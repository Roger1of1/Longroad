import Foundation

/// A day's number beside the person's usual one, as the page You today prints them: "58, usually 54", "4,210, usually 7,900" (D-UI-25, 25
/// December 2026; the plan's 3.6 and 3.13 g). Both or neither: one number alone answers nothing.
public struct AgainstUsual: Sendable, Equatable {
    public let value: Int
    public let usual: Int

    public init(value: Int, usual: Int) {
        self.value = value
        self.usual = usual
    }

    /// `roundedTo`: what the usual is rounded to, 1 for beats a minute, 100 for a day's steps (the hundred every sentence about the
    /// typical day uses, `WalkSteps`). The day's own number is a count and stays whole. nil unless both are there and make sense.
    public static func make(value: Double?, usual: Double?, roundedTo step: Double) -> AgainstUsual? {
        guard let value, let usual, value.isFinite, usual.isFinite, value >= 0, usual > 0, value < 1_000_000, usual < 1_000_000 else { return nil }
        return AgainstUsual(value: Int(value.rounded()), usual: Int((usual / step).rounded() * step))
    }
}
