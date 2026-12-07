import SwiftUI

extension View {
    /// A widget's sample picture drawn as it is, never masked (26 November 2026; Roger, TestFlight 2153.2: "小组件刚下载的时候
    /// … 我会看到黑屏，然后一个方块儿，然后过几秒才能显示正常的画面").
    ///
    /// Before a widget's first timeline arrives, WidgetKit draws the entry of its provider's `placeholder(in:)` under
    /// `.redacted(reason: .placeholder)`, and that reason masks every text and every image into a grey block of its own size
    /// (SwiftUI's `RedactionReasons.placeholder`). The drawn widgets' placeholder is their still in the light picture: the still
    /// is an image, so the first thing on the Home Screen was the sky with a block where the child stands, and a bar where the
    /// diagnostic line is; the Hillside Walker's painted scene is images too. A sample (the gallery's made-up picture,
    /// `SceneWidgetEntry.gallery(at:)`) holds no one's data, so it has nothing to hide: `.unredacted()` lifts the mask and the
    /// first picture is the finished one.
    ///
    /// Only a sample: every other entry keeps the system's redaction, so the caption and the diagnostic line, which are
    /// `.privacySensitive()`, stay hidden where the system hides private content (StandBy on a locked phone).
    @ViewBuilder
    func unredactedSample(_ isSample: Bool) -> some View {
        if isSample {
            self.unredacted()
        } else {
            self
        }
    }
}
