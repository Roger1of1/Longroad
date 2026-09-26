import Foundation

// 云端 Linux 自查的替身（tools/linux-check，不进仓库的任何 target）：真的 `CatchUpPlanner` 在 import Storage（SwiftData）的文件里，
// `WhoopRequestBudget` 只用到它的这一个常量。值与 Sources/Ingestion/CatchUpPlanner.swift 相同，改那边时一起改。
public enum CatchUpPlanner {
    public static let maxRecoveryRefetchesPerDay = 6
}
