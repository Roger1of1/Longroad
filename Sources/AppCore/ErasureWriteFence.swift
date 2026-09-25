import Foundation
import Synchronization

/// 数据删除的写入栅栏（阶段 5 收尾，裁定 R-P5-B16）：给**不经代际闸**的场景写入用——专注会话的开始 / 结束 / 兜底（app 屏、快捷指令、
/// Live Activity 与组件按钮）、组件按钮的补写、调试页。它们写场景快照（由结算算出的画面）与 HR_base 缓存（由 WHOOP 的 RHR 与心率桶
/// 算出），删除的排空等不到它们：读过结算的那一次若在删完之后才写，组件就把删掉的画面画出来，且之后没有结算、不会再被覆盖。
///
/// **乐观并发**：写入方在读任何东西之前取一张票（`ticket()`，此刻的纪元）；真正写的那一刻问 `admits`——没有删除在做、墓碑不在、
/// 取票之后也没有删除开始或结束过（纪元没变）才写，否则丢掉这次写入。删除开始（`begin`，在动任何东西之前）与结束（`end`）各推进一次纪元。
/// 判定必须与写入**原子**：
/// - 库（场景快照）：判定在 `VitalsStore` 的 actor 上、紧挨着写（`saveSceneSnapshot(_:admittedBy:)`），删除的 purge 也在那个 actor 上。
///   写在 purge 之前 → purge 删掉它；在之后 → purge 在 `begin` 之后，判定看得见纪元变了。
/// - App Group（HR_base 缓存）：判定与写在栅栏的锁里（`write(ifAdmitted:_:)`），与 `begin` 互斥：写在 `begin` 之前 → 之后的清 App Group
///   删掉它；之后 → 拒绝。
/// 被丢掉的写入只是晚了一步的旧画面：删除之后第一次刷新读的是删过的库（没有结算就不写快照）。
///
/// 不选「每次写都拿通行证」：会话写入在权益锁定时也要照做（锁定时进行中的会话可以结束，R-P5-B6），不能等代际交接（最多 30 秒）或备份导入；
/// 也不选「删除末尾再清一遍快照」：它挡不住读了旧结算、删除整个做完（没有令牌的 WHOOP 删除只要几毫秒）之后才落下的那一次写。
public final class ErasureWriteFence: Sendable {
    /// 写入方取的票：取票那一刻的纪元。
    public struct Ticket: Sendable, Equatable {
        fileprivate let epoch: UInt64
    }

    private struct State {
        var epoch: UInt64 = 0
        var erasures = 0
    }

    private let state = Mutex(State())
    private let erasurePending: @Sendable () -> Bool

    /// `erasurePending`：有没有删数据的删除在墓碑里（组合根传 `ErasureTombstone.pending?.purgesData`；缺省恒 false）。在时同样拒绝：
    /// 覆盖崩溃续做开始之前与删除失败、等下次启动续做的那一段。保留历史的断开不删行，不拦。
    public init(erasurePending: @escaping @Sendable () -> Bool = { false }) {
        self.erasurePending = erasurePending
    }

    /// 取票：写入方在读任何东西（结算、睡眠、状态行）之前取。
    public func ticket() -> Ticket {
        state.withLock { Ticket(epoch: $0.epoch) }
    }

    /// 这张票此刻还能不能写（见类型注释）。
    public func admits(_ ticket: Ticket) -> Bool {
        state.withLock { Self.admits(ticket, state: $0) } && !erasurePending()
    }

    /// 在栅栏的锁里判定并执行一次同步写入（App Group），与 `begin` 互斥；返回写了没有。
    @discardableResult
    public func write(ifAdmitted ticket: Ticket, _ body: () -> Void) -> Bool {
        guard !erasurePending() else { return false }
        return state.withLock { current in
            guard Self.admits(ticket, state: current) else { return false }
            body()
            return true
        }
    }

    /// 删数据的删除开始（`DataErasureService` 在动任何东西之前调；保留历史的断开不调）。
    func begin() {
        state.withLock {
            $0.epoch &+= 1
            $0.erasures += 1
        }
    }

    /// 删除结束（做完或中途抛错都调）。
    func end() {
        state.withLock {
            $0.epoch &+= 1
            $0.erasures = max(0, $0.erasures - 1)
        }
    }

    private static func admits(_ ticket: Ticket, state: State) -> Bool {
        state.erasures == 0 && state.epoch == ticket.epoch
    }
}
