import AppCore
import AppPresentation
import SwiftUI

/// The shape a focus session's stretch fills as its time passes: the page while the person is focused, the road on the walk, the trail
/// in a workout (`SessionTimers`; A2: no digits). It is the one part of a session's words that moves on every second (UI review U5, 8
/// November 2026); what stands around it changes with the stretch, on Home's text schedule (`HomeTextSchedule`).
///
/// For VoiceOver it is one element: the stretch's name, and how far it is in one of three words, which are printed nowhere (Roger, 28
/// November 2026, the UI text audit's L13; D-UI-9's words, "the same words spoken").
struct SessionProgressShape: View {
    let progress: SessionProgress
    /// Home's own moment; the shape never stands earlier than it.
    let now: Date
    /// False: the shape stands at `now`, as in previews.
    var ticks: Bool = true
    /// The trail's pencilled note, "No finish line"; not where the words beside it say as much.
    var showsNote: Bool = true

    var body: some View {
        if ticks {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                shape(at: max(AppClock.shown(context.date), now))
            }
        } else {
            shape(at: now)
        }
    }

    private func shape(at date: Date) -> some View {
        let fraction: Double = FocusPanelState.fraction(of: progress.interval, at: date)
        let bucket: ProgressBucket = ProgressBucket.bucket(fraction: fraction)
        return timer(fraction: fraction)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(labelKey))
            .accessibilityValue(Text(QualitativeProgressValue.key(for: bucket)))
            .accessibilityIdentifier(AccessibilityID.Focus.progress)
    }

    @ViewBuilder
    private func timer(fraction: Double) -> some View {
        switch progress.stage {
        case .reading: PageTimer(fraction: fraction)
        case .walking: RoadTimer(fraction: fraction)
        case .exercising: TrailTimer(fraction: fraction, showsNote: showsNote)
        }
    }

    /// What the shape is called to VoiceOver, by the stretch (the Live Activity's own words, `WidgetCopy.readingProgress`).
    private var labelKey: LocalizedStringKey {
        switch progress.stage {
        case .reading: "focus.progress.reading.a11y"
        case .walking: "focus.progress.walk.a11y"
        case .exercising: "focus.progress.exercise.a11y"
        }
    }
}
