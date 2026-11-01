import Foundation

/// The expected value of a bitwise fingerprint on this platform's C math library (TS-4, research report of 1 November 2026,
/// `docs/research/2026-11-01-backend-and-prediction-research.md`, "Testing and determinism").
///
/// Bitwise fingerprints hash the bit patterns of an engine's doubles. The engines call `exp`, `log`, `sin`, `cos`, `lgamma` and
/// `erfc` from the platform's libm (and the seeded normal generator calls `log` and `cos`). Darwin's libm and glibc round some
/// results differently in the last place, so the same source gives different bits on the two platforms (blocker B3).
///
/// - The **macOS (Darwin) value is the authority.** It is the value an engine version is pinned with, official replay numbers
///   come from macOS, and a change to it needs the version and fingerprint discipline of `CLAUDE.md`. iOS, watchOS and every
///   other Apple platform use it too.
/// - The **Linux (glibc) value only guards the Linux check** against Linux-side regressions between Mac rounds. It was computed
///   on Linux from a source whose macOS value is the one beside it, and it never decides an engine's output: when an engine's
///   output changes, the macOS value is re-pinned on a Mac and the Linux value is recomputed from the same source.
///   The values were computed with Swift 6.2.4 on Ubuntu 24.04 (glibc 2.39, x86_64 with FMA; glibc picks its FMA code paths when
///   the CPU has them), the image `tools/linux-check/setup-swift.sh` installs. Another glibc or CPU may round differently again.
///
/// The decisions these fingerprints feed (tiers, flags, alerts, weather) must agree on both platforms; tests that pin them use
/// one platform-independent value (`EngineDecisions` in ModelEngineTests, the weather timelines in SceneEngineTests).
public enum PlatformFingerprint {
    /// `macOS` on Apple platforms, `linux` on Linux.
    public static func expected<Value>(macOS: Value, linux: Value) -> Value {
        #if os(Linux)
        linux
        #else
        macOS
        #endif
    }
}
