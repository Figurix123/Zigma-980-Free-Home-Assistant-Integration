import Foundation
import Combine

@MainActor
final class RobotStore: ObservableObject {
    @Published private(set) var status: RobotStatus?
    @Published private(set) var map: RobotMap?
    @Published private(set) var isConnected = false
    @Published private(set) var isLoading = false
    @Published private(set) var isCommandInFlight = false
    @Published private(set) var hasStoredCredential = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var commandMessage: String?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var successCount = 0
    @Published var baseAddress: String

    @Published private(set) var connectionID = UUID()
    var webURL: URL? { client?.baseURL }
    private var credential: String?
    private var client: RobotClient?
    private var pollingTask: Task<Void, Never>?

    init() {
        baseAddress = UserDefaults.standard.string(forKey: "robot-address") ?? ""
        credential = KeychainStore.read()
        hasStoredCredential = credential != nil
        if let credential { client = try? RobotClient(address: baseAddress, token: credential) }
    }

    func startPolling() {
        guard pollingTask == nil else { return }
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func refresh() async {
        guard !isLoading, !isCommandInFlight else { return }
        guard let credential, !credential.isEmpty else {
            isConnected = false
            return
        }
        let activeClient: RobotClient
        if let client {
            activeClient = client
        } else {
            do {
                activeClient = try RobotClient(address: baseAddress, token: credential)
                client = activeClient
            } catch {
                isConnected = false
                errorMessage = error.localizedDescription
                return
            }
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let latestStatus = try await activeClient.fetchStatus()
            guard client === activeClient else { return }
            status = latestStatus
            isConnected = true
            errorMessage = nil
            lastUpdated = Date()
            let currentMap = try? await activeClient.fetchMap()
            if client === activeClient { map = currentMap }
        } catch {
            isConnected = false
            errorMessage = error.localizedDescription
        }
    }

    func connect(address: String, password: String) async -> Bool {
        guard !isLoading else { return false }
        if password.isEmpty, (try? RobotClient(address: address, token: "").baseURL) != client?.baseURL {
            errorMessage = "Bitte gib für diese Adresse das Passwort ein."
            return false
        }
        let candidatePassword = password.isEmpty ? credential : password
        guard let candidatePassword, !candidatePassword.isEmpty else {
            errorMessage = "Gib das Roboterpasswort ein."
            return false
        }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            let candidate = try RobotClient(address: address, token: candidatePassword)
            let newStatus = try await candidate.fetchStatus()
            let newMap = try? await candidate.fetchMap()
            try KeychainStore.save(candidatePassword)
            baseAddress = candidate.baseURL.absoluteString
            UserDefaults.standard.set(baseAddress, forKey: "robot-address")
            credential = candidatePassword
            hasStoredCredential = true
            client = candidate
            connectionID = UUID()
            status = newStatus
            map = newMap
            isConnected = true
            lastUpdated = Date()
            errorMessage = nil
            return true
        } catch {
            isConnected = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func clearCredential() {
        KeychainStore.delete()
        credential = nil
        client = nil
        connectionID = UUID()
        hasStoredCredential = false
        status = nil
        map = nil
        isConnected = false
        errorMessage = nil
        commandMessage = nil
    }

    func startOrResume(fanPower: Int, waterLevel: Int) async {
        guard let status else { return }
        let action = status.isPaused ? "resume" : "clean"
        var payload: [String: Any] = ["action": action]
        if status.isMopping {
            payload["clean_mode"] = "mop"
            payload["water_level"] = waterLevel
        } else {
            payload["fan_power"] = fanPower
        }
        await send(payload)
    }

    func pause() async { await send(["action": "pause"]) }
    func dock() async { await send(["action": "dock"]) }
    func setFan(_ level: Int) async { await send(["action": "setfan", "fan_power": level]) }
    func setWater(_ level: Int) async { await send(["action": "setwater", "water_level": level]) }

    func setOption(_ name: String, enabled: Bool) async {
        guard name == "y_mop" || name == "dnd" else { return }
        guard status?.optionsEditable == true else { return }
        await send(["action": "setoption", name: enabled])
    }

    private func send(_ payload: [String: Any]) async {
        let action = payload["action"] as? String
        let permitted = action == "setoption" ? status?.optionsEditable == true : status?.capabilities?.basicControl == true
        guard !isCommandInFlight, isConnected, permitted, let client else { return }
        isCommandInFlight = true
        errorMessage = nil
        commandMessage = nil
        defer { isCommandInFlight = false }
        do {
            try await client.sendCommand(payload)
            successCount += 1
            commandMessage = "Befehl gesendet · warte auf Roboter-Rückmeldung"
            isCommandInFlight = false
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
