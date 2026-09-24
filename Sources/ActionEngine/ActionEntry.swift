import Foundation
import VitalsCore

/// 动作库里的一条动作（规格 8.2）：节奏、载体与措辞模板。候选条件与参数公式不在这里（`TriggerSource.action`、
/// `ActionParameterCalculator`），这里只是「这条动作是什么、写在哪、怎么说」。
public struct ActionEntry: Sendable, Equatable {
    public let id: ActionID
    public let cadence: ActionCadence
    /// 规格 8.2 载体表，按投放优先顺序（主载体在前）。
    public let carriers: [ActionCarrier]
    /// 措辞模板，≥ 2 种等价说法轮换（规格 8.3「每条动作 ≥ 2 种等价措辞轮换」），每句两种语言（阶段 5 copy-en）；占位符
    /// `{N}` `{X}` `{M}` 由 `ActionCopy` 代入参数。E 没有模板（空行）：它的措辞是 `ActionLibrary.consolidation` 里按被巩固的动作
    /// 选的巩固句。
    public let templates: [LocalizedCopy]

    init(id: ActionID, cadence: ActionCadence, carriers: [ActionCarrier], templates: [LocalizedCopy]) {
        self.id = id
        self.cadence = cadence
        self.carriers = carriers
        self.templates = templates
    }
}
