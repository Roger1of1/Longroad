import CoreGraphics
import Foundation
import ImageIO
import SceneEngine
import SwiftUI

/// The coast the drawn figure walks along on the scene Home and in the pages' headers (D-UI-27, 25 December 2026): the baked
/// pictures and their table (`SceneCoastTable`, tools/coast/bake.py), read from one folder.
///
/// Set as the environment's `sceneCoast` beside `sceneFigureFrames`, it takes the place of the painted sky's wash and hill
/// (`WatercolorCoast`), and the road moves back under him by what his shoe covers (`SceneFigurePlayer`). The moving Home Screen widget
/// sets its own small set on its light picture, which draws it at rest behind his clip (`SceneDrawnLightCoast`). Nil, the default,
/// draws the picture exactly as before: Release, the classic Home, the onboarding example, the other widgets.
public final class SceneCoast: Sendable {
    /// One decoded picture and the colours that run on under it; told apart by its file.
    struct Picture: Equatable {
        let file: String
        let image: CGImage
        let deep: [UInt32]

        static func == (one: Picture, other: Picture) -> Bool { one.file == other.file }
    }

    /// One layer's pictures in a light: the day's and the night's, each nil where it does not show; both, where the layer lies out of the
    /// picture.
    struct Shown: Equatable {
        let day: Picture?
        let night: Picture?
    }

    /// The four layers' pictures, back to front.
    struct Pictures: Equatable {
        let bay: Shown
        let dunes: Shown
        let path: Shown
        let bank: Shown
    }

    /// A decoded picture. Images are immutable once made, so one may be read from any thread.
    private struct Decoded: @unchecked Sendable {
        let image: CGImage
    }

    let table: SceneCoastTable
    private let store: SceneCoastStore<Decoded>
    /// No picture stays decoded but those asked for last.
    private let keepsOneLight: Bool

    /// The coast whose table is `url` (the pictures beside it); nil, with one console line saying why, when the table cannot be read
    /// or names a file that is not there. `keepsOneLight`: no picture stays decoded but those asked for last, for a process with little
    /// memory (the widget's).
    public static func load(table url: URL, keepsOneLight: Bool = false) -> SceneCoast? {
        do {
            let table: SceneCoastTable = try SceneCoastTable.read(Data(contentsOf: url))
            let folder: URL = url.deletingLastPathComponent()
            for file in table.files where !FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path) {
                print("[coast] \(file) is missing; the hill is painted as before")
                return nil
            }
            return SceneCoast(table: table, folder: folder, keepsOneLight: keepsOneLight)
        } catch {
            print("[coast] \(url.lastPathComponent) cannot be read (\(error)); the hill is painted as before")
            return nil
        }
    }

    private init(table: SceneCoastTable, folder: URL, keepsOneLight: Bool) {
        self.table = table
        self.keepsOneLight = keepsOneLight
        store = SceneCoastStore(bytes: { $0.image.width * $0.image.height * 4 }) { Self.decode(folder.appendingPathComponent($0)) }
    }

    /// The pictures in `light` of the layers that `place` puts in sight, decoded now where they are not kept; nil when one cannot be.
    /// `isHome`: the picture stays on screen, so in the last minutes before the day gives way to the night, or the night to the day, the
    /// other's pictures are decoded off the main thread and are there when they begin to show. `hasRoad`: false where the path and the grass are
    /// not this coast's (`SceneDrawnGround`); they are not decoded then.
    func pictures(in light: SceneCoastLight, of place: SceneCoastLayout, isHome: Bool = false, hasRoad: Bool = true) -> Pictures? {
        let layers: [(isSeen: Bool, strip: SceneCoastTable.Strip, names: SceneCoastLight.Names)] = [
            (place.bay.isInSight, table.bay, light.bay), (place.dunes.isInSight, table.dunes, light.strips),
            (place.path.isInSight && hasRoad, table.path, light.strips), (place.bank.isInSight && hasRoad, table.bank, light.strips),
        ]
        let days: [SceneCoastTable.Picture?] = layers.map { layer in
            layer.isSeen && light.showsDay ? layer.strip.lights[layer.names.day] : nil
        }
        let nights: [SceneCoastTable.Picture?] = layers.map { layer in
            layer.isSeen && light.showsNight ? layer.strip.lights[layer.names.night] : nil
        }
        let files = Set((days + nights).compactMap { $0?.file })
        guard let images = store.pictures(files, room: room(in: light)) else { return nil }
        if isHome, light.changesSoon { store.decodeAhead(table.files(in: light, both: true), room: room(in: light)) }
        let shown: [Shown] = zip(days, nights).map { day, night in
            Shown(day: Self.picture(day, in: images), night: Self.picture(night, in: images))
        }
        return Pictures(bay: shown[0], dunes: shown[1], path: shown[2], bank: shown[3])
    }

    /// Decodes what Home's picture of `parameters` will show in `daylight`, off the main thread: what is ready when it is first drawn, it
    /// need not wait for. The rest is decoded where it is asked for, as ever.
    public func decodeAhead(for parameters: SceneParameters, in daylight: SceneDaylight) {
        let light = SceneCoastLight(parameters, daylight: daylight)
        store.decodeAhead(table.files(in: light, both: light.changesSoon), room: room(in: light))
    }

    /// Lets go of every decoded picture but those asked for last: the app is in the background, or the system wants memory back.
    public func keepOnlyLast() {
        store.keepOnlyLast()
    }

    private func room(in light: SceneCoastLight) -> Int {
        keepsOneLight ? 0 : light.room
    }

    /// The Recovery page's one road and the colour at its top, for a light page or a dark one (`SceneCoastRoad`); nil when the table has
    /// none (the widget's) or it cannot be decoded.
    func road(isDark: Bool) -> (picture: CGImage, air: UInt32)? {
        guard let scale = table.scale else { return nil }
        let light: SceneCoastTable.Scale.Light = isDark ? scale.night : scale.day
        let file: String = light.picture.file
        guard let image = store.pictures([file], room: keepsOneLight ? 0 : SceneCoastLight.bothLights)?[file]?.image else { return nil }
        return (image, light.air)
    }

    private static func picture(_ given: SceneCoastTable.Picture?, in images: [String: Decoded]) -> Picture? {
        guard let given, let decoded = images[given.file] else { return nil }
        return Picture(file: given.file, image: decoded.image, deep: given.deep)
    }

    private static func decode(_ url: URL) -> Decoded? {
        let options: CFDictionary = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, options)
        else {
            print("[coast] \(url.lastPathComponent) cannot be decoded")
            return nil
        }
        return Decoded(image: image)
    }
}

/// The environment's coast, nil by default: the painted hill.
struct SceneCoastKey: EnvironmentKey {
    static let defaultValue: SceneCoast? = nil
}

/// Where across the picture the coast's lighthouse stands before the road has moved, nil by default: Home's place.
struct SceneCoastTowerKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

extension EnvironmentValues {
    /// The coast to draw behind and before the drawn figure (`SceneCoast`; the scene Home and the pages' headers set it, together with
    /// `sceneFigureFrames`: only that figure walks along it). A picture of the backdrop alone (`SceneLayers.backdrop`) draws it at rest,
    /// and so does the moving widget's light picture (`SceneDrawnLightView`). Nil, the painted sky and hill.
    public var sceneCoast: SceneCoast? {
        get { self[SceneCoastKey.self] }
        set { self[SceneCoastKey.self] = newValue }
    }

    /// Where across the picture the coast's lighthouse stands before the road has moved, a share of the width; nil, Home's place: 0.84,
    /// or further on where he stands near it (`SceneCoastLayout.towerAhead`).
    public var sceneCoastTower: Double? {
        get { self[SceneCoastTowerKey.self] }
        set { self[SceneCoastTowerKey.self] = newValue }
    }
}
