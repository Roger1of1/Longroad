import Foundation
import SceneEngine
import SceneRendering
import VitalsCore
@testable import WidgetCore

/// What the texts of an entry take of the memory the system keeps its pictures in, by the plan's count (docs/plans/2027-01-01-widget-film.md, section 6):
/// every text has a layer as large as it is laid out, three pixels a point and four bytes a pixel.
enum FilmLayers {
    /// How long the pool of shadow under somebody lies on the path, a share of the child's height (`SceneLivingShadow`; tools/figure-rig/app-probe says
    /// 0.55, 0.71 and 0.72, and on the path it is longer by 0.15 of that), and how deep, a share of its length.
    private static let pools: [FigureAgeLevel: Double] = [.child: 0.55 * 1.15, .middle: 0.71 * 1.15, .old: 0.72 * 1.15]
    private static let depth = 0.12
    /// Laid out so many times smaller than it is seen: a picture of somebody's steps (`DrawnFilmPicture.growthOfASingle`).
    private static let growthOfASingle = 1.5

    /// In bytes, on a widget of `size`.
    static func bytes(of shown: DrawnFilmShown, in film: DrawnFilm, on size: CGSize) -> Double {
        // Pixels of the screen for each of the film's: their number goes with the widget's height.
        let pixel: Double = Double(size.height) / 170
        var pixels: Double = 0
        for person in shown.people {
            let (wide, high) = (Double(person.channel.widthPx), Double(person.channel.heightPx))
            let over: (wide: Double, high: Double) = view(of: person, in: film)
            switch person.play {
            case .lanes(let lanes): pixels += Double(lanes.count * DrawnFilmLane.timers) * wide * high
            case .still: pixels += wide * high + Double(person.shutters.count) * over.wide * over.high
            case .once: pixels += (wide * high + Double(person.shutters.count) * over.wide * over.high) / (growthOfASingle * growthOfASingle)
            case .shadow: pixels += Double(person.shutters.count) * over.wide * over.high
            }
        }
        if let ground = shown.ground {
            let seen: Double = Double(size.width) * 3 / pixel
            let wide = Double(ground.tile.shutter(covering: seen)?.widthPx ?? ground.tile.widthPx)
            let growth: Double = Double(film.scale) / ground.scale
            let texts: Int = 1 + ground.lanes.count * DrawnFilmLane.timers
            pixels += Double(texts) * wide * Double(ground.tile.heightPx) / (growth * growth)
        }
        return pixels * pixel * pixel * 4
    }

    /// How large the view is that holds somebody's picture and the pool under it, for the shutters to cover (`SceneDrawnPersonBox`), in pixels of the film.
    private static func view(of person: DrawnFilmShown.Person, in film: DrawnFilm) -> (wide: Double, high: Double) {
        let long: Double = (pools[person.age] ?? 0) * (film.ages[.child]?.tall ?? 0) * film.pxPerUnit
        if case .shadow = person.play { return (long, long * depth) }
        let (left, over) = (Double(person.channel.originPx[0]), Double(person.channel.originPx[1]))
        let wide: Double = max(left, long / 2) + max(Double(person.channel.widthPx) - left, long / 2)
        return (wide, over + max(Double(person.channel.heightPx) - over, long * depth / 2))
    }
}
