import AppCore
import SwiftUI
import VitalsCore

/// 隐私政策页（阶段 6 第 3.4 节 About 的 Privacy policy 一行；样稿没画，按方法页的版式、不编号）：页眉「Settings」、标题、最后更新日期（小字），
/// 然后 `PrivacyPolicyContent` 的各节（页边栏 `info`、节标题 20 中等、正文 15.5；两种语言的正文按 app 的文案语言渲染，与方法页同一做法），
/// 页尾免责一句（`WellnessDisclaimer`）。正文同一份导出在 `docs/privacy-policy.md` 给 owner 托管；托管后填了
/// `AppCoreConstants.Links.privacyPolicy`，页尾多一个「Open on the web ›」，没填就没有。
///
/// Each section is one card (D-UI-15 carried to settings, 28 October 2026), 12 pt apart; the disclaimer and the web link stay on
/// the pad below them, as on the methods page.
struct PrivacyPolicyPage: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.privacy.title"),
            lead: Text(verbatim: PrivacyPolicyContent.lastUpdated.text(AppLanguage.current)),
            identifier: AccessibilityID.Settings.privacyPolicyScreen
        ) {
            ForEach(Array(PrivacyPolicyContent.sections.enumerated()), id: \.element.id) { entry in
                PolicySectionView(
                    title: entry.element.title(AppLanguage.current),
                    paragraphs: entry.element.paragraphs(AppLanguage.current),
                    cardSeed: entry.offset
                )
                .padding(.top, NotebookMetrics.pieceSpacing)
            }
            WellnessDisclaimer(label: Text("methods.disclaimer.label"))
                .padding(.top, 34)
            if let url = AppCoreConstants.Links.privacyPolicy.flatMap({ URL(string: $0) }) {
                Button {
                    openURL(url)
                } label: {
                    Text("settings.privacy.openWeb")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
                .padding(.leading, NotebookMetrics.textLeading - 6)
                .padding(.top, 12)
            }
        }
    }
}

/// 一节：页边栏 `info`、节标题（读屏的标题）、各段正文。On a card of its own (`cardSeed`: the section's place in the policy), the
/// mark in the card's left column.
private struct PolicySectionView: View {
    let title: String
    let paragraphs: [String]
    let cardSeed: Int

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        NotebookCard(seed: cardSeed, top: 16, bottom: 18) {
            SurfaceMarginRow(alignment: .top) {
                MarkImage(.info)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(NotebookColor.ink.color)
            } content: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: title)
                        .notebookText(.sectionTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(paragraphs.indices, id: \.self) { index in
                        Text(verbatim: paragraphs[index])
                            .notebookText(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.trailing, NotebookMetrics.pieceTextInset)
            }
        }
    }
}
