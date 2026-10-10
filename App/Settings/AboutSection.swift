import AppPresentation
import SwiftUI

/// 设置 › About（阶段 6 第 3.4 节）：Methods & Disclaimer ▸、Language（当前语言；点按到系统设置里为本 app 改语言，`LanguageRow`）、
/// Privacy Policy ▸（app 内页面，`PrivacyPolicyPage`）、版本号（`CFBundleShortVersionString (CFBundleVersion)`，`AppVersionText`）。
/// DEBUG 构建多一个调试页入口。
struct AboutSection: View {

    var body: some View {
        Section {
            NavigationLink(value: SettingsRoute.methods) {
                Text("settings.about.methods")
            }
            .accessibilityIdentifier(AccessibilityID.Settings.methodsLink)
            LanguageRow()
            NavigationLink(value: SettingsRoute.privacyPolicy) {
                Text("settings.about.privacyPolicy")
            }
            .accessibilityIdentifier(AccessibilityID.Settings.privacyPolicy)
            if let version = Self.version {
                LabeledContent("settings.about.version") {
                    Text(verbatim: version)
                }
                .accessibilityIdentifier(AccessibilityID.Settings.version)
            }
            #if DEBUG
            NavigationLink(value: SettingsRoute.debug) {
                Text(verbatim: "Debug (development builds)")
            }
            #endif
        } header: {
            Text("settings.about.header").sectionCaption()
        } footer: {
            Text("settings.about.languageFooter").sectionCaption()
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
