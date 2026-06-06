import Foundation
import Testing
@testable import NightscoutHealthSync

struct NightscoutClientTests {
    @Test
    func normalizesHostToHTTPSApiV1AndRemovesQuery() throws {
        let client = NightscoutClient(
            configuration: NightscoutClientConfiguration(
                baseURLString: " example.org/nightscout?token=old#fragment ",
                authMethod: .accessToken,
                credential: "new-token",
                allowHTTPForLocalTesting: false
            )
        )

        let request = try client.makeRequest(path: ["status.json"], queryItems: [])
        let components = try #require(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))

        #expect(components.scheme == "https")
        #expect(components.host == "example.org")
        #expect(components.path == "/nightscout/api/v1/status.json")
        #expect(components.queryItems == [URLQueryItem(name: "token", value: "new-token")])
    }

    @Test
    func rejectsHTTPUnlessLocalTestModeIsEnabled() throws {
        let client = NightscoutClient(
            configuration: NightscoutClientConfiguration(
                baseURLString: "http://example.org",
                authMethod: .accessToken,
                credential: "token",
                allowHTTPForLocalTesting: false
            )
        )

        do {
            _ = try client.makeRequest(path: ["status.json"], queryItems: [])
            Issue.record("HTTP ohne lokalen Testmodus muss abgelehnt werden.")
        } catch NightscoutClientError.insecureURL {
            return
        } catch {
            Issue.record("Unerwarteter Fehler: \(error)")
        }
    }

    @Test
    func allowsHTTPWhenLocalTestModeIsEnabled() throws {
        let client = NightscoutClient(
            configuration: NightscoutClientConfiguration(
                baseURLString: "http://localhost:1337",
                authMethod: .accessToken,
                credential: "token",
                allowHTTPForLocalTesting: true
            )
        )

        let request = try client.makeRequest(path: ["status.json"], queryItems: [])
        #expect(request.url?.scheme == "http")
        #expect(request.url?.host == "localhost")
    }

    @Test
    func sendsAPISecretAsSHA1Header() throws {
        let client = NightscoutClient(
            configuration: NightscoutClientConfiguration(
                baseURLString: "https://example.org",
                authMethod: .apiSecret,
                credential: "my-secret",
                allowHTTPForLocalTesting: false
            )
        )

        let request = try client.makeRequest(path: ["status.json"], queryItems: [])

        #expect(request.value(forHTTPHeaderField: "api-secret") == PayloadHasher.sha1Hex("my-secret"))
        #expect(request.value(forHTTPHeaderField: "api-secret") != "my-secret")
        #expect(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems == nil)
    }

    @Test
    func redactsSecretsFromHTTPErrorDescriptions() throws {
        let error = NightscoutClientError.badResponse(
            401,
            #"{"message":"token=raw-token api-secret: raw-secret"}"#
        )

        let description = try #require(error.errorDescription)

        #expect(description.contains("401"))
        #expect(description.contains("raw-token") == false)
        #expect(description.contains("raw-secret") == false)
        #expect(description.contains("<redacted>"))
    }
}
