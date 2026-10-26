#if DEBUG
import SwiftUI

/// Development-only diagnostics, opened with the --font-check launch argument.
struct FontCheckView: View {
    private let referenceDate = RunnerTiming.referenceDate(for: .now)

    var body: some View {
        VStack(spacing: 12) {
            Text("Static image / static glyph / timer glyph / stack").font(.caption)
            Image("RunnerPoster").resizable().scaledToFit().frame(height: 130)
            Text("24").font(.custom("Longroad2DRun7-Regular", fixedSize: 130))
                .frame(width: 130, height: 130).border(.red)
            RunnerGlyph(date: referenceDate, fontName: "Longroad2DRun7-Regular", edge: 130)
                .border(.blue)
            RunnerAnimation(referenceDate: referenceDate, edge: 130).border(.green)
        }
        .padding()
    }
}
#endif
