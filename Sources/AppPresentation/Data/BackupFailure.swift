import AppCore
import Foundation
import Storage

/// 加密备份的导出或导入没成（阶段 6 Task 8）。模型只给这个语义枚举，视图把它 `switch` 成目录键（裁定 R-P6-2）。
///
/// 每一种都对应一个本人能照着做的说法，且都如实：导入失败时**什么都没有导入**——解密在任何写入之前，表的导入一次存、失败回滚
///（`VitalsStore.importEnvelope`），本机维护被拒时维护体一步没做（`PipelineMaintenanceRefusal`），导出文件不是备份时直接拒绝
///（`BackupImport.run`）。导出失败时没有存下任何文件（加密在写之前，写是原子的）。
///
/// 计划第 7.2 节列的是六种；`notABackup` 是阶段 7 Task 24 之后才有的拒绝（给别人看的导出文件与备份同一种加密格式），单列一种——
/// 并进 `corrupted`（「已损坏」）或 `other`（「再试一次」）都不如实。
public enum BackupFailure: Sendable, Equatable {
    /// 口令不对，或文件在导出之后被改过（AES-GCM 分不出这两者，`ExportError.wrongPassphrase`）。
    case wrongPassphrase
    /// 文件已损坏，或根本不是加密备份（太短、解开后不是备份的结构）。
    case corrupted
    /// 文件头的格式版本或载荷的 schema 版本比这个 app 新——也包括随便一个别的文件（第一个字节对不上版本号）。
    case unsupportedVersion
    /// 是给别人看的导出文件（`WellnessExportFile`），不是备份。
    case notABackup
    /// 有数据删除没做完（墓碑在），本机维护拒绝；删除在下次启动续做完之后才能导入。
    case erasurePending
    /// 在飞的流水线（WHOOP 或 HealthKit 同步）没在上限内交还，本机维护这次不做；稍后再试。
    case pipelinesBusy
    /// 其他：读不了文件、系统加密或派生密钥失败、存储的读写错误、空口令（模型先挡住了，到不了端口）。
    case other

    /// 端口抛的错误 → 失败（导出与导入共用一张表）。
    public init(_ error: any Error) {
        switch error {
        case let export as ExportError:
            switch export {
            case .wrongPassphrase:
                self = .wrongPassphrase
            case .corrupted:
                self = .corrupted
            case .unsupportedVersion:
                self = .unsupportedVersion
            case .emptyPassphrase, .randomGenerationFailed, .invalidIterations, .keyDerivationFailed:
                self = .other
            }
        case let refusal as PipelineMaintenanceRefusal:
            switch refusal {
            case .erasurePending:
                self = .erasurePending
            case .pipelinesBusy:
                self = .pipelinesBusy
            }
        case is WellnessExportFile.NotABackup:
            self = .notABackup
        default:
            self = .other
        }
    }
}
