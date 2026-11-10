import Foundation
import Insights
import ModelEngine
import VitalsCore

/// Section 43 (`DailyAgeEvaluation`; `--daily-age`): the figure's daily age over the synthetic people, a design lane's preview
/// (design note `docs/plans/2026-11-10-figure-daily-age-design.md`). Rule A was adopted on 10 November 2026 and ships as
/// `Insights.DailyFigureAge`, which the lab calls; the variants stay lab only.
extension ReplayReport {

    public static func dailyAgeMarkdown(_ set: DailyAgeEvaluation.SeedSet, command: String) -> String {
        var out = dailyAgeRunInfo(set, command: command)
        let production = set.panels.filter { !$0.isRealism }
        out += dailyAgeSharesTable(set, panels: production)
        out += dailyAgePeopleTable(set, panels: production)
        out += dailyAgeEventsTable(set, panels: production)
        out += dailyAgeVariantsTable(set, panels: production)
        out += dailyAgeColdStartTable(set, panels: production)
        out += dailyAgeScoreTable(set, panels: production)
        out += dailyAgeTierTable(set, panels: production)
        out += dailyAgeReasonTable(set, panels: production)
        if set.panels.contains(where: \.isRealism) {
            out += dailyAgeRealismTable(set)
        }
        if let first = production.first {
            out += dailyAgePerPersonTable(set, panel: first)
        }
        out += dailyAgeNotes()
        return Section.dailyAge.prefixingHeadings(out)
    }

    // MARK: - Grouping

    /// The groups the tables split people into.
    enum DailyAgeGroup: Hashable {
        case all
        case age(ClosedRange<Int>)
        case record(CycleRecordStatus)
        case device(AppleDeviceClass)

        var title: String {
            switch self {
            case .all: "Everyone"
            case .age(let range): "· Aged \(range.lowerBound)–\(range.upperBound)"
            case .record(let status): "· " + ReplayReport.levelShiftGroupTitle(.record(status))
            case .device(let device): "· " + ReplayReport.acuteGapDeviceTitle(device)
            }
        }

        func contains(_ user: DailyAgeEvaluation.UserOutcome) -> Bool {
            switch self {
            case .all: true
            case .age(let range): range.contains(user.ageYears)
            case .record(let status): user.recordStatus == status
            case .device(let device): user.device == device
            }
        }
    }

    static let dailyAgeAgeBands: [ClosedRange<Int>] = [22...34, 35...47, 48...60]

    static func dailyAgeGroups(_ panel: DailyAgeEvaluation.Panel) -> [DailyAgeGroup] {
        var groups: [DailyAgeGroup] = [.all] + dailyAgeAgeBands.map(DailyAgeGroup.age)
            + CycleRecordStatus.allCases.map(DailyAgeGroup.record)
        if panel.isApple { groups += AppleDeviceClass.allCases.map(DailyAgeGroup.device) }
        return groups
    }

    static func dailyAgeStats(
        _ set: DailyAgeEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel, rule: DailyAgeRule, group: DailyAgeGroup = .all
    ) -> (sum: DailyAgeStats, people: [DailyAgeStats]) {
        let people = set.users.filter(group.contains).compactMap { $0.panels[panel]?.rules[rule] }
        return (people.reduce(DailyAgeStats(), +), people)
    }

    static func dailyAgeEvents(
        _ set: DailyAgeEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel, rule: DailyAgeRule
    ) -> [DailyAgeEvent: DailyAgeLevelCounts] {
        var result: [DailyAgeEvent: DailyAgeLevelCounts] = [:]
        for user in set.users {
            for (event, counts) in user.panels[panel]?.events[rule] ?? [:] {
                result[event, default: DailyAgeLevelCounts()] += counts
            }
        }
        return result
    }

    // MARK: - Formatting

    static func dailyAgeShares(_ counts: DailyAgeLevelCounts) -> String {
        DailyAgeLevel.allCases.map { percent(counts.share($0)) }.joined(separator: " / ")
    }

    static func dailyAgeRunSummary(_ runs: [Int]) -> String {
        guard !runs.isEmpty else { return "—" }
        let sorted = runs.map(Double.init).sorted()
        let mean = sorted.reduce(0, +) / Double(sorted.count)
        return fixed(mean, 2) + " · " + fixed(quantile(sorted, 0.5), 0) + " · " + fixed(quantile(sorted, 0.95), 0)
            + " · " + fixed(sorted.last, 0)
    }

    static func dailyAgeSpread(_ values: [Double]) -> String {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return "—" }
        return percent(quantile(sorted, 0.1)) + "–" + percent(quantile(sorted, 0.9))
    }

    static func dailyAgeEventTitle(_ event: DailyAgeEvent) -> String {
        switch event {
        case .all: "Every morning (steady period)"
        case .noOverride: "· without an override"
        case .drinksOneOrTwo: "After 1–2 drinks (life plan)"
        case .drinksThreeOrMore: "After 3 or more drinks"
        case .lateNight: "After an occasional late night (≥ 60 min later, life plan)"
        case .shortNight: "After a short night (≤ own 28-night median − 90 min)"
        case .goodSleepStreak: "Third or later night of a good-sleep streak (≥ own median, on time, no drinks)"
        case .trainingNight: "After a TRAINING night (hard session)"
        case .trip: "On a trip (life plan)"
        case .lutealUntracked: "Women not recording their cycle: luteal (weight ≥ 0.5)"
        case .follicularUntracked: "· the same women: follicular (weight < 0.1)"
        case .lutealTracked: "Women recording their cycle: luteal"
        case .follicularTracked: "· the same women: follicular"
        case .infectionNights: "Infection cluster nights (acute run)"
        case .infectionNightsNull: "· the same nights in the null run"
        case .infectionFirstNight: "· the cluster's first night (acute run)"
        case .afterInfection: "· the two nights after the cluster (acute run)"
        case .vaccineNights: "Vaccine cluster nights (acute run)"
        case .vaccineNightsNull: "· the same nights in the null run"
        }
    }

    static func dailyAgeReasonTitle(_ reason: DailyAgeReason) -> String {
        switch reason {
        case .nightHeart: "Night heart"
        case .sleepLength: "Sleep length"
        case .lateBedtime: "Late bedtime"
        case .movement: "Yesterday's movement"
        case .usual: "Usual day"
        case .strain: "Override: strain"
        case .unwell: "Override: unwell or vaccine"
        case .travel: "Override: travel"
        }
    }

    static func dailyAgeTierTitle(_ raw: Int) -> String {
        switch StatusTier(rawValue: raw) {
        case .go: "Go"
        case .steady: "Steady"
        case .care: "Care"
        case .recover: "Recover"
        case nil: "No tier"
        }
    }

    // MARK: - Tables

    static func dailyAgeRunInfo(_ set: DailyAgeEvaluation.SeedSet, command: String) -> String {
        let configuration = set.configuration
        var out = "### A. Run information\n\n"
        out += "- Engine `ModelEngine` \(ModelEngine.version); rule A = `Insights.DailyFigureAge` \(DailyFigureAge.version) (shipped since 10 November 2026; the lab's `DailyAgeRule` runs it and its variants); command `\(command)`\n"
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let users = configuration.populationSeeds.count * configuration.usersPerSeed
        out += "- Seeds \(seeds): \(users) users, \(fixed(set.personYears, 1)) person-years; "
            + "\(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) nights per user; AR(1) calibration "
            + "\(configuration.calibrationSimulations) paths; population `\(configuration.population)`; ages 22–60\n"
        out += "- Panels: " + set.panels.map(\.title).joined(separator: "; ") + " (the same people; the realism panels run their null "
            + "run only)\n"
        out += "- Proposed rule (A): score = 0.45 night + 0.35 sleep + 0.20 movement, renormalized over the parts present; night = "
            + "0.4 z(ln RMSSD) − 0.4 z(sleeping HR) − 0.2 max(0, z(breathing)), each against the lagged robust baseline (t−21…t−7), "
            + "its negative side halved on a TRAINING night; sleep = 0.6 clip(innovation of total sleep, −2.5, +1.5) − 0.4 "
            + "clip(innovation of bedtime, 0, 2.5); movement = clip(innovation of yesterday's steps, −2.5, +1.5); every z clipped "
            + "±3. Level: the percentile of today's score among the scored days without an override of the previous "
            + "\(DailyAgeRule.historyDays) calendar days (≥ \(DailyAgeRule.minimumHistory) of them): < 25% old, ≥ 75% child; "
            + "before that, a fixed cut: ≥ " + fixed(DailyAgeRule.fallbackChildCut, 2) + " child, ≤ "
            + fixed(DailyAgeRule.fallbackOldCut, 2) + " old. Cycle adjustment: on a LUTEAL night (people who record their cycle) "
            + "the night part gains the amount by which the person's own luteal night parts in the history run below their other "
            + "nights' (≥ \(DailyAgeRule.cycleMinimumDays) of each; never negative). Overrides: an acute yellow night or a red night "
            + "in the last seven → old; FEELING_UNWELL or TRANSIENT_IMMUNE → old; TRAVEL → middle\n"
        out += "- Periods: cold start = calendar nights 0–\(DailyAgeEvaluation.coldStartNights - 1) of the replay; steady = from "
            + "night \(DailyAgeEvaluation.steadyFromNight) (every table unless it says cold start). Windows: consecutive "
            + "\(DailyAgeEvaluation.windowNights)-night blocks of the steady period with ≥ \(DailyAgeEvaluation.windowMinimumDays) "
            + "levelled days\n\n"
        return out
    }

    static func dailyAgeSharesTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D1. How often each level shows (rule A, null run, steady period)\n\n"
        for panel in panels {
            out += "**\(panel.title).** Levelled mornings and their split; the share of consecutive mornings whose level changes (and "
                + "that jump child ↔ old); run lengths (mean · median · P95 · longest); the 28-night windows holding all three "
                + "levels; and, across people, the 10th–90th percentile of each person's child and old shares.\n\n"
            out += "| Group | People | Mornings | Child / middle / old | Change rate | Jumps | Runs (mean · median · P95 · max) "
                + "| Windows with all three | Child share P10–P90 | Old share P10–P90 |\n"
            out += "|---|---|---|---|---|---|---|---|---|---|\n"
            for group in dailyAgeGroups(panel) {
                let (sum, people) = dailyAgeStats(set, panel: panel, rule: .proposed, group: group)
                guard sum.people > 0 else { continue }
                out += "| \(group.title) | \(sum.people) | \(sum.steady.total) | \(dailyAgeShares(sum.steady)) | "
                    + percent(sum.changeRate) + " | " + percent(share(sum.jumps, of: sum.pairs)) + " | "
                    + dailyAgeRunSummary(sum.runs) + " | " + acuteGapCount(sum.windowsAllLevels, of: sum.windows) + " | "
                    + dailyAgeSpread(people.compactMap { $0.steady.share(.child) }) + " | "
                    + dailyAgeSpread(people.compactMap { $0.steady.share(.old) }) + " |\n"
            }
            out += "\n"
        }
        return out
    }

    static func dailyAgePeopleTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D2. Does everyone see every level? (rule A, null run, steady period)\n\n"
        out += "Per person: at least 10% of mornings at each level; every 28-night window holding a child's and an old person's day; "
            + "the person's own change rate and longest run.\n\n"
        out += "| Panel | People | ≥ 10% at each level | Every window with a child's day | Every window with an old day | "
            + "Every window with all three | Change rate P10–P90 | Longest run, median [max] |\n"
        out += "|---|---|---|---|---|---|---|---|\n"
        for panel in panels {
            let people = dailyAgeStats(set, panel: panel, rule: .proposed).people
            let eachLevel = people.filter { stats in DailyAgeLevel.allCases.allSatisfy { (stats.steady.share($0) ?? 0) >= 0.10 } }
            let child = people.filter { $0.windows > 0 && $0.windowsWithChild == $0.windows }
            let old = people.filter { $0.windows > 0 && $0.windowsWithOld == $0.windows }
            let all = people.filter { $0.windows > 0 && $0.windowsAllLevels == $0.windows }
            let longest = people.compactMap { $0.runs.max() }.map(Double.init).sorted()
            out += "| \(panel.title) | \(people.count) | " + acuteGapCount(eachLevel.count, of: people.count) + " | "
                + acuteGapCount(child.count, of: people.count) + " | " + acuteGapCount(old.count, of: people.count) + " | "
                + acuteGapCount(all.count, of: people.count) + " | " + dailyAgeSpread(people.compactMap(\.changeRate)) + " | "
                + fixed(quantile(longest, 0.5), 0) + " [" + fixed(longest.last, 0) + "] |\n"
        }
        return out + "\n"
    }

    static let dailyAgeEventOrder: [DailyAgeEvent] = DailyAgeEvent.allCases

    static func dailyAgeEventsTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D3. What a night does to the level (rule A)\n\n"
        out += "The morning after each kind of night, from the life plan (drinks, occasional late nights, trips, the cycle) and the "
            + "rows the engine read (short nights and good-sleep streaks against the person's own previous 28 nights); the clusters "
            + "come from the acute run, paired with the same nights of the null run. Steady period for the null-run rows.\n\n"
        out += "| Morning | " + panels.map { "\($0.title): mornings | child / middle / old" }.joined(separator: " | ") + " |\n"
        out += "|---|" + panels.map { _ in "---|---|" }.joined() + "\n"
        let events = panels.map { dailyAgeEvents(set, panel: $0, rule: .proposed) }
        for event in dailyAgeEventOrder {
            guard events.contains(where: { ($0[event]?.total ?? 0) > 0 }) else { continue }
            out += "| " + dailyAgeEventTitle(event) + " | "
            out += events.map { counts in
                let c = counts[event] ?? DailyAgeLevelCounts()
                return "\(c.total) | " + dailyAgeShares(c)
            }.joined(separator: " | ") + " |\n"
        }
        return out + "\n"
    }

    static func dailyAgeVariantsTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D4. The proposal beside four variants (null and acute runs)\n\n"
        out += "A is the proposal; B adds hysteresis 0.10 on the percentile (leaving yesterday's child or old level needs 10 points "
            + "past its cut); C splits 20 / 60 / 20; D uses A's score with the fixed cut every day (no own history, no cycle "
            + "adjustment); E ranks the night heart alone; F is A without the cycle adjustment; G is A without the strain override (an acute "
            + "yellow night or a red night in the last seven scored like any other day). Old shares are the morning after "
            + "the event; child for the good-sleep streak; the luteal columns are women who record their cycle (luteal / "
            + "follicular).\n\n"
        for panel in panels {
            out += "**\(panel.title).**\n\n"
            out += "| Rule | Child / middle / old | Change rate | Jumps | Runs (mean · median · P95 · max) | Windows with all three | "
                + "≥ 10% at each level | Old after 3+ drinks | Old after a short night | Old after a late night | Child in a good-sleep "
                + "streak | Old on infection nights | Old on the same nights, null | Old: luteal / follicular |\n"
            out += "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
            for rule in DailyAgeRule.all {
                let (sum, people) = dailyAgeStats(set, panel: panel, rule: rule)
                guard sum.people > 0 else { continue }
                let events = dailyAgeEvents(set, panel: panel, rule: rule)
                let eachLevel = people.filter { stats in DailyAgeLevel.allCases.allSatisfy { (stats.steady.share($0) ?? 0) >= 0.10 } }
                func old(_ event: DailyAgeEvent) -> String { percent(events[event]?.share(.old)) }
                out += "| \(rule.id): \(rule.title) | \(dailyAgeShares(sum.steady)) | " + percent(sum.changeRate) + " | "
                    + percent(share(sum.jumps, of: sum.pairs)) + " | " + dailyAgeRunSummary(sum.runs) + " | "
                    + percent(share(sum.windowsAllLevels, of: sum.windows)) + " | "
                    + acuteGapCount(eachLevel.count, of: people.count) + " | " + old(.drinksThreeOrMore) + " | "
                    + old(.shortNight) + " | " + old(.lateNight) + " | " + percent(events[.goodSleepStreak]?.share(.child)) + " | "
                    + old(.infectionNights) + " | " + old(.infectionNightsNull) + " | " + old(.lutealTracked) + " / "
                    + old(.follicularTracked) + " |\n"
            }
            out += "\n"
        }
        return out
    }

    static func dailyAgeColdStartTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D5. The first four weeks and how levels are decided (rule A, null run)\n\n"
        out += "Cold start: mornings of nights 0–\(DailyAgeEvaluation.coldStartNights - 1) (a new watch with no history; a "
            + "watch owner with Health history gets the 90-day backfill instead). The first child's and old person's day without an "
            + "override, median night [P90]. The steady period's levels by how they were decided.\n\n"
        out += "| Panel | Cold-start mornings | Child / middle / old | First child's day | First old day | Steady: own history / fixed "
            + "cut / override |\n"
        out += "|---|---|---|---|---|---|\n"
        for panel in panels {
            let sum = dailyAgeStats(set, panel: panel, rule: .proposed).sum
            let firstChild = sum.firstChild.map(Double.init).sorted()
            let firstOld = sum.firstOld.map(Double.init).sorted()
            let basisTotal = sum.basis.values.reduce(0, +)
            let basis = DailyAgeBasis.allCases.map { percent(share(sum.basis[$0] ?? 0, of: basisTotal)) }.joined(separator: " / ")
            out += "| \(panel.title) | \(sum.coldStart.total) | \(dailyAgeShares(sum.coldStart)) | "
                + fixed(quantile(firstChild, 0.5), 0) + " [" + fixed(quantile(firstChild, 0.9), 0) + "] (\(firstChild.count) people) | "
                + fixed(quantile(firstOld, 0.5), 0) + " [" + fixed(quantile(firstOld, 0.9), 0) + "] (\(firstOld.count) people) | "
                + basis + " |\n"
        }
        return out + "\n"
    }

    static func dailyAgeScoreTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D6. The score itself (rule A, null run)\n\n"
        out += "Pooled over people: mean, SD and quartiles; the shares at or beyond the fixed cuts (≥ "
            + fixed(DailyAgeRule.fallbackChildCut, 2) + " / ≤ " + fixed(DailyAgeRule.fallbackOldCut, 2)
            + ", what the fallback gives); and the median [P10–P90] across people of the score's lag-1 correlation on consecutive "
            + "mornings. Scores after the cycle adjustment.\n\n"
        out += "| Panel | Period | Scores | Mean | SD | Q1 · median · Q3 | Child cut / old cut | Lag-1 correlation |\n"
        out += "|---|---|---|---|---|---|---|---|\n"
        for panel in panels {
            let outcomes = set.users.compactMap { $0.panels[panel] }
            let steady = outcomes.map(\.steadyScores).reduce(DailyAgeScoreMoments(), +)
            let cold = outcomes.map(\.coldStartScores).reduce(DailyAgeScoreMoments(), +)
            let lag = outcomes.compactMap(\.lagOneCorrelation).sorted()
            for (name, moments) in [("Steady", steady), ("Cold start", cold)] {
                out += "| \(panel.title) | \(name) | \(moments.count) | " + fixed(moments.mean, 2) + " | "
                    + fixed(moments.standardDeviation, 2) + " | " + fixed(moments.quantile(0.25), 2) + " · "
                    + fixed(moments.quantile(0.5), 2) + " · " + fixed(moments.quantile(0.75), 2) + " | "
                    + percent(moments.shareAtOrAbove(DailyAgeRule.fallbackChildCut)) + " / "
                    + percent(moments.shareAtOrBelow(DailyAgeRule.fallbackOldCut)) + " | "
                    + (name == "Steady" ? fixed(quantile(lag, 0.5), 2) + " [" + fixed(quantile(lag, 0.1), 2) + "–"
                        + fixed(quantile(lag, 0.9), 2) + "]" : "—") + " |\n"
            }
        }
        return out + "\n"
    }

    static func dailyAgeTierTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D7. The level beside the slope's tier on the same morning (rule A, null run, steady period)\n\n"
        out += "The slope and the figure's spirit read the sustained HRV band; the daily age adds last night and yesterday. Each row "
            + "is one production tier: its mornings and their level split.\n\n"
        out += "| Tier | " + panels.map { "\($0.title): mornings | child / middle / old" }.joined(separator: " | ") + " |\n"
        out += "|---|" + panels.map { _ in "---|---|" }.joined() + "\n"
        let tiers: [Int] = [StatusTier.go.rawValue, StatusTier.steady.rawValue, StatusTier.care.rawValue, StatusTier.recover.rawValue, -1]
        let sums = panels.map { panel in
            set.users.compactMap { $0.panels[panel]?.tiers }.reduce(into: [Int: DailyAgeLevelCounts]()) { result, tiers in
                for (tier, counts) in tiers { result[tier, default: DailyAgeLevelCounts()] += counts }
            }
        }
        for tier in tiers {
            out += "| " + dailyAgeTierTitle(tier) + " | " + sums.map { counts in
                let c = counts[tier] ?? DailyAgeLevelCounts()
                return "\(c.total) | " + dailyAgeShares(c)
            }.joined(separator: " | ") + " |\n"
        }
        return out + "\n"
    }

    static func dailyAgeReasonTable(_ set: DailyAgeEvaluation.SeedSet, panels: [DailyAgeEvaluation.Panel]) -> String {
        var out = "### D8. Which line a day would get (rule A, null run, steady period)\n\n"
        out += "The stand-out part in the level's direction (its largest weighted contribution), or the override; a middle day is "
            + "\"usual\". Shares within each level.\n\n"
        out += "| Panel | Level | Mornings | " + DailyAgeReason.allCases.map(dailyAgeReasonTitle).joined(separator: " | ") + " |\n"
        out += "|---|---|---|" + DailyAgeReason.allCases.map { _ in "---|" }.joined() + "\n"
        for panel in panels {
            let sum = dailyAgeStats(set, panel: panel, rule: .proposed).sum
            for level in DailyAgeLevel.allCases {
                let reasons = sum.reasons[level] ?? [:]
                let total = reasons.values.reduce(0, +)
                out += "| \(panel.title) | \(level.title) | \(total) | "
                    + DailyAgeReason.allCases.map { percent(share(reasons[$0] ?? 0, of: total)) }.joined(separator: " | ") + " |\n"
            }
        }
        return out + "\n"
    }

    static func dailyAgeRealismTable(_ set: DailyAgeEvaluation.SeedSet) -> String {
        var out = "### D9. TS-6 realism variants (rule A, null run, steady period)\n\n"
        out += "Each realism panel beside the production panel of the same path, on the same people: V1a makes Apple Watch wear a "
            + "persistent, heterogeneous process; V7 combines every WHOOP-path mechanism that passed the realism gate (more "
            + "nightly HRV noise, a less persistent skin temperature, more irregular and less weekly sleep, weaker weekend "
            + "drinking).\n\n"
        out += "| Panel | People | Mornings | Unlevelled nights | Child / middle / old | Change rate | Runs (mean · median · P95 · max) | "
            + "Windows with all three | ≥ 10% at each level |\n"
        out += "|---|---|---|---|---|---|---|---|---|\n"
        let order: [DailyAgeEvaluation.Panel] = [.appleWatch, .appleWatchRealismWear, .whoop, .whoopRealismAll]
        for panel in order where set.panels.contains(panel) {
            let (sum, people) = dailyAgeStats(set, panel: panel, rule: .proposed)
            let eachLevel = people.filter { stats in DailyAgeLevel.allCases.allSatisfy { (stats.steady.share($0) ?? 0) >= 0.10 } }
            out += "| \(panel.title) | \(sum.people) | \(sum.steady.total) | "
                + percent(share(sum.unlevelledNights, of: sum.steadyNights)) + " | \(dailyAgeShares(sum.steady)) | "
                + percent(sum.changeRate) + " | " + dailyAgeRunSummary(sum.runs) + " | "
                + percent(share(sum.windowsAllLevels, of: sum.windows)) + " | " + acuteGapCount(eachLevel.count, of: people.count) + " |\n"
        }
        return out + "\n"
    }

    static func dailyAgePerPersonTable(_ set: DailyAgeEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel) -> String {
        var out = "### D10. Per person (rule A, \(panel.title), null run, steady period)\n\n"
        out += "<details><summary>\(set.users.count) people</summary>\n\n"
        out += "| Seed · user | Sex | Age | Cycle record | Watch | Mornings | Child / middle / old | Change rate | Longest run | "
            + "Windows with all three |\n"
        out += "|---|---|---|---|---|---|---|---|---|---|\n"
        for user in set.users {
            guard let stats = user.panels[panel]?.rules[.proposed] else { continue }
            let seed = set.configuration.populationSeeds[user.seedIndex]
            out += "| \(seed) · \(user.userIndex) | \(user.sex == .female ? "F" : "M") | \(user.ageYears) | "
                + levelShiftGroupTitle(.record(user.recordStatus)) + " | " + acuteGapDeviceTitle(user.device) + " | "
                + "\(stats.steady.total) | \(dailyAgeShares(stats.steady)) | " + percent(stats.changeRate) + " | "
                + fixed(stats.runs.max().map(Double.init), 0) + " | " + acuteGapCount(stats.windowsAllLevels, of: stats.windows) + " |\n"
        }
        return out + "\n</details>\n\n"
    }

    static func dailyAgeNotes() -> String {
        "### N. Reading notes\n\n"
            + "- Lab only, a design lane's preview: no engine output, existing section, scenario, data variant or random stream "
            + "changes. The null and acute runs are bitwise the lab's `.appleNull` / `.appleAcute` and `.null` / `.acute`; the "
            + "daily age only reads their day traces (three DLM innovations were added to the trace for it).\n"
            + "- The percentile rule makes the long-run split 25 / 50 / 25 for every person by construction; what the tables test is "
            + "how the levels are spread over time (change rate, runs, windows), what each kind of night does, how the fixed cut "
            + "behaves before the history exists, and whether people of different ages, sexes and watches spread alike.\n"
            + "- The events are the lab's: drinks, late nights, trips and the cycle come from the life plan; their effect sizes on "
            + "the readings are the lab's assumptions (sources in sections 2–16 of `docs/replay-results.md`), not measurements.\n"
            + "- Official replay numbers come from macOS (CLAUDE.md); the score reads libm only through the engine's own outputs, so "
            + "a Mac run may differ in the last bits and, rarely, in a borderline percentile.\n"
    }
}
