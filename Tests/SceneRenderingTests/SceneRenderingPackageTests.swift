import Testing
@testable import SceneRendering

@Suite("SceneRendering 包立项")
struct SceneRenderingPackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(SceneRendering.version == "3.12.0")
    }
}
