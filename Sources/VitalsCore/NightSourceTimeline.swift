import Foundation

/// 一次换夜间来源（阶段 7 车道 I，裁定 R-P7-I10；T32 缺口 ②）：开始时刻 ≥ `at` 的周期归 `to`，之前的归 `from`。
/// 存在库的事件表里（`EventLogEntry.nightSourceSwitchKind`，detail 是本类型的 JSON），随导出导入走，删除全部数据时一并删掉。
public struct NightSourceSwitch: Sendable, Equatable, Codable {
    /// 生效时刻：`NightSourceTimeline.switchMoment(latestCycleStart:)`——旧来源最后一个周期的开始 + 12 h，于是那一夜仍归旧来源，
    /// 之后的第一夜归新来源（与 `ProfileSettings.whoopHardwareChanges` 存「当地当天 12:00」同一个想法）。
    public let at: Date
    public let from: NightSource
    public let to: NightSource

    public init(at: Date, from: NightSource, to: NightSource) {
        self.at = at
        self.from = from
        self.to = to
    }
}

/// 换夜间来源的时间线（R-P7-I10：一个档案同一时间只有一个来源，换来源 = 换设备，基线不跨设备混）。
///
/// 库里两种周期（WHOOP 的与 Apple 合成的 `aw-`）可以并存：换到 Apple 之后回填会把换之前的 Apple 夜也读进来，换回 WHOOP 之后
/// WHOOP 的分页也会带回 Apple 那段时间的周期。读的一侧按时间线只留当时生效来源的记录（`apply`），于是引擎、年龄、报告、序列、
/// 场景都只看一个来源；换的那一刻进硬件更换（`HardwareChanges`），那一夜标 `hardwareChanged`。**没换过来源（时间线为空）时
/// `apply` 原样返回**——WHOOP 用户与只戴 Apple Watch 的用户逐位照旧。
///
/// 记录的整理（`init`）：按生效时刻稳定排序；同一时刻的几次合成一次（第一次的 `from` → 最后一次的 `to`，来回换了一圈的就没了）；
/// 与当时已生效来源相同的那次丢掉。于是同一天里换过去又换回来（还没有新来源的夜）不留痕迹、不标硬件更换。
public struct NightSourceTimeline: Sendable, Equatable {

    /// 整理过的切换，按生效时刻升序；相邻两次的来源首尾相接（`switches[i].to == switches[i + 1].from`）。
    public let switches: [NightSourceSwitch]

    public static let empty = NightSourceTimeline([])

    /// 旧来源最后一个周期的开始之后多久算「下一夜」（见 `NightSourceSwitch.at`）。周期约 24 h 一个，同一夜两种设备的入睡
    /// 差不过几十分钟，12 h 把它们分在切换的同一侧。
    public static let sameNightWindow: TimeInterval = 12 * 3_600

    /// `recorded`：按记录先后（事件表的 `recordedAt` 升序）。
    public init(_ recorded: [NightSourceSwitch]) {
        // 稳定排序：同一时刻保持记录先后。
        let ordered = recorded.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
        var merged: [NightSourceSwitch] = []
        for item in ordered {
            if let last = merged.last, last.at == item.at {
                merged[merged.count - 1] = NightSourceSwitch(at: item.at, from: last.from, to: item.to)
            } else {
                merged.append(item)
            }
        }
        var kept: [NightSourceSwitch] = []
        var inEffect: NightSource?
        for item in merged where item.from != item.to {
            let current = inEffect ?? item.from
            guard item.to != current else { continue }
            kept.append(NightSourceSwitch(at: item.at, from: current, to: item.to))
            inEffect = item.to
        }
        switches = kept
    }

    public var isEmpty: Bool { switches.isEmpty }

    /// 现在生效的来源；没换过为 nil（调用方按库里最新的周期或档案设置定）。
    public var current: NightSource? { switches.last?.to }

    /// `date` 时刻生效的来源；没换过为 nil。
    public func source(at date: Date) -> NightSource? {
        guard let first = switches.first else { return nil }
        return switches.last { $0.at <= date }?.to ?? first.from
    }

    /// 某个来源各段的起点（换到它的那些时刻）。Apple 的校准夜从这些时刻起重新数（R-P7-I15）。
    public func starts(of source: NightSource) -> [Date] {
        switches.filter { $0.to == source }.map(\.at)
    }

    /// 周期号属于哪个来源：`aw-` 是 Apple 合成的，其余（WHOOP 的 UUID）是 WHOOP。
    public static func source(of cycleID: CycleID) -> NightSource {
        AppleNightRecord.isAppleNight(cycleID) ? .appleWatch : .whoop
    }

    /// 睡眠号属于哪个来源：Apple 合成的睡眠号以周期号开头（`aw-…-main` / `aw-…-nap-…`）。
    public static func source(of sleepID: SleepID) -> NightSource {
        sleepID.rawValue.hasPrefix(AppleNightRecord.cycleIDPrefix) ? .appleWatch : .whoop
    }

    public func admits(_ cycle: CycleRecord) -> Bool {
        guard let source = source(at: cycle.start) else { return true }
        return Self.source(of: cycle.cycleID) == source
    }

    /// 睡眠按「入睡 + `DayBoundary.onsetTolerance`」判段：主睡眠可早于周期开始半小时，这样它与自己的周期落在切换的同一侧。
    public func admits(_ sleep: SleepRecord) -> Bool {
        guard let source = source(at: sleep.start.addingTimeInterval(DayBoundary.onsetTolerance)) else { return true }
        return Self.source(of: sleep.sleepID) == source
    }

    /// 只留生效来源的周期，并在段与段之间把周期接上：前一段最后一个周期的 `end` = 下一段第一个周期的 `start`；最后一个周期若
    /// 落在已经过去的段里（新来源还没有夜），`end` 置 nil（仍是进行中的周期）——管线处处假定「周期首尾相接、只有最新一条开放」。
    /// `cycles` 要是库里的全部周期（按开始升序），接缝才找得对。时间线为空原样返回。
    public func apply(_ cycles: [CycleRecord]) -> [CycleRecord] {
        guard !isEmpty else { return cycles }
        var admitted = cycles.filter(admits)
        for index in admitted.indices {
            let segment = segmentIndex(admitted[index].start)
            let nextStart: Date?
            if index + 1 < admitted.count {
                guard segmentIndex(admitted[index + 1].start) != segment else { continue }
                nextStart = admitted[index + 1].start
            } else {
                guard segment != switches.count else { continue }
                nextStart = nil
            }
            guard admitted[index].end != nextStart else { continue }
            let cycle = admitted[index]
            admitted[index] = CycleRecord(
                cycleID: cycle.cycleID, start: cycle.start, end: nextStart, timezoneOffset: cycle.timezoneOffset,
                strain: cycle.strain, scoreState: cycle.scoreState, updatedAt: cycle.updatedAt
            )
        }
        return admitted
    }

    /// 只留生效来源的睡眠（见 `admits(_: SleepRecord)`）。时间线为空原样返回。
    public func apply(_ sleeps: [SleepRecord]) -> [SleepRecord] {
        guard !isEmpty else { return sleeps }
        return sleeps.filter(admits)
    }

    /// 硬件更换时刻按来源归段：登记的 WHOOP 更换只留 WHOOP 段里的，Apple 自动检测的换表只留 Apple 段里的，再加上每次换来源的时刻。
    /// 时间线为空时 = 两者之并（与车道 I T32 缺口 ③ 的 `HardwareChanges` 逐位相同）。升序。
    public func hardwareChanges(whoop registered: [Date], appleWatch detected: [Date]) -> [Date] {
        guard !isEmpty else { return (registered + detected).sorted() }
        let whoop = registered.filter { source(at: $0) == .whoop }
        let apple = detected.filter { source(at: $0) == .appleWatch }
        return (whoop + apple + switches.map(\.at)).sorted()
    }

    /// 换来源的生效时刻：旧来源最后一个（生效的）周期的开始 + `sameNightWindow`。那一夜（含同一夜另一台设备的记录）仍归旧来源，
    /// 之后的夜归新来源——不管是在早上换还是戴着新设备过了两周才换（这两周的新来源夜都留下）。
    public static func switchMoment(latestCycleStart: Date) -> Date {
        latestCycleStart.addingTimeInterval(sameNightWindow)
    }

    /// `date` 之前生效的切换次数（第几段，从 0 起）。
    private func segmentIndex(_ date: Date) -> Int {
        switches.lastIndex { $0.at <= date }.map { $0 + 1 } ?? 0
    }
}
