import Testing

@testable import CopypastaCore

@Suite struct AppIdentityTests {
    @Test func nameIsLowercase() {
        #expect(AppIdentity.name == AppIdentity.name.lowercased())
    }

    @Test func bundleIDMatchesDecision() {
        #expect(AppIdentity.bundleID == "site.yamnyk.copypasta")
    }
}
