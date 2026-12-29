#if LONGROAD_FREE
import AppIntents
import Foundation
import Storage
import VitalsCore
import WidgetCore

/// A finger on him in the Home Screen widget (26 December 2026, D-UI-31; docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.4).
///
/// A plain `AppIntent`, run in the widget's own process like `ShowAgeLineIntent`: it keeps when he was touched and how often in a row
/// (`WidgetTouch`, one App Group value), wakes no app and opens no store. WidgetKit asks for the timeline again after a control's intent,
/// outside the reload budget, and in that one he answers (`DrawnFigureLife`).
struct TouchHimIntent: AppIntent {
    static let title: LocalizedStringResource = "Tap Him"
    static let isDiscoverable = false

    /// The widget's kind: the touch test has touches of its own.
    @Parameter(title: "Widget")
    var kind: String

    /// "small" or "medium" (`DrawnFigureWidgetName`).
    @Parameter(title: "Size")
    var size: String

    /// Which of the two controls on him the finger found (`Control`): for the widget's log alone.
    @Parameter(title: "Control")
    var control: String

    /// `DrawnFigureTouch`'s: the toggle that shows him looking at us at once, and the button under it.
    enum Control: String {
        case toggle, button
    }

    init() {}

    init(_ widget: DrawnFigureWidgetName, through control: Control) {
        self.kind = widget.kind
        self.size = widget.size
        self.control = control.rawValue
    }

    func perform() async throws -> some IntentResult {
        let now = Date()
        let widget = DrawnFigureWidgetName(kind: kind, size: size)
        let peace: TimeInterval = Double(DrawnFigureTable.clips?.touch.peace ?? 0) / 10
        if let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) {
            WidgetTouch.touch(widget: widget.full, at: now, peace: peace, in: defaults)
        }
        DrawnFigureRequestLog.touch(widget, through: control, at: now)
        return .result()
    }
}
#endif
