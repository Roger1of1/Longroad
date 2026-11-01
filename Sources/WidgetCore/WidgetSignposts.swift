import os

/// WidgetCore's signposter (research BG-1, 1 November 2026): subsystem `com.longroad.app`, category `widget` (the same
/// category as the app's reload requests, `AppCoreSignposts.widget`), for Instruments' os_signpost instrument. It marks each
/// timeline build in the widget process (`widgetTimeline`: the schema gate, the read-only store, the snapshot's decode and the
/// expansion). A signposter that is not recording costs almost nothing.
enum WidgetSignposts {
    static let widget = OSSignposter(subsystem: "com.longroad.app", category: "widget")
}
