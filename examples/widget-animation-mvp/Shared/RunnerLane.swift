import SwiftUI

struct RunnerLane: View {
    let index: Int
    let referenceDate: Date
    let edge: CGFloat

    var body: some View {
        RunnerGlyph(date: referenceDate + 1 + Double(index) * RunnerTiming.frameDuration,
                    fontName: "Longroad2DRun\(index % 30)-Regular", edge: edge)
            .mask {
                RunnerBlink(referenceDate: referenceDate,
                            offset: -Double(index) * RunnerTiming.frameDuration, edge: edge)
            }
    }
}
