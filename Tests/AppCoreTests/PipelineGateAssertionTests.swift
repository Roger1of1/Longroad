import Foundation
import Synchronization
import Testing
@testable import AppCore

/// D9 (8 November 2026): every pass the gate admits holds a background-task assertion from its admission to its release, after the
/// work it holds; a pass refused on the second admission check ends its assertion at once.
@Suite("Pipeline gate: a background-task assertion per pass (D9)", .serialized)
struct PipelineGateAssertionTests {

    /// Counts the assertions begun and ended.
    final class FakeAssertions: PipelineAssertionProviding {
        private let counts = Mutex<(begun: Int, ended: Int)>((0, 0))
        var begun: Int { counts.withLock { $0.begun } }
        var ended: Int { counts.withLock { $0.ended } }

        func beginAssertion(named name: String) -> (any PipelineAssertion)? {
            counts.withLock { $0.begun += 1 }
            return Assertion(owner: self)
        }

        func noteEnd() {
            counts.withLock { $0.ended += 1 }
        }
    }

    final class Assertion: PipelineAssertion {
        let owner: FakeAssertions

        init(owner: FakeAssertions) {
            self.owner = owner
        }

        func end() {
            owner.noteEnd()
        }
    }

    /// Numbers the admission checks.
    final class CheckCounter: Sendable {
        private let count = Mutex(0)

        func next() -> Int {
            count.withLock { value in
                value += 1
                return value
            }
        }
    }

    @Test("Admission begins one; the release ends it only after the work the pass holds; a drained gate has ended it")
    func heldUntilTheHeldWorkEnds() async throws {
        let gate = PipelineGate(handoverTimeout: 1)
        let assertions = FakeAssertions()
        gate.installBackgroundAssertions(assertions)
        let generation = gate.issueGeneration()
        let pass = try #require(await gate.enter(generation: generation))
        #expect(assertions.begun == 1 && assertions.ended == 0)

        let finish = TestFlag(false)
        pass.hold(Task {
            while !finish.isOn { try? await Task.sleep(for: .milliseconds(5)) }
        })
        gate.release(pass)
        #expect(await gate.drain(timeout: 0.1) == false, "the held work is still running")
        #expect(assertions.ended == 0, "so the assertion is still held")

        finish.set(true)
        #expect(await gate.drain(timeout: 2))
        #expect(assertions.begun == 1 && assertions.ended == 1)
    }

    @Test("A pass refused on the second admission check ends its assertion at once; a refusal before any pass begins none")
    func refusedPassEndsItsAssertion() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let assertions = FakeAssertions()
        gate.installBackgroundAssertions(assertions)
        let checks = CheckCounter()
        // Admits on the first check, refuses on the second: the pass was taken in between.
        gate.installAdmission { checks.next() == 1 }
        let generation = gate.issueGeneration()
        guard case .paused = await gate.admit(generation: generation) else {
            Issue.record("the second check refuses")
            return
        }
        #expect(assertions.begun == 1 && assertions.ended == 1)

        // Every check refuses now: no pass, no assertion.
        guard case .paused = await gate.admit(generation: generation) else {
            Issue.record("refused")
            return
        }
        #expect(assertions.begun == 1)
        #expect(await gate.drain(timeout: 0.1))
    }

    @Test("perform holds one for its body; without a provider nothing is begun and passes work as before")
    func performAndNoProvider() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let assertions = FakeAssertions()
        gate.installBackgroundAssertions(assertions)
        _ = gate.issueGeneration()
        let during = await gate.perform { assertions.begun - assertions.ended }
        #expect(during == 1, "one assertion held while the body ran")
        #expect(await gate.drain(timeout: 2))
        #expect(assertions.begun == 1 && assertions.ended == 1)

        let plain = PipelineGate(handoverTimeout: 1)
        let generation = plain.issueGeneration()
        let pass = await plain.enter(generation: generation)
        #expect(pass != nil)
        if let pass { plain.release(pass) }
        #expect(await plain.drain(timeout: 2))
    }
}
