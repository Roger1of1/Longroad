import Foundation

/// 哪些层可以推送（阶段 4 Task 12 规则 D；App Group 键 `"notification.readiness"`）。
///
/// 默认三层全开：急性确认层的 h 本就是在用户自己的残差上按 ARL0 = 120 校的（规格 7.1）；规格 13 要的「用户自身 8 周回放」由 Mac 工具
/// 出报告（`lr-inspect` 第 3 节），不达标由 Roger 在调试页关掉该层（校准清单第 5 条）。没存过、或存的内容解不开 → 三层全开
///（宁可多推，不因一个坏值静默关掉通知）。存的是层名的升序数组（JSON），认不出的层名忽略。
public enum NotificationReadiness {

    public static func load(from defaults: SharedDefaults) -> Set<NotificationLayer> {
        guard let data = defaults.data(forKey: AppCoreConstants.Notification.readinessDefaultsKey),
              let names = try? JSONDecoder().decode([String].self, from: data) else {
            return Set(NotificationLayer.allCases)
        }
        return Set(names.compactMap(NotificationLayer.init(rawValue:)))
    }

    public static func save(_ layers: Set<NotificationLayer>, to defaults: SharedDefaults) {
        // 字符串数组编码不会失败；万一失败就不写，保留上次的值。
        guard let data = try? JSONEncoder().encode(layers.map(\.rawValue).sorted()) else { return }
        defaults.set(data, forKey: AppCoreConstants.Notification.readinessDefaultsKey)
    }
}
