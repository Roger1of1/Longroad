import SwiftUI

/// How the night falls over a painted sky and the twilight glows on it (UI decision D-UI-17, `SceneDaylight`): over the sky's wash
/// (`WatercolorBackdrop`) and over the coast's bay (`WatercolorCoast`) alike. Each fills the picture; `horizon`: where the sky ends, as
/// a share of the picture's height.

/// The night painting's mask: opaque from the top down to where the night has reached (`SceneDaylight.nightStops`, placed between the
/// top and the horizon), flat below the horizon.
struct WatercolorNightFall: View {
    let daylight: SceneDaylight
    let horizon: Double

    var body: some View {
        let stops: [(location: Double, opacity: Double)] = daylight.nightStops
        var gradient: [Gradient.Stop] = stops.map {
            Gradient.Stop(color: .black.opacity($0.opacity), location: $0.location * horizon)
        }
        if horizon < 1, let last = stops.last {
            gradient.append(Gradient.Stop(color: .black.opacity(last.opacity), location: 1))
        }
        return LinearGradient(stops: gradient, startPoint: .top, endPoint: .bottom)
    }
}

/// The twilight's glow over the sky, multiplied at `strength`: the zenith's, the middle's and the horizon's colour, flat below. Over a
/// `sea` the water gives the sky back: from the horizon's colour to the middle's, that share of the way from the horizon to the picture's
/// foot, and to the zenith's at the foot.
struct WatercolorSkyGlow: View {
    let daylight: SceneDaylight
    let strength: Double
    let horizon: Double
    var sea: Double? = nil

    var body: some View {
        let colors: [SceneColor] = WatercolorArt.Daylight.glow(daylight)
        let middle: Double = WatercolorArt.Daylight.glowMiddleAt * horizon
        var stops: [Gradient.Stop] = [
            Gradient.Stop(color: colors[0].color, location: 0),
            Gradient.Stop(color: colors[1].color, location: middle),
            Gradient.Stop(color: colors[2].color, location: horizon),
        ]
        if let sea {
            stops.append(Gradient.Stop(color: colors[1].color, location: horizon + sea * (1 - horizon)))
        }
        stops.append(Gradient.Stop(color: colors[sea == nil ? 2 : 0].color, location: 1))
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            .blendMode(.multiply)
            .opacity(strength)
            .allowsHitTesting(false)
    }
}
