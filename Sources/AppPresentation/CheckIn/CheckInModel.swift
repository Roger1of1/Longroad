import Foundation
import Insights
import Observation
import VitalsCore

/// 「我的感觉」那一页（2026-10-08）：一键感觉打卡（1–5，精力可选 1–5；裁定 R-P7-40）与「身体不适」的开始 / 好些了 / 删掉（裁定 R-P7-25）。
/// 判定都在这里（有单测），视图只排版。打开时读今天最后一条打卡与进行中的那段不适；同一时刻只做一件事（做的时候再点不调端口）。
/// 失败只在页面上说一句（`failure`），下一次操作开始时清掉。The exposure (what Home's picture showed when the sheet opened, LP6
/// protocol section 3) is given at creation and stored with every check-in recorded from this sheet.
@Observable @MainActor
public final class CheckInModel {

    /// 选中的感觉（1–5）；nil = 还没选，不能记。
    public var feel: Int?
    /// 选中的精力（1–5）；nil = 不填（可选）。
    public var energy: Int?
    /// 今天最后一条打卡（打开时读，记下后换成刚记的那条）。
    public private(set) var latestToday: FeelCheckIn?
    /// 本人标的、还在进行的那段「身体不适」。
    public private(set) var unwell: UserStateTag?
    public private(set) var isWorking = false
    public private(set) var failure: CheckInFailure?

    @ObservationIgnored private let port: any CheckInPort
    /// What Home's picture showed when this sheet opened (`SceneScreenModel.checkInExposure(at:)`); nil = not known.
    @ObservationIgnored public let exposure: CheckInExposure?

    public init(port: any CheckInPort, exposure: CheckInExposure?) {
        self.port = port
        self.exposure = exposure
    }

    /// 打开时读一次。
    public func load() async {
        latestToday = await port.latestCheckInToday()
        unwell = await port.activeUnwellTag()
    }

    /// 记下时用的时区（端口给，`CheckInPort.timeZone`）；Save 旁的时段小字用它，与记下的时段同一口径。
    public var timeZone: TimeZone { port.timeZone }

    /// 选了感觉、且没有在做别的。
    public var canRecord: Bool { feel != nil && !isWorking }

    /// 记下这次打卡；成功返回 true（视图据此收起）。没选感觉或正在做别的 → false，不调端口。
    @discardableResult
    public func record() async -> Bool {
        guard let feel, !isWorking else { return false }
        isWorking = true
        failure = nil
        defer { isWorking = false }
        do {
            try await port.recordFeelCheckIn(feel: feel, energy: energy, exposure: exposure)
        } catch {
            failure = .recordFailed
            return false
        }
        latestToday = await port.latestCheckInToday()
        return true
    }

    /// 从今天起标「身体不适」。已经有进行中的一段时不重复开。
    public func markUnwell() async {
        guard unwell == nil else { return }
        await changeTag { port in try await port.beginUnwell() }
    }

    /// 「好些了」：进行中的那段结束在今天。
    public func markBetter() async {
        guard let id = unwell?.id else { return }
        await changeTag { port in try await port.endUnwell(id: id) }
    }

    /// 删掉进行中的那段（标错了）。
    public func removeUnwellMark() async {
        guard let id = unwell?.id else { return }
        await changeTag { port in try await port.removeUnwell(id: id) }
    }

    /// `change` 在主 actor 上跑（端口是主 actor 的）：不标的话，把端口交给一个非隔离的闭包算跨隔离传递（Swift 6 报数据竞争）。
    private func changeTag(_ change: @MainActor (any CheckInPort) async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        failure = nil
        defer { isWorking = false }
        do {
            try await change(port)
        } catch {
            failure = .tagFailed
        }
        unwell = await port.activeUnwellTag()
    }
}

/// 「我的感觉」那一页上说的失败。
public enum CheckInFailure: Sendable, Equatable {
    /// 打卡没记下。
    case recordFailed
    /// 「身体不适」没改成。
    case tagFailed
}
