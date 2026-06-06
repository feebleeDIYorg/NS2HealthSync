import Testing
@testable import NightscoutHealthSync

struct SecurityUtilityTests {
    @Test
    func redactsSecretsFromQueryStringsAndHeaders() {
        let input = """
        https://example.org/api/v1/status.json?token=plain-token&count=1
        api-secret: plain-secret
        Authorization: Bearer plain-bearer
        access_token=plain-access-token
        """

        let redacted = Redactor.redact(input)

        #expect(redacted?.contains("plain-token") == false)
        #expect(redacted?.contains("plain-secret") == false)
        #expect(redacted?.contains("plain-bearer") == false)
        #expect(redacted?.contains("plain-access-token") == false)
        #expect(redacted?.contains("<redacted>") == true)
    }

    @Test
    func producesStableKnownHashes() {
        #expect(PayloadHasher.sha1Hex("my-secret") == "5c5a15a8b0b3e154d77746945e563ba40100681b")
        #expect(PayloadHasher.sha256Hex("nightscout") == "e7cb946ca284bfdc406424851d6fe70f4f01258b8f5d2b6a1e120678c63fd531")
    }
}
