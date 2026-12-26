import SwiftUI

struct RobotMapView: View {
    @EnvironmentObject private var store: RobotStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZigmaSpacing.roomy) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Zuhause")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(ZigmaPalette.ink)
                        Text("Karte vom Roboter")
                            .font(.subheadline)
                            .foregroundStyle(ZigmaPalette.secondaryInk)
                    }
                    Spacer()
                    Button {
                        Task { await store.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(ZigmaPalette.accent)
                            .frame(width: 44, height: 44)
                            .background(ZigmaPalette.elevated, in: Circle())
                    }
                    .accessibilityLabel("Karte und Status aktualisieren")
                    .disabled(store.isLoading)
                }

                if let map = store.map, map.usableGrid {
                    ZigmaCard {
                        HStack {
                            SectionLabel(title: "Aktuelle Karte", detail: map.source == "synthetic" ? "Beispiel" : "Lokal")
                        }
                        RobotMapCanvas(map: map, status: store.status)
                            .frame(height: 310)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                            .accessibilityLabel(mapAccessibilityDescription(map: map, status: store.status))
                            .accessibilityAddTraits(.isImage)
                        HStack(spacing: 16) {
                            LegendItem(color: ZigmaPalette.mapWall, title: "Wand")
                            LegendItem(color: ZigmaPalette.mapDetail, title: "Details")
                            LegendItem(color: ZigmaPalette.accent, title: "Roboter")
                            Spacer(minLength: 0)
                        }
                    }
                    if let position = map.bestPosition(status: store.status) {
                        Label("Position \(position.x.formatted(.number.precision(.fractionLength(0)))) · \(position.y.formatted(.number.precision(.fractionLength(0))))", systemImage: "location.fill")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(ZigmaPalette.secondaryInk)
                            .padding(.horizontal, 5)
                    } else {
                        Label("Roboterposition gerade nicht verfügbar", systemImage: "location.slash")
                            .font(.footnote)
                            .foregroundStyle(ZigmaPalette.secondaryInk)
                            .padding(.horizontal, 5)
                    }
                } else {
                    ZigmaCard {
                        Image(systemName: "map")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(ZigmaPalette.accent)
                        Text(store.map?.resetPending == true || store.status?.mapResetPending == true ? "Neue Karte wird erwartet" : "Karte noch nicht verfügbar")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(ZigmaPalette.ink)
                        Text(store.isConnected ? "Die lokale Schnittstelle hat aktuell keine lesbare Karte gemeldet." : "Verbinde dich mit dem Roboter im Heimnetz, um die Karte zu laden.")
                            .font(.subheadline)
                            .foregroundStyle(ZigmaPalette.secondaryInk)
                        if store.isLoading { ProgressView().tint(ZigmaPalette.accent) }
                    }
                }
                if let message = store.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(ZigmaPalette.danger)
                        .padding(.horizontal, 5)
                }
            }
            .padding(.horizontal, ZigmaSpacing.roomy)
            .padding(.top, ZigmaSpacing.compact)
            .padding(.bottom, 30)
        }
        .background(ZigmaPalette.canvas.ignoresSafeArea())
        .navigationTitle("Karte")
        .navigationBarTitleDisplayMode(.large)
    }

    private func mapAccessibilityDescription(map: RobotMap, status: RobotStatus?) -> String {
        let location = map.bestPosition(status: status).map { "Roboter bei \(Int($0.x)), \(Int($0.y))." } ?? "Roboterposition nicht verfügbar."
        return "Karte mit \(map.width ?? 0) mal \(map.height ?? 0) Rasterzellen. \(location)"
    }
}

private struct RobotMapCanvas: View {
    let map: RobotMap
    let status: RobotStatus?

    var body: some View {
        Canvas { context, size in
            guard map.usableGrid, let width = map.width, let height = map.height, let cells = map.cells else { return }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ZigmaPalette.mapFloor))
            let inset: CGFloat = 14
            let scale = min((size.width - inset * 2) / CGFloat(width), (size.height - inset * 2) / CGFloat(height))
            guard scale > 0 else { return }
            let drawWidth = CGFloat(width) * scale
            let drawHeight = CGFloat(height) * scale
            let origin = CGPoint(x: (size.width - drawWidth) / 2, y: (size.height - drawHeight) / 2)
            let step = max(1, Int(ceil(sqrt(Double(cells.count) / 320_000))))
            var floor = Path()
            var walls = Path()
            var details = Path()
            for y in stride(from: 0, to: height, by: step) {
                for x in stride(from: 0, to: width, by: step) {
                    let value = cells[y * width + x]
                    let rect = CGRect(x: origin.x + CGFloat(x) * scale,
                                      y: origin.y + CGFloat(y) * scale,
                                      width: CGFloat(min(step, width - x)) * scale + 0.2,
                                      height: CGFloat(min(step, height - y)) * scale + 0.2)
                    switch value {
                    case 0: floor.addRect(rect)
                    case 1: walls.addRect(rect)
                    case 2: details.addRect(rect)
                    default: break
                    }
                }
            }
            context.fill(floor, with: .color(ZigmaPalette.mapFloor))
            context.fill(walls, with: .color(ZigmaPalette.mapWall))
            context.fill(details, with: .color(ZigmaPalette.mapDetail))

            if let pathPoints = map.path, pathPoints.count > 1 {
                var path = Path()
                for (index, point) in pathPoints.enumerated() {
                    let mapped = CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
                    if index == 0 { path.move(to: mapped) } else { path.addLine(to: mapped) }
                }
                context.stroke(path, with: .color(ZigmaPalette.ink.opacity(0.48)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: [4, 4]))
            }

            if let dock = map.dock {
                let center = CGPoint(x: origin.x + dock.x * scale, y: origin.y + dock.y * scale)
                let dockRect = CGRect(x: center.x - 6, y: center.y - 5, width: 12, height: 10)
                context.fill(Path(roundedRect: dockRect, cornerRadius: 3), with: .color(ZigmaPalette.success))
                context.stroke(Path(roundedRect: dockRect, cornerRadius: 3), with: .color(ZigmaPalette.surface), lineWidth: 1.5)
            }

            if let robot = map.bestPosition(status: status) {
                let center = CGPoint(x: origin.x + robot.x * scale, y: origin.y + robot.y * scale)
                let outer = CGRect(x: center.x - 9, y: center.y - 9, width: 18, height: 18)
                let inner = CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)
                context.fill(Path(ellipseIn: outer), with: .color(ZigmaPalette.surface))
                context.fill(Path(ellipseIn: inner), with: .color(ZigmaPalette.accent))
                context.stroke(Path(ellipseIn: outer), with: .color(ZigmaPalette.accent), lineWidth: 2)
            }
        }
        .background(ZigmaPalette.mapFloor)
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(ZigmaPalette.line.opacity(0.7), lineWidth: 0.8)
        }
    }
}

private struct LegendItem: View {
    let color: Color
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.caption2).foregroundStyle(ZigmaPalette.secondaryInk)
        }
        .accessibilityElement(children: .combine)
    }
}
