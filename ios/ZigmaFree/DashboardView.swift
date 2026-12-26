import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: RobotStore
    let openSettings: () -> Void
    @State private var fanPower = 3
    @State private var waterLevel = 2

    private var canControl: Bool {
        store.isConnected && store.status?.capabilities?.basicControl == true && !store.isCommandInFlight
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZigmaSpacing.roomy) {
                header
                if let status = store.status {
                    statusCard(status)
                    controlCard(status)
                    optionsCard(status)
                    statsGrid(status)
                } else {
                    connectCard
                }
                feedback
                footer
            }
            .padding(.horizontal, ZigmaSpacing.roomy)
            .padding(.top, ZigmaSpacing.compact)
            .padding(.bottom, 30)
        }
        .background(ZigmaPalette.canvas.ignoresSafeArea())
        .navigationTitle("Zigma Free")
        .navigationBarTitleDisplayMode(.large)
        .sensoryFeedback(.success, trigger: store.successCount)
        .onAppear {
            fanPower = store.status?.fanSetting?.level.flatMap { (1...3).contains($0) ? $0 : nil } ?? 3
            waterLevel = store.status?.water?.level.flatMap { (1...3).contains($0) ? $0 : nil } ?? 2
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(store.status?.robot ?? "Spark 980")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(ZigmaPalette.ink)
                Text("Lokale Robotersteuerung")
                    .font(.subheadline)
                    .foregroundStyle(ZigmaPalette.secondaryInk)
            }
            Spacer()
            StatusPill(
                title: store.isConnected ? (store.status?.fresh == true ? "Verbunden" : "Daten alt") : "Offline",
                symbol: store.isConnected ? (store.status?.fresh == true ? "wifi" : "clock") : "wifi.slash",
                color: store.isConnected ? (store.status?.fresh == true ? ZigmaPalette.success : ZigmaPalette.warning) : ZigmaPalette.danger
            )
        }
    }

    private func statusCard(_ status: RobotStatus) -> some View {
        let state = status.displayState
        return ZigmaCard {
            HStack(alignment: .top, spacing: ZigmaSpacing.regular) {
                ZStack {
                    Circle().fill(ZigmaPalette.accent.opacity(0.12)).frame(width: 56, height: 56)
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(ZigmaPalette.accent)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(status.hasReportedError ? "Roboter meldet einen Fehler" : state.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(status.hasReportedError ? ZigmaPalette.danger : ZigmaPalette.ink)
                    Text(status.hasReportedError ? (status.error ?? "Fehlerstatus") : state.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(ZigmaPalette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 12) {
                Label(status.isMopping ? "Wassertank" : (status.accessory == "dustbin" ? "Staubbehälter" : "Zubehör unbekannt"), systemImage: status.isMopping ? "drop.fill" : "wind")
                Spacer(minLength: 8)
                if let battery = status.batteryLevel {
                    Label("\(Int(battery.rounded())) %", systemImage: battery < 20 ? "battery.25percent" : "battery.100percent")
                        .accessibilityLabel("Akkustand \(Int(battery.rounded())) Prozent")
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(ZigmaPalette.secondaryInk)
            .padding(.top, 4)
            if let battery = status.batteryLevel {
                ProgressView(value: min(max(battery, 0), 100), total: 100)
                    .tint(battery < 20 ? ZigmaPalette.warning : ZigmaPalette.accent)
                    .accessibilityLabel("Akku")
                    .accessibilityValue("\(Int(battery.rounded())) Prozent")
            }
        }
    }

    private func controlCard(_ status: RobotStatus) -> some View {
        ZigmaCard {
            SectionLabel(title: "Steuerung", detail: status.isMopping ? "Wischen" : "Saugen")
            Button {
                Task { await store.startOrResume(fanPower: fanPower, waterLevel: waterLevel) }
            } label: {
                HStack(spacing: 10) {
                    if store.isCommandInFlight { ProgressView().tint(ZigmaPalette.accentContrast) }
                    else { Image(systemName: status.isPaused ? "play.fill" : "sparkles") }
                    Text(store.isCommandInFlight ? "Sende Befehl …" : (status.isPaused ? "Fortsetzen" : (status.isMopping ? "Wischen starten" : "Reinigung starten")))
                        .font(.headline.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(ZigmaPalette.accentContrast)
                .padding(.horizontal, 18)
                .frame(minHeight: 56)
                .background(ZigmaPalette.accent, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canControl)
            .opacity(canControl ? 1 : 0.55)
            .accessibilityHint("Sendet den lokalen Reinigungsbefehl an den Roboter.")

            HStack(spacing: 10) {
                SecondaryActionButton(title: "Pause", symbol: "pause.fill", enabled: canControl && !status.isPaused) {
                    Task { await store.pause() }
                }
                SecondaryActionButton(title: "Zur Station", symbol: "house.fill", enabled: canControl) {
                    Task { await store.dock() }
                }
            }
        }
    }

    @ViewBuilder
    private func optionsCard(_ status: RobotStatus) -> some View {
        ZigmaCard {
            SectionLabel(title: status.isMopping ? "Wasserfluss" : "Saugstärke", detail: "Stufe 1–3")
            Picker(status.isMopping ? "Wasserfluss" : "Saugstärke", selection: status.isMopping ? $waterLevel : $fanPower) {
                Text(status.isMopping ? "Niedrig" : "Leise").tag(1)
                Text(status.isMopping ? "Mittel" : "Normal").tag(2)
                Text(status.isMopping ? "Hoch" : "Stark").tag(3)
            }
            .pickerStyle(.segmented)
            .disabled(!canControl)
            .accessibilityLabel(status.isMopping ? "Wasserfluss" : "Saugstärke")
            .onChange(of: fanPower) { _, value in
                guard !status.isMopping else { return }
                Task { await store.setFan(value) }
            }
            .onChange(of: waterLevel) { _, value in
                guard status.isMopping else { return }
                Task { await store.setWater(value) }
            }

            if status.optionsEditable == true {
                Divider().overlay(ZigmaPalette.line)
                OptionalRobotToggle(title: "Y-Muster", subtitle: "Zickzack-Wischmuster", symbol: "water.waves", value: status.yMop, enabled: store.isConnected && !store.isCommandInFlight) { value in
                    Task { await store.setOption("y_mop", enabled: value) }
                }
                OptionalRobotToggle(title: "Nicht stören", subtitle: "Sprachmeldungen unterdrücken", symbol: "moon.zzz", value: status.dnd, enabled: store.isConnected && !store.isCommandInFlight) { value in
                    Task { await store.setOption("dnd", enabled: value) }
                }
            }
        }
    }

    private func statsGrid(_ status: RobotStatus) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            MetricCard(title: "Fläche", value: status.cleanAreaSquareMeters.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—", unit: "m²", symbol: "square.dashed")
            MetricCard(title: "Laufzeit", value: status.cleanTimeSeconds.map { Int($0 / 60).formatted() } ?? "—", unit: "Min.", symbol: "clock")
            MetricCard(title: "WLAN", value: status.wifi?.signalDBM.map { Int($0.rounded()).formatted() } ?? "—", unit: "dBm", symbol: "wifi")
            MetricCard(title: "Karte", value: store.map?.available == true ? "Verfügbar" : "Wartet", unit: "", symbol: "map")
        }
    }

    private var connectCard: some View {
        ZigmaCard {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(ZigmaPalette.accent)
            Text("Verbinde deinen Roboter")
                .font(.title3.weight(.bold))
                .foregroundStyle(ZigmaPalette.ink)
            Text(store.hasStoredCredential ? "Die lokale Steuerung ist gerade nicht erreichbar." : "Trage die lokale Adresse und das Roboterpasswort ein, um loszulegen.")
                .font(.subheadline)
                .foregroundStyle(ZigmaPalette.secondaryInk)
            Button("Verbindung einrichten", systemImage: "slider.horizontal.3", action: openSettings)
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 48)
        }
    }

    @ViewBuilder
    private var feedback: some View {
        if let message = store.errorMessage {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(ZigmaPalette.danger)
                .padding(.horizontal, 5)
        } else if let message = store.commandMessage {
            Label(message, systemImage: "checkmark.circle")
                .font(.footnote)
                .foregroundStyle(ZigmaPalette.secondaryInk)
                .padding(.horizontal, 5)
        }
    }

    private var footer: some View {
        HStack {
            Image(systemName: "lock.shield")
            Text("Verbindung nur im Heimnetz")
            Spacer()
            if let lastUpdated = store.lastUpdated {
                Text("Aktualisiert \(lastUpdated.formatted(date: .omitted, time: .shortened))")
            }
        }
        .font(.caption2)
        .foregroundStyle(ZigmaPalette.secondaryInk)
        .accessibilityElement(children: .combine)
    }
}

private struct SecondaryActionButton: View {
    let title: String
    let symbol: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(ZigmaPalette.elevated, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(ZigmaPalette.ink)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityHint(title == "Zur Station" ? "Sendet den Rückkehrbefehl an den Roboter." : "Pausiert die aktuelle Reinigung.")
    }
}

private struct OptionalRobotToggle: View {
    let title: String
    let subtitle: String
    let symbol: String
    let value: Bool?
    let enabled: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(ZigmaPalette.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(ZigmaPalette.ink)
                Text(value == nil ? "Status nicht verfügbar" : subtitle)
                    .font(.caption)
                    .foregroundStyle(ZigmaPalette.secondaryInk)
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: Binding(get: { value ?? false }, set: onChange))
                .labelsHidden()
                .disabled(!enabled || value == nil)
                .accessibilityLabel(title)
                .accessibilityValue(value == nil ? "Status nicht verfügbar" : ((value ?? false) ? "Ein" : "Aus"))
        }
        .padding(.vertical, 3)
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let unit: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(ZigmaPalette.secondaryInk)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title3.weight(.bold)).foregroundStyle(ZigmaPalette.ink)
                if !unit.isEmpty { Text(unit).font(.caption).foregroundStyle(ZigmaPalette.secondaryInk) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
        .background(ZigmaPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ZigmaPalette.line.opacity(0.7), lineWidth: 0.7) }
        .accessibilityElement(children: .combine)
    }
}
