import SceneEngine
import SwiftUI

/// The sky as a small still on a card (D-UI-28, 25 December 2026: Energy's in Details): the picture's own sun, by night its moon, the light
/// with its cloud, or the rain under its cloud, fitted into the view and centred (`WatercolorSky.still`). A light card takes the day's paint and
/// a dark one the night's (on a light one the moon is the paper left bare in a dab of blue: pale paint would not be seen there). Decorative:
/// the card says what it means.
public struct SceneSkyStill: View {
    private let weather: Weather
    private let isNight: Bool

    @Environment(\.colorScheme) private var colorScheme

    public init(_ weather: Weather, isNight: Bool) {
        self.weather = weather
        self.isNight = isNight
    }

    public var body: some View {
        GeometryReader { proxy in
            let pieces: [SkyPiece] = WatercolorSky.still(weather, isNight: isNight, in: proxy.size)
            ZStack {
                ForEach(pieces, id: \.art) { piece in
                    painted(piece)
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func painted(_ piece: SkyPiece) -> some View {
        if let image = WatercolorArt.image(piece.art.rawValue, dark: colorScheme == .dark) {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(width: piece.rect.width, height: piece.rect.height)
                .position(x: piece.rect.midX, y: piece.rect.midY)
        }
    }
}
