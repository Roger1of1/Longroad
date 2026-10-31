import AppCore
import Foundation
import Ingestion
import Storage
import Synchronization
import UIKit

/// Time-zone changes with the process alive (29 October 2026).
///
/// The composition root took the calendar once at launch (`production`), and it feeds the scene (bucket grid, local days, the
/// evening entry, the forecast's zone offset), the reload budget and the acute daily cap, the weekly jobs, the background refresh
/// policy, the settlement's 14:00 provisional cutoff and HealthKit's local days. After flying Shanghai to London with the process
/// suspended, the weather timeline was 8 hours off and the daily caps reset in the afternoon, until relaunch.
///
/// Now `NSSystemTimeZoneDidChange` and `UIApplication.significantTimeChangeNotification`, and every foreground and background
/// refresh before its pipeline (a notification can be missed while suspended), compare the device's zone with the one in use. On
/// a change the new calendar is adopted inside `PipelineGate.performLocalMaintenance`: it waits for every pipeline in flight to
/// hand back its pass and admits none meanwhile, so no pipeline run mixes two zones (`adoptCalendar`). `.autoupdatingCurrent` was
/// not used: it changes under a run that is already going, and nothing shows when Foundation drops its cached zone.
///
/// The notification scheduler reads the device's zone at each call (`UserNotificationScheduler.schedule`). Since 30 October 2026
/// the same swap also reaches the holders that serve the user's own entries and were on the launch zone until relaunch: the
/// experiment unit service (a session's rest day and zone offset), the check-in and unwell-tag services (the local day of an
/// entry), the WHOOP traffic governor (the local day of a 429; internal build only), all swapped in place, and the profile reader
/// (the menstrual look-back and the local days of cycle starts), rebuilt. Age in whole years already followed: `rebuildEngine`
/// computes it with the swapped calendar. Entries already stored keep the zone they were recorded in.
extension AppEnvironment {

    /// The weekly jobs with `calendar`: at launch and after a time-zone change (`adoptCalendar`).
    static func makeWeeklyJobs(
        store: VitalsStore, defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar,
        insightsSlot: InsightsServiceSlot
    ) -> WeeklyJobRunner {
        WeeklyJobRunner(
            defaults: defaults, now: now, calendar: calendar,
            jobs: [
                ExperimentAnalysisJob(store: store, defaults: defaults, calendar: calendar, now: now),
                ForecastCalibrationJob(store: store, defaults: defaults, calendar: calendar, now: now),
                // 阶段 7 Task 25：行为关联（上一周）；Task 24：周报 v2（上一周；排在实验周分析与行为关联之后，上一周的实验结论与关联已算好）。
                BehaviorAssociationJob(insights: { insightsSlot.current }, calendar: calendar),
                WeeklyDigestJob(insights: { insightsSlot.current }, calendar: calendar),
                // 2026-10-08：感觉打卡的一致率（裁定 R-P7-40：≥ 60 条后每 4 周一份，只记录）。
                FeelAgreementJob(store: store, now: now),
            ]
        )
    }

    /// Listens for the two notifications that can report a new zone (`timeZoneMayHaveChanged`). Once per process.
    func startTimeZoneObservation() {
        guard timeZoneObservation.isEmpty else { return }
        let names: [Notification.Name] = [.NSSystemTimeZoneDidChange, UIApplication.significantTimeChangeNotification]
        timeZoneObservation = names.map { name in
            Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: name) {
                    guard let self else { return }
                    await self.timeZoneMayHaveChanged()
                }
            }
        }
    }

    /// Adopts the device's calendar when its zone differs from the one in use (type doc); returns whether it did. Concurrent
    /// callers (the notification and the foreground on resume) share one swap. Pipelines busy past the gate's handover limit: not
    /// now, the next trigger tries again.
    @discardableResult
    func adoptTimeZoneIfChanged() async -> Bool {
        if let timeZoneSwap { return await timeZoneSwap.value }
        let fresh = Self.currentCivilCalendar()
        guard fresh.timeZone.identifier != calendar.timeZone.identifier else { return false }
        let swap = Task { await self.swapCalendar(to: fresh) }
        timeZoneSwap = swap
        let swapped = await swap.value
        timeZoneSwap = nil
        return swapped
    }

    /// The backend calendar for the device's settings now (`CivilCalendar`), read after Foundation's cached zone is dropped.
    static func currentCivilCalendar() -> Calendar {
        NSTimeZone.resetSystemTimeZone()
        var device = Calendar.current
        device.timeZone = TimeZone.current
        return CivilCalendar.gregorian(from: device)
    }

    private func swapCalendar(to fresh: Calendar) async -> Bool {
        do {
            try await pipelineGate.performLocalMaintenance { await self.adoptCalendar(fresh) }
        } catch PipelineMaintenanceRefusal.erasurePending {
            // No pipeline runs while a deletion is pending: nothing to wait for.
            await adoptCalendar(fresh)
        } catch {
            logger.notice("Time zone changed but pipelines are busy: the calendar is swapped at the next trigger")
            return false
        }
        logger.notice("Time zone changed: calendar swapped, a new generation built")
        return true
    }
}

/// A value the composition root replaces after closures built once captured it (the scene's action lines, `adoptCalendar`).
final class ValueSlot<Value: Sendable>: Sendable {
    private let value: Mutex<Value>

    init(_ value: Value) {
        self.value = Mutex(value)
    }

    var current: Value {
        value.withLock { $0 }
    }

    func set(_ newValue: Value) {
        value.withLock { $0 = newValue }
    }
}
