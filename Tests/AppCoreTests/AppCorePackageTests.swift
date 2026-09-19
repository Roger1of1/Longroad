import Testing
@testable import AppCore

@Suite("AppCore 包立项")
struct AppCorePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(AppCore.version == "3.0.0")
    }
}
