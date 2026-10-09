import AppPresentation
import Insights
import SceneRendering
import SwiftUI
import UIKit
import VitalsCore

/// 「我的感觉」（2026-10-08，灰盒）：一键感觉打卡（1–5，精力可选 1–5；裁定 R-P7-40）与「身体不适」的开始 / 好些了 / 删掉
///（裁定 R-P7-25）。场景屏底部的「我的感觉」打开。判定都在 `CheckInModel`（有单测），这里只排版。
///
/// 五档的形状与词与会话自评同一套（`SceneSymbols.selfRating`、`SceneVocabulary.selfRatingWord`，从拖着腿到精神抖擞），没有数字
///（规格 10.6）。版式是灰盒：定稿随 UI 讨论（分支 `claude/ui-design-discussion` 的 `ui-design-decisions.md`）。
struct CheckInSheet: View {
    @State private var model: CheckInModel
    @Environment(\.dismiss) private var dismiss

    init(port: any CheckInPort) {
        _model = State(initialValue: CheckInModel(port: port))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScalePicker(selection: $model.feel, identifier: AccessibilityID.CheckIn.feel)
                    if let latest = model.latestToday {
                        Text("scene.checkIn.latest \(Self.word(latest.feel))")
                            .font(.footnote)
                            .sectionCaption()
                            .accessibilityIdentifier(AccessibilityID.CheckIn.latest)
                    }
                } header: {
                    Text("scene.checkIn.feel.question")
                        .sectionCaption()
                }
                Section {
                    ScalePicker(selection: $model.energy, identifier: AccessibilityID.CheckIn.energy)
                } header: {
                    Text("scene.checkIn.energy.question")
                        .sectionCaption()
                }
                Section {
                    Button {
                        Task {
                            if await model.record() { dismiss() }
                        }
                    } label: {
                        Text("scene.checkIn.save")
                            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
                    }
                    .disabled(!model.canRecord)
                    .accessibilityIdentifier(AccessibilityID.CheckIn.save)
                    if model.failure == .recordFailed {
                        Text("scene.checkIn.failure.record")
                            .font(.footnote)
                            .foregroundStyle(.primary)
                    }
                }
                unwellSection
            }
            .accessibilityIdentifier(AccessibilityID.CheckIn.sheet)
            .navigationTitle("scene.checkIn.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                        .accessibilityIdentifier(AccessibilityID.CheckIn.close)
                }
            }
            .task { await model.load() }
        }
    }

    // MARK: - 身体不适

    private var unwellSection: some View {
        Section {
            if let tag = model.unwell {
                Text("scene.checkIn.unwell.since \(tag.firstDay.formatted(date: .abbreviated, time: .omitted))")
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await model.markBetter() }
                } label: {
                    Text("scene.checkIn.unwell.better")
                }
                .disabled(model.isWorking)
                .accessibilityIdentifier(AccessibilityID.CheckIn.unwellBetter)
                Button(role: .destructive) {
                    Task { await model.removeUnwellMark() }
                } label: {
                    Text("scene.checkIn.unwell.remove")
                }
                .disabled(model.isWorking)
                .accessibilityIdentifier(AccessibilityID.CheckIn.unwellRemove)
            } else {
                Button {
                    Task { await model.markUnwell() }
                } label: {
                    Text("scene.checkIn.unwell.begin")
                }
                .disabled(model.isWorking)
                .accessibilityIdentifier(AccessibilityID.CheckIn.unwellBegin)
            }
            if model.failure == .tagFailed {
                Text("scene.checkIn.failure.tag")
                    .font(.footnote)
                    .foregroundStyle(.primary)
            }
        } header: {
            Text("scene.checkIn.unwell.header")
                .sectionCaption()
        } footer: {
            Text("scene.checkIn.unwell.footer")
                .sectionCaption()
        }
    }

    /// 一到五的读法（与会话自评同一个词）。
    static func word(_ value: Int) -> String {
        SceneVocabulary.selfRatingWord(value, language: AppLanguage.current)
    }
}

/// 一到五选一个（再点一次已选的取消）：形状 + 词，与会话自评的五个小人同一套；选中的描一圈边（不改底色，对比度不变）。
/// 无障碍字号下一行放不下，改竖排。
private struct ScalePicker: View {
    @Binding var selection: Int?
    let identifier: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: ChromeMetrics.itemSpacing / 2) {
                ForEach(1...5, id: \.self) { value in
                    option(value, stacked: true)
                }
            }
        } else {
            HStack(alignment: .top, spacing: ChromeMetrics.itemSpacing / 2) {
                ForEach(1...5, id: \.self) { value in
                    option(value, stacked: false)
                }
            }
        }
    }

    private func option(_ value: Int, stacked: Bool) -> some View {
        let word = CheckInSheet.word(value)
        let isSelected = selection == value
        return Button {
            selection = isSelected ? nil : value
        } label: {
            Group {
                if stacked {
                    HStack(spacing: ChromeMetrics.itemSpacing) {
                        symbol(value)
                        wordText(word, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, ChromeMetrics.itemSpacing)
                } else {
                    VStack(spacing: ChromeMetrics.itemSpacing / 2) {
                        symbol(value)
                        wordText(word, alignment: .center)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            .padding(.vertical, ChromeMetrics.itemSpacing / 2)
            .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: ChromeMetrics.cornerRadius / 2))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: ChromeMetrics.cornerRadius / 2)
                        .stroke(Color.accentColor, lineWidth: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: word))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier + "." + String(value))
    }

    private func symbol(_ value: Int) -> some View {
        Image(systemName: SceneSymbols.selfRating(value))
            .font(.title2)
            .accessibilityHidden(true)
    }

    private func wordText(_ word: String, alignment: TextAlignment) -> some View {
        Text(verbatim: word)
            .font(.caption)
            .foregroundStyle(.primary)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}
