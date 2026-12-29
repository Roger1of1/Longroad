import Foundation
import VitalsCore

/// He looks at you in the very moment a finger touches him (26 December 2026; docs/handoffs/living-widget.md, "The touch"): what the other
/// drawn state of the toggle over him shows during a minute. WidgetKit keeps both states drawn, their timers counting, so this one is there
/// with the finger, long before the timeline that answers it.
///
/// **Wherever he stays in a posture that has a look** (`DrawnFigureClips.look`: he walks, stands, sits) he does here what he does in the
/// minute, by the same clock, with his head turned to us. In the middle of a clip, asleep, running or out of breath there is nothing here but
/// the strokes over him. A pause shorter than `least` has no look either: his head would turn to us and away again in the blink of an eye.
///
/// **A piece of the backdrop covers him** (`covers`), and he is drawn on it: his own lanes stand outside of the toggle, where the picture
/// everybody sees all day takes no new risk.
///
/// **Somebody is always there.** The cover comes a tenth after the look's lanes and goes a tenth before them, so with any timer up to 100 ms
/// late, each on its own, there is no moment without him. In those two tenths both stand there, and they are one body in one step: only the
/// heads differ, and the one that looks at us is on top.
///
/// Where the minute itself shows him looking at us, because his answer to the touch before has not begun, there is nothing to cover and
/// nothing to draw (`Stay.isShown`).
public struct DrawnFigureLooks: Sendable, Equatable {
    /// A stay in which he looks at us.
    public struct Stay: Sendable, Equatable {
        /// The tenth of the minute it begins at, 0 ..< 600.
        public let begins: Int
        public let frames: Int
        /// The posture he looks at us in.
        public let posture: DrawnFigurePosture
        /// The minute itself has him look at us there.
        public let isShown: Bool

        /// Whether the tenth `tenth` is one of its own.
        func holds(_ tenth: Int) -> Bool { DrawnFigureMinute.inMinute(tenth - begins) < frames }
    }

    /// The shortest stay he looks at us out of.
    static let least = 10
    /// The most texts of this state alone, beside the other one's (`DrawnFigureMinute.textsAtMost`).
    public static let textsAtMost = 130

    public let age: FigureAgeLevel
    /// The stays he looks at us out of, in their order; without the ones in which the minute shows it itself.
    public let stays: [Stay]
    /// The shutters under which the piece of the backdrop covers him, one piece each; none for a piece that lies there all minute long.
    public let covers: [[DrawnFigureMinute.Layer.Mask]]
    /// Him looking at us, the lanes of the minute over the pieces.
    public let layers: [DrawnFigureMinute.Layer]
    /// The box that holds every tile a piece covers and every tile drawn on it, ground point on ground point.
    public let box: DrawnFigureClips.Box
    /// How high he comes over the ground looking at us, as `DrawnFigureMinute.tops`.
    public let tops: DrawnFigureClip.Tops

    private let clips: [DrawnFigurePack: DrawnFigureClip]

    /// nil: he does not look at us once in `minute`.
    public init?(_ minute: DrawnFigureMinute, clips table: DrawnFigureClips) {
        let stays: [Stay] = Self.stays(of: minute, clips: table).filter { !$0.isShown }
        var used: [DrawnFigurePack: DrawnFigureClip] = [:]
        for posture in Set(stays.map(\.posture)) { used[DrawnFigurePack(minute.age, posture.action)] = table.held(minute.age, posture) }
        let covered: [DrawnFigureClip] = Set(stays.map(\.posture)).compactMap { look in
            table.looks.first { $0.value == look }.flatMap { table.held(minute.age, $0.key) }
        }
        let looking: [DrawnFigureClip] = used.map(\.value)
        guard !stays.isEmpty, let box = DrawnFigureClips.box(of: covered + looking) else { return nil }
        self.age = minute.age
        self.stays = stays
        self.box = box
        self.clips = used
        self.tops = .highest(looking.map(\.tops))
        self.layers = DrawnFigureMinute.layers(
            of: stays.map { DrawnFigureMinute.Stretch(begins: $0.begins, frames: $0.frames, posture: $0.posture) }, isRound: false, clips: used,
            age: minute.age, table: table
        )
        let windows: [(posture: DrawnFigurePosture, begins: Int, frames: Int)] = stays.map { stay in
            stay.frames == DrawnFigureMinute.frames ? (.stand, stay.begins, stay.frames) : (.stand, stay.begins + 1, stay.frames - 1)
        }
        self.covers = DrawnFigureMinute.standing(windows, table: table).map(\.masks)
    }

    /// The clip a layer's tile is of.
    public func clip(_ layer: DrawnFigureMinute.Layer) -> DrawnFigureClip? { clips[layer.pack] }

    public var texts: Int { layers.reduce(0) { $0 + $1.texts } + covers.reduce(0) { $0 + $1.count } }

    /// Four bytes a pixel, the pieces of the backdrop with their shutters among them.
    public var bytes: Int {
        let pieces: Int = covers.reduce(0) { $0 + 1 + $1.count } * box.widthPx * box.heightPx * 4
        return pieces + layers.reduce(0) { sum, layer in sum + layer.texts * (clips[layer.pack]?.layerBytes ?? 0) }
    }

    /// One font of every clip in it: what the widget asks CoreText about before it draws them.
    public var sampledFonts: [String] { clips.keys.sorted().compactMap { clips[$0]?.fonts.first } }

    // MARK: - Where he looks at us

    /// The stays of `minute` in which this state shows him looking at us, blinks and the minute's own beginning in the middle of them or not.
    static func stays(of minute: DrawnFigureMinute, clips: DrawnFigureClips) -> [Stay] {
        var found: [Stay] = []
        for stretch in minute.stretches {
            if let act = stretch.act {
                // In a blink he stays as he is.
                guard let clip = clips.clip(minute.age, act), clip.isOver, clip.from == clip.to else { continue }
            }
            let isShown: Bool = clips.isLook(stretch.posture)
            guard let look = isShown ? stretch.posture : clips.look(minute.age, stretch.posture) else { continue }
            let stay = Stay(begins: stretch.begins, frames: stretch.frames, posture: look, isShown: isShown)
            if let last = found.last, let both = last.and(stay) {
                found[found.count - 1] = both
            } else {
                found.append(stay)
            }
        }
        // The stay the minute ends in goes on where the minute begins again.
        if minute.isRound, found.count > 1, let both = found[found.count - 1].and(found[0]) {
            found[0] = both
            found.removeLast()
        }
        return found.filter { $0.isShown || $0.frames >= least }
    }

    /// What this state shows during `minute`, in no order: what he does there, with him looking at us in every one of the stays.
    static func stretches(of minute: DrawnFigureMinute, clips: DrawnFigureClips) -> [DrawnFigureMinute.Stretch] {
        let stays: [Stay] = stays(of: minute, clips: clips)
        return stays.map { DrawnFigureMinute.Stretch(begins: $0.begins, frames: $0.frames, posture: $0.posture) }
            + minute.stretches.filter { stretch in !stays.contains { $0.holds(stretch.begins) } }
    }

    /// What this state shows during the tenth `tenth` of `minute`: him looking at us, or what the minute has him do.
    static func due(at tenth: Int, in minute: DrawnFigureMinute, clips: DrawnFigureClips) -> (pack: DrawnFigurePack, picture: Int) {
        guard let stay = stays(of: minute, clips: clips).first(where: { $0.holds(tenth) }) else { return minute.due(at: tenth) }
        let pack = DrawnFigurePack(minute.age, stay.posture.action)
        let round: Int = clips.clips[pack]?.frames ?? 0
        return (pack, round > 0 ? DrawnFigureMinute.inMinute(tenth) % round : 0)
    }
}

private extension DrawnFigureLooks.Stay {
    /// This stay and `next` as one, where `next` goes on with it.
    func and(_ next: Self) -> Self? {
        guard posture == next.posture, isShown == next.isShown, DrawnFigureMinute.inMinute(begins + frames - next.begins) == 0 else { return nil }
        return Self(begins: begins, frames: frames + next.frames, posture: posture, isShown: isShown)
    }
}
