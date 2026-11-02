import Foundation

/// The trial manifest: what the analyst writes for one run (docs/plans/2026-10-31-lp6-trial-analysis.md has an example). Dates are
/// ISO 8601 with an offset ("2026-11-02T09:00:00+08:00" or "…Z"); relative paths are read from the manifest's folder.
public struct TrialManifest: Decodable, Sendable, Equatable {

    public struct Block: Decodable, Sendable, Equatable {
        public let id: String
        public let sceneVersions: [String]
        public let start: String?
        public let end: String?
    }

    public struct Lock: Decodable, Sendable, Equatable {
        public let commit: String
        public let lambda: Double
        public let divergentShareLevel: Double
        public let targetParticipants: Int
        public let targetHeldOut: Int?
        public let declaredEffect: Double?
    }

    /// One participant: a study id, the enrolment instant and exactly one data source. `store` (a copied store folder) and
    /// `encryptedExport` (with the passphrase in the environment variable `passphraseEnvironment`) are read by `lr-inspect lp6` on
    /// the Mac; `export` (an export's plaintext JSON) is read anywhere.
    public struct Participant: Decodable, Sendable, Equatable {
        public let studyID: String
        public let enrolledAt: String
        public let store: String?
        public let export: String?
        public let encryptedExport: String?
        public let passphraseEnvironment: String?
    }

    /// The allocation seed committed with the accepted protocol, as hexadecimal text (section 9).
    public let allocationSeed: String
    public let block: Block
    public let developmentCutoff: String?
    public let asOf: String?
    public let lock: Lock?
    public let participants: [Participant]

    public static func read(_ url: URL) throws -> TrialManifest {
        try JSONDecoder().decode(TrialManifest.self, from: Data(contentsOf: url))
    }
}

/// The command shared by `CalibrationTrialCLI` and `lr-inspect lp6`: argument parsing, the manifest's plan, reading the
/// participants and the report text. The host passes a loader for the sources it can open (stores and encrypted exports need
/// macOS); plaintext exports are read here.
public enum TrialCommand {

    public enum Mode: String, Sendable, Equatable {
        case development
        case final
        case synthetic
    }

    public struct Arguments: Sendable, Equatable {
        public var mode: Mode
        public var manifest: String?
        public var participants = 12
        public var days = 49
    }

    public enum Failure: Error, Equatable, CustomStringConvertible {
        case help
        case usage(String)
        case manifest(String)
        case source(String)

        public var description: String {
            switch self {
            case .help: "help"
            case .usage(let text), .manifest(let text), .source(let text): text
            }
        }
    }

    public static func usage(_ program: String) -> String {
        """
        Usage: \(program) development <manifest.json>
               \(program) final <manifest.json>
               \(program) synthetic [--participants N] [--days D]

        LP6 personal-calibration trial analysis (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md; how to run it:
        docs/plans/2026-10-31-lp6-trial-analysis.md). Prints a Markdown report on standard output.

          development   section 9 step 1: λ selection, the paired-difference SD and missingness on the development cohort's
                        development periods. No contrast means, no promotion statistics.
          final         section 9 step 3: every metric of section 7 on the final-evaluation data, the promotion rule of section 13
                        and the stability report of section 14. Refuses to run without the manifest's "lock" (the interim
                        amendment: commit, lambda, divergentShareLevel, targetParticipants); reports counts only until the
                        confirmation size is reached.
          synthetic     both analyses on synthetic participants made through the real SceneEngine path (\(TrialSynthetic.self)),
                        with a synthetic lock: a check of the analysis, never trial data.

        Analysis version: \(TrialConstants.version).
        """
    }

    public static func parse(_ arguments: [String]) throws -> Arguments {
        guard let first = arguments.first else { throw Failure.usage("missing the mode (development, final or synthetic)") }
        if first == "-h" || first == "--help" { throw Failure.help }
        guard let mode = Mode(rawValue: first) else { throw Failure.usage("unknown mode \(first)") }
        var parsed = Arguments(mode: mode)
        var iterator = arguments.dropFirst().makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "-h", "--help":
                throw Failure.help
            case "--participants", "--days":
                guard mode == .synthetic, let value = iterator.next(), let number = Int(value), number > 0 else {
                    throw Failure.usage("\(argument) takes a positive number and only with synthetic")
                }
                if argument == "--days" { parsed.days = number } else { parsed.participants = number }
            default:
                guard mode != .synthetic, !argument.hasPrefix("-"), parsed.manifest == nil else {
                    throw Failure.usage("unexpected argument \(argument)")
                }
                parsed.manifest = argument
            }
        }
        if mode != .synthetic, parsed.manifest == nil { throw Failure.usage("\(mode.rawValue) needs a manifest") }
        return parsed
    }

    /// Reads a participant the host can open (stores, encrypted exports); nil when the host cannot read that kind of source.
    public typealias Loader = @Sendable (TrialManifest.Participant, _ enrolledAt: Date, _ base: URL) async throws -> TrialParticipantData?

    public static func run(_ arguments: Arguments, loader: Loader? = nil) async throws -> String {
        switch arguments.mode {
        case .synthetic:
            return synthetic(participants: arguments.participants, days: arguments.days)
        case .development, .final:
            let url = URL(fileURLWithPath: arguments.manifest ?? "")
            let manifest: TrialManifest
            do {
                manifest = try TrialManifest.read(url)
            } catch {
                throw Failure.manifest("cannot read the manifest \(url.path): \(error)")
            }
            let plan = try plan(manifest)
            let participants = try await read(manifest, base: url.deletingLastPathComponent(), loader: loader)
            if arguments.mode == .development {
                return TrialReportText.markdown(TrialDevelopmentAnalysis.run(plan: plan, participants: participants))
            }
            do {
                return TrialReportText.markdown(try TrialFinalAnalysis.run(plan: plan, participants: participants))
            } catch let refusal as TrialFinalAnalysis.Refusal {
                throw Failure.manifest(refusal.description)
            }
        }
    }

    public static func plan(_ manifest: TrialManifest) throws -> TrialPlan {
        guard let seed = TrialAllocation.bytes(hex: manifest.allocationSeed) else {
            throw Failure.manifest("allocationSeed must be hexadecimal text with an even number of digits")
        }
        guard !manifest.block.sceneVersions.isEmpty else { throw Failure.manifest("block.sceneVersions must name the block's SceneEngine versions") }
        let block = TrialPlan.Block(
            id: manifest.block.id, sceneVersions: Set(manifest.block.sceneVersions), start: try date(manifest.block.start, "block.start"),
            end: try date(manifest.block.end, "block.end")
        )
        let lock = manifest.lock.map {
            TrialPlan.Lock(
                commit: $0.commit, lambda: $0.lambda, divergentShareLevel: $0.divergentShareLevel, targetParticipants: $0.targetParticipants,
                targetHeldOut: $0.targetHeldOut, declaredEffect: $0.declaredEffect
            )
        }
        return TrialPlan(
            allocationSeed: seed, block: block, developmentCutoff: try date(manifest.developmentCutoff, "developmentCutoff"),
            asOf: try date(manifest.asOf, "asOf"), lock: lock
        )
    }

    static func read(_ manifest: TrialManifest, base: URL, loader: Loader?) async throws -> [TrialParticipantData] {
        var result: [TrialParticipantData] = []
        for participant in manifest.participants {
            guard let enrolledAt = try date(participant.enrolledAt, "enrolledAt of \(participant.studyID)") else {
                throw Failure.manifest("enrolledAt of \(participant.studyID) is missing")
            }
            let sources = [participant.store, participant.export, participant.encryptedExport].compactMap { $0 }
            guard sources.count == 1 else {
                throw Failure.manifest("\(participant.studyID): give exactly one of store, export, encryptedExport")
            }
            if let export = participant.export {
                let url = resolve(export, base: base)
                do {
                    result.append(try TrialExportReader.participant(
                        plaintext: Data(contentsOf: url), studyID: participant.studyID, enrolledAt: enrolledAt, source: "export \(export)"
                    ))
                } catch {
                    throw Failure.source("\(participant.studyID): cannot read the export \(url.path): \(error)")
                }
                continue
            }
            guard let loader, let data = try await loader(participant, enrolledAt, base) else {
                throw Failure.source("\(participant.studyID): stores and encrypted exports are read by `lr-inspect lp6` on the Mac")
            }
            result.append(data)
        }
        return result
    }

    public static func resolve(_ path: String, base: URL) -> URL {
        path.hasPrefix("/") ? URL(fileURLWithPath: path) : base.appendingPathComponent(path)
    }

    static func date(_ text: String?, _ field: String) throws -> Date? {
        guard let text else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        guard let date = formatter.date(from: text) else { throw Failure.manifest("\(field) is not an ISO 8601 instant: \(text)") }
        return date
    }

    // MARK: - Synthetic run

    /// Both analyses on `TrialSynthetic.population`: the development analysis selects λ, a synthetic lock takes it (commit
    /// "synthetic", divergent-share level 10 %, confirmation size half the population), then the final analysis runs.
    public static func synthetic(participants: Int, days: Int) -> String {
        let data = TrialSynthetic.population(count: participants, days: days).map { TrialSynthetic.generate($0).participant }
        let development = TrialDevelopmentAnalysis.run(plan: TrialSynthetic.plan(), participants: data)
        let lock = TrialPlan.Lock(
            commit: "synthetic", lambda: development.selected?.lambda ?? 1, divergentShareLevel: 0.1,
            targetParticipants: max(1, participants / 2), declaredEffect: -0.1
        )
        let final = (try? TrialFinalAnalysis.run(plan: TrialSynthetic.plan(lock: lock), participants: data))
        return "<!-- Synthetic participants (TrialSynthetic): a check of the analysis, not trial data. -->\n\n"
            + TrialReportText.markdown(development) + "\n" + (final.map { TrialReportText.markdown($0) } ?? "")
    }
}
