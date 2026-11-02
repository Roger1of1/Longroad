import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

extension AppleNightQualityShadow {

    /// The tier changes a set of DQ-1 rules would have caused (lr-inspect section 14): each day's sustained tier, the one the
    /// settlement writes (`StatusItem.tier(output:isScored:)`), from production's replay and from a replay of the same rows with
    /// the rules' values (`rows(_:nights:rules:)`). Only the value changes are replayed: the engine has no per-night noise input,
    /// so the rules' variance multipliers are not in it. Deterministic: both replays use the same profile, seed and budget.
    public struct TierComparison: Sendable, Equatable {

        /// A day's tier in production and under the rules; nil is a day without a tier (TRAVEL, not scored, no band yet).
        public struct Change: Sendable, Hashable, Comparable {
            public let production: StatusTier?
            public let shadow: StatusTier?

            public init(production: StatusTier?, shadow: StatusTier?) {
                self.production = production
                self.shadow = shadow
            }

            /// Recover first, a day without a tier before all.
            public static func < (lhs: Change, rhs: Change) -> Bool {
                (lhs.production?.rawValue ?? -1, lhs.shadow?.rawValue ?? -1) < (rhs.production?.rawValue ?? -1, rhs.shadow?.rawValue ?? -1)
            }
        }

        /// Days compared.
        public let days: Int
        /// Rows whose values the rules changed.
        public let changedRows: Int
        /// Days whose tier differs, by production's and the shadow's tier.
        public let changes: [Change: Int]

        /// Days whose tier differs.
        public var changedDays: Int { changes.values.reduce(0, +) }

        /// Compares day by day, over the days all four arrays have.
        public init(rows: [FeatureRow], production: [DailyEngineOutput], shadowRows: [FeatureRow], shadow: [DailyEngineOutput]) {
            let days = min(rows.count, production.count, shadowRows.count, shadow.count)
            var changes: [Change: Int] = [:]
            var changedRows = 0
            for day in 0..<days {
                if rows[day] != shadowRows[day] { changedRows += 1 }
                let before = StatusItem.tier(output: production[day], isScored: rows[day].isScored)
                let after = StatusItem.tier(output: shadow[day], isScored: shadowRows[day].isScored)
                if before != after { changes[Change(production: before, shadow: after), default: 0] += 1 }
            }
            self.days = days
            self.changedRows = changedRows
            self.changes = changes
        }
    }

    /// The comparison for `rules` over `rows` (production's rows) and `production` (their replay). `replay` is the caller's
    /// production replay applied to other rows; it runs only when the rules change a row, otherwise nothing can differ.
    public static func tierComparison(
        rows: [FeatureRow], production: [DailyEngineOutput], nights: [Night], rules: Set<Rule>,
        replay: ([FeatureRow]) -> [DailyEngineOutput]
    ) -> TierComparison {
        let shadowRows = Self.rows(rows, nights: nights, rules: rules)
        guard shadowRows != rows else {
            return TierComparison(rows: rows, production: production, shadowRows: rows, shadow: production)
        }
        return TierComparison(rows: rows, production: production, shadowRows: shadowRows, shadow: replay(shadowRows))
    }
}
