import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: RobotStore
    @State private var address = ""
    @State private var password = ""
    @State private var showForgetConfirmation = false
    @FocusState private var focus: Field?

    private enum Field { case address, password }

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    TextField("zigma.local:8765", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .address)
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel("Lokale Roboteradresse")
                } label: {
                    Label("Roboteradresse", systemImage: "network")
                }
                LabeledContent {
                    SecureField(store.hasStoredCredential ? "Gespeichert · leer lassen zum Beibehalten" : "Roboterpasswort", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .password)
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel("Roboterpasswort")
                } label: {
                    Label("Zugriffsschlüssel", systemImage: "key.fill")
                }
                Button {
                    focus = nil
                    Task { await connect() }
                } label: {
                    HStack {
                        if store.isLoading { ProgressView().tint(ZigmaPalette.accentContrast) }
                        Text(store.isLoading ? "Verbinde …" : "Verbinden & speichern")
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .foregroundStyle(ZigmaPalette.accentContrast)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(ZigmaPalette.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 4, trailing: 0))
                .listRowBackground(Color.clear)
                .disabled(store.isLoading || (password.isEmpty && !store.hasStoredCredential))
            } header: {
                Text("Lokale Verbindung")
            } footer: {
                Text("Zigma Free läuft auf dem Roboter. Die App verbindet sich direkt im Heimnetz über Port 8765.")
            }

            if let error = store.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(ZigmaPalette.danger)
                }
            } else if store.isConnected {
                Section {
                    Label("Roboter erreichbar", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(ZigmaPalette.success)
                    if store.hasStoredCredential {
                        Label("Zugriffsschlüssel sicher auf diesem iPhone gespeichert", systemImage: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(ZigmaPalette.secondaryInk)
                    }
                }
            }

            Section {
                Label("Nur Heimnetz", systemImage: "house.lodge.fill")
                    .font(.subheadline.weight(.medium))
                Text("Die App akzeptiert private IP-Adressen und lokale Gerätenamen. Sie nutzt keinen Cloud-Dienst und stellt keinen Fernzugriff bereit.")
                    .font(.footnote)
                    .foregroundStyle(ZigmaPalette.secondaryInk)
            } header: {
                Text("Datenschutz")
            }

            if store.hasStoredCredential {
                Section {
                    Button(role: .destructive) {
                        showForgetConfirmation = true
                    } label: {
                        Label("Zugriffsschlüssel löschen", systemImage: "trash")
                    }
                }
            }

            Section {
                HStack {
                    Text("App")
                    Spacer()
                    Text("Zigma Free · 1.2.0")
                        .foregroundStyle(ZigmaPalette.secondaryInk)
                }
                HStack {
                    Text("Schnittstelle")
                    Spacer()
                    Text("Lokale Zigma-Free-API")
                        .foregroundStyle(ZigmaPalette.secondaryInk)
                }
            } header: {
                Text("Über")
            }
        }
        .scrollContentBackground(.hidden)
        .background(ZigmaPalette.canvas)
        .tint(ZigmaPalette.accent)
        .navigationTitle("Einstellungen")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog("Zugriffsschlüssel löschen?", isPresented: $showForgetConfirmation, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                store.clearCredential()
                password = ""
            }
            Button("Abbrechen", role: .cancel) { }
        } message: {
            Text("Du musst das Roboterpasswort erneut eingeben, um dich wieder zu verbinden.")
        }
        .onAppear {
            if address.isEmpty { address = store.baseAddress }
        }
    }

    private func connect() async {
        let succeeded = await store.connect(address: address, password: password)
        if succeeded { password = "" }
    }
}
