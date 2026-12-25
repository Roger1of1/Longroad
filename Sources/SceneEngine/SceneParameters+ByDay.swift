import Foundation

// Who walks by day (25 December 2026; D-UI-25, docs/plans/2026-12-24-clear-first-minute.md, section 3.8.3).

extension SceneParameters {

    /// The energy band the figure is drawn at: the reading's band (LP4 Step C), steady when the reading is unknown (the picture
    /// draws the Steady vector then); without a reading (`.morningTier` snapshots, illustrations) the band whose vector the spirit
    /// is, else the nearest by eye brightness, as `SceneVocabulary` names it. The one rule behind the packs' column
    /// (SceneRendering's `RigPoseSource.energy(_:)`), the drawn stills and clips (WidgetCore's `DrawnFigureDrawing`,
    /// `DrawnFigurePlayState`) and `walkingByDay(focusActive:)`. In SceneRendering until 25 December 2026, unchanged since.
    public var figureEnergyBand: SpiritBand {
        if let reading = spiritReading { return reading.band ?? .steady }
        if let exact = SpiritBand.allCases.first(where: { $0.spirit == spirit }) { return exact }
        var nearest: SpiritBand = .steady
        var gap: Double = .infinity
        for candidate in SpiritBand.allCases {
            let distance: Double = abs(candidate.spirit.eyeBrightness - spirit.eyeBrightness)
            if distance < gap {
                gap = distance
                nearest = candidate
            }
        }
        return nearest
    }

    /// These parameters as Home and the drawn widget draw them by day: he keeps walking, also while the person sits, and stands or
    /// sits only for a reason (Roger, 24 December 2026: the widget walked a little and then stood still, "就走一下然后就不动了").
    /// One rule for both, because they are seen one after the other.
    ///
    /// Standing and reading become walking when nothing holds him:
    /// - no focus session runs (`focusActive`: the session's own posture stays, the reading stretch and the walking one);
    /// - the body is not recovering from a workout (`recovering`);
    /// - the energy he is drawn at is high or steady (`figureEnergyBand`): tired, he stays where he is.
    ///
    /// Resting, walking and running stay as they are. `PostureMapper` already gives resting the other reasons to sit down: after a
    /// workout, a Very low morning (the Recover tier) and from half an hour before the usual bedtime.
    ///
    /// Only the posture changes. Apply it once, before a view reads the parameters, so the clip, the feet on the ground, the shadow
    /// and VoiceOver's sentence all say the same; never to a stored snapshot, whose posture is what the person was seen doing. No
    /// text may take the walk for the person's own.
    public func walkingByDay(focusActive: Bool) -> SceneParameters {
        guard !focusActive, !recovering, posture == .standing || posture == .reading else { return self }
        guard figureEnergyBand == .high || figureEnergyBand == .steady else { return self }
        return replacing(
            weather: weather, posture: .walking, position: position, projectedPosition: projectedPosition, subtitle: subtitle
        )
    }
}
