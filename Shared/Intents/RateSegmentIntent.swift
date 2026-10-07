import AppIntents
import Foundation

/// Live Activity 走动段的一键分段自评（阶段 6 裁定 R-P6-11 的第三个入口；Task 10）：走动段上的五个小人各带一个，对象是刚结束的读段。
///
/// 与 `RateFocusIntent` 同一做法：`LiveActivityIntent` 在主 app 进程执行（要写实验单元），源文件编进两个 target，执行体只在 app target
/// 编译（`LONGROAD_APP`）。参数是（会话号、刚结束读段的终点、评分）——不改 `LiveActivityContent`（ActivityKit 的内容状态）；
/// app 进程经 `SegmentRatingTarget.readingIndex(in:readingEnd:)` 把终点解析成读段序号（±1 s，日期参数经编码往返可能差到亚秒），
/// 对不上就丢弃、不猜（`FocusIntentExecution.rateSegment`）。**一次性控件**：Live Activity 内容不因点过而变，按钮仍在，
/// 首击为准由实验单元服务的 `segmentRated` 保证（通知动作、app 内自评条先点了，这里的点击静默丢弃）。锁定时也执行（R-P6-9）。
struct RateSegmentIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Rate Reading Stretch"
    static let description = IntentDescription("A one-tap rating during a walk break for the reading stretch that just ended, from dragging to full of energy.")
    /// 只给 Live Activity 的按钮用，不进快捷指令。
    static let isDiscoverable = false

    /// 会话号（`FocusActivityAttributes.sessionID` 的 `uuidString`）。
    @Parameter(title: "Session")
    var sessionID: String

    /// 刚结束读段的终点（= 走动段的起点，`FocusActivityPresentation.segmentRatingTarget`）。
    @Parameter(title: "Reading End")
    var readingEnd: Date

    /// 1…5（`FocusConstants.ratingRange`）；范围外的值在执行时丢弃。
    @Parameter(title: "Rating")
    var rating: Int

    init() {}

    init(sessionID: UUID, readingEnd: Date, rating: Int) {
        self.sessionID = sessionID.uuidString
        self.readingEnd = readingEnd
        self.rating = rating
    }

    func perform() async throws -> some IntentResult {
        #if LONGROAD_APP
        await FocusIntentHandler.rateSegment(sessionID: sessionID, readingEnd: readingEnd, rating: rating)
        #endif
        return .result()
    }
}
