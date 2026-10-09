import AppPresentation
import FocusSession
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// 走动节奏表（规格 10.5 节奏表「可在设置页改」；阶段 6 Task 7 字换键、逻辑经 `RhythmTableModel`）：按今晨坡度四格，读段与走动段各一个
/// 步进器；没改的格显示规格默认，改过的格多一个「Restore Default」。分钟数是动作参数，不是度量（规格 10.6「无数字原则」的定义），设置页
/// 可以写数字。每格的标题是坡度词（`SceneVocabulary.slopeWord`，后端词汇，按 app 的文案语言渲染）。
struct RhythmSettingsScreen: View {
    @State private var model: RhythmTableModel

    init(model: RhythmTableModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Form {
            ForEach(RhythmTableModel.tiers, id: \.self) { tier in
                Section {
                    Stepper(value: readingMinutes(tier), in: model.readingRange, step: model.readingStep) {
                        LabeledContent("settings.rhythm.reading") {
                            Text("settings.rhythm.minutes \(model.rhythm(for: tier).readingMinutes)")
                        }
                    }
                    Stepper(value: walkingMinutes(tier), in: model.walkingRange) {
                        LabeledContent("settings.rhythm.walking") {
                            Text("settings.rhythm.minutes \(model.rhythm(for: tier).walkingMinutes)")
                        }
                    }
                    if model.isOverridden(tier) {
                        Button("settings.rhythm.reset") {
                            model.resetToDefault(tier)
                        }
                    }
                } header: {
                    Text(verbatim: SceneVocabulary.slopeWord(SlopeTier(tier: tier), language: AppLanguage.current)).sectionCaption()
                }
            }
            Section {
            } footer: {
                Text("settings.rhythm.footer").sectionCaption()
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.rhythmScreen)
        .navigationTitle("settings.rhythm.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func readingMinutes(_ tier: StatusTier) -> Binding<Int> {
        Binding {
            model.rhythm(for: tier).readingMinutes
        } set: { minutes in
            model.setReadingMinutes(minutes, for: tier)
        }
    }

    private func walkingMinutes(_ tier: StatusTier) -> Binding<Int> {
        Binding {
            model.rhythm(for: tier).walkingMinutes
        } set: { minutes in
            model.setWalkingMinutes(minutes, for: tier)
        }
    }
}
