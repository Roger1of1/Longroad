import SwiftUI

// The notebook's haptics (docs/specs/notebook-motion.md, "Stamps press"), through SwiftUI's own feedback API and nothing
// custom: a light tap on the primary action of a screen, a selection tick when a tier or a feeling figure is chosen, a success
// when a check-in or a focus session is saved, and none elsewhere. Each is tied to the state that changes when the thing
// happens, at the place it happens, so a press that is dragged away, or a save that fails, is not felt.

extension View {
    /// The light tap of a screen's primary action (Start focus, Continue, Unlock): felt each time `taps` changes. The action
    /// counts its own taps, so the tap is felt when the button acts.
    func primaryActionFeedback(taps: Int) -> some View {
        sensoryFeedback(.impact(weight: .light), trigger: taps)
    }

    /// The tick of a choice among a few (a feeling figure, an energy box, the night's source): felt when `choice` changes to
    /// something chosen, not when a choice is taken back.
    func choiceFeedback<Choice: Equatable>(_ choice: Choice?) -> some View {
        sensoryFeedback(.selection, trigger: choice) { _, new in
            new != nil
        }
    }

    /// The success of something saved (a check-in recorded, a focus session ended and kept): felt when `saved` changes to a
    /// new saved thing.
    func savedFeedback<Saved: Equatable>(_ saved: Saved?) -> some View {
        sensoryFeedback(.success, trigger: saved) { _, new in
            new != nil
        }
    }
}
