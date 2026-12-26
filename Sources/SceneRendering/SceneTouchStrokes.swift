import SwiftUI

/// The three pencil strokes of a touch (`SceneTouchPlace`), as plain paths in the picture's own pencil: dark over the day's sky, chalk over
/// the night's, turning with the coast behind them (`SceneDaylight.paintsNight`); the colour of text where the system paints the widget in
/// one ink.
public struct SceneTouchStrokes: View {
    private let place: SceneTouchPlace
    private let daylight: SceneDaylight
    private let isOneInk: Bool

    public init(place: SceneTouchPlace, daylight: SceneDaylight, isOneInk: Bool = false) {
        self.place = place
        self.daylight = daylight
        self.isOneInk = isOneInk
    }

    public var body: some View {
        let ink: Color = isOneInk ? .primary : WatercolorArt.pencil(dark: daylight.paintsNight).color
        lines.stroke(ink, style: StrokeStyle(lineWidth: place.strokeWidth, lineCap: .round))
            .accessibilityHidden(true)
    }

    private var lines: Path {
        var path = Path()
        for stroke in place.strokes {
            path.move(to: stroke.start)
            path.addLine(to: stroke.end)
        }
        return path
    }
}
