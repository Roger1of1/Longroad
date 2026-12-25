import Foundation

/// Which night is "last night" (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (e)): a settled
/// night is it for twenty hours after its main sleep ended (`AppCoreConstants.Scene.maximumAwakeSpan`), about as long as a person is awake.
///
/// After that another night has passed, or should have: the watch was not worn, its data is not in yet, or on the day of the install the
/// newest night in Health is days old. The picture then keeps its hill, which reads seven nights, and its sky, which is today's own
/// forecast, and nothing speaks of last night any more: the person is drawn without an age and without a reason for one, and neither the
/// widget nor Home gives that night's hours. Whether the road is drawn as read is another question with a longer answer
/// (`SettlementFreshness`, `AppCoreConstants.Scene.settlementStaleAfter`): a day without the watch is no dashed road.
///
/// The one rule, for this morning's wake time too (`SceneService.wakeSleep`). Pure: it runs off the Mac.
public enum LastNight {

    /// Until when the night whose main sleep ended at `wake` is last night, that moment included.
    public static func ends(wake: Date) -> Date {
        wake.addingTimeInterval(AppCoreConstants.Scene.maximumAwakeSpan)
    }

    /// Whether it is last night at `now`.
    public static func holds(wake: Date, at now: Date) -> Bool {
        now <= ends(wake: wake)
    }
}
