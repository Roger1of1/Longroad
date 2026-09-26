import Foundation

extension WeeklyDigest {
    /// 周报 v2 的事件种类（计划「命名与版本」的新事件种类；detail = `CanonicalJSON` 编码的 `WeeklyDigest`）。同一周可有多条（周任务补跑、
    /// 数据后来补齐），**同一周最后一条为准**；与这一周此刻的最后一条逐字节相同就不再落（幂等）。
    public static let eventKind = "weeklyDigest"
}
