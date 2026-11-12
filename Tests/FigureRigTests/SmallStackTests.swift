import Foundation
import Testing
@testable import FigureRig

/// The deepest path of the action player, on small stacks. On Apple platforms Swift Testing runs each test on one of Swift
/// concurrency's worker threads, whose stacks are 512 KB (the Mac's crash report: 544 KB with its guard), and an unoptimized
/// build gives every temporary copy of a value its own stack slot, so a large value copied at many call sites makes a large
/// frame. The Mac round on `e0c0d134` (12 November 2026) died with SIGBUS in `SceneAnimationHoldTests.meshHold()`: a stretch at
/// a focus session's end (`RigPoseSource.Stretch`, SceneRendering, Mac only) started its clip, sized the clip's fade out from
/// its last still (`FigureActionPlayer.fadeOut(for:next:front:)` → `still(_:at:front:)` → `stillFrame` →
/// `StillEvaluation.pose(at:upto:)`, which poses the clip again up to an effector to capture where its activation began), and
/// the stack ran out in `FigureActionPlayer.origin`. Here the same player runs that path on Linux, on a thread of its own:
/// once with its stack measured, against a budget that leaves the rest of a worker stack to the frames above the player
/// (the pose source, its caches and the test harness), and once on a 512 KB stack, as the Mac runs it.
@Suite("Small stacks: the focus-end stretch on 512 KB threads")
struct SmallStackTests {

    /// The most stack the stretch's player may take below its caller, in bytes. Measured on 12 November 2026 (Linux x86-64,
    /// unoptimized, as `swift build` builds the tests): 369,264 bytes on every body before the fix, 101,776 after it. The rest
    /// of a 512 KB worker stack is for the frames above the player: on the Mac's crashing thread the pose source's own
    /// (`RigPoseSource.Caches` and the stretch around the player: about 150 KB before the fix and 50 KB after it, measured the
    /// same way from SceneRendering compiled against the type-check stubs), the test's and Swift Testing's.
    /// On Darwin the budget is wider (arm64 frames are estimated within a few per cent of x86-64's, but not measured here): the
    /// Mac's own guard is SceneRenderingTests running this path on 512 KB workers; this test's job there is the 512 KB run.
    #if canImport(Darwin)
    static let budget = 224 * 1024
    #else
    static let budget = 128 * 1024
    #endif

    /// The bodies the app draws: the reference figure and the two ages painted after him.
    static let bodies: [String] = ["young", "middle", "old"]

    /// The app's stretch at a focus session's end (SceneRendering's bundled `figure-clip-stretch.json`, the frozen stretch
    /// `RigPoseSource` plays).
    static func stretchClip() throws -> FigureClip {
        let url = ClipFixture.repository.appendingPathComponent("Sources/SceneRendering/Resources/figure-clip-stretch.json")
        return try FigureClip(json: Data(contentsOf: url))
    }

    /// What `RigPoseSource.Stretch` does with its player, on `body`: standing with the stretch queued and the walk asked for
    /// after it (`Stretch.player`, the source's seed 1 and strip tolerance 3), advanced at most a second a call
    /// (`Stretch.run`) through the stretch and into the walk, each second drawn as strips and as a mesh frame. The first step
    /// starts the stretch and sizes its fades from its stills: the Mac's crash.
    static func playStretch(_ clip: FigureClip, body: FigureBody) -> Int {
        var player = FigureActionPlayer(parameters: WalkParameters(), clips: FigureClipLibrary([clip]), seed: 1, stripTolerance: 3, body: body)
        player.play(clip: clip.name)
        player.startWalking()
        var strips = 0
        var time = 0.0
        while time < clip.duration + 2 {
            time = min(clip.duration + 2, time + 1)
            player.advance(to: time)
            strips += player.pose().stripCount + player.meshFrame().items.count
        }
        return strips
    }

    @Test("the focus-end stretch takes less than its budget of stack on every body, and runs on a 512 KB thread", arguments: bodies)
    func stretchFitsWorkerStacks(_ id: String) throws {
        let body = try #require(FigureBody.bundled(id), "no bundled body \(id)")
        let clip = try Self.stretchClip()
        let drawn = Locked(0)
        let used = StackProbe.bytesUsed { drawn.value = Self.playStretch(clip, body: body) }
        #expect(drawn.value > 0)
        #expect(used > 8 * 1024, "\(id): the probe saw the stack used (\(used) bytes)")
        #expect(used <= Self.budget, "\(id): the stretch's player used \(used / 1024) KB of stack, over its budget of \(Self.budget / 1024) KB")
        // As the Mac runs it: a stack that is too small ends the test process here (SIGSEGV on Linux, SIGBUS on the Mac).
        let again = Locked(0)
        StackProbe.run(stackSize: 512 * 1024) { again.value = Self.playStretch(clip, body: body) }
        #expect(again.value == drawn.value)
    }

    @Test("the values copied from frame to frame on this path stay small inline (unoptimized builds copy them at every call)")
    func smallValues() {
        // 12 November 2026, before → after (64-bit): the action player 1,120 → 256 bytes, the walking rig 1,776 → 136, a playable
        // clip 440 → a reference (a final class, as the still's evaluation is now: it was a 1,656-byte struct), the evaluation's
        // result 576 → a reference (an indirect enum); the target spaces the evaluation keeps instead of the player are 56.
        let reference = MemoryLayout<AnyObject>.size
        #expect(MemoryLayout<FigureActionPlayer>.size <= 320, "the action player: \(MemoryLayout<FigureActionPlayer>.size) bytes")
        #expect(MemoryLayout<FigureRig>.size <= 192, "the walking rig: \(MemoryLayout<FigureRig>.size) bytes")
        #expect(MemoryLayout<PlayableClip>.size == reference && MemoryLayout<StillEvaluation>.size == reference)
        #expect(MemoryLayout<StillEvaluation.Result>.size <= 2 * reference, "a still's result: \(MemoryLayout<StillEvaluation.Result>.size) bytes")
        #expect(MemoryLayout<TargetSpaces>.size <= 64, "the target spaces: \(MemoryLayout<TargetSpaces>.size) bytes")
    }
}

/// A value one thread writes and another reads after waiting for it (`StackProbe` signals after the write).
final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Value

    init(_ value: Value) {
        stored = value
    }

    var value: Value {
        get {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            stored = newValue
        }
    }
}

/// Running work on a thread of its own with a stack of a given size, and measuring how much of it the work used.
enum StackProbe {
    /// What the stack below the measuring frame is painted with before the work runs.
    static let pattern: UInt64 = 0x5A5A_A5A5_5A5A_A5A5

    /// Runs `work` on a new thread whose stack is `stackSize` bytes and waits for it. Work that needs more stack overflows it:
    /// the test process dies.
    static func run(stackSize: Int, _ work: @escaping @Sendable () -> Void) {
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            work()
            done.signal()
        }
        thread.stackSize = stackSize
        thread.start()
        done.wait()
    }

    /// The bytes of stack `work` used below the frame that called it, measured on a new thread with a large stack: `paint`
    /// bytes below the measuring frame are painted with `pattern` first, and after `work` returns the deepest word it changed
    /// gives the depth. The thread's stack (4 MB) is far larger than the painted part, which also leaves room above the
    /// thread's own start frames, so painting stays inside it.
    static func bytesUsed(paint: Int = 3 << 20, _ work: @escaping @Sendable () -> Void) -> Int {
        let used = Locked(0)
        run(stackSize: 4 << 20) { used.value = measure(paint: paint, work) }
        return used.value
    }

    @inline(never)
    private static func measure(paint: Int, _ work: () -> Void) -> Int {
        var marker = 0
        let here: UInt = withUnsafeMutablePointer(to: &marker) { UInt(bitPattern: $0) }
        // Painting starts 16 KB below this frame, out of reach of this frame and of what painting itself calls.
        let high: UInt = (here - 16 * 1024) & ~UInt(7)
        let low: UInt = high - UInt(paint)
        let words: Int = paint / 8
        guard let bottom = UnsafeMutableRawPointer(bitPattern: low) else { return 0 }
        bottom.initializeMemory(as: UInt64.self, repeating: pattern, count: words)
        work()
        var untouched = 0
        while untouched < words && bottom.load(fromByteOffset: untouched * 8, as: UInt64.self) == pattern {
            untouched += 1
        }
        return Int(here - (low + UInt(untouched * 8)))
    }
}
