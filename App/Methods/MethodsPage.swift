import AppCore
import AppPresentation
import SwiftUI

/// 方法页的本体（`MethodsScreen` 带着组合根构造模型，这里 `@State` 持有）：页头（题记与一句说明）→ 目录（点一节跳过去）→ 正文各节
///（`MethodsContent`，个人实验一节紧跟「个人实验能看出多少」）→ 底部免责一次。统计术语只在这一页出现；正文与实验句子是后端句子
///（模型按注入的语言渲染），页头、目录、实验一节的标题与日期标签是视图字（`methods.*`）。表单类页面不设字号上限（第 4 节）。
///
/// DEBUG 直达 `-DVScreen experiment` 时进页即滚到实验一节（`DebugLaunchScreen`，Release 恒为 nil）。
struct MethodsPage: View {
    @State private var model: MethodsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: MethodsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                header
                contents(proxy: proxy)
                ForEach(model.items) { item in
                    content(for: item)
                }
                Section {
                    Disclaimer()
                        .accessibilityIdentifier(AccessibilityID.Methods.disclaimer)
                }
            }
            .onAppear {
                if DebugLaunchScreen.current == .experiment {
                    proxy.scrollTo(MethodsModel.Item.experiment.id, anchor: .top)
                }
            }
        }
        .navigationTitle("methods.title")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier(AccessibilityID.Methods.screen)
        .task {
            await model.load()
        }
    }

    /// 页头：题记（裁定 R-P6-33）与这一页讲什么。
    private var header: some View {
        Section {
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 3) {
                Text(verbatim: model.epigraph)
                    .font(.footnote)
                    .italic()
                Text(verbatim: model.epigraphSource)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            Text("methods.intro")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 目录：每一节一行，点了滚到那一节（与正文同一份顺序，`MethodsModel.items`）。行的标识用下标，不与正文各节的标识重名。
    private func contents(proxy: ScrollViewProxy) -> some View {
        Section("methods.contents") {
            ForEach(model.items.indices, id: \.self) { index in
                let item = model.items[index]
                Button {
                    jump(to: item, proxy: proxy)
                } label: {
                    contentsLabel(for: item)
                }
            }
        }
    }

    @ViewBuilder
    private func contentsLabel(for item: MethodsModel.Item) -> some View {
        switch item {
        case .section(let section):
            Text(verbatim: model.title(of: section))
        case .experiment:
            Text("methods.experiment.title")
        }
    }

    /// 一节正文，或个人实验一节（读到之前显示进度）。
    @ViewBuilder
    private func content(for item: MethodsModel.Item) -> some View {
        switch item {
        case .section(let section):
            Section(model.title(of: section)) {
                let paragraphs = model.paragraphs(of: section)
                ForEach(paragraphs.indices, id: \.self) { index in
                    Text(verbatim: paragraphs[index])
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .experiment:
            if let display = model.experiment {
                ExperimentStatusSection(display: display)
            } else {
                Section("methods.experiment.title") {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func jump(to item: MethodsModel.Item, proxy: ScrollViewProxy) {
        if reduceMotion {
            proxy.scrollTo(item.id, anchor: .top)
        } else {
            withAnimation {
                proxy.scrollTo(item.id, anchor: .top)
            }
        }
    }
}
