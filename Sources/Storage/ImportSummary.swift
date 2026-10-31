import Foundation

/// `VitalsStore.importEnvelope(_:)` 的结果。载荷里每一行落到四个桶之一，
/// 四个数之和 = 载荷里各表的总行数。
///
/// - `inserted`：本地没有，新写入。
/// - `updated`：本地已有但备份更新（观测按 `sourceUpdatedAt` 比本地晚；结算与 journal 标签按内容不同），已覆盖。
/// - `unchanged`：本地已有且相同，没写。同一份载荷导两次，第二次每一行都落在这里。
/// - `skipped`：没写，且不是因为「已经一样」——本地已有且**本地更新**（观测的 `sourceUpdatedAt`、实验单元的 `updatedAt`
///   比备份晚，以本地为准），或该行无法解释（结算的 `dataQuality` 不是 `DataQuality` 的已知取值）。
///   A focus session the local row has taken further (ended, costed or rated where the backup's is not) is skipped too.
///   事件与 journal 标签没有 skipped 的情形。
///
/// 不含 `EngineStateRecord` 的计数：导入器不碰派生状态（见 `importEnvelope`）。
public struct ImportSummary: Sendable, Equatable {
    public let inserted: Int
    public let updated: Int
    public let unchanged: Int
    public let skipped: Int

    public init(inserted: Int, updated: Int, unchanged: Int, skipped: Int) {
        self.inserted = inserted
        self.updated = updated
        self.unchanged = unchanged
        self.skipped = skipped
    }
}
