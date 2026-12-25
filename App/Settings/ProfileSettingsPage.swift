import AppCore
import AppPresentation
import SwiftUI

/// 设置的「You」页（阶段 6 第 3.4 节；规格 10.6「设置页」、6.3、6.6、16 第 4 条；样稿 `p-set` 的 You 一节，D-UI-10 第 13 条「You」仍是一页）：
///
/// - 「From Apple Health」：性别 / 出生年份 / 经期（`ProfileFactRows`，读自健康 app、只读——两份会各说各话），「Read again from Health」与
///   没填时「Add details in Health」；脚注说要改去健康 app 改。Where one is missing the footnote says instead that access may be turned off
///   (25 December 2026): HealthKit gives a refused detail as "not set", and the button above it already leads to Health. While Health is put
///   off, "Use my data" stands in their place, the sample day's button with the same page behind it: nothing may be read again yet.
/// - 「Reference points」：地区（寿命表与公共假日，R-P6-16；点开选地区的半高弹层）、规律训练（小方框）、VO2 max 校准 ▸、睡眠 RHR 参照点 ▸
///   （没改过时值后面一个「Default」小注）。
/// - 「WHOOP」：换设备日期 ▸（R-P6-15）。Not in the public build (`AppEnvironment.whoopAvailable == false`; public release scope).
///
/// 每改一项经 `ProfileSettingsModel` 写一次 `updateProfileSettings`，组合根重建引擎一侧。`open` 推子页（VO2、RHR、换设备日期）。
/// Each section is one card (D-UI-15 carried to settings, 28 October 2026).
struct ProfileSettingsPage: View {
    @State private var model: ProfileSettingsModel
    @State private var showsRegion = false
    @State private var showsUseMyData = false
    let open: (SettingsRoute) -> Void

    /// The sections' cards (constants per place).
    private static let healthSeed: Int = 5
    private static let referencesSeed: Int = 8
    private static let whoopSeed: Int = 10

    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(AppEnvironment.self) private var environment

    init(model: ProfileSettingsModel, open: @escaping (SettingsRoute) -> Void) {
        _model = State(initialValue: model)
        self.open = open
    }

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.you.title"),
            identifier: AccessibilityID.Settings.profileScreen
        ) {
            healthSection
            referenceSection
            if environment.whoopAvailable {
                IndexSection(mark: .band, title: Text("settings.whoop.title"), style: .card(seed: Self.whoopSeed)) {
                    RuledRow(
                        title: Text("settings.hardwareChanges.title"),
                        subtitle: Text("settings.hardwareChanges.linkFooter"),
                        showsChevron: true,
                        action: { open(.hardwareChanges) }
                    )
                    .accessibilityIdentifier(AccessibilityID.Settings.hardwareChanges)
                }
            }
        }
        .task {
            await model.loadFactsIfNeeded()
        }
        .sheet(isPresented: $showsRegion) {
            RegionSheet(selection: $model.region)
        }
        .fullScreenCover(isPresented: $showsUseMyData) {
            UseMyDataScreen(environment: environment) { showsUseMyData = false }
        }
    }

    private var healthSection: some View {
        let isPutOff: Bool = environment.isHealthPutOff && model.facts.isEmpty
        let hasGaps: Bool = !isPutOff && model.facts.needsHealthDetails
        return IndexSection(
            mark: .person, title: Text("settings.profile.health.header"),
            footnote: Text(hasGaps ? "settings.health.footer" : "settings.profile.health.footer"),
            style: .card(seed: Self.healthSeed)
        ) {
            ProfileFactRows(facts: isPutOff ? nil : model.healthFacts)
            RuledActions {
                if isPutOff {
                    Button {
                        showsUseMyData = true
                    } label: {
                        Text("onboarding.start.useMyData")
                    }
                    .buttonStyle(.notebookLink(.regular, showsChevron: true))
                    .accessibilityIdentifier(AccessibilityID.Settings.useMyData)
                } else {
                    Button {
                        Task { await model.reloadFacts() }
                    } label: {
                        Text("settings.profile.reload")
                    }
                    .buttonStyle(.notebookLink(.regular))
                }
                if hasGaps, let health = URL(string: AppCoreConstants.Links.health) {
                    Button {
                        openURL(health)
                    } label: {
                        Text("settings.profile.openHealth")
                    }
                    .buttonStyle(.notebookLink(.regular, showsChevron: true))
                }
            }
        }
    }

    private var referenceSection: some View {
        IndexSection(mark: .pulse, title: Text("settings.you.references"), style: .card(seed: Self.referencesSeed)) {
            RuledRow(title: Text("settings.region.title"), note: Text("settings.region.stamp"), showsChevron: true, action: { showsRegion = true }) {
                RegionLabel.text(for: model.region, locale: locale)
                    .notebookText(.secondary, color: .pen)
            }
            .accessibilityIdentifier(AccessibilityID.Settings.regionPicker)
            TickBoxRow(
                title: Text("settings.profile.regularlyTrained"),
                subtitle: Text("settings.profile.regularlyTrained.footer"),
                isOn: $model.isRegularlyTrained
            )
            RuledRow(title: Text("settings.vo2.title"), showsChevron: true, action: { open(.vo2Calibration) }) {
                VO2Value(calibration: model.savedVO2Calibration)
            }
            .accessibilityIdentifier(AccessibilityID.Settings.vo2Page)
            RuledRow(
                title: Text("settings.rhr.title"),
                note: model.savedSleepRHRReference == nil ? Text("settings.rhr.isDefault") : nil,
                subtitle: Text("settings.rhr.row.detail"),
                showsChevron: true,
                action: { open(.sleepRHRReference) }
            ) {
                BeatsValue(bpm: SleepRHRReferenceValue.bpm(override: model.savedSleepRHRReference, sex: model.facts.sex))
            }
            .accessibilityIdentifier(AccessibilityID.Settings.rhrPage)
        }
    }
}

/// VO2 max 校准的值：填过的数（Reddit Mono，单位 mL/kg/min），没填写「not calibrated」。
private struct VO2Value: View {
    let calibration: Double?

    var body: some View {
        if let calibration {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(calibration, format: .number.precision(.fractionLength(0...1)))
                    .notebookText(.settingValue)
                Text(verbatim: "mL/kg/min")
                    .notebookText(.unit)
            }
        } else {
            Text("settings.vo2.placeholder")
                .notebookText(.secondary)
        }
    }
}

/// 每分钟心跳数的值（Reddit Mono + 小号的「bpm」）；没有值时什么也不写。
private struct BeatsValue: View {
    let bpm: Int?

    var body: some View {
        if let bpm {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(bpm, format: .number)
                    .notebookText(.settingValue)
                Text(verbatim: "bpm")
                    .notebookText(.unit)
            }
        }
    }
}
