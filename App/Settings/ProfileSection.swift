import AgeEngine
import AppCore
import Ingestion
import ModelEngine
import SwiftUI

/// 档案（规格 10.6「设置页」、10.7 第三步、6.3 VO2 校准、16 第 4 条 RHR 参照点、6.6 寿命表地区）。
///
/// 性别与生日来自健康 app（`HealthKitProfileReader`），这里只显示、不另存一份——两份会各说各话；改要去健康 app。
/// 经期同样来自健康 app 的记录：有记录才建模（规格 16 第 14 条），没有开关。
/// 其余四项（规律训练、寿命表地区、VO2 max 校准值、睡眠 RHR 参照点）存 `ProfileSettings`，改了立即重建引擎一侧。
struct ProfileSection: View {
    let environment: AppEnvironment
    var embedded = false

    @State private var vo2Input: Double?
    @State private var rhrInput: Double?
    @State private var message: String?

    var body: some View {
        if embedded {
            VStack(alignment: .leading, spacing: 12) { content }
                .textFieldStyle(.roundedBorder)
                .buttonStyle(.bordered)
                .onAppear(perform: loadInputs)
        } else {
            Section {
                content
            } header: {
                Text("档案")
            } footer: {
                Text("基准年龄的参照是同龄同性别人群的中位数。VO2 max 校准值填实验室或跑步测试的实测值：app 用填入当时手表近 60 天的平均估计算出偏差，之后不再重算。")
            }
            .onAppear(perform: loadInputs)
        }
    }

    @ViewBuilder
    private var content: some View {
        LabeledContent("性别", value: sexText)
        LabeledContent("出生年份") {
            if let year = environment.healthFacts?.dateOfBirth?.year {
                Text(year, format: .number.grouping(.never))
            } else {
                Text("健康 app 里没填")
            }
        }
        LabeledContent("经期", value: environment.healthFacts?.menstrualCycleLengthDays == nil ? "没有记录，不建模" : "按健康 app 的记录建模")
        Button("重新读取健康 app 的档案") {
            Task { await environment.reloadHealthFacts() }
        }
        Toggle("规律训练", isOn: trainedBinding)
        Picker("寿命表地区", selection: regionBinding) {
            Text("跟随设备地区（\(Self.regionName(LifeTableRegion.resolve(settings: ProfileSettings(), locale: .current))))")
                .tag(String?.none)
            ForEach(LifeTable.bundledRegions, id: \.self) { region in
                Text(Self.regionName(region)).tag(String?.some(region))
            }
        }
        vo2Row
        rhrRow
        if let message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - VO2 max 校准

    @ViewBuilder
    private var vo2Row: some View {
        HStack {
            Text("VO2 max 校准值")
            TextField("未校准", value: $vo2Input, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            Text("mL/kg/min")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("保存") {
                Task { await saveVO2() }
            }
            .buttonStyle(.borderless)
            .disabled(vo2Input == environment.profileSettings.vo2MaxCalibration)
        }
        if let offset = environment.profileSettings.vo2MaxCalibrationOffset {
            LabeledContent("手表估计的偏差") {
                Text(offset, format: .number.precision(.fractionLength(1)).sign(strategy: .always()))
            }
            .font(.footnote)
        }
    }

    private func saveVO2() async {
        let outcome = await environment.applyVO2Calibration(vo2Input)
        switch outcome {
        case .saved:
            message = "已保存校准值与偏差"
        case .savedWithoutOffset:
            message = "已保存校准值；手表近 60 天没有 VO2 max 估计，等有了估计时自动补算偏差"
        case .cleared:
            message = "已清除校准，年龄区间回到带偏置区间的宽度"
        case .outOfRange:
            message = "超出可信范围（\(Int(AgeParameters.Metric.VO2Max.clampRange.lowerBound))–\(Int(AgeParameters.Metric.VO2Max.clampRange.upperBound))），没有保存"
            vo2Input = environment.profileSettings.vo2MaxCalibration
        }
    }

    // MARK: - 睡眠 RHR 参照点

    @ViewBuilder
    private var rhrRow: some View {
        HStack {
            Text("睡眠 RHR 参照点")
            TextField(defaultRHRText, value: $rhrInput, format: .number.precision(.fractionLength(0)))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
            Text("bpm")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("保存") {
                saveRHR()
            }
            .buttonStyle(.borderless)
            .disabled(rhrInput == environment.profileSettings.sleepRHRReferenceOverride)
        }
    }

    /// 占位字显示规格参照（男 60 / 女 64 bpm，WHOOP healthspan 阈值，规格 16 第 4 条）。
    private var defaultRHRText: String {
        switch environment.healthFacts?.sex {
        case .female: "默认 \(Int(AgeParameters.Metric.SleepRHR.referenceFemale))"
        case .male: "默认 \(Int(AgeParameters.Metric.SleepRHR.referenceMale))"
        case nil: "默认"
        }
    }

    private func saveRHR() {
        guard let updated = ProfileSettingsEditor.applyingSleepRHRReference(rhrInput, to: environment.profileSettings) else {
            let range = AppCoreConstants.Settings.sleepRHRReferenceRange
            message = "超出范围（\(Int(range.lowerBound))–\(Int(range.upperBound)) bpm），没有保存"
            rhrInput = environment.profileSettings.sleepRHRReferenceOverride
            return
        }
        environment.updateProfileSettings(updated)
        message = updated.sleepRHRReferenceOverride == nil ? "已恢复默认参照点" : "已保存参照点"
    }

    // MARK: - 绑定

    private var trainedBinding: Binding<Bool> {
        Binding {
            environment.profileSettings.isRegularlyTrained
        } set: { value in
            var settings = environment.profileSettings
            settings.isRegularlyTrained = value
            environment.updateProfileSettings(settings)
        }
    }

    private var regionBinding: Binding<String?> {
        Binding {
            environment.profileSettings.lifeTableRegion
        } set: { value in
            var settings = environment.profileSettings
            settings.lifeTableRegion = value
            environment.updateProfileSettings(settings)
        }
    }

    private func loadInputs() {
        vo2Input = environment.profileSettings.vo2MaxCalibration
        rhrInput = environment.profileSettings.sleepRHRReferenceOverride
    }

    private var sexText: String {
        switch environment.healthFacts?.sex {
        case .female: "女"
        case .male: "男"
        case nil: environment.healthFacts == nil ? "还没读取" : "健康 app 里没填"
        }
    }

    static func regionName(_ region: String) -> String {
        switch region {
        case "CN": "中国"
        case "US": "美国"
        case "JP": "日本"
        case "GB": "英国"
        case "WORLD": "世界平均"
        default: region
        }
    }
}
