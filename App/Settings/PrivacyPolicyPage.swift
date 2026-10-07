import AppCore
import SwiftUI
import VitalsCore

/// 隐私政策页（阶段 6 第 3.4 节 About 的 Privacy Policy 一行）：app 内显示 `PrivacyPolicyContent`（两种语言的分节正文，按 app 的文案语言
/// 渲染，与方法页正文同一做法），页尾一句免责（`Disclaimer`）。正文同一份导出在 `docs/privacy-policy.md` 给 owner 托管；托管后填了
/// `AppCoreConstants.Links.privacyPolicy`，页面底部多一个「Open on the Web」外链，没填就没有这一行。表单类页面不设字号上限（第 4 节）。
struct PrivacyPolicyPage: View {

    var body: some View {
        List {
            Section {
                Text(verbatim: PrivacyPolicyContent.lastUpdated.text(AppLanguage.current))
                    .font(.footnote)
                    .foregroundStyle(ChromeColors.secondaryText)
            }
            ForEach(PrivacyPolicyContent.sections) { section in
                Section(section.title(AppLanguage.current)) {
                    let paragraphs = section.paragraphs(AppLanguage.current)
                    ForEach(paragraphs.indices, id: \.self) { index in
                        Text(verbatim: paragraphs[index])
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section {
                Disclaimer()
                if let url = AppCoreConstants.Links.privacyPolicy.flatMap({ URL(string: $0) }) {
                    Link("settings.privacy.openWeb", destination: url)
                }
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.privacyPolicyScreen)
        .navigationTitle("settings.privacy.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}
