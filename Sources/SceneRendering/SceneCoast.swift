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
/// (`WatercolorCoast`), and the road moves back under him by what his shoe covers (`SceneFigurePlayer`). Nil, the default, draws
/// the picture exactly as before: Release, the classic Home, the onboarding example, the widgets.
public final class SceneCoast: @unchecked Sendable {
    /// One decoded picture and the colours that run on under it; told apart by its file.
    struct Picture: Equatable {
        let file: String
        let image: CGImage
        let deep: [UInt32]

        static func == (one: Picture, other: Picture) -> Bool { one.file == other.file }
    }

    /// One layer's pictures in a light: the day's and the night's, each nil where it does not show.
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
    /// or names a file that is not there.
    public static func load(table url: URL) -> SceneCoast? {
        do {
            let table: SceneCoastTable = try SceneCoastTable.read(Data(contentsOf: url))
            let folder: URL = url.deletingLastPathComponent()
            for file in table.files where !FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path) {
                print("[coast] \(file) is missing; the hill is painted as before")
                return nil
            }
            return SceneCoast(table: table, folder: folder)
        } catch {
            print("[coast] \(url.lastPathComponent) cannot be read (\(error)); the hill is painted as before")
            return nil
        }
    }

    init(table: SceneCoastTable, folder: URL) {
        self.table = table
        self.folder = folder
    }

    /// The four layers' pictures in `light`, decoded now where they are not kept; nil when one cannot be. `changes`: the light is about
    /// to change between day and night, so the pictures it does not show yet are decoded too, off the main thread.
    func pictures(in light: SceneCoastLight, changes: Bool) -> Pictures? {
        let layers: [(strip: SceneCoastTable.Strip, names: SceneCoastLight.Names)] = [
            (table.bay, light.bay), (table.dunes, light.strips), (table.path, light.strips), (table.bank, light.strips),
        ]
        let days: [SceneCoastTable.Picture?] = layers.map { light.showsDay ? $0.strip.lights[$0.names.day] : nil }
        let nights: [SceneCoastTable.Picture?] = layers.map { light.showsNight ? $0.strip.lights[$0.names.night] : nil }
        guard let images = images((days + nights).compactMap { $0?.file }) else { return nil }
        if changes {
            let both: [String] = layers.flatMap { layer in
                [layer.names.day, layer.names.night].compactMap { layer.strip.lights[$0]?.file }
            }
            decoding.async { [self] in _ = self.images(both) }
        }
        let shown: [Shown] = zip(days, nights).map { day, night in
            Shown(day: Self.picture(day, in: images), night: Self.picture(night, in: images))
        }
        return Pictures(bay: shown[0], dunes: shown[1], path: shown[2], bank: shown[3])
    }

    /// The Recovery page's one road, by day or by night; nil when it cannot be decoded.
    func scale(night: Bool) -> CGImage? {
        let file: String = (night ? table.scale.night : table.scale.day).picture.file
        return images([file])?[file]?.image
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
            while bytes > Self.budget, let oldest = state.recency.first, found[oldest] == nil {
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

/// Whether the picture shows the sky's piece, true by default.
struct SceneShowsWeatherPieceKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

extension EnvironmentValues {
    /// The coast to draw under and before the drawn figure (`SceneCoast`; the scene Home and the pages' headers set it, together with
    /// `sceneFigureFrames`, without which it is not drawn); nil, the painted sky and hill.
    public var sceneCoast: SceneCoast? {
        get { self[SceneCoastKey.self] }
        set { self[SceneCoastKey.self] = newValue }
    }

    /// Where across the picture the coast's lighthouse stands before the road has moved, a share of the width (0.84 on Home); nil,
    /// Home's place.
    public var sceneCoastTower: Double? {
        get { self[SceneCoastTowerKey.self] }
        set { self[SceneCoastTowerKey.self] = newValue }
    }

    /// Whether the picture shows the sky's piece (the sun or the moon, the cloud, the rain), over the coast and over the painted hill
    /// alike. A page's header that is not about the energy leaves it out: readers took it for a second message. The light stays the
    /// weather's.
    public var sceneShowsWeatherPiece: Bool {
        get { self[SceneShowsWeatherPieceKey.self] }
        set { self[SceneShowsWeatherPieceKey.self] = newValue }
    }
}
