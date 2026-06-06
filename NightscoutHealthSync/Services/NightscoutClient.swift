import Foundation

enum NightscoutClientError: LocalizedError {
    case missingURL
    case insecureURL
    case invalidURL(String)
    case missingCredential
    case badResponse(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingURL:
            "Nightscout-URL fehlt."
        case .insecureURL:
            "Nur HTTPS ist erlaubt. HTTP kann nur im lokalen Testmodus aktiviert werden."
        case .invalidURL(let value):
            "Ungültige Nightscout-URL: \(value)"
        case .missingCredential:
            "Zugangsdaten fehlen."
        case .badResponse(let status, let body):
            "Nightscout antwortete mit Status \(status): \(Redactor.redact(body) ?? "")"
        }
    }
}

struct NightscoutClientConfiguration {
    let baseURLString: String
    let authMethod: AuthMethod
    let credential: String?
    let allowHTTPForLocalTesting: Bool
}

final class NightscoutClient: @unchecked Sendable {
    private let configuration: NightscoutClientConfiguration
    private let decoder = JSONDecoder()

    init(configuration: NightscoutClientConfiguration) {
        self.configuration = configuration
    }

    func fetchStatus() async throws -> NightscoutStatus {
        do {
            return try await get(path: ["status.json"], queryItems: [])
        } catch {
            return try await get(path: ["status"], queryItems: [])
        }
    }

    func fetchEntries(from startDate: Date, to endDate: Date) async throws -> [NightscoutEntry] {
        let queryItems = [
            URLQueryItem(name: "count", value: "100000"),
            URLQueryItem(name: "find[date][$gte]", value: String(Int(startDate.timeIntervalSince1970 * 1000))),
            URLQueryItem(name: "find[date][$lte]", value: String(Int(endDate.timeIntervalSince1970 * 1000)))
        ]
        return try await get(path: ["entries", "sgv.json"], queryItems: queryItems)
    }

    func fetchTreatments(from startDate: Date, to endDate: Date) async throws -> [NightscoutTreatment] {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let queryItems = [
            URLQueryItem(name: "count", value: "100000"),
            URLQueryItem(name: "find[created_at][$gte]", value: iso.string(from: startDate)),
            URLQueryItem(name: "find[created_at][$lte]", value: iso.string(from: endDate))
        ]
        return try await get(path: ["treatments.json"], queryItems: queryItems)
    }

    func makeRequest(path: [String], queryItems: [URLQueryItem]) throws -> URLRequest {
        var components = URLComponents(url: try apiURL(path: path), resolvingAgainstBaseURL: false)
        var items = queryItems
        if configuration.authMethod == .accessToken, let credential = configuration.credential?.trimmedNonEmpty {
            items.append(URLQueryItem(name: "token", value: credential))
        }
        components?.queryItems = items.isEmpty ? nil : items

        guard let url = components?.url else {
            throw NightscoutClientError.invalidURL(configuration.baseURLString)
        }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if configuration.authMethod == .apiSecret {
            guard let credential = configuration.credential?.trimmedNonEmpty else {
                throw NightscoutClientError.missingCredential
            }
            request.setValue(PayloadHasher.sha1Hex(credential), forHTTPHeaderField: "api-secret")
        }
        return request
    }

    private func get<Response: Decodable>(path: [String], queryItems: [URLQueryItem]) async throws -> Response {
        let request = try makeRequest(path: path, queryItems: queryItems)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NightscoutClientError.badResponse(-1, "Keine HTTP-Antwort")
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let body = String(data: Data(data.prefix(512)), encoding: .utf8) ?? ""
            throw NightscoutClientError.badResponse(httpResponse.statusCode, body)
        }

        return try decoder.decode(Response.self, from: data)
    }

    private func apiURL(path: [String]) throws -> URL {
        let base = try normalizedBaseURL()
        return path.reduce(base) { partial, component in
            partial.appendingPathComponent(component)
        }
    }

    private func normalizedBaseURL() throws -> URL {
        var input = configuration.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { throw NightscoutClientError.missingURL }
        if !input.contains("://") {
            input = "https://\(input)"
        }
        guard var components = URLComponents(string: input), let scheme = components.scheme?.lowercased() else {
            throw NightscoutClientError.invalidURL(configuration.baseURLString)
        }
        if scheme != "https" && !(configuration.allowHTTPForLocalTesting && scheme == "http") {
            throw NightscoutClientError.insecureURL
        }

        var path = components.path
        while path.hasSuffix("/") {
            path.removeLast()
        }
        if !path.hasSuffix("/api/v1") {
            path += "/api/v1"
        }
        components.path = path
        components.query = nil
        components.fragment = nil
        guard let url = components.url else {
            throw NightscoutClientError.invalidURL(configuration.baseURLString)
        }
        return url
    }
}

private extension String {
    var trimmedNonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
