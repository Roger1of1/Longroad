import Foundation
import VitalsCore

/// How `drawn-film.json` is read (docs/plans/2027-01-01-widget-film.md, section 5).
extension DrawnFilm: Decodable {
    private enum CodingKeys: String, CodingKey { case format, version, fps, pxPerUnit, scale, shutter, once, ages, day, touch }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let format: String = try table.decode(String.self, forKey: .format)
        let version: Int = try table.decode(Int.self, forKey: .version)
        let fps: Int = try table.decode(Int.self, forKey: .fps)
        guard format == Self.format, version == Self.version, fps == Self.framesPerSecond else {
            throw DecodingError.dataCorruptedError(
                forKey: .version, in: table, debugDescription: "\(format) \(version) at \(fps) pictures a second"
            )
        }
        var ages: [FigureAgeLevel: Age] = [:]
        for (name, age) in try table.decode([String: Age].self, forKey: .ages) {
            guard let level = FigureAgeLevel(rawValue: name) else {
                throw DecodingError.dataCorruptedError(forKey: .ages, in: table, debugDescription: "nobody is \(name)")
            }
            ages[level] = age
        }
        self.init(
            pxPerUnit: try table.decode(Double.self, forKey: .pxPerUnit), scale: try table.decode(Int.self, forKey: .scale),
            shutter: try table.decode(Face.self, forKey: .shutter), once: try table.decodeIfPresent(Once.self, forKey: .once), ages: ages,
            day: try table.decodeIfPresent(DrawnFigureDay.self, forKey: .day) ?? DrawnFigureDay(),
            touch: try table.decodeIfPresent(DrawnFigureTouchRule.self, forKey: .touch) ?? DrawnFigureTouchRule()
        )
        let problems: [String] = self.problems
        guard problems.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .ages, in: table, debugDescription: problems.joined(separator: " "))
        }
    }
}

extension DrawnFilm.Age: Decodable {
    private enum CodingKeys: String, CodingKey { case tall, channels, answers, moments, ground, passage }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            tall: try table.decode(Double.self, forKey: .tall),
            channels: try table.decode([String: DrawnFilm.Channel].self, forKey: .channels),
            answers: try table.decodeIfPresent([DrawnFilm.Answer].self, forKey: .answers) ?? [],
            moments: try table.decodeIfPresent([DrawnFilm.Moment].self, forKey: .moments) ?? [],
            ground: try table.decodeIfPresent(DrawnFilm.Ground.self, forKey: .ground),
            passage: try table.decodeIfPresent(DrawnFilm.Passage.self, forKey: .passage)
        )
    }
}

extension DrawnFilm.Channel: Decodable {
    private enum CodingKeys: String, CodingKey {
        case font, file, stills, hour, hours, minutes, widthPx, heightPx, originPx, tops, moves, parts
    }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        var stills: [DrawnFilm.Posture: String] = [:]
        for (name, character) in try table.decodeIfPresent([String: String].self, forKey: .stills) ?? [:] {
            guard let posture = DrawnFilm.Posture(rawValue: name) else {
                throw DecodingError.dataCorruptedError(forKey: .stills, in: table, debugDescription: "no posture is called \(name)")
            }
            stills[posture] = character
        }
        let font: String = try table.decode(String.self, forKey: .font)
        let file: String = try table.decode(String.self, forKey: .file)
        self.init(
            face: DrawnFilm.Face(font: font, file: file), stills: stills,
            hour: try table.decode(Int.self, forKey: .hour), hours: try table.decode(Int.self, forKey: .hours),
            minutes: try table.decode(Int.self, forKey: .minutes),
            widthPx: try table.decode(Int.self, forKey: .widthPx), heightPx: try table.decode(Int.self, forKey: .heightPx),
            originPx: try table.decode([Int].self, forKey: .originPx),
            tops: try table.decodeIfPresent(DrawnFilm.Tops.self, forKey: .tops) ?? .none,
            moves: try table.decodeIfPresent(Bool.self, forKey: .moves) ?? false,
            parts: try table.decodeIfPresent([DrawnFilm.Part].self, forKey: .parts) ?? []
        )
    }
}

extension DrawnFilm.Part: Decodable {
    private enum CodingKeys: String, CodingKey {
        case at, name, walks, round, first, place, road
        case length = "for"
        case kind = "is"
    }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            at: try table.decode(Int.self, forKey: .at), length: try table.decode(Int.self, forKey: .length),
            kind: try table.decode(Kind.self, forKey: .kind), name: try table.decodeIfPresent(String.self, forKey: .name) ?? "",
            walks: try table.decodeIfPresent(Bool.self, forKey: .walks) ?? false,
            round: try table.decodeIfPresent(Int.self, forKey: .round) ?? 0, first: try table.decodeIfPresent(Int.self, forKey: .first) ?? 0,
            place: try table.decodeIfPresent(Int.self, forKey: .place) ?? 0, road: try table.decodeIfPresent(Int.self, forKey: .road) ?? 0
        )
    }
}

extension DrawnFilm.Ground: Decodable {
    private enum CodingKeys: String, CodingKey { case strip, widthPx, heightPx, originPx, scale, stills, shutters, fonts, below }

    private struct Stills: Decodable {
        let cut: String
        let full: String
    }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let stills: Stills = try table.decode(Stills.self, forKey: .stills)
        self.init(
            strip: try table.decode(Int.self, forKey: .strip),
            widthPx: try table.decode(Int.self, forKey: .widthPx), heightPx: try table.decode(Int.self, forKey: .heightPx),
            originPx: try table.decode([Int].self, forKey: .originPx), scale: try table.decodeIfPresent(Int.self, forKey: .scale) ?? 3,
            cut: stills.cut, full: stills.full, shutters: try table.decode([Shutter].self, forKey: .shutters),
            fonts: try table.decode([String: String].self, forKey: .fonts),
            below: try table.decodeIfPresent([String: [Below]].self, forKey: .below) ?? [:]
        )
    }
}

extension DrawnFilm.Ground.Shutter: Decodable {
    private enum CodingKeys: String, CodingKey { case font, file, widthPx }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let font: String = try table.decode(String.self, forKey: .font)
        let file: String = try table.decode(String.self, forKey: .file)
        self.init(face: DrawnFilm.Face(font: font, file: file), widthPx: try table.decode(Int.self, forKey: .widthPx))
    }
}

extension DrawnFilm.Ground.Below: Decodable {
    /// A row and its colour: [104, "#c8b48c"].
    public init(from decoder: any Decoder) throws {
        var pair = try decoder.unkeyedContainer()
        let row: Int = try pair.decode(Int.self)
        let name: String = try pair.decode(String.self)
        guard name.hasPrefix("#"), name.count == 7, let colour = UInt32(name.dropFirst(), radix: 16) else {
            throw DecodingError.dataCorruptedError(in: pair, debugDescription: "\(name) is no colour")
        }
        self.init(row: row, colour: colour)
    }
}

extension DrawnFilm.Passage: Decodable {
    private enum CodingKeys: String, CodingKey { case walkOut, walkIn, comeUp, behind, arrive }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        var behind: [FigureAgeLevel: Pictures] = [:]
        for (name, one) in try table.decodeIfPresent([String: Pictures].self, forKey: .behind) ?? [:] {
            guard let level = FigureAgeLevel(rawValue: name) else {
                throw DecodingError.dataCorruptedError(forKey: .behind, in: table, debugDescription: "nobody is \(name)")
            }
            behind[level] = one
        }
        self.init(
            walkOut: try table.decodeIfPresent(Pictures.self, forKey: .walkOut), walkIn: try table.decodeIfPresent(Pictures.self, forKey: .walkIn),
            comeUp: try table.decodeIfPresent(Pictures.self, forKey: .comeUp), behind: behind,
            arrive: try table.decodeIfPresent(Arrive.self, forKey: .arrive)
        )
    }
}
