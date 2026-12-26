import Foundation

enum RobotClientError: LocalizedError {
    case invalidAddress(String)
    case unauthorized
    case server(String)
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidAddress(let message): return message
        case .unauthorized: return "Der Zugriffsschlüssel stimmt nicht. Prüfe das Roboterpasswort in den Einstellungen."
        case .server(let message): return message
        case .unexpectedResponse: return "Die Antwort des Roboters konnte nicht gelesen werden."
        }
    }
}

@MainActor
final class RobotClient {
    let baseURL: URL
    private let token: String
    private let session: URLSession
    private let decoder = JSONDecoder()
    private var cachedMap: RobotMap?
    private var mapETag: String?

    init(address: String, token: String) throws {
        baseURL = try Self.localBaseURL(from: address)
        self.token = token
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 6
        configuration.timeoutIntervalForResource = 9
        configuration.waitsForConnectivity = false
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
    }

    func fetchStatus() async throws -> RobotStatus {
        let status: RobotStatus = try await get("/api/status")
        guard status.workingStatus != nil || status.capabilities != nil else {
            throw RobotClientError.unexpectedResponse
        }
        return status
    }

    func fetchMap() async throws -> RobotMap {
        var headers: [String: String] = [:]
        if let mapETag { headers["If-None-Match"] = mapETag }
        let (data, response) = try await requestData("/api/map", method: "GET", body: nil, headers: headers)
        if response.statusCode == 304 {
            guard let cachedMap else { throw RobotClientError.unexpectedResponse }
            return cachedMap
        }
        let map: RobotMap
        do { map = try decoder.decode(RobotMap.self, from: data) }
        catch { throw RobotClientError.server("Die Roboterantwort hat ein unerwartetes Format.") }
        cachedMap = map
        mapETag = response.value(forHTTPHeaderField: "ETag")
        return map
    }

    func sendCommand(_ payload: [String: Any]) async throws {
        let body = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        let response: CommandResponse = try await request("/api/commands", method: "POST", body: body)
        guard response.accepted else { throw RobotClientError.server("Der Roboter hat den Befehl nicht angenommen.") }
    }

    func sendSetting(action: String, value: Bool) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["action": "setoption", action: value], options: [.sortedKeys])
        let response: CommandResponse = try await request("/api/commands", method: "POST", body: body)
        guard response.accepted else { throw RobotClientError.server("Die Einstellung wurde nicht angenommen.") }
    }

    private func get<Value: Decodable>(_ path: String) async throws -> Value {
        try await request(path, method: "GET", body: nil)
    }

    private func request<Value: Decodable>(_ path: String, method: String, body: Data?) async throws -> Value {
        let (data, _) = try await requestData(path, method: method, body: body)
        do { return try decoder.decode(Value.self, from: data) }
        catch { throw RobotClientError.server("Die Roboterantwort hat ein unerwartetes Format.") }
    }

    private func requestData(
        _ path: String,
        method: String,
        body: Data?,
        headers: [String: String] = [:]
    ) async throws -> (Data, HTTPURLResponse) {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw RobotClientError.unexpectedResponse
        }
        components.path = path
        guard let url = components.url else { throw RobotClientError.unexpectedResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = method == "GET" ? 6 : 8
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "X-Zigma-Request")
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let response = response as? HTTPURLResponse else { throw RobotClientError.unexpectedResponse }
        if response.statusCode == 401 { throw RobotClientError.unauthorized }
        if response.statusCode == 304 { return (data, response) }
        guard (200..<300).contains(response.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw RobotClientError.server(message ?? "Der Roboter antwortete mit HTTP \(response.statusCode).")
        }
        return (data, response)
    }

    private static func localBaseURL(from rawValue: String) throws -> URL {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw RobotClientError.invalidAddress("Gib die lokale Adresse deines Roboters ein.") }
        let candidate = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        guard var components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = components.host?.lowercased(), !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.path.isEmpty || components.path == "/" else {
            throw RobotClientError.invalidAddress("Nutze eine lokale Adresse wie zigma.local.")
        }
        guard isLocalHost(host) else {
            throw RobotClientError.invalidAddress("Die App ist für dein Heimnetz gedacht. Verwende eine private IP-Adresse oder einen lokalen .local-Namen.")
        }
        if components.port == nil { components.port = 8765 }
        components.path = ""
        guard let url = components.url else { throw RobotClientError.invalidAddress("Die Roboteradresse ist ungültig.") }
        return url
    }

    private static func isLocalHost(_ host: String) -> Bool {
        if host == "localhost" || host.hasSuffix(".local") { return true }
        if !host.contains(".") && !host.contains(":") {
            return host.contains(where: { $0.isLetter }) && !host.hasPrefix("0x")
        }
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count == 4 {
            let octets = parts.compactMap { UInt8($0) }
            guard octets.count == 4, octets.map({ String($0) }).joined(separator: ".") == host else { return false }
            if octets[0] == 10 || octets[0] == 127 || octets[0] == 169 && octets[1] == 254 { return true }
            if octets[0] == 192 && octets[1] == 168 { return true }
            if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        }
        let ipv6 = host.lowercased()
        return ipv6.contains(":") && (ipv6.hasPrefix("fd") || ipv6.hasPrefix("fc") || ipv6.hasPrefix("fe80:") || ipv6 == "::1")
    }
}

private struct CommandResponse: Decodable {
    let accepted: Bool
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
