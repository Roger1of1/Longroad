import AppCore
import SwiftUI

/// 方法页（规格 10.6「方法页与免责」、第 16 节诚实清单）：静态，正文在 `MethodsContent`（AppCore，测试核对主题齐全）。
/// 统计术语只在这一页出现；页头一句题记（裁定 R-P6-33），底部一次免责。
struct MethodsScreen: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(MethodsContent.epigraph.text(AppLanguage.current))
                        .font(.footnote)
                        .italic()
                    Text(MethodsContent.epigraphSource.text(AppLanguage.current))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            ForEach(MethodsContent.sections) { section in
                Section(section.title(AppLanguage.current)) {
                    ForEach(section.paragraphs(AppLanguage.current), id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section {
                Disclaimer()
            }
        }
        .navigationTitle("方法与免责")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview("方法页") {
    NavigationStack {
        MethodsScreen()
    }
}
#endif
