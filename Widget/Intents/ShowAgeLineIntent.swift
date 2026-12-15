import AppIntents
import Foundation
import Storage
import WidgetCore

/// 组件里点小人出年龄行（规格 10.2「组件里的点击走 `Button(intent:)`，intent 只翻转一个"显示年龄行"的标志并放两个
/// timeline 条目（现在显示、3 秒后收回）」）。
///
/// 普通 `AppIntent`，在 **widget 进程**执行：只写 App Group 里的一个标志（`AgeLineFlag`），不唤醒主 app、不写库。
/// 设置里隐藏了年龄行时标志不写（`AgeLineFlag.show` 读 `AgeLinePreference`），时间线展开也不出年龄行、不叠这个按钮。
/// WidgetKit 在按钮 intent 之后自动重要一次时间线，provider 读到标志，展开器放出「现在显示」「3 秒后收回」两条；
/// 这次刷新不计预算（规格 10.6），也不经 app 的 `ReloadBudget`。年龄行文案已在快照参数里。
///
/// 计划原稿写的是经 `SceneService.showAgeLine` 写快照：那要把 app 拉起来读 HealthKit 重合成整张画，只为 3 秒的一行字，
/// 慢到年龄行可能在该收回时才出现，且锁屏（StandBy）时读不到 HealthKit 就根本出不来。规格原文就是「只翻转一个标志」。
/// (That method stayed in `SceneService` with no caller until the cleanup of 14 December 2026 removed it.)
struct ShowAgeLineIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Age Line"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        if let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) {
            AgeLineFlag.show(at: Date(), in: defaults)
        }
        return .result()
    }
}
