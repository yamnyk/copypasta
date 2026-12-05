import CopypastaCore
import Testing

@Suite struct SmokeTests {
    @Test func coreIsLinked() {
        #expect(AppIdentity.name == "copypasta")
    }
}
