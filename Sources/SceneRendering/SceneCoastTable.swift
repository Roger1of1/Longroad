import Foundation
import SceneEngine

/// The coast's table (25 December 2026; `coast.json`, tools/coast/bake.py, format `longroad-coast` version 1): the four layers he
/// walks along on the scene Home, in units, and the files that hold them in every light; and the Recovery page's one road (`Scale`).
/// The moving Home Screen widget has a table and small pictures of its own (`coast-widget.json`), without that road.
///
/// One unit is `unit` points where the child stands `child` points tall; everywhere else both scale together
/// (`SceneCoastLayout`).
struct SceneCoastTable: Sendable, Equatable {
    /// One layer's measures, in units, and its pictures by the light they are baked in.
    struct Strip: Sendable, Equatable {
        let length: Double
        let depth: Double
        /// Its top edge from the walking line, down positive; 0 for the bay, whose place is its own (`BayPlace`).
        let edge: Double
        /// How fast it moves, the road being 1.
        let speed: Double
        /// The share of the road's slope it takes.
        let lean: Double
        /// How far its lowest colour runs on under it.
        let deep: Double
        let lights: [String: Picture]
    }

    /// Where the bay stands: how high its top lies over the walking line where the picture does not begin at the screen's top, how far
    /// under its top the sea meets the sky, the lighthouse's place from its left end, and where that stands across Home before he has
    /// walked (a share of the width).
    struct BayPlace: Sendable, Equatable {
        let overGround: Double
        let horizon: Double
        let tower: Double
        let towerAt: Double
    }

    /// One baked picture: its file, its size in pixels and, for a strip that runs on down, its lowest colours from its left end to
    /// its right (`0xRRGGBB`).
    struct Picture: Sendable, Equatable {
        let file: String
        let width: Int
        let height: Int
        let deep: [UInt32]
    }

    /// The Recovery page's picture: one road from a good recovery on the left to a very low one on the right, and where today's
    /// person stands on it, for each tier, in points from its top left corner.
    struct Scale: Sendable, Equatable {
        struct Light: Sendable, Equatable {
            let picture: Picture
            /// The colour at its top.
            let air: UInt32
        }

        let width: Double
        let height: Double
        let stands: [SlopeTier: CGPoint]
        let day: Light
        let night: Light
    }

    enum ReadError: Error, Equatable {
        case notTheTable(String)
    }

    static let format: String = "longroad-coast"
    static let version: Int = 1
    /// The lights every strip is baked in, and those of the bay (`SceneCoastLight`).
    static let stripLights: [String] = ["clear", "cloudy", "rain", "night", "pale", "pale-night"]
    static let bayLights: [String] = ["clear", "cloudy", "rain", "clear-night", "cloudy-night", "rain-night", "pale", "pale-night"]

    let unit: Double
    let child: Double
    /// Back to front: the bay with its own sky, the dunes, the path under his feet, the grass in front of them.
    let bay: Strip
    let dunes: Strip
    let path: Strip
    let bank: Strip
    let bayPlace: BayPlace
    let scale: Scale?

    /// The table in `data`; an error naming what is wrong when it is not this format and version, a layer or one of its lights is
    /// missing, a measure is not a finite number (a length, a depth and a unit above 0), a file's name leads out of the folder, or
    /// a strip that runs on down says no colour.
    static func read(_ data: Data) throws -> SceneCoastTable {
        let raw: Raw
        do {
            raw = try JSONDecoder().decode(Raw.self, from: data)
        } catch {
            throw ReadError.notTheTable("not JSON of the table's shape: \(error)")
        }
        guard raw.format == format, raw.version == version else {
            throw ReadError.notTheTable("\(raw.format) version \(raw.version), not \(format) version \(version)")
        }
        guard raw.unit.isFinite, raw.unit > 0, raw.child.isFinite, raw.child > 0 else {
            throw ReadError.notTheTable("unit \(raw.unit), child \(raw.child)")
        }
        guard let bay = raw.layers["bay"], let over = bay.overGround, let horizon = bay.horizon, let tower = bay.tower,
              let at = bay.towerAt, [over, horizon, tower, at].allSatisfy(\.isFinite)
        else { throw ReadError.notTheTable("the bay's place") }
        let strips: [Strip] = try ["bay", "dunes", "path", "bank"].map { name in
            guard let layer = raw.layers[name] else { throw ReadError.notTheTable("no \(name)") }
            return try strip(name, layer, lights: name == "bay" ? bayLights : stripLights)
        }
        return SceneCoastTable(
            unit: raw.unit, child: raw.child, bay: strips[0], dunes: strips[1], path: strips[2], bank: strips[3],
            bayPlace: BayPlace(overGround: over, horizon: horizon, tower: tower, towerAt: at), scale: try raw.scale.map(scale)
        )
    }

    /// Every file the table names.
    var files: [String] {
        let strips: [String] = [bay, dunes, path, bank].flatMap { $0.lights.values.map(\.file) }
        let scales: [String] = scale.map { [$0.day.picture.file, $0.night.picture.file] } ?? []
        return (strips + scales).sorted()
    }

    private static func strip(_ name: String, _ raw: Raw.Layer, lights names: [String]) throws -> Strip {
        let measures: [Double] = [raw.length, raw.depth, raw.edge ?? 0, raw.speed, raw.lean ?? 0, raw.deep ?? 0]
        guard measures.allSatisfy(\.isFinite), raw.length > 0, raw.depth > 0 else {
            throw ReadError.notTheTable("the \(name)'s measures \(measures)")
        }
        var lights: [String: Picture] = [:]
        for light in names {
            guard let given = raw.lights[light] else { throw ReadError.notTheTable("the \(name) has no \(light)") }
            let picture: Picture = try self.picture(given)
            guard (raw.deep ?? 0) == 0 || !picture.deep.isEmpty else {
                throw ReadError.notTheTable("the \(name) by \(light) runs on in no colour")
            }
            lights[light] = picture
        }
        return Strip(
            length: raw.length, depth: raw.depth, edge: raw.edge ?? 0, speed: raw.speed, lean: raw.lean ?? 0, deep: raw.deep ?? 0,
            lights: lights
        )
    }

    private static func scale(_ raw: Raw.Scale) throws -> Scale {
        guard raw.size.count == 2, raw.size.allSatisfy({ $0.isFinite && $0 > 0 }), let day = raw.lights["day"],
              let night = raw.lights["night"]
        else { throw ReadError.notTheTable("the scale") }
        let names: [(name: String, tier: SlopeTier)] = [
            ("go", .go), ("steady", .steady), ("care", .care), ("recover", .recover),
        ]
        var stands: [SlopeTier: CGPoint] = [:]
        for (name, tier) in names {
            guard let place = raw.stand[name], place.count == 2, place.allSatisfy(\.isFinite) else {
                throw ReadError.notTheTable("where the scale's person stands for \(name)")
            }
            stands[tier] = CGPoint(x: place[0], y: place[1])
        }
        let light: (Raw.Light) throws -> Scale.Light = { given in
            guard let air = given.air.flatMap(hex) else { throw ReadError.notTheTable("the scale's air") }
            return Scale.Light(picture: try picture(given), air: air)
        }
        return Scale(width: raw.size[0], height: raw.size[1], stands: stands, day: try light(day), night: try light(night))
    }

    private static func picture(_ raw: Raw.Light) throws -> Picture {
        guard raw.size.count == 2, raw.size.allSatisfy({ $0 > 0 }), !raw.file.isEmpty, !raw.file.contains("/") else {
            throw ReadError.notTheTable("file \(raw.file), size \(raw.size)")
        }
        let deep: [UInt32] = (raw.deep ?? []).compactMap(hex)
        guard deep.count == raw.deep?.count ?? 0 else { throw ReadError.notTheTable("\(raw.file)'s colours \(raw.deep ?? [])") }
        return Picture(file: raw.file, width: raw.size[0], height: raw.size[1], deep: deep)
    }

    /// `#rrggbb` as `0xRRGGBB`.
    private static func hex(_ text: String) -> UInt32? {
        guard text.count == 7, text.hasPrefix("#") else { return nil }
        return UInt32(text.dropFirst(), radix: 16)
    }

    private struct Raw: Decodable {
        struct Light: Decodable {
            let file: String
            let size: [Int]
            let deep: [String]?
            let air: String?
        }

        struct Layer: Decodable {
            let length: Double
            let depth: Double
            let edge: Double?
            let speed: Double
            let lean: Double?
            let deep: Double?
            let overGround: Double?
            let horizon: Double?
            let tower: Double?
            let towerAt: Double?
            let lights: [String: Light]
        }

        struct Scale: Decodable {
            let size: [Double]
            let stand: [String: [Double]]
            let lights: [String: Light]
        }

        let format: String
        let version: Int
        let unit: Double
        let child: Double
        let layers: [String: Layer]
        let scale: Scale?
    }
}
