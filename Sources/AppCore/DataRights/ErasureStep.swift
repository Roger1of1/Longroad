import Foundation

/// 数据删除的一步（`ErasureRequest.steps`）。每一步都幂等：做过的再做一遍结果不变——墓碑续做（R-P5-B12）靠这一点。
public enum ErasureStep: String, Sendable, CaseIterable {
    /// 准入已拒绝（墓碑在）之后，等在飞的流水线交还通行证（有上限）。
    case drainPipelines
    /// 专注会话服务忘掉内存里的会话（删全部：之后的写入不会把删掉的会话行写回来）。
    case forgetFocusSession
    /// 尽力撤销 WHOOP 授权（`DELETE /v2/user/access`；没有令牌时不发请求）。
    case revokeWhoopAccess
    /// 删 Keychain 里的 WHOOP 令牌与 client ID / secret，清令牌 actor 的内存副本。
    case deleteWhoopCredentials
    /// 库：WHOOP 清除（`VitalsStore.purgeWhoopData`）或全部删除（`deleteAllRows`）。一次 save，原子。
    /// Delete-all then asks the next launch to compact the file (`VitalsStore.scheduleCompaction()`).
    case purgeStore
    /// App Group：WHOOP 派生的键（`AppCoreConstants.DataRights.whoopDerivedDefaultsKeys`）或整个域。
    case purgeAppGroup
    /// app 临时目录里导出过的加密备份文件。
    case removeExportFiles
    /// 系统里留下的：未发出与已送达的通知、（删全部时）Live Activity 与 BG 请求，最后 reload 组件。
    case clearSystemArtifacts
}
