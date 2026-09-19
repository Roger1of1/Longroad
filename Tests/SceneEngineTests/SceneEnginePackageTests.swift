import Testing
@testable import SceneEngine

@Suite("SceneEngine 包立项")
struct SceneEnginePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(SceneEngine.version == "3.0.0")
    }
}
