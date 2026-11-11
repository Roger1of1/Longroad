import Testing
@testable import SceneEngine

@Suite("SceneEngine 包立项")
struct SceneEnginePackageTests {
    @Test("版本号按计划「命名与版本」表")
    func versionMatchesPlan() {
        #expect(SceneEngine.version == "3.12.0")
    }

    /// FocusSession 不 import SceneEngine，`LiveActivityContent.posture` 用这些字符串（`FocusConstants.Posture`，计划附录 B 第 1 条）；
    /// 改 `Posture` 的 case 名要同步改那边。
    @Test("Posture rawValue 与 FocusSession 的姿态字符串约定一致")
    func postureRawValuesMatchFocusSessionContract() {
        #expect(Posture.reading.rawValue == "reading")
        #expect(Posture.walking.rawValue == "walking")
        #expect(Posture.running.rawValue == "running")
        #expect(Posture.standing.rawValue == "standing")
        #expect(Posture.resting.rawValue == "resting")
    }
}
