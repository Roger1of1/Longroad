import SwiftUI
import UIKit
import VitalsCore

/// 设置 About 的 Language 一行（阶段 6 第 3.4 节；样稿 `Language ··· English ›`）：当前语言的本地名（`AppLanguage.current.nativeName`：
/// English / 简体中文，不随界面语言变），点了打开系统设置里本 app 的页面（`UIApplication.openSettingsURLString`）——iOS 的「按 app 设语言」就在
/// 那一页的「语言」里；换了语言系统会结束 app 进程，下次启动重新读（`AppLanguage`）。说明写在 About 一节的脚注里。
struct LanguageRow: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        RuledRow(title: Text("settings.about.language"), showsChevron: true, action: { openSettings() }) {
            Text(verbatim: AppLanguage.current.nativeName)
                .notebookText(.secondary)
        }
        .accessibilityIdentifier(AccessibilityID.Settings.languageRow)
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}
