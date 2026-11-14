import Foundation

extension SceneRenderingConstants {

    /// The picture's light through the day (UI decision D-UI-17, Roger, 9 November 2026: in both appearances the picture follows
    /// the real local time, "按真实时间"; only the page and the cards around it follow the appearance). Ruled values, the spec
    /// gives none (it only asked for a night sky "redrawn, not dimmed", 10.8).
    ///
    /// Fixed civil hours on the local clock, in minutes after local midnight: the app asks for no location (privacy, "Data Not
    /// Collected"), so it knows no sunrise or sunset. The hours are a mid-latitude year's average: the evening glow peaks at
    /// 18:00 and the night is complete by 19:30, the morning glow peaks at 06:15 and the day is complete by 07:30. Each range is a
    /// ramp that eases (smoothstep) from its lower to its upper bound, so the light never changes in a step.
    /// `tools/watercolor-art/render_sky_times.py` copies these values; change both together.
    public enum Daylight {
        /// The night painting gives way to the day's (05:00–06:30) and returns (18:00–19:30).
        public static let nightEnds: ClosedRange<Double> = 300...390
        public static let nightBegins: ClosedRange<Double> = 1_080...1_170
        /// The morning glow rises (05:00–06:15) and fades (06:15–07:30), at most `dawnGlowPeak`: a dawn is paler than a dusk.
        public static let dawnGlowRises: ClosedRange<Double> = 300...375
        public static let dawnGlowFades: ClosedRange<Double> = 375...450
        public static let dawnGlowPeak: Double = 0.8
        /// The evening glow rises (16:30–18:00, the late afternoon warming) and fades (18:00–19:45, after the sun has gone).
        public static let duskGlowRises: ClosedRange<Double> = 990...1_080
        public static let duskGlowFades: ClosedRange<Double> = 1_080...1_185
        /// The sun shows (05:45–06:30) and goes (18:00–18:45); the moon goes (04:45–05:30) and shows (19:00–19:45). They never
        /// share the sky: a quarter of an hour of neither at each end of the night.
        public static let sunRises: ClosedRange<Double> = 345...390
        public static let sunSets: ClosedRange<Double> = 1_080...1_125
        public static let moonSets: ClosedRange<Double> = 285...330
        public static let moonRises: ClosedRange<Double> = 1_140...1_185
        /// The lines (the hill's pencil, the projection, the focus track) turn from the day's dark to the night's chalk while the
        /// night's share passes through this range, so they stay readable against a sky that darkens around them.
        public static let inkShare: ClosedRange<Double> = 0.35...0.75
        /// The night falls from the top of the sky down and lifts from the top up: its painting shows through a ramp this share
        /// of the way from the top of the picture to the horizon, so the horizon keeps the day's warmth longest.
        public static let nightBand: Double = 0.6
        /// Where widgets redraw for the light (`SceneDaylight.moments(after:before:calendar:)`): on the local half hours whose
        /// light differs from the half hour before. About 13 entries a day, all in the same timeline: no extra reload.
        public static let widgetStepMinutes: Int = 30
    }
}
