import Foundation

/// What the figure plays in each of the scene's postures, as data: the postures manifest (`Resources/postures.json`, format
/// `longroad-postures`, copied from the parts lab's `clips/postures.json` by `tools/figure-rig/sync_clips.py`; the figure-animation
/// handoff, "Dropping in new animation"). A posture plays the procedural walk (`walk`), the procedural run (`run`, running only,
/// since 9 November 2026), the illustrator's drawn pose (`drawn`), or clips on the action player (`clips`: a clip that brings the
/// figure into the posture, the loop it holds there, the clip that takes it out, and the still that widgets and Reduce Motion
/// draw). Adding a posture's animation is new clip files and one entry here, no code.
///
/// The postures are the scene's (SceneEngine's `Posture` raw values: `walking`, `standing`, `running`, `reading`, `resting`);
/// SceneRendering's `RigPoseSource` asks `plan(_:)`. A posture the manifest does not name, or whose clips the library lacks,
/// plays the drawn pose (and `walking` the walk): what every posture but walking played before the manifest.
///
/// Figures (age versions): the manifest keys its postures by figure, and `figure` names the one drawn. FigureRig draws one art
/// set, the first PSD (`art: "first_psd"`); a figure with other art is read and kept but not drawn until FigureRig carries that
/// figure's art tables (the handoff's backlog), so the manifest's own figure falls back to the first PSD's entry.
public struct FigurePostures: Sendable, Equatable {
    /// The value of `format`.
    public static let format = "longroad-postures"
    /// The newest version this reader reads.
    public static let version = 1
    /// The art set FigureRig draws.
    public static let drawableArt = "first_psd"
    /// The scene's postures (SceneEngine's `Posture`).
    public static let postureNames: Set<String> = ["walking", "standing", "running", "reading", "resting"]
    /// The postures that may play the walk: walking, and running where a manifest asks for the walk instead of the run (Release's
    /// did for a day, 9 November 2026, before the run cycle; the bundled manifest runs since 10 November 2026, and the entry stays
    /// a way back by data alone).
    public static let walkingPostures: Set<String> = ["walking", "running"]

    /// The clips a posture plays (`plays: "clips"`).
    public struct Clips: Sendable, Hashable {
        /// Played once when the posture starts (its `exit.next` chain may lead into `hold`), or nil.
        public var enter: String?
        /// The loop held while the posture lasts (a clip with a `loop`), played after `enter`'s chain if that does not reach it.
        public var hold: String
        /// Played when the posture ends, before the next posture takes over, or nil.
        public var exit: String?
        /// The still (widgets, Reduce Motion): this clip at this time (s).
        public var stillClip: String
        public var stillAt: Double

        public init(enter: String? = nil, hold: String, exit: String? = nil, stillClip: String? = nil, stillAt: Double = 0) {
            self.enter = enter
            self.hold = hold
            self.exit = exit
            self.stillClip = stillClip ?? hold
            self.stillAt = stillAt.isFinite ? max(0, stillAt) : 0
        }

        /// Every clip it names.
        public var names: [String] { [enter, hold, exit, stillClip].compactMap { $0 } }
    }

    /// What a posture plays.
    public enum Plan: Sendable, Hashable {
        /// The procedural walk (`FigureRig`), with the stretch at a focus session's end: walking, and running where a manifest
        /// asks for it (`walkingPostures`).
        case walk
        /// The procedural run (`FigureRig` with `WalkGait.run`): running only. A change between walking and running eases one gait
        /// into the other with the feet planted.
        case run
        /// The illustrator's drawn pose (SceneRendering's `RestPoseProvider`).
        case drawn
        /// Clips on the action player.
        case clips(Clips)
    }

    /// One figure's entry.
    public struct Figure: Sendable, Equatable {
        public var title: String?
        /// Its art set: `first_psd`, the parts the app bundles.
        public var art: String
        public var postures: [String: Plan]

        public init(title: String? = nil, art: String = FigurePostures.drawableArt, postures: [String: Plan]) {
            self.title = title
            self.art = art
            self.postures = postures
        }
    }

    /// The figure drawn.
    public var figure: String
    public var figures: [String: Figure]

    public init(figure: String, figures: [String: Figure]) {
        self.figure = figure
        self.figures = figures
    }

    /// What every posture played before the manifest: the walk for walking, the drawn pose for the others.
    public static let builtIn = FigurePostures(figure: "young", figures: [
        "young": Figure(title: nil, postures: ["walking": .walk, "standing": .drawn, "running": .drawn, "reading": .drawn, "resting": .drawn]),
    ])

    /// The bundled manifest (`Resources/postures.json`), its clips checked against the bundled clips (`checked(against:)`); the
    /// built-in one when it is missing or unreadable.
    public static let bundled: FigurePostures = loadBundled()

    private static func loadBundled() -> FigurePostures {
        guard let url = Bundle.module.url(forResource: "postures", withExtension: "json"), let data = try? Data(contentsOf: url),
              let read = try? FigurePostures(json: data) else { return builtIn }
        return read.checked(against: .bundled)
    }

    /// The plan for `posture` (a `Posture` raw value) of the figure drawn: its entry when the figure's art can be drawn, else the
    /// first figure whose art can be; walking's default is the walk, every other posture's the drawn pose.
    public func plan(_ posture: String) -> Plan {
        let entry = figures[figure].flatMap { $0.art == Self.drawableArt ? $0 : nil }
            ?? figures.keys.sorted().lazy.compactMap { figures[$0] }.first { $0.art == Self.drawableArt }
        return entry?.postures[posture] ?? (posture == "walking" ? .walk : .drawn)
    }

    /// Whether the reading figure holds its book (SceneRendering draws it at the far hand's grip while the scene's posture is
    /// reading): where reading draws the PSD's pose, whose far hand holds the book up, and where it plays clips that seat it (the
    /// ground seat's `read_ground_idle` brings the book up from the far knee; 9 November 2026). Not where reading plays a
    /// standing hold (Release's did for a day, 9 November 2026: the stand hides the far hand behind the near arm and its picks
    /// would swing a book about), nor where a manifest has it walk or run.
    public func readingHoldsBook(in library: FigureClipLibrary = .bundled) -> Bool {
        switch plan("reading") {
        case .drawn: return true
        case .clips(let clips): return library[clips.hold]?.entryPosture == .seated
        case .walk, .run: return false
        }
    }

    /// The manifest with every `clips` plan whose clips `library` lacks, or whose `hold` has no loop, playing the drawn pose
    /// instead (the walk for walking): a delivery missing a clip falls back to today's still, never to a broken posture.
    public func checked(against library: FigureClipLibrary) -> FigurePostures {
        var out = self
        for (id, entry) in figures {
            var postures = entry.postures
            for (name, plan) in entry.postures {
                guard case .clips(let clips) = plan else { continue }
                let complete = clips.names.allSatisfy { library[$0] != nil } && library[clips.hold]?.loop != nil
                if !complete { postures[name] = name == "walking" ? .walk : .drawn }
            }
            out.figures[id]?.postures = postures
        }
        return out
    }

    /// The problems that keep a manifest from being read.
    public struct FormatError: Error, Sendable, Equatable, CustomStringConvertible {
        public var problems: [String]
        public var description: String { "postures: \(problems.joined(separator: "; "))" }
    }

    /// Reads a manifest, checking every entry (as `tools/figure-rig/sync_clips.py --check` does): the format and version, a
    /// default figure that exists, posture names the scene has, `plays` one of walk, drawn, clips, and a clips plan's names
    /// (lower_snake_case), its `hold`, and a still time ≥ 0; `run` for running only. Unknown keys are refused, as the lab's readers
    /// refuse them.
    public init(json data: Data) throws {
        let tree: FigureClip.Value
        do {
            tree = try JSONDecoder().decode(FigureClip.Value.self, from: data)
        } catch {
            throw FormatError(problems: ["\(error)"])
        }
        var problems: [String] = []
        func known(_ o: [String: FigureClip.Value], _ keys: [String], _ at: String) {
            for k in o.keys.sorted() where !keys.contains(k) { problems.append("\(at): unknown key \"\(k)\"") }
        }
        func isName(_ s: String) -> Bool {
            guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
            return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
        }
        guard let o = tree.object else { throw FormatError(problems: ["not an object"]) }
        known(o, ["$schema", "format", "version", "note", "figure", "figures"], "manifest")
        if o["format"]?.string != Self.format { problems.append("format must be \"\(Self.format)\"") }
        if o["version"]?.number != Double(Self.version) { problems.append("version must be \(Self.version)") }
        var figures: [String: Figure] = [:]
        for (id, value) in o["figures"]?.object ?? [:] {
            let at = "figures.\(id)"
            if !isName(id) { problems.append("\(at): a figure's name is lower_snake_case") }
            guard let f = value.object else {
                problems.append("\(at): an object { title?, art, postures }")
                continue
            }
            known(f, ["title", "note", "art", "postures"], at)
            guard let art = f["art"]?.string, isName(art) else {
                problems.append("\(at).art: the art set's name (\(Self.drawableArt) for the first PSD)")
                continue
            }
            var postures: [String: Plan] = [:]
            for (name, plan) in f["postures"]?.object ?? [:] {
                let where_ = "\(at).postures.\(name)"
                guard Self.postureNames.contains(name) else {
                    problems.append("\(where_): not a posture of the scene (\(Self.postureNames.sorted().joined(separator: ", ")))")
                    continue
                }
                guard let p = plan.object else {
                    problems.append("\(where_): an object { plays, … }")
                    continue
                }
                switch p["plays"]?.string {
                case "walk":
                    known(p, ["plays", "note"], where_)
                    if !Self.walkingPostures.contains(name) { problems.append("\(where_): only walking and running play the walk") }
                    postures[name] = .walk
                case "run":
                    known(p, ["plays", "note"], where_)
                    if name != "running" { problems.append("\(where_): only running plays the run") }
                    postures[name] = .run
                case "drawn":
                    known(p, ["plays", "note"], where_)
                    postures[name] = .drawn
                case "clips":
                    known(p, ["plays", "note", "enter", "hold", "exit", "still"], where_)
                    let names = ["enter", "hold", "exit"].map { p[$0]?.string }
                    for (key, value) in zip(["enter", "hold", "exit"], names) where p[key] != nil && !(value.map(isName) ?? false) {
                        problems.append("\(where_).\(key): a clip name")
                    }
                    guard let hold = names[1] else {
                        problems.append("\(where_).hold: the loop held in the posture")
                        continue
                    }
                    var stillClip: String?
                    var stillAt = 0.0
                    if let still = p["still"] {
                        let s = still.object ?? [:]
                        known(s, ["clip", "t"], "\(where_).still")
                        stillClip = s["clip"]?.string
                        stillAt = s["t"]?.number ?? .nan
                        if !(stillClip.map(isName) ?? false) || !(stillAt >= 0 && stillAt.isFinite) {
                            problems.append("\(where_).still: { clip, t >= 0 }")
                        }
                    }
                    postures[name] = .clips(Clips(enter: names[0], hold: hold, exit: names[2], stillClip: stillClip, stillAt: stillAt))
                default:
                    problems.append("\(where_).plays: walk, run, drawn or clips")
                }
            }
            figures[id] = Figure(title: f["title"]?.string, art: art, postures: postures)
        }
        let figure = o["figure"]?.string ?? ""
        if figures[figure] == nil { problems.append("figure: the figure drawn, one of figures") }
        if !problems.isEmpty { throw FormatError(problems: problems) }
        self.init(figure: figure, figures: figures)
    }
}
