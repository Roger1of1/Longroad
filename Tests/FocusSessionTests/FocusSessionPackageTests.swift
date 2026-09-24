import Testing
@testable import FocusSession

@Suite("FocusSession 包立项")
struct FocusSessionPackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(FocusSession.version == "3.2.0")
    }
}
