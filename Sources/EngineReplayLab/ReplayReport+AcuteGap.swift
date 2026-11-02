import Foundation
import ModelEngine

/// The Apple acute-gap diagnosis's section (`AcuteGapDiagnostics`; `--acute-gap`): where Longroad's production acute rule loses
/// the infection clusters that AC-1's matched NightSignal-style cell detects, and what the false reds look like. Numbered 39 by
/// merge order; the markers follow the subject (`replay-results-apple-acute-gap`).
extension ReplayReport {

    public static func acuteGapMarkdown(_ set: AcuteGapDiagnostics.SeedSet, command: String) -> String {
        let panels = ComparatorGrid.Panel.allCases.filter { set.panels[$0] != nil }
        var out = acuteGapRunInfo(set, command: command, panels: panels)
        out += "### AG1. Infection clusters: Longroad's production rule against the reference rule, by the person's Apple Watch class\n\n"
        for panel in panels {
            out += acuteGapClusterTable(set.panels[panel] ?? AcuteGapTally(), panel: panel)
        }
        out += "### AG2. Where Longroad stops on the clusters it misses: the furthest step its confirmation layer reached in the window\n\n"
        out += acuteGapStageTable(set, panels: panels)
        out += "### AG3. The gate on the withheld reference-only clusters: what respiratory rate and skin temperature showed\n\n"
        for panel in panels {
            out += acuteGapWithheldTable(set.panels[panel] ?? AcuteGapTally(), panel: panel)
        }
        out += "### AG4. Reference-only clusters that never confirmed: what followed an over-threshold night\n\n"
        out += acuteGapBreakTable(set, panels: panels)
        out += "### AG5. The reference's elevated nights inside the windows: their fate in the confirmation layer, and their scale\n\n"
        out += acuteGapElevatedTable(set, panels: panels)
        out += "### AG6. The acute layer's verdicts on window nights\n\n"
        for panel in panels {
            out += acuteGapVerdictTable(set.panels[panel] ?? AcuteGapTally(), panel: panel)
        }
        out += "### AG7. The gate's evidence: infection windows against null nights\n\n"
        for panel in panels {
            out += acuteGapVisibilityTable(set.panels[panel] ?? AcuteGapTally(), panel: panel)
        }
        out += "### AG8. Offline removals in the confirmation layer (one at a time, then all four; diagnosis, not candidates)\n\n"
        for panel in panels {
            out += acuteGapLadderTable(set.panels[panel] ?? AcuteGapTally(), panel: panel)
        }
        out += "### AG9. The null run's red nights: Longroad's and the reference's\n\n"
        out += acuteGapFalseRedTable(set, panels: panels)
        out += acuteGapNotes()
        return Section.acAppleGap.prefixingHeadings(out)
    }

    /// The device classes' English labels.
    static func acuteGapDeviceTitle(_ device: AppleDeviceClass?) -> String {
        switch device {
        case nil: "All"
        case .series12: "Series 12 / Ultra 4 (RMSSD)"
        case .series8to11: "Series 8–11 / Ultra 1–3 (SDNN only)"
        case .se: "SE (SDNN only, no wrist temperature)"
        }
    }

    static let acuteGapDevices: [AppleDeviceClass?] = [nil] + AppleDeviceClass.allCases.map(Optional.some)

    static func acuteGapReferenceTitle(_ panel: ComparatorGrid.Panel) -> String {
        ComparatorArm.nightSignal(AcuteGapDiagnostics.reference(panel)).title
    }

    static func acuteGapCount(_ part: Int, of whole: Int) -> String {
        "\(part) (" + percent(share(part, of: whole)) + ")"
    }

    static func acuteGapMedian(_ values: [Double], _ digits: Int = 1) -> String {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return "—" }
        return fixed(quantile(sorted, 0.5), digits) + " [" + fixed(quantile(sorted, 0.25), digits) + "–"
            + fixed(quantile(sorted, 0.75), digits) + "]"
    }

    static func acuteGapRunInfo(_ set: AcuteGapDiagnostics.SeedSet, command: String, panels: [ComparatorGrid.Panel]) -> String {
        let configuration = set.configuration
        var out = "### A. Run information\n\n"
        out += "- Engine `ModelEngine` \(ModelEngine.version); command `\(command)`\n"
        let seeds: String = configuration.populationSeeds.map(String.init).joined(separator: ", ")
        let users: Int = configuration.populationSeeds.count * configuration.usersPerSeed
        let nights = "\(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound)"
        out += "- Seeds \(seeds): \(users) users, \(fixed(set.personYears, 1)) person-years; \(nights) nights per user; "
        out += "AR(1) calibration \(configuration.calibrationSimulations) paths; population `\(configuration.population)`\n"
        let panelTitles: String = panels.map(\.title).joined(separator: "; ")
        out += "- The production engine's null and acute runs (\(panelTitles)), bitwise the traces of AC-1 (section 38) on the same "
        out += "seeds; everything below is read from them offline. Lab only: nothing is selected or adopted (candidates: "
        out += "`docs/plans/2026-11-02-apple-acute-gap-preregistration.md`)\n"
        for panel in panels {
            guard let tally = set.panels[panel] else { continue }
            let counts = tally.comparator
            let longroad = counts[.longroad]
            let budget = longroad.redEventRate ?? 0
            let match = ComparatorSelection.matched([.nightSignalTwoNights, .nightSignalThreeNights], counts: counts, budget: budget)
            let reference = ComparatorArm.nightSignal(AcuteGapDiagnostics.reference(panel))
            let agrees = match?.arm == reference && match?.withinBudget == true
            let referenceRate: String = fixed(counts[reference].redEventRate)
            let referenceDetection: String = percent1(counts[reference].detection)
            let longroadDetection: String = percent1(longroad.detection)
            let matchTitle: String = match.map { $0.arm.title } ?? "—"
            let verdict: String = agrees ? " (the reference)" : " (**not the reference**: read the tables with that in mind)"
            out += "- \(panel.title): reference rule \(reference.title) (\(referenceRate) red events per active person-year, "
            out += "\(referenceDetection) of infection clusters); Longroad \(fixed(budget)) and \(longroadDetection) "
            out += "(\(longroad.infections.detected)/\(longroad.infections.total)). AC-1's matching rule on these seeds picks "
            out += matchTitle + verdict
            out += "; offline production rung against the engine's reds: \(tally.parityMismatches) run(s) differ (must be 0)\n"
        }
        out += "- Detected = a red night in the cluster's window (first night to last + 2). The reference rule's reds count only on rows "
            + "where Longroad's confirmation layer is active (AC-1, section 5). Device class = the person's Apple Watch class; the "
            + "WHOOP-format panel is the same people\n\n"
        return out
    }

    static func acuteGapClusterTable(_ tally: AcuteGapTally, panel: ComparatorGrid.Panel) -> String {
        let rows = acuteGapDevices.map { device -> [String] in
            let both = tally.clusterCount(.both, device: device)
            let referenceOnly = tally.clusterCount(.referenceOnly, device: device)
            let longroadOnly = tally.clusterCount(.longroadOnly, device: device)
            let neither = tally.clusterCount(.neither, device: device)
            let total = both + referenceOnly + longroadOnly + neither
            return [
                acuteGapDeviceTitle(device), "\(total)", "\(both)", "\(referenceOnly)", "\(longroadOnly)", "\(neither)",
                percent1(share(both + longroadOnly, of: total)), percent1(share(both + referenceOnly, of: total)),
                (referenceOnly >= longroadOnly ? "+" : "−") + "\(abs(referenceOnly - longroadOnly))",
            ]
        }
        return "\(panel.title); reference rule \(acuteGapReferenceTitle(panel)):\n\n"
            + table(
                [
                    "Device class", "Infection clusters", "Both detect", "Reference only", "Longroad only", "Neither",
                    "Longroad detection", "Reference detection", "Reference − Longroad (clusters)",
                ],
                rows
            ) + "\n"
    }

    static func acuteGapStageTable(_ set: AcuteGapDiagnostics.SeedSet, panels: [ComparatorGrid.Panel]) -> String {
        var header = ["Furthest step in the window"]
        var columns: [(AcuteGapTally, AcuteGapTally.ClusterGroup, AppleDeviceClass?)] = []
        for panel in panels {
            guard let tally = set.panels[panel] else { continue }
            let devices: [AppleDeviceClass?] = panel == .appleWatch ? acuteGapDevices : [nil]
            for device in devices {
                header.append("\(panel.title): reference only, " + acuteGapDeviceTitle(device))
                columns.append((tally, .referenceOnly, device))
            }
            header.append("\(panel.title): neither")
            columns.append((tally, .neither, nil))
        }
        let stageTitles: [(AcuteGapTally.MissStage, String)] = [
            (.gateWithheld, "Confirmed, but the secondary gate stayed shut"),
            (.notConfirmed, "Over the threshold, never on two consecutive nights"),
            (.neverOverThreshold, "Residuals fed, never over the threshold"),
            (.noResidual, "No residual on any window night"),
            (.inactive, "Confirmation layer not active"),
        ]
        var rows = stageTitles.map { stage, title -> [String] in
            [title] + columns.map { tally, group, device in
                acuteGapCount(tally.stageCount(group, stage, device: device), of: tally.clusterCount(group, device: device))
            }
        }
        rows.append(["Clusters"] + columns.map { tally, group, device in "\(tally.clusterCount(group, device: device))" })
        rows.append(["Of these, a Longroad red within \(AcuteGapDiagnostics.lateRedNights) nights after the window"] + columns.map { tally, group, device in
            device == nil ? acuteGapCount(tally.lateReds[group] ?? 0, of: tally.clusterCount(group)) : "—"
        })
        return table(header, rows) + "\n"
            + "Each step needs the one before it: a residual (the night's sleeping-RHR baseline z, fed unless R1, R3 or a missing "
            + "baseline keeps it out), the statistic over h (× 1.5 on an R0 night, × 1.25 when CLOCK_SHIFT is its only R0 label), a second consecutive over-threshold night "
            + "(confirmation), and the secondary gate (respiratory-rate z ≥ 2, or skin-temperature z ≥ 2 on a night that is not an R4 hot "
            + "night, on the night or the two before). Reference only = clusters the reference rule detects and Longroad misses; neither "
            + "= both miss.\n\n"
    }

    static func acuteGapWithheldTable(_ tally: AcuteGapTally, panel: ComparatorGrid.Panel) -> String {
        let skinTitles: [(AcuteGapTally.SkinStatus, String)] = [
            (.none, "No skin-temperature z"), (.vetoedHotNight, "z ≥ 2 only on R4 hot nights"),
            (.from1_5To2, "Best z 1.5–2"), (.below1_5, "Best z < 1.5"),
        ]
        let respiratoryTitles: [(AcuteGapTally.RespiratoryBin, String)] = [
            (.none, "No respiratory-rate z"), (.below1, "Best respiratory-rate z < 1"), (.from1To1_5, "Best z 1–1.5"),
            (.from1_5To2, "Best z 1.5–2"),
        ]
        let total = tally.withheld.values.reduce(0) { $0 + $1.values.reduce(0, +) }
        var rows = respiratoryTitles.map { bin, title -> [String] in
            let line = tally.withheld[bin] ?? [:]
            return [title] + skinTitles.map { "\(line[$0.0] ?? 0)" } + [acuteGapCount(line.values.reduce(0, +), of: total)]
        }
        rows.append(["All"] + skinTitles.map { status, _ in
            acuteGapCount(tally.withheld.values.reduce(0) { $0 + ($1[status] ?? 0) }, of: total)
        } + ["\(total)"])
        return "\(panel.title) (\(total) withheld reference-only clusters):\n\n"
            + table(["Respiratory rate \\ skin temperature"] + skinTitles.map(\.1) + ["All"], rows) + "\n"
            + "Over the gate's nights at every withheld night of the cluster (the night and the two before). The gate needs one z ≥ 2, so "
            + "no cell here has one that counts; \"only on R4 hot nights\" = skin temperature reached 2 but the acute layer called the "
            + "night hot (skin z ≥ 2, RHR up or HRV down, respiratory-rate z < 1), and the gate does not count a hot night's skin "
            + "temperature (ModelEngine 2.3.0).\n\n"
    }

    static func acuteGapBreakTable(_ set: AcuteGapDiagnostics.SeedSet, panels: [ComparatorGrid.Panel]) -> String {
        let titles: [(AcuteGapTally.ConfirmationBreak, String)] = [
            (.droppedByLabel, "The next night fed no residual: R1 (EXOGENOUS) or R3 (TRANSIENT_IMMUNE)"),
            (.noBaselineZ, "The next night had no baseline z"),
            (.missingNight, "The next night had no sleeping RHR"),
            (.contextMultiplier, "The next night was over h but under h × its R0 multiplier"),
            (.fellBelow, "The next night's statistic fell to h or below"),
            (.windowEnd, "The over-threshold night was the window's last"),
        ]
        var rows = titles.map { kind, title -> [String] in
            [title] + panels.compactMap { set.panels[$0] }.map { acuteGapCount($0.breaks[kind] ?? 0, of: $0.notConfirmed) }
        }
        rows.append(["Clusters with only one over-threshold night"]
            + panels.compactMap { set.panels[$0] }.map { acuteGapCount($0.singleOverThresholdNight, of: $0.notConfirmed) })
        rows.append(["Unconfirmed reference-only clusters"] + panels.compactMap { set.panels[$0] }.map { "\($0.notConfirmed)" })
        return table(["After an over-threshold window night"] + panels.map(\.title), rows) + "\n"
            + "A cluster counts once per kind it shows (not exclusive). Two consecutive observed over-threshold nights confirm; a night "
            + "without a residual between them breaks the run (`UnivariateCUSUM.step`).\n\n"
    }

    static func acuteGapElevatedTable(_ set: AcuteGapDiagnostics.SeedSet, panels: [ComparatorGrid.Panel]) -> String {
        var header = ["Elevated nights (reference rule)"]
        var columns: [AcuteGapTally.ElevatedNights] = []
        for panel in panels {
            guard let tally = set.panels[panel] else { continue }
            for (group, title) in [(AcuteGapTally.ClusterGroup.referenceOnly, "reference only"), (.both, "both detect")] {
                header.append("\(panel.title): \(title)")
                columns.append(tally.elevated[group] ?? AcuteGapTally.ElevatedNights())
            }
        }
        let fateTitles: [(AcuteGapTally.NightFate, String)] = [
            (.fed, "Fed as a residual"), (.fedWithContext, "Fed, on an R0 night (h × 1.25–1.5)"),
            (.exogenous, "Not fed: R1 night (EXOGENOUS)"), (.transientImmune, "Not fed: R3 relabel (TRANSIENT_IMMUNE)"),
            (.noBaselineZ, "Not fed: no baseline z"), (.other, "Not fed: other (calibration)"),
        ]
        var rows: [[String]] = [["Nights"] + columns.map { "\($0.nights)" }]
        rows += fateTitles.map { fate, title in [title] + columns.map { acuteGapCount($0.fates[fate] ?? 0, of: $0.nights) } }
        rows.append(["Fed nights: residual z, median [IQR]"] + columns.map { acuteGapMedian($0.z, 2) })
        rows.append(["Fed nights with z ≥ 2"] + columns.map { acuteGapCount($0.z.filter { $0 >= 2 }.count, of: $0.z.count) })
        rows.append(["Fed nights: h, median [IQR]"] + columns.map { acuteGapMedian($0.threshold, 2) })
        rows.append(["Lagged scale 1.4826 × MAD, bpm, median [IQR]"] + columns.map { acuteGapMedian($0.sigma) })
        rows.append(["RHR − lagged median (nights t−21…t−7), bpm"] + columns.map { acuteGapMedian($0.laggedDeviation) })
        rows.append(["RHR − streaming median (all earlier nights), bpm"] + columns.map { acuteGapMedian($0.streamingDeviation) })
        return table(header, rows) + "\n"
            + "Elevated = a window night on which the reference rule's condition holds (sleeping RHR at least δ above the streaming "
            + "median of all earlier nights), on rows where the confirmation layer is active. Longroad's residual is the same night's "
            + "z against its lagged robust baseline (median and 1.4826 × MAD of nights t−21…t−7, at least 10 valid). Medians are over "
            + "nights, pooled across users.\n\n"
    }

    static func acuteGapVerdictTable(_ tally: AcuteGapTally, panel: ComparatorGrid.Panel) -> String {
        var lines: [(String, AcuteGapTally.WindowVerdicts)] = AcuteGapTally.ClusterGroup.allCases.map { group in
            (acuteGapGroupTitle(group), tally.verdictTotals(group))
        }
        for device in AppleDeviceClass.allCases {
            lines.append(("Reference only, " + acuteGapDeviceTitle(device), tally.verdictTotals(.referenceOnly, device: device)))
            lines.append(("Both detect, " + acuteGapDeviceTitle(device), tally.verdictTotals(.both, device: device)))
        }
        let rows = lines.map { title, verdicts -> [String] in
            [
                title, "\(verdicts.nights)", acuteGapCount(verdicts.exogenous, of: verdicts.nights),
                acuteGapCount(verdicts.hotNight, of: verdicts.nights), acuteGapCount(verdicts.candidate, of: verdicts.nights),
                acuteGapCount(verdicts.context, of: verdicts.nights),
            ]
        }
        return "\(panel.title):\n\n"
            + table(["Clusters", "Window nights", "R1 (no residual that night)", "R4 hot night", "R2 candidate (yellow)", "R0 label"], rows)
            + "\n"
    }

    static func acuteGapGroupTitle(_ group: AcuteGapTally.ClusterGroup) -> String {
        switch group {
        case .both: "Both detect"
        case .referenceOnly: "Reference only"
        case .longroadOnly: "Longroad only"
        case .neither: "Neither"
        }
    }

    static func acuteGapVisibilityTable(_ tally: AcuteGapTally, panel: ComparatorGrid.Panel) -> String {
        let rows = acuteGapDevices.map { device -> [String] in
            let v = tally.visibilityTotals(device: device)
            return [
                acuteGapDeviceTitle(device), "\(v.infectionWindows)", acuteGapCount(v.windowsWithRespiratory, of: v.infectionWindows),
                acuteGapCount(v.windowsWithSkin, of: v.infectionWindows), acuteGapCount(v.windowsWithVetoedSkinOnly, of: v.infectionWindows),
                acuteGapCount(v.windowsWithEvidence, of: v.infectionWindows), percent1(share(v.nullNightsWithRespiratory, of: v.nullNights)),
                percent1(share(v.nullNightsWithSkin, of: v.nullNights)), percent1(share(v.nullNightsWithEvidence, of: v.nullNights)),
            ]
        }
        return "\(panel.title):\n\n"
            + table(
                [
                    "Device class", "Infection windows", "With respiratory-rate z ≥ 2", "With skin z ≥ 2 (not a hot night)",
                    "Skin z ≥ 2 only on hot nights", "With either (gate evidence)", "Null nights: gate open by respiratory rate",
                    "Null nights: by skin", "Null nights: gate open",
                ],
                rows
            ) + "\n"
            + "Infection windows: any night of the window (first night to last + 2) in the acute run. Null nights: the null run's "
            + "exposure nights (confirmation layer active), with the gate's evidence on the night or the two before, as the gate reads "
            + "it; the share is how often the gate would let a confirmation through by chance.\n\n"
    }

    static func acuteGapLadderTable(_ tally: AcuteGapTally, panel: ComparatorGrid.Panel) -> String {
        let production = tally.ladder[.production] ?? AcuteGapTally.LadderTally()
        let referenceOnly = tally.clusterCount(.referenceOnly)
        let rows = AcuteGapDiagnostics.Rung.allCases.map { rung -> [String] in
            let ladder = tally.ladder[rung] ?? AcuteGapTally.LadderTally()
            let rateChange = ladder.redEventRate.flatMap { rate in production.redEventRate.map { rate - $0 } }
            let detectionChange = ladder.infections.rate.flatMap { rate in production.infections.rate.map { rate - $0 } }
            return [
                rung.title, fixed(ladder.redEventRate), rateChange.map { ($0 >= 0 ? "+" : "−") + fixed(abs($0)) } ?? "—",
                percent1(ladder.infections.rate) + " (\(ladder.infections.detected)/\(ladder.infections.total))",
                detectionChange.map { ($0 >= 0 ? "+" : "−") + fixed(abs($0) * 100, 1) + " pts" } ?? "—",
                "\(ladder.recoveredReferenceOnly)/\(referenceOnly)",
                percent1(ladder.precision) + " (\(ladder.acuteRedEventsInInfection)/\(ladder.acuteRedEvents))",
            ]
        }
        return "\(panel.title):\n\n"
            + table(
                [
                    "Confirmation layer", "Red events / active person-year (null)", "vs production", "Infection detection",
                    "vs production", "Reference-only clusters now detected", "Alert precision",
                ],
                rows
            ) + "\n"
            + "Each row recomputes Longroad's confirmation layer offline on the same traces (`AcuteGapDiagnostics.redRows`) with one part "
            + "removed; the acute rules R0–R4, the baseline z and h are the trace's. Production reproduces the engine (run information). "
            + "These are removals to locate the loss, not candidate rules: none is proposed, and the null run here has no "
            + "infection-like look-alike but drinking, training, luteal nights, travel and hot nights.\n\n"
    }

    static func acuteGapFalseRedTable(_ set: AcuteGapDiagnostics.SeedSet, panels: [ComparatorGrid.Panel]) -> String {
        let present = panels.compactMap { panel in set.panels[panel].map { (panel: panel, tally: $0) } }
        var header = ["Null red nights"]
        for (panel, _) in present {
            header += ["\(panel.title): Longroad", "\(panel.title): " + acuteGapReferenceTitle(panel)]
        }
        typealias Reds = AcuteGapTally.FalseReds
        func cells(_ longroad: (Reds) -> String, _ reference: (Reds) -> String) -> [String] {
            present.flatMap { [longroad($0.tally.falseReds), reference($0.tally.falseReds)] }
        }
        func shares(_ longroad: @escaping (Reds) -> Int, _ reference: @escaping (Reds) -> Int) -> [String] {
            cells({ acuteGapCount(longroad($0), of: $0.longroadNights) }, { acuteGapCount(reference($0), of: $0.referenceNights) })
        }
        let rates = present.flatMap { panel, tally -> [String] in
            let reference = ComparatorArm.nightSignal(AcuteGapDiagnostics.reference(panel))
            return [fixed(tally.comparator[.longroad].redEventRate), fixed(tally.comparator[reference].redEventRate)]
        }
        let rows: [[String]] = [
            ["Red nights"] + cells({ "\($0.longroadNights)" }, { "\($0.referenceNights)" }),
            ["Red events / active person-year (merged over 7 rows)"] + rates,
            ["Gate evidence: respiratory rate only"] + shares({ $0.longroadRespiratoryOnly }, { $0.referenceRespiratoryOnly }),
            ["Gate evidence: skin temperature only"] + shares({ $0.longroadSkinOnly }, { $0.referenceSkinOnly }),
            ["Gate evidence: both"] + shares({ $0.longroadBoth }, { $0.referenceBoth }),
            ["No gate evidence (the gate would stay shut)"] + shares(
                { $0.longroadNights - $0.longroadRespiratoryOnly - $0.longroadSkinOnly - $0.longroadBoth },
                { $0.referenceNights - $0.referenceRespiratoryOnly - $0.referenceSkinOnly - $0.referenceBoth }
            ),
            ["Longroad's statistic over its threshold that night"] + shares({ $0.longroadNights }, { $0.referenceLongroadOver }),
            ["An R1 night (feeds Longroad no residual)"] + cells({ _ in "—" }, { acuteGapCount($0.referenceExogenous, of: $0.referenceNights) }),
            ["An R0 label that night"] + shares({ $0.longroadContext }, { $0.referenceContext }),
            ["Drinking on 2 or more of the night and the 3 before"]
                + shares({ $0.longroadMultiNightDrinking }, { $0.referenceMultiNightDrinking }),
        ]
        return table(header, rows) + "\n"
            + "Null run, nights on which each rule is red (the reference rule stays red while its condition holds; Longroad's red is "
            + "the night its confirmation fires). Gate evidence on the night or the two before, as Longroad's gate reads it. The "
            + "look-alike shares of all exposure nights are in table 38.AC4 (drinking on 2 or more nights: 27%).\n\n"
    }

    static func acuteGapNotes() -> String {
        var out = "### AG10. What the diagnosis can and cannot say\n\n"
        out += "- The populations and the infections are synthetic. An injected infection raises respiratory rate by 0.8–2.0 rpm and "
            + "skin temperature by 0.3–0.8 °C at its peak, and the Apple path adds 0.8 rpm of nightly respiratory-rate noise and "
            + "0.25 °C of wrist-temperature noise, assumptions without PSG validation (`AppleMeasurementParameters`, evidence [L]). The "
            + "gate's losses on Apple data scale with those assumptions.\n"
        out += "- Wear is forced on the three nights around each injected cluster, so missing nights inside a window are not measured "
            + "here (they still thin the lagged baseline). The lab has no heart-rate coverage model, so DQ-1's coverage gate cannot be "
            + "replayed.\n"
        out += "- The removals in AG8 recompute only the confirmation layer; R1–R4 and the residuals' baseline stay the trace's. A "
            + "removal's red-event rate is its cost on this null population, which has drinking, training, luteal nights, travel and "
            + "hot nights but no other infection-like look-alike (no vaccine-only null, no short-sleep label).\n"
        out += "- The device columns split the same people on both panels, so a difference that also shows on WHOOP-format data belongs "
            + "to the people who drew that watch, not to the watch.\n"
        out += "- Since phase 7 Task 15 the engine judges a night whose only R0 label is CLOCK_SHIFT against h × 1.25. This diagnosis "
            + "follows the engine (`AcuteGapDiagnostics.contextMultiplier`; the run information checks it run by run). `CUSUMVariant` "
            + "(table H) and `DayTrace.isOverThreshold` still use 1.5 on every R0 night, so their production rows can differ from the "
            + "engine on a few runs; they are left as they are, because changing them would change existing sections.\n"
        out += "- No decision follows. Any change to the acute layer is an engine output change: it needs a preregistration committed "
            + "before its replay, Roger's decision, a ModelEngine version bump and new fingerprints.\n\n"
        return out
    }
}
