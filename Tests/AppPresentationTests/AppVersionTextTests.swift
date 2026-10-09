import AppPresentation
import Testing

/// 设置 About 的版本行（阶段 6 Task 7）：`CFBundleShortVersionString (CFBundleVersion)`。
@Suite("版本行")
struct AppVersionTextTests {

    @Test("版本行：版本号 + 括号里的构建号；构建号缺、空或与版本号相同只给版本号；版本号缺或空 → nil")
    func formatsVersionAndBuild() {
        #expect(AppVersionText.display(shortVersion: "1.0.0", build: "412") == "1.0.0 (412)")
        #expect(AppVersionText.display(shortVersion: "1.0.0", build: nil) == "1.0.0")
        #expect(AppVersionText.display(shortVersion: "1.0.0", build: " ") == "1.0.0")
        #expect(AppVersionText.display(shortVersion: "1.0.0", build: "1.0.0") == "1.0.0")
        #expect(AppVersionText.display(shortVersion: " 1.2 ", build: " 7 ") == "1.2 (7)")
        #expect(AppVersionText.display(shortVersion: nil, build: "412") == nil)
        #expect(AppVersionText.display(shortVersion: "", build: "412") == nil)
    }
}
