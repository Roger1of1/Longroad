import FocusSession
import SwiftUI

/// 走动段的分段自评条（阶段 6 裁定 R-P6-11）：五个小人，一次点击即收起。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 10 只改 body 与私有成员。
struct SegmentRatingStrip: View {
    let onRate: (SelfRating) -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Rating")
            } icon: {
                Image(systemName: "figure.walk")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Focus.segmentRatingStrip)
    }
}
