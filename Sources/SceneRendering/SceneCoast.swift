import CoreGraphics
import Dispatch
import Foundation
import ImageIO
import SwiftUI
import Synchronization

/// The coast the drawn figure walks along on the scene Home and in the pages' headers (D-UI-27, 25 December 2026): the baked
/// pictures and their table (`SceneCoastTable`, tools/coast/bake.py), read from one folder.
///
/// Set as the environment's `sceneCoast` beside `sceneFigureFrames`, it takes the place of the painted sky's wash and hill
/// (`WatercolorCoast`), and the road moves back under him by what his shoe covers (`SceneFigurePlayer`). The moving Home Screen widget
/// sets its own small set on its light picture, which draws it at rest behind his clip (`SceneDrawnLightCoast`). Nil, the default,
/// draws the picture exactly as before: Release, the classic Home, the onboarding example, the other widgets.
public final class SceneCoast: @unchecked Sendable {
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

    /// The most bytes of decoded pictures kept (4 bytes a pixel): those of two lights, 19 MB each. While the night falls or lifts
    /// both the day's and the night's show; those not asked for the longest go when another light needs the room.
    static let budget: Int = 40 << 20

    let table: SceneCoastTable
    private let folder: URL
    /// The most bytes this one keeps beside the pictures asked for last.
    private let budget: Int

    /// A decoded picture. Images are immutable once made, so one may be read from any thread.
    private struct Decoded: @unchecked Sendable {
        let image: CGImage

        var bytes: Int { image.width * image.height * 4 }
    }

    private struct State {
        var images: [String: Decoded] = [:]
        /// The kept files, the one asked for longest ago first.
        var recency: [String] = []
    }

    private let state = Mutex(State())
    private let decoding = DispatchQueue(label: "scene-coast.decode", qos: .userInitiated)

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
            return SceneCoast(table: table, folder: folder, budget: keepsOneLight ? 0 : budget)
        } catch {
            print("[coast] \(url.lastPathComponent) cannot be read (\(error)); the hill is painted as before")
            return nil
        }
    }

    private init(table: SceneCoastTable, folder: URL, budget: Int) {
        self.table = table
        self.folder = folder
        self.budget = budget
    }

    /// The pictures in `light` of the layers that `place` puts in sight, decoded now where they are not kept; nil when one cannot be.
    /// `changes`: the light is about to change between day and night, so the pictures it does not show yet are decoded too, off the main
    /// thread.
    func pictures(in light: SceneCoastLight, of place: SceneCoastLayout, changes: Bool) -> Pictures? {
        let layers: [(row: SceneCoastLayout.Row, strip: SceneCoastTable.Strip, names: SceneCoastLight.Names)] = [
            (place.bay, table.bay, light.bay), (place.dunes, table.dunes, light.strips), (place.path, table.path, light.strips),
            (place.bank, table.bank, light.strips),
        ]
        let days: [SceneCoastTable.Picture?] = layers.map { layer in
            layer.row.isInSight && light.showsDay ? layer.strip.lights[layer.names.day] : nil
        }
        let nights: [SceneCoastTable.Picture?] = layers.map { layer in
            layer.row.isInSight && light.showsNight ? layer.strip.lights[layer.names.night] : nil
        }
        guard let images = images((days + nights).compactMap { $0?.file }) else { return nil }
        if changes {
            let both: [String] = layers.filter(\.row.isInSight).flatMap { layer in
                [layer.names.day, layer.names.night].compactMap { layer.strip.lights[$0]?.file }
            }
            decoding.async { [self] in _ = self.images(both) }
        }
        let shown: [Shown] = zip(days, nights).map { day, night in
            Shown(day: Self.picture(day, in: images), night: Self.picture(night, in: images))
        }
        return Pictures(bay: shown[0], dunes: shown[1], path: shown[2], bank: shown[3])
    }

    /// The Recovery page's one road and the colour at its top, for a light page or a dark one (`SceneCoastRoad`); nil when the table has
    /// none (the widget's) or it cannot be decoded.
    func road(isDark: Bool) -> (picture: CGImage, air: UInt32)? {
        guard let scale = table.scale else { return nil }
        let light: SceneCoastTable.Scale.Light = isDark ? scale.night : scale.day
        guard let image = images([light.picture.file])?[light.picture.file]?.image else { return nil }
        return (image, light.air)
    }

    private static func picture(_ given: SceneCoastTable.Picture?, in images: [String: Decoded]) -> Picture? {
        guard let given, let decoded = images[given.file] else { return nil }
        return Picture(file: given.file, image: decoded.image, deep: given.deep)
    }

    /// The decoded pictures of `files`, those not kept decoded now, side by side; nil when one cannot be.
    private func images(_ files: [String]) -> [String: Decoded]? {
        let missing: [String] = state.withLock { state in files.filter { state.images[$0] == nil } }
        if !missing.isEmpty {
            DispatchQueue.concurrentPerform(iterations: missing.count) { index in
                let file: String = missing[index]
                guard let decoded = Self.decode(folder.appendingPathComponent(file)) else { return }
                state.withLock { $0.images[file] = decoded }
            }
        }
        return state.withLock { state -> [String: Decoded]? in
            var found: [String: Decoded] = [:]
            for file in files { found[file] = state.images[file] }
            state.recency.removeAll { found[$0] != nil }
            state.recency.append(contentsOf: files.filter { found[$0] != nil })
            var bytes: Int = state.images.values.reduce(0) { $0 + $1.bytes }
            while bytes > budget, let oldest = state.recency.first, found[oldest] == nil {
                state.recency.removeFirst()
                if let dropped = state.images.removeValue(forKey: oldest) { bytes -= dropped.bytes }
            }
            return found.count == Set(files).count ? found : nil
        }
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
