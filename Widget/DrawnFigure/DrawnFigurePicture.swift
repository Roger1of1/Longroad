#if LONGROAD_FREE
import CoreText
import Foundation
import os
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore

/// The table of his clips (`drawn-clips.json` in the widget's bundle, written by tools/widget-bake/clip_bake.py with the fonts it names),
/// read once in a process, and whether those fonts are there.
enum DrawnFigureTable {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure")

    /// nil: missing, or it cannot be read; the painted scene stands in then.
    static let clips: DrawnFigureClips? = {
        guard let url = Bundle.main.url(forResource: DrawnFigureClips.fileName, withExtension: "json") else {
            logger.fault("the table of his clips is not in the widget's bundle")
            return nil
        }
        do {
            let table = try DrawnFigureClips(json: Data(contentsOf: url))
            if !table.leftOut.isEmpty {
                let names: String = table.leftOut.joined(separator: ", ")
                logger.fault("left out of the table of his clips: \(names, privacy: .public)")
            }
            return table
        } catch {
            logger.fault("the table of his clips cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    /// The fonts asked about in this process, and whether each is registered.
    @MainActor private static var known: [String: Bool] = [:]

    /// How many of `fonts` are not registered (the widget's `UIAppFonts`): a timer in one of them would show its digits.
    @MainActor static func missing(_ fonts: [String]) -> Int {
        var missing = 0
        for name in fonts {
            let isThere: Bool = known[name] ?? isRegistered(name)
            if known[name] == nil, !isThere {
                logger.fault("the font \(name, privacy: .public) is not registered")
            }
            known[name] = isThere
            if !isThere { missing += 1 }
        }
        return missing
    }

    /// CoreText answers a name it does not know with another font.
    private static func isRegistered(_ postScriptName: String) -> Bool {
        let font: CTFont = CTFontCreateWithName(postScriptName as CFString, 12, nil)
        let found: String = CTFontCopyPostScriptName(font) as String
        return found == postScriptName
    }
}

/// What an entry shows of him: the minute he plays, or one picture of it that stands still. nil: he cannot be drawn (no table, or not even
/// that picture's font), and the painted scene stands in.
@MainActor
struct DrawnFigurePicture {
    let minute: DrawnFigureMinute
    /// Why he stands still; nil: he moves.
    let still: DrawnFigureMotion.Still?
    /// Him as the scene lays him on the road.
    let motion: SceneDrawnFigure.Motion
    /// How high he stands, in figure units: his face is kept straight on a hill by it. nil: it is not, as a tester can ask.
    let tall: Double?
    /// Him looking at us, for the moment a finger touches him; nil where he never does in this minute, where he stands still, and where one
    /// of its fonts is not registered.
    let looking: Looking?

    /// The same scene lays this one too, with a box of the same size round the same point: what does not move stays pixel on pixel.
    struct Looking {
        let looks: DrawnFigureLooks
        let motion: SceneDrawnFigure.Motion
    }

    init?(entry: DrawnFigureEntry, environment: DrawnFigureMotion.Environment) {
        guard let table = DrawnFigureTable.clips, let minute = entry.minute, let box = table.box(minute.age) else { return nil }
        let still: DrawnFigureMotion.Still?
        if let reason = environment.still {
            still = reason
        } else if entry.holds != nil {
            still = .startingUp
        } else {
            let missing: Int = DrawnFigureTable.missing(minute.sampledFonts)
            still = missing == 0 ? nil : .fontsMissing(missing)
        }

        let tall: Double? = entry.pick?.leavesOut(.straightFace) == true ? nil : table.tall(minute.age)
        /// Him as the scene lays him on the road, whatever he does in it.
        func laid(_ content: @escaping @MainActor @Sendable (CGSize) -> AnyView) -> SceneDrawnFigure.Motion? {
            SceneDrawnFigure.Motion(
                pixelSize: CGSize(width: box.widthPx, height: box.heightPx), pixelsPerUnit: table.pxPerUnit,
                originPixel: CGPoint(x: box.originPx[0], y: box.originPx[1]), tall: tall, content: content
            )
        }
        let content: @MainActor @Sendable (CGSize) -> AnyView
        var looking: Looking?
        if let still {
            // The picture he goes on from in a moment, or the one he stands in wherever he may not move.
            let tenth: Int = DrawnFigureMinute.tenth(at: entry.date)
            let going: DrawnFigureMinute.Still? = still == .startingUp ? entry.holds.flatMap { minute.still(at: $0) } : nil
            guard let held = going ?? minute.posed(at: tenth), let clip = minute.clip(held.pack.action),
                  DrawnFigureTable.missing([held.font]) == 0
            else { return nil }
            content = { size in AnyView(DrawnFigureStillView(still: held, clip: clip, box: box, size: size)) }
        } else {
            let reference: Date = DrawnFigureMinute.reference(for: entry.date)
            content = { size in
                AnyView(DrawnFigureMinuteView(
                    layers: minute.layers, clip: { minute.clip($0) }, box: box, reference: reference, size: size
                ))
            }
            if let looks = entry.looks, DrawnFigureTable.missing(looks.sampledFonts) == 0 {
                looking = laid { size in
                    AnyView(DrawnFigureMinuteView(layers: looks.layers, clip: { looks.clip($0) }, box: box, reference: reference, size: size))
                }.map { Looking(looks: looks, motion: $0) }
            }
        }
        guard let motion = laid(content) else { return nil }
        self.minute = minute
        self.still = still
        self.motion = motion
        self.looking = looking
        self.tall = tall
    }

    /// Whether a touch on him is answered: he moves, or will in a moment. Where he stands still for good, it opens the app.
    var answersTouches: Bool { still == nil || still == .startingUp }

    /// How high he comes over the point he stands on, column by column, in the highest of the postures he is in during the minute and in
    /// those he looks at us in (`SceneTouchPlace`): the strokes are drawn ahead, once for the whole entry, and may lie on him in none of
    /// them.
    var outline: [SceneTouchPlace.Column] {
        guard let table = DrawnFigureTable.clips else { return [] }
        let tops: DrawnFigureClip.Tops = .highest([minute.tops] + (looking.map { [$0.looks.tops] } ?? []))
        let unit: Double = table.pxPerUnit
        return tops.heights.enumerated().map { index, height in
            let left: Int = tops.from + index * tops.column
            let right: Int = left + tops.column
            return SceneTouchPlace.Column(left: Double(left) / unit, right: Double(right) / unit, top: Double(height) / unit)
        }
    }

    /// The room he takes round the point he stands on wherever a piece of the backdrop covers him, as he is and as he looks at us.
    var roomLookedFrom: SceneTouchPlace.Room? {
        guard let table = DrawnFigureTable.clips, let box = looking?.looks.box else { return nil }
        let unit: Double = table.pxPerUnit
        return SceneTouchPlace.Room(
            left: Double(-box.originPx[0]) / unit, right: Double(box.widthPx - box.originPx[0]) / unit,
            over: Double(box.originPx[1]) / unit, under: Double(box.heightPx - box.originPx[1]) / unit
        )
    }
}
#endif
