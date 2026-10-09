import Foundation
import Testing
import VitalsCore

/// 设置 About 的 Language 一行（阶段 6 Task 7）：显示当前语言的本地名。
@Suite("语言的本地名（设置 About 的 Language 一行）")
struct CopyLanguageNativeNameTests {

    @Test("语言行：en → English、zh-Hans → 简体中文（本地名，不随界面语言变）")
    func nativeNames() {
        #expect(CopyLanguage.en.nativeName == "English")
        #expect(CopyLanguage.zhHans.nativeName == "简体中文")
        // 由首选本地化解析出的语言（app 的 `AppLanguage.current` 同一条链）给出同一个本地名，与界面语言无关。
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hans-CN"]).nativeName == "简体中文")
        #expect(CopyLanguage.resolve(preferredLocalizations: ["en-US"]).nativeName == "English")
        let names = Set(CopyLanguage.allCases.map { $0.nativeName })
        #expect(names.count == CopyLanguage.allCases.count, "两种语言的本地名不重复")
    }
}
