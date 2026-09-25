import Foundation

extension WhoopReadError {
    /// 这次失败的请求是否打到了 WHOOP（阶段 5 C 线：打到了就计入当日预算，与成功的请求一样）。429、5xx、答复了却拒绝（4xx、回包
    /// 解不开）都到了；没连接（没发）、瞬时（没得到答复：离线、超时）、需要重新授权（多半是本地令牌状态，没发数据请求）不算——宁少勿多
    /// 在这三类上不会让预算失真：它们不消耗 WHOOP 的共用限额。
    var reachedWhoop: Bool {
        switch self {
        case .rateLimited, .serverError, .rejected: true
        case .notConnected, .needsReauthorization, .transient: false
        }
    }
}
