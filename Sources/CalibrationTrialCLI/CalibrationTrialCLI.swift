import CalibrationTrial
import Foundation

/// `CalibrationTrialCLI`: the LP6 trial analysis on plaintext exports or synthetic participants (Linux and Mac). The Markdown report
/// goes to standard output; errors and usage to standard error. Exit codes: 0 success or usage, 1 a manifest or source failure, 2 an
/// argument error. Copied stores and encrypted exports are read by `lr-inspect lp6` (macOS).
@main
struct CalibrationTrialCLI {
    static func main() async {
        let program = "CalibrationTrialCLI"
        do {
            let arguments = try TrialCommand.parse(Array(CommandLine.arguments.dropFirst()))
            let report = try await TrialCommand.run(arguments)
            FileHandle.standardOutput.write(Data(report.utf8))
        } catch TrialCommand.Failure.help {
            FileHandle.standardOutput.write(Data((TrialCommand.usage(program) + "\n").utf8))
        } catch TrialCommand.Failure.usage(let message) {
            FileHandle.standardError.write(Data("\(program): \(message)\n\n\(TrialCommand.usage(program))\n".utf8))
            exit(2)
        } catch {
            FileHandle.standardError.write(Data("\(program): \(error)\n".utf8))
            exit(1)
        }
    }
}
