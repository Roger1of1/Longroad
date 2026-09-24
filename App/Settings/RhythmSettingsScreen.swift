import AppCore
import FocusSession
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// 走动节奏表（规格 10.5 节奏表「可在设置页改」）：按今晨坡度四格，读段与走动段各一个步进器；没改的格用规格默认。
/// 分钟数是动作参数，不是度量（规格 10.6「无数字原则」的定义），设置页可以写数字。
struct RhythmSettingsScreen: View {
    let environment: AppEnvironment

    /// 坡度从平到陡（与规格 10.5 表同序）。
    private static let tiers: [StatusTier] = [.go, .steady, .care, .recover]

    var body: some View {
        Form {
            ForEach(Self.tiers, id: \.self) { tier in
                Section {
                    Stepper(value: minutes(tier, reading: true), in: AppCoreConstants.Settings.readingMinutesRange, step: 5) {
                        LabeledContent("读段") {
                            Text("\(Text(rhythm(tier).readingMinutes, format: .number)) 分钟")
                        }
                    }
                    Stepper(value: minutes(tier, reading: false), in: AppCoreConstants.Settings.walkingMinutesRange) {
                        LabeledContent("走动段") {
                            Text("\(Text(rhythm(tier).walkingMinutes, format: .number)) 分钟")
                        }
                    }
                    if environment.preferences.rhythmOverrides[tier] != nil {
                        Button("恢复默认") {
                            environment.updatePreferences { $0.rhythmOverrides[tier] = nil }
                        }
                    }
                } header: {
                    Text(SceneVocabulary.slopeWord(SlopeTier(tier: tier), language: AppLanguage.current))
                }
            }
        }
        .navigationTitle("走动节奏表")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rhythm(_ tier: StatusTier) -> Rhythm {
        environment.preferences.rhythmOverrides.rhythm(for: tier)
    }

    /// 读段（`reading == true`）或走动段的分钟数绑定；改一格只改那一格的那一段，另一段沿用当前值（覆盖或默认）。
    private func minutes(_ tier: StatusTier, reading: Bool) -> Binding<Int> {
        Binding {
            let current = rhythm(tier)
            return reading ? current.readingMinutes : current.walkingMinutes
        } set: { value in
            let current = rhythm(tier)
            let updated = reading
                ? Rhythm(readingMinutes: max(1, value), walkingMinutes: current.walkingMinutes)
                : Rhythm(readingMinutes: current.readingMinutes, walkingMinutes: max(1, value))
            environment.updatePreferences { $0.rhythmOverrides[tier] = updated }
        }
    }
}
