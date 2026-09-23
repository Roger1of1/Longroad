import Testing
@testable import AgeEngine

@Suite("AgeEngine 包立项")
struct AgeEnginePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(AgeEngine.version == "3.2.0")
    }
}
