import Foundation
import Insights
import ModelEngine
import VitalsCore

/// The parts a picture-combinations run selects or is given (preregistration sections A.6, B.6, C.5): the downhill (nil: none),
/// the age's reference rule, and the strain rule the yardstick's "proposed" row uses (C is Roger's decision; the run reports the
/// recommendation of C.5).
public struct PictureSelection: Sendable, Equatable {
    public var downhill: DownhillCandidate?
    public var reference: DailyAgeRule
    public var strain: DailyAgeRule

    public init(downhill: DownhillCandidate?, reference: DailyAgeRule, strain: DailyAgeRule) {
        self.downhill = downhill
        self.reference = reference
        self.strain = strain
    }

    /// Today's picture: no downhill, R0, C0.
    public static let today = PictureSelection(
        downhill: nil, reference: PictureAgeVariants.referenceToday, strain: PictureAgeVariants.strainForcedOld
    )

    /// Parses `--selected <A id>,<B id>,<C id>` (for example `G5,R7,C1`; `A0` for no downhill).
    public init?(argument: String) {
        let parts = argument.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
        guard parts.count == 3,
              let downhill = DownhillCandidate.grid.first(where: { $0.id == parts[0] }),
              let reference = PictureAgeVariants.reference.first(where: { $0.id == parts[1] }),
              let strain = PictureAgeVariants.strain.first(where: { $0.id == parts[2] }) else { return nil }
        self.init(downhill: downhill == .none ? nil : downhill, reference: reference, strain: strain)
    }

    public var argument: String {
        (downhill ?? .none).id + "," + reference.id + "," + strain.id
    }
}

/// Section 44 (`PictureCombinationsEvaluation`; `--picture-combinations`): the picture-combinations preregistration's run. The
/// tuning seeds select (sections A.6, B.6, C.5); the holdout seeds confirm a given selection (A.7, B.7) without reselecting.
extension ReplayReport {

    /// The binding panel: Apple Watch only (the public build).
    static let pictureBindingPanel = DailyAgeEvaluation.Panel.appleWatch

    /// `confirming`: nil on the tuning seeds (the run selects); the tuning seeds' selection on the holdout seeds.
    public static func pictureCombinationsMarkdown(
        _ set: PictureCombinationsEvaluation.SeedSet, command: String, confirming: PictureSelection? = nil
    ) -> String {
        let downhill = pictureDownhillAssessments(set, panel: pictureBindingPanel)
        let reference = pictureReferenceAssessments(set, panel: pictureBindingPanel)
        let strainSplits = pictureStrainSplits(set, panel: pictureBindingPanel)
        let selected: PictureSelection
        if let confirming {
            selected = confirming
        } else {
            let base = reference.first { $0.rule.id == PictureAgeVariants.referenceToday.id }
            let chosenReference = base.flatMap { ReferenceAssessment.select(reference, reference: $0) }
            let scored = strainSplits[PictureAgeVariants.strainScored.id].map(StrainRecommendation.recommendsScored) ?? false
            selected = PictureSelection(
                downhill: DownhillAssessment.select(downhill),
                reference: chosenReference ?? PictureAgeVariants.referenceToday,
                strain: scored ? PictureAgeVariants.strainScored : PictureAgeVariants.strainForcedOld
            )
        }
        var out = pictureRunInfo(set, command: command, confirming: confirming)
        out += pictureDownhillTable(set, assessments: downhill, confirming: confirming)
        out += pictureDownhillDetail(set, candidate: selected.downhill)
        out += pictureReferenceTable(reference, confirming: confirming)
        out += pictureFaceValidityTable(reference)
        out += pictureStrainTable(strainSplits)
        out += pictureCoverageTable(set, selection: selected)
        out += pictureSenseTable(set, selection: selected)
        if set.panels.contains(where: \.isRealism) {
            out += pictureRealismTable(set, selection: selected)
        }
        out += pictureStructuralChecks(set, strainSplits: strainSplits)
        out += pictureDecision(selected, confirming: confirming, downhill: downhill, reference: reference)
        let section: Section = confirming == nil ? .pictureCombinations : .pictureCombinationsHoldout
        return section.prefixingHeadings(out)
    }

    // MARK: - Groups

    enum PictureGroup: Hashable {
        case all
        case age(ClosedRange<Int>)
        case sex(Sex)
        case device(AppleDeviceClass)

        var title: String {
            switch self {
            case .all: "Everyone"
            case .age(let range): "Aged \(range.lowerBound)–\(range.upperBound)"
            case .sex(let sex): sex == .male ? "Men" : "Women"
            case .device(let device): ReplayReport.acuteGapDeviceTitle(device)
            }
        }

        func contains(_ user: PictureCombinationsEvaluation.UserOutcome) -> Bool {
            switch self {
            case .all: true
            case .age(let range): range.contains(user.ageYears)
            case .sex(let sex): user.sex == sex
            case .device(let device): user.device == device
            }
        }
    }

    /// The binding groups of objective O3 (A.5): three age bands, men and women, the three Apple Watch classes.
    static func pictureGroups(_ panel: DailyAgeEvaluation.Panel) -> [PictureGroup] {
        var groups: [PictureGroup] = dailyAgeAgeBands.map(PictureGroup.age) + [.sex(.male), .sex(.female)]
        if panel.isApple { groups += AppleDeviceClass.allCases.map(PictureGroup.device) }
        return groups
    }

    static func pictureDownhillStats(
        _ set: PictureCombinationsEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel, candidate: DownhillCandidate,
        group: PictureGroup = .all
    ) -> DownhillStats {
        set.users.filter(group.contains).compactMap { $0.panels[panel]?.downhill[candidate.id] }.reduce(DownhillStats(), +)
    }

    static func pictureDownhillAssessments(
        _ set: PictureCombinationsEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel
    ) -> [DownhillAssessment] {
        guard set.panels.contains(panel) else { return [] }
        return DownhillCandidate.grid.map { candidate in
            DownhillAssessment(
                candidate: candidate, everyone: pictureDownhillStats(set, panel: panel, candidate: candidate),
                groups: pictureGroups(panel).map { pictureDownhillStats(set, panel: panel, candidate: candidate, group: $0) }
            )
        }
    }

    static func pictureReferenceAssessments(
        _ set: PictureCombinationsEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel
    ) -> [ReferenceAssessment] {
        guard set.panels.contains(panel) else { return [] }
        func table(_ rule: DailyAgeRule) -> AgeSlopeTable {
            set.users.compactMap { $0.panels[panel]?.ageSlope[rule.id] }.reduce(AgeSlopeTable(), +)
        }
        func events(_ rule: DailyAgeRule) -> [DailyAgeEvent: DailyAgeLevelCounts] {
            var result: [DailyAgeEvent: DailyAgeLevelCounts] = [:]
            for user in set.users {
                for (event, counts) in user.panels[panel]?.events[rule.id] ?? [:] { result[event, default: DailyAgeLevelCounts()] += counts }
            }
            return result
        }
        let base = events(PictureAgeVariants.referenceToday)
        return PictureAgeVariants.reference.map {
            ReferenceAssessment(rule: $0, table: table($0), events: events($0), referenceEvents: base)
        }
    }

    static func pictureStrainSplits(
        _ set: PictureCombinationsEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel
    ) -> [String: StrainSplit] {
        var result: [String: StrainSplit] = [:]
        for rule in PictureAgeVariants.strain {
            result[rule.id] = set.users.compactMap { $0.panels[panel]?.strain[rule.id] }.reduce(StrainSplit(), +)
        }
        return result
    }

    static func pictureCoverage(
        _ set: PictureCombinationsEvaluation.SeedSet, panel: DailyAgeEvaluation.Panel, selection: PictureSelection
    ) -> (coverage: CoverageStats, table: AgeSlopeTable) {
        let age = PictureAgeVariants.combined(reference: selection.reference, strain: selection.strain).id
        let downhill = (selection.downhill ?? .none).id
        var coverage = CoverageStats()
        var table = AgeSlopeTable()
        for user in set.users {
            guard let outcome = user.panels[panel] else { continue }
            let pictures = outcome.pictures(downhill: downhill, age: age)
            coverage = coverage + CoverageStats(
                pictures: pictures, steadyFrom: PictureCombinationsEvaluation.steadyFromNight, lastNight: outcome.lastNight
            )
            for cell in pictures.values { table.add(level: cell.level, slope: cell.slope) }
        }
        return (coverage, table)
    }

    // MARK: - Tables

    static func pictureRunInfo(
        _ set: PictureCombinationsEvaluation.SeedSet, command: String, confirming: PictureSelection?
    ) -> String {
        let configuration = set.configuration
        var out = "### A. Run information\n\n"
        out += "- Preregistered in `docs/plans/2026-11-10-picture-combinations-preregistration.md`, unchanged. Engine `ModelEngine` "
            + "\(ModelEngine.version); the age = `Insights.DailyFigureAge` \(DailyFigureAge.version) with the parameters of parts B "
            + "and C; command `\(command)`\n"
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let users = configuration.populationSeeds.count * configuration.usersPerSeed
        out += "- Seeds \(seeds): \(users) users; \(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) nights "
            + "per user; AR(1) calibration \(configuration.calibrationSimulations) paths; population `\(configuration.population)`\n"
        out += "- Panels: " + set.panels.map(\.title).joined(separator: "; ") + ". Binding: Apple Watch only; the others are reported\n"
        out += "- Steady period from night \(PictureCombinationsEvaluation.steadyFromNight); the downhill's share is of the steady "
            + "mornings with a production tier\n"
        if let confirming {
            out += "- Confirmation of the tuning seeds' selection `\(confirming.argument)` (sections A.7 and B.7); nothing is "
                + "reselected on these seeds\n"
        } else {
            out += "- Tuning seeds: the run selects by the registered tie rules (sections A.6, B.6) and reports C.5's recommendation\n"
        }
        return out + "\n"
    }

    static func pictureCheckMarks(_ checks: [Bool]) -> String {
        checks.map { $0 ? "✓" : "✗" }.joined(separator: " ")
    }

    static func pictureDownhillTable(
        _ set: PictureCombinationsEvaluation.SeedSet, assessments: [DownhillAssessment], confirming: PictureSelection?
    ) -> String {
        let bounds: DownhillAssessment.Bounds = confirming == nil ? .tuning : .confirmation
        var out = "### PA1. The downhill's candidates (null run, steady period; Apple Watch only binding)\n\n"
        out += "| Id | Candidate | Share of mornings | Median person (P10–P90) | Largest group gap (points) | Run: median · P90 | "
            + "Violations | WHOOP-format share | O1 O2 O3 O4 O5 |\n|---|---|---|---|---|---|---|---|---|\n"
        let hasWhoop = set.panels.contains(.whoop)
        for assessment in assessments {
            let stats = pictureDownhillStats(set, panel: pictureBindingPanel, candidate: assessment.candidate)
            let runs = stats.runs.map(Double.init).sorted()
            let whoop = hasWhoop ? percent1(pictureDownhillStats(set, panel: .whoop, candidate: assessment.candidate).share) : "—"
            out += "| \(assessment.candidate.id) | \(assessment.candidate) | \(percent1(assessment.share)) | "
                + "\(percent1(assessment.medianPerson)) (\(percent1(assessment.p10Person))–\(percent1(assessment.p90Person))) | "
                + "\(fixed(assessment.groupDeviation.map { $0 * 100 }, 1)) | \(fixed(quantile(runs, 0.5), 1)) · "
                + "\(fixed(quantile(runs, 0.9), 0)) | \(assessment.violations) | \(whoop) | "
                + (assessment.candidate == .none ? "control" : pictureCheckMarks(assessment.checks(bounds))) + " |\n"
        }
        out += "\nO1 pooled share in " + percentRange(bounds.share) + "; O2 median person in " + percentRange(bounds.medianPerson)
            + ", P10 ≥ " + percent1(bounds.p10AtLeast) + ", P90 ≤ " + percent1(bounds.p90AtMost) + "; O3 every binding group "
            + "(three age bands, men and women, three Apple Watch classes; ≥ \(DownhillAssessment.minimumGroupPeople) people) within "
            + fixed(bounds.groupDeviationAtMost * 100, 1) + " points of everyone; O4 no downhill on a morning that is not Go, is "
            + "acute yellow or within seven nights of a red night; O5 median run ≥ " + fixed(bounds.medianRunAtLeast, 0)
            + " mornings.\n\n"
        return out
    }

    static func pictureNeighbourTitle(_ raw: Int) -> String {
        PictureSlope(rawValue: raw)?.title ?? "No tier / no morning"
    }

    static func pictureDownhillDetail(_ set: PictureCombinationsEvaluation.SeedSet, candidate: DownhillCandidate?) -> String {
        var out = "### PA2. The selected downhill by group, before and after, and the age on its mornings\n\n"
        guard let candidate else {
            return out + "No candidate is selected: no downhill.\n\n"
        }
        out += "Candidate \(candidate.id) (\(candidate)).\n\n| Group | People | Share of mornings | Median run |\n|---|---|---|---|\n"
        for group in [PictureGroup.all] + pictureGroups(pictureBindingPanel) {
            let stats = pictureDownhillStats(set, panel: pictureBindingPanel, candidate: candidate, group: group)
            out += "| \(group.title) | \(stats.people) | \(percent1(stats.share)) | \(fixed(stats.medianRun, 1)) |\n"
        }
        let stats = pictureDownhillStats(set, panel: pictureBindingPanel, candidate: candidate)
        out += "\n| Neighbour | Before a run | After a run |\n|---|---|---|\n"
        let keys = Set(stats.before.keys).union(stats.after.keys).sorted()
        for key in keys {
            out += "| \(pictureNeighbourTitle(key)) | \(stats.before[key] ?? 0) | \(stats.after[key] ?? 0) |\n"
        }
        out += "\nThe age (R0 + C0) on downhill mornings, child / middle / old: \(dailyAgeShares(stats.levels)).\n\n"
        return out
    }

    static func pictureReferenceTable(_ assessments: [ReferenceAssessment], confirming: PictureSelection?) -> String {
        var out = "### PB1. The age's reference window: dependence on the slope (null run, steady period, Apple Watch only)\n\n"
        out += "| Rule | I(age; tier), bits | Child on Go · Steady · Care | Old on Go · Steady · Care | "
            + "Child / middle / old overall | Lowers dependence |\n|---|---|---|---|---|---|\n"
        let base = assessments.first { $0.rule.id == PictureAgeVariants.referenceToday.id }
        let ratio = confirming == nil ? ReferenceAssessment.tuningInformationRatio : ReferenceAssessment.confirmationInformationRatio
        for assessment in assessments {
            out += "| \(assessment.rule.id): \(assessment.rule.title) | \(fixed(assessment.mutualInformation, 4)) | "
            out += pictureConditional(assessment, .child) + " | " + pictureConditional(assessment, .old) + " | "
            out += pictureOverall(assessment) + " | "
            if assessment.rule.id == PictureAgeVariants.referenceToday.id {
                out += "reference |\n"
            } else {
                out += (base.map { assessment.lowersDependence(against: $0, ratio: ratio) ? "✓" : "✗" } ?? "—") + " |\n"
            }
        }
        out += "\nThe tier is the production slope's (no downhill), on the mornings that are not strain mornings (acute yellow, or a "
            + "red night in the last seven: the override makes them old under every rule here, and every Recover morning is one). "
            + "Lowers dependence: I(age; tier) ≤ "
            + fixed(ratio, 2) + " × R0's.\n\n"
        return out
    }

    static func pictureConditional(_ assessment: ReferenceAssessment, _ level: DailyAgeLevel) -> String {
        [PictureSlope.flat, .gentle, .uphill].map { slope in
            percent(assessment.table(level: level, slope: slope))
        }.joined(separator: " · ")
    }

    static func pictureOverall(_ assessment: ReferenceAssessment) -> String {
        DailyAgeLevel.allCases.map { percent(assessment.overall($0)) }.joined(separator: " / ")
    }

    static func pictureFaceValidityTable(_ assessments: [ReferenceAssessment]) -> String {
        var out = "### PB2. Face validity against today's rule (Apple Watch only; null and acute runs)\n\n| Night | Level | Bound |"
        out += assessments.map { " \($0.rule.id) |" }.joined() + "\n|---|---|---|" + assessments.map { _ in "---|" }.joined() + "\n"
        for (index, (event, level, tolerance)) in ReferenceAssessment.registered.enumerated() {
            let bound = tolerance >= 0 ? "≥ R0 − \(fixed(tolerance * 100, 0)) points" : "≤ R0 + \(fixed(-tolerance * 100, 0)) points"
            out += "| \(dailyAgeEventTitle(event)) | \(level.title) | \(bound) |"
            for assessment in assessments {
                let check = assessment.checks[index]
                let mark = assessment.rule.id == PictureAgeVariants.referenceToday.id ? "" : (check.passes ? " ✓" : " ✗")
                out += " \(percent(check.share))\(mark) |"
            }
            out += "\n"
        }
        return out + "\n"
    }

    static func pictureStrainTable(_ splits: [String: StrainSplit]) -> String {
        var out = "### PC1. The strain day: the age on and after strain nights (Apple Watch only; null and acute runs, steady period)\n\n"
        out += "| Rule | Acute yellow nights | Red nights | The six nights after a red | Every strain morning | Other mornings | "
            + "C.5 recommends |\n|---|---|---|---|---|---|---|\n"
        for rule in PictureAgeVariants.strain {
            guard let split = splits[rule.id] else { continue }
            let recommends = rule.id == PictureAgeVariants.strainScored.id
                ? (StrainRecommendation.recommendsScored(split) ? "C1" : "C0") : "—"
            out += "| \(rule.id): \(rule.title) | \(dailyAgeShares(split.yellow)) (\(split.yellow.total)) | "
                + "\(dailyAgeShares(split.red)) (\(split.red.total)) | \(dailyAgeShares(split.afterRed)) (\(split.afterRed.total)) | "
                + "\(dailyAgeShares(split.strain)) | \(dailyAgeShares(split.other)) | \(recommends) |\n"
        }
        out += "\nChild / middle / old (mornings). C.5: recommend C1 when its strain mornings stay old ≥ "
            + percent(StrainRecommendation.oldAtLeast) + " and reach middle ≥ " + percent(StrainRecommendation.middleAtLeast)
            + " (child is 0 by construction); the decision is Roger's.\n\n"
        return out
    }

    static func pictureCoverageTable(_ set: PictureCombinationsEvaluation.SeedSet, selection: PictureSelection) -> String {
        var out = "### PD1. The common yardstick: coverage and independence (null run, steady period)\n\n"
        out += "| Panel | Choice | Distinct pictures per 4 weeks: median (P10–P90) | Cells seen | Mornings in never cells | "
            + "I(age; slope), bits |\n|---|---|---|---|---|---|\n"
        for panel in set.panels {
            for (title, choice) in [("Today", PictureSelection.today), ("Proposed " + selection.argument, selection)] {
                let (coverage, table) = pictureCoverage(set, panel: panel, selection: choice)
                let distinct = coverage.distinct.map(Double.init).sorted()
                let seen = PictureCell.all.filter { (coverage.cells[$0] ?? 0) > 0 }.count
                out += "| \(panel.title) | \(title) | \(fixed(quantile(distinct, 0.5), 0)) (\(fixed(quantile(distinct, 0.1), 0))–"
                    + "\(fixed(quantile(distinct, 0.9), 0))) | \(seen) of \(PictureCell.all.count) | \(coverage.neverMornings) | "
                    + "\(fixed(table.mutualInformation, 4)) |\n"
            }
        }
        out += "\nA picture = the figure's age × the slope (downhill, flat, gentle, uphill, steep); mornings without an age or a tier "
            + "are left out. Windows: consecutive \(CoverageStats.windowNights)-night blocks of the steady period with ≥ "
            + "\(CoverageStats.windowMinimumMornings) such mornings.\n\n"
        return out
    }

    static func pictureSenseTable(_ set: PictureCombinationsEvaluation.SeedSet, selection: PictureSelection) -> String {
        var out = "### PD2. The sense table: every cell, its story, and how often it shows (Apple Watch only)\n\n"
        out += "| Slope | Age | Story | Today | Proposed |\n|---|---|---|---|---|\n"
        let today = pictureCoverage(set, panel: pictureBindingPanel, selection: .today).coverage
        let proposed = pictureCoverage(set, panel: pictureBindingPanel, selection: selection).coverage
        for cell in PictureCell.all {
            out += "| \(cell.slope.title) | \(cell.level.title) | \(PictureSense.story(cell)) | \(percent1(today.share(cell))) | "
                + "\(percent1(proposed.share(cell))) |\n"
        }
        return out + "\n"
    }

    static func pictureRealismTable(_ set: PictureCombinationsEvaluation.SeedSet, selection: PictureSelection) -> String {
        var out = "### PR. Robustness: the TS-6 realism variants (null run only; reported)\n\n"
        out += "| Panel | Selected downhill: share · median run | I(age; tier): R0 → selected reference |\n|---|---|---|\n"
        for panel in set.panels where panel.isRealism {
            let downhill = selection.downhill.map { pictureDownhillStats(set, panel: panel, candidate: $0) }
            let table: (DailyAgeRule) -> AgeSlopeTable = { rule in
                set.users.compactMap { $0.panels[panel]?.ageSlope[rule.id] }.reduce(AgeSlopeTable(), +)
            }
            out += "| \(panel.title) | " + (downhill.map { percent1($0.share) + " · " + fixed($0.medianRun, 1) } ?? "none") + " | "
                + fixed(table(PictureAgeVariants.referenceToday).mutualInformation, 4) + " → "
                + fixed(table(selection.reference).mutualInformation, 4) + " |\n"
        }
        return out + "\n"
    }

    static func pictureStructuralChecks(_ set: PictureCombinationsEvaluation.SeedSet, strainSplits: [String: StrainSplit]) -> String {
        var violations = 0
        var splitMismatch = 0
        for panel in set.panels {
            for candidate in DownhillCandidate.grid {
                let stats = pictureDownhillStats(set, panel: panel, candidate: candidate)
                violations += stats.violations
                if stats.downhill > stats.go { splitMismatch += 1 }
            }
        }
        let otherEqual = strainSplits[PictureAgeVariants.strainForcedOld.id]?.other == strainSplits[PictureAgeVariants.strainScored.id]?.other
        var out = "### S. Structural checks (a failure is a defect, not a result)\n\n"
        out += "- S1 every downhill morning is a production Go morning, never acute yellow and never within seven nights of a red "
            + "night (every candidate, every panel): " + (violations == 0 ? "holds" : "**fails (\(violations) mornings)**") + "\n"
        out += "- S2 the downhill only splits Go mornings (downhill ≤ Go for every candidate and panel; section 37's tiers and budgets "
            + "are the production engine's, unchanged): " + (splitMismatch == 0 ? "holds" : "**fails**") + "\n"
        out += "- S3 C1 leaves every morning that is not a strain morning as C0 has it (the other mornings' split, Apple Watch "
            + "only): " + (otherEqual ? "holds" : "**fails**") + "\n\n"
        return out
    }

    static func pictureDecision(
        _ selection: PictureSelection, confirming: PictureSelection?, downhill: [DownhillAssessment],
        reference: [ReferenceAssessment]
    ) -> String {
        var out = "### N. Selection and reading notes\n\n"
        if let confirming {
            let downhillPasses = confirming.downhill.map { candidate in
                downhill.first { $0.candidate == candidate }?.meets(.confirmation) ?? false
            }
            let base = reference.first { $0.rule.id == PictureAgeVariants.referenceToday.id }
            let chosen = reference.first { $0.rule.id == confirming.reference.id }
            let referencePasses: Bool? = confirming.reference.id == PictureAgeVariants.referenceToday.id ? nil : {
                guard let base, let chosen else { return false }
                return chosen.faceValid
                    && chosen.lowersDependence(against: base, ratio: ReferenceAssessment.confirmationInformationRatio)
            }()
            out += "- A: " + (downhillPasses.map { $0 ? "the selected downhill is confirmed (A.7)" : "**the selected downhill fails "
                + "its confirmation (A.7): no downhill**" } ?? "no downhill was selected") + "\n"
            out += "- B: " + (referencePasses.map { $0 ? "the selected reference is confirmed (B.7)" : "**the selected reference "
                + "fails its confirmation (B.7): R0 stays**" } ?? "R0 was kept") + "\n"
        } else {
            out += "- A (tie rule A.6): " + (selection.downhill.map { "\($0.id), \($0)" } ?? "no candidate meets every objective: "
                + "no downhill") + "\n"
            out += "- B (tie rule B.6): \(selection.reference.id), \(selection.reference.title)\n"
            out += "- C (C.5, recommendation only; Roger decides): \(selection.strain.id), \(selection.strain.title)\n"
            out += "- Holdout command: `--picture-combinations --preset holdout --selected \(selection.argument)`\n"
        }
        out += "- Nothing here changes what a person sees: adopting any part is Roger's decision, then a version bump with its "
            + "fingerprints (preregistration section E).\n"
        return out
    }
}

extension ReferenceAssessment {
    /// P(level | slope) in the rule's table (the report's conditional columns).
    func table(level: DailyAgeLevel, slope: PictureSlope) -> Double? { ageSlope.share(level, given: slope) }
    func overall(_ level: DailyAgeLevel) -> Double? { ageSlope.share(level) }
}
