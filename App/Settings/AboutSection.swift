import AppPresentation
import SwiftUI

/// 设置的「About」一节（阶段 6 第 3.4 节；样稿 `p-set`）：Methods & disclaimer ▸、Language ··· English ▸（点了到系统设置里为本 app 改语言，
/// `LanguageRow`）、Privacy policy ▸（app 内页面，`PrivacyPolicyPage`）、Version ··· 3.0.0 (605)（Reddit Mono；`CFBundleShortVersionString
/// (CFBundleVersion)`，`AppVersionText`）。DEBUG 构建多一个调试页入口。脚注：Longroad 跟随 iPhone 的语言、怎么单独换。
struct AboutSection: View {
    let open: (SettingsRoute) -> Void

    var body: some View {
        IndexSection(
            mark: .info, title: Text("settings.about.header"), footnote: Text("settings.about.languageFooter"),
            style: .card(seed: SettingsCardSeed.about)
        ) {
            RuledRow(title: Text("settings.about.methods"), showsChevron: true, action: { open(.methods) })
                .accessibilityIdentifier(AccessibilityID.Settings.methodsLink)
            LanguageRow()
            RuledRow(title: Text("settings.about.privacyPolicy"), showsChevron: true, action: { open(.privacyPolicy) })
                .accessibilityIdentifier(AccessibilityID.Settings.privacyPolicy)
            if let version = Self.version {
                RuledRow(title: Text("settings.about.version")) {
                    Text(verbatim: version)
                        .notebookText(.settingValue)
                }
                .accessibilityIdentifier(AccessibilityID.Settings.version)
            }
            #if DEBUG
            RuledRow(title: Text(verbatim: "Debug (development builds)"), showsChevron: true, action: { open(.debug) })
            #endif
        }
    }

    /// 本 app 的版本号与构建号（Info.plist 的 `$(MARKETING_VERSION)`、`$(CURRENT_PROJECT_VERSION)`）。
    private static var version: String? {
        AppVersionText.display(
            shortVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        )
    }
}
