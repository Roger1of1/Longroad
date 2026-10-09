import Foundation
import Ingestion

/// 设置页 Connections 顶部的跨源不一致提示（规格 12「设置页提示」；阶段 6 裁定 R-P6-14）：只在两表的静息心率差离开常态、
/// 依赖它的提醒被暂停时出现（`CrossSourceRHRStatus.isInconsistent`，= `suppressesRHRAlerts`，阶段 7 起即 `.shifted`），定性说法、不给数。
/// 学习中、一致、重学中、没有状态（引擎没建、只戴一台设备）都不显示；只有异常偏移（`unusualOffset`）而不抑制的也不显示——
/// 它进报告的数据说明（阶段 7 R-P7-E15），设置页只管「提醒为什么停了」。
public enum CrossSourceNotice {

    public static func shows(_ status: CrossSourceRHRStatus?) -> Bool {
        status?.isInconsistent ?? false
    }
}
