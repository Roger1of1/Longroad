import AppCore
import AppPresentation
import Foundation
import Insights
import VitalsCore

/// 「我的感觉」（2026-10-08）：组合根遵守 `CheckInPort`，转给只建一次的两个服务（`feelCheckIns`、`userStateTags`）。入口只有 app 场景屏的
/// 底部「我的感觉」（`CheckInEntry.app`）；「今天」按此刻的当地日（与打卡自己记的时区同一口径）。A recorded check-in refreshes the
/// scene at once through the current hub (`TriggerHub.checkInRecorded(withEnergy:)`, 30 October 2026) and Home redraws. The exposure is what
/// Home drew when the sheet opened (`SceneScreenModel.checkInExposure(at:)`, LP6 protocol section 3).
extension AppEnvironment: CheckInPort {

    /// The composition root's calendar's zone (`FeelCheckInService.record` takes its slot in it). It follows a time-zone change
    /// with the process alive (`adoptCalendar`, `AppEnvironment+TimeZone.swift`); Home's readouts read it too.
    var timeZone: TimeZone { calendar.timeZone }

    func recordFeelCheckIn(feel: Int, energy: Int?, exposure: CheckInExposure?) async throws {
        _ = try await feelCheckIns.record(feel: feel, energy: energy, entry: .app, exposure: exposure, at: now())
        // The refresh does not hold up the sheet: it closes on the answer.
        Task {
            // An energy answer changes the figure's spirit (LP4 Step C): it reloads the widget as a check-in (LP4-D16).
            await self.hub?.checkInRecorded(withEnergy: energy != nil)
            self.sceneRefreshed()
        }
    }

    func latestCheckInToday() async -> FeelCheckIn? {
        let at = now()
        let offset = TimeInterval(timeZone.secondsFromGMT(for: at))
        return await feelCheckIns.latest(for: LocalDay(date: at, calendar: Calendar.deterministic(offset: offset)))
    }

    func activeUnwellTag() async -> UserStateTag? {
        UnwellMark.current(await userStateTags.tags(), at: now(), calendar: calendar)
    }

    /// The service reads the person's own marks only; the engine adds an imported journal's by itself (`UserStateTagSources`).
    func unwellMark() async -> UnwellMark {
        UnwellMark.make(await userStateTags.tags(), at: now(), calendar: calendar)
    }

    func beginUnwell() async throws {
        _ = try await userStateTags.begin(kind: .feelingUnwell, on: now())
    }

    /// The mark ends on the day before: a night is counted by the day it begins on (`UserStateTag.covers`), so a mark that ended today would
    /// still hold tonight, and tomorrow's look would say "not feeling well" to somebody who said yesterday that they feel better. Set and
    /// taken back on the same day it has held no night, and is removed.
    func endUnwell(id: String) async throws {
        let marks: [UserStateTag] = await userStateTags.tags()
        guard let mark = marks.first(where: { tag in tag.id == id }) else { throw UserStateTagError.notFound }
        if let lastDay = UnwellMark.lastDay(of: mark, betterOn: now(), calendar: calendar) {
            _ = try await userStateTags.end(id: id, on: lastDay)
        } else {
            try await userStateTags.remove(id: id)
        }
    }

    func removeUnwell(id: String) async throws {
        try await userStateTags.remove(id: id)
    }
}
