import SwiftUI

/// Public-API experiment based on Bryce Bostwick's timer/font masking technique.
/// Sixty staggered lanes span two seconds, targeting thirty distinct poses/second.
struct RunnerAnimation: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let referenceDate: Date
    let edge: CGFloat

    var body: some View {
        Group {
            if reduceMotion {
                Image("RunnerPoster")
                    .resizable()
                    .scaledToFit()
            } else {
                ZStack {
                    RunnerGlyph(date: referenceDate + 1,
                                fontName: "Longroad2DRun0-Regular", edge: edge)
                    ForEach(1..<30, id: \.self) { index in
                        RunnerLane(index: index, referenceDate: referenceDate, edge: edge)
                    }
                    ZStack {
                        ForEach(30..<RunnerTiming.laneCount, id: \.self) { index in
                            RunnerLane(index: index, referenceDate: referenceDate, edge: edge)
                        }
                    }
                    .mask {
                        RunnerBlink(referenceDate: referenceDate, offset: 1, edge: edge)
                    }
                }
            }
        }
        .frame(width: edge, height: edge)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reduceMotion ? "Cartoon runner, paused for Reduce Motion" : "Running cartoon character")
    }
}
