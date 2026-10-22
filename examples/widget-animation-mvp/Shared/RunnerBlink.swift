import SwiftUI

/// System-rendered timer text is the shutter; no app-owned timer runs here.
struct RunnerBlink: View {
    let referenceDate: Date
    let offset: TimeInterval
    let edge: CGFloat

    var body: some View {
        RunnerGlyph(date: referenceDate - offset,
                    fontName: "LongroadBlink-Regular", edge: edge)
            .foregroundStyle(.white)
    }
}
