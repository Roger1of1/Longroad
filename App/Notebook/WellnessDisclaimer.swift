import AppCore
import SwiftUI

/// 免责一句（规格 10.6：首启页与方法页底部各一次；样稿方法页的 `.msec.disc`、引导收尾一页的「Wellness reference」页边注）：页边栏里一个
/// `info` 记号，正文列里一个可选的小型大写标签，然后是那一句（15，墨色）。句子是 `MethodsContent.disclaimer`——全目录唯一可以说
/// 「medical」的地方（禁用词表），所以不进字串目录，按 app 的文案语言渲染。方法页、隐私政策页与引导的收尾一页共用。读屏当一句读。
/// On a card (the onboarding finale's) the mark sits in the card's left column (`SurfaceMarginRow`); on the pad as before.
struct WellnessDisclaimer: View {
    let label: Text?

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    init(label: Text? = nil) {
        self.label = label
    }

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            MarkImage(.info)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                if let label {
                    label
                        .notebookText(.sectionCaption)
                        .frame(minHeight: 24, alignment: .leading)
                }
                Text(verbatim: MethodsContent.disclaimer.text(AppLanguage.current))
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.trailing, 20)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Wellness disclaimer, light") {
    WellnessDisclaimer(label: Text(verbatim: "Disclaimer"))
        .padding(.top, 24)
        .frame(maxHeight: .infinity, alignment: .top)
        .notebookPage()
}

#Preview("Wellness disclaimer, dark") {
    WellnessDisclaimer(label: Text(verbatim: "Disclaimer"))
        .padding(.top, 24)
        .frame(maxHeight: .infinity, alignment: .top)
        .notebookPage()
        .preferredColorScheme(.dark)
}
#endif
