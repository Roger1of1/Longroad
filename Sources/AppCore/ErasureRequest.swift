import Foundation

/// 一次数据删除（阶段 5 B 线，裁定 R-P5-B9…B12）。写进墓碑的就是它；按强度排序，墓碑里已有一个时取更强的那个（更强的步骤是
/// 更弱的超集）。
public enum ErasureRequest: String, Sendable, CaseIterable, Comparable, Codable {
    /// 断开 WHOOP、保留历史：撤销授权、删 Keychain 凭据。
    case disconnectWhoopKeepingHistory
    /// 断开 WHOOP 并删除 WHOOP 数据（R-P5-B10 的范围）。
    case disconnectWhoopDeletingData
    /// 删除全部数据（R-P5-B11）。
    case deleteAllData

    public static func < (lhs: ErasureRequest, rhs: ErasureRequest) -> Bool {
        allCases.firstIndex(of: lhs) ?? 0 < allCases.firstIndex(of: rhs) ?? 0
    }

    /// 删不删库里的数据（有 `purgeStore` 一步）：只有这样的删除推进写入栅栏（`ErasureWriteFence`，R-P5-B16）——保留历史的断开不删任何行，
    /// 与它同时的会话写入照写。
    public var purgesData: Bool {
        steps.contains(.purgeStore)
    }

    /// 按顺序执行的步骤（`DataErasureService`）。撤销在删凭据之前（要用令牌）；删全部时先让会话服务忘掉内存里的会话，
    /// 它之后的任何写入都不会把删掉的会话行写回来。
    public var steps: [ErasureStep] {
        switch self {
        case .disconnectWhoopKeepingHistory:
            [.drainPipelines, .revokeWhoopAccess, .deleteWhoopCredentials]
        case .disconnectWhoopDeletingData:
            [.drainPipelines, .revokeWhoopAccess, .deleteWhoopCredentials, .purgeStore, .purgeAppGroup, .clearSystemArtifacts]
        case .deleteAllData:
            [
                .drainPipelines, .forgetFocusSession, .revokeWhoopAccess, .deleteWhoopCredentials, .purgeStore, .purgeAppGroup,
                .removeExportFiles, .clearSystemArtifacts,
            ]
        }
    }
}
