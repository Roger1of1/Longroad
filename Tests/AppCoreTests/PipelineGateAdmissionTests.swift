import Foundation
import Testing
@testable import AppCore

/// 代际闸的准入与排空（阶段 5 B 线：权益锁定 R-P5-B5，数据删除先停流水线 R-P5-B12）。
@Suite("代际闸：准入与排空", .serialized)
struct PipelineGateAdmissionTests {

    @Test("没装准入：恒放行（与之前逐位相同）")
    func noAdmissionAlwaysAdmits() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let generation = gate.issueGeneration()
        let pass = await gate.enter(generation: generation)
        #expect(pass != nil)
        if let pass { gate.release(pass) }
        #expect(await gate.admits(generation: generation))
    }

    @Test("准入拒绝：不发通行证、不计在飞（排空立刻完成）；放行后照常")
    func pausedDoesNotCountAsActive() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let open = TestFlag(false)
        gate.installAdmission { open.isOn }
        let generation = gate.issueGeneration()
        guard case .paused = await gate.admit(generation: generation) else {
            Issue.record("准入拒绝应为 paused")
            return
        }
        #expect(await gate.admits(generation: generation) == false)
        #expect(await gate.drain(timeout: 0.1))
        open.set(true)
        guard case .pass(let pass) = await gate.admit(generation: generation) else {
            Issue.record("放行后应拿到通行证")
            return
        }
        gate.release(pass)
    }

    @Test("被取代优先于准入：旧代永远 superseded，场景入口也不放行")
    func supersededGenerationIsRefused() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let old = gate.issueGeneration()
        _ = gate.issueGeneration()
        guard case .superseded = await gate.admit(generation: old) else {
            Issue.record("旧代应为 superseded")
            return
        }
        #expect(await gate.admits(generation: old) == false)
    }

    @Test("排空：等在飞的通行证与它持有的限时任务都结束才返回 true")
    func drainWaitsForHeldWork() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let generation = gate.issueGeneration()
        guard let pass = await gate.enter(generation: generation) else {
            Issue.record("应放行")
            return
        }
        let finished = TestFlag(false)
        let held = Task {
            try? await Task.sleep(for: .milliseconds(200))
            finished.set(true)
        }
        pass.hold(held)
        gate.release(pass)
        #expect(await gate.drain(timeout: 5))
        #expect(finished.isOn, "排空返回时持有的任务已结束")
    }

    @Test("排空有上限：挂住的通行证到时返回 false")
    func drainTimesOut() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let generation = gate.issueGeneration()
        guard let pass = await gate.enter(generation: generation) else {
            Issue.record("应放行")
            return
        }
        #expect(await gate.drain(timeout: 0.1) == false)
        gate.release(pass)
        #expect(await gate.drain(timeout: 5))
    }

    @Test("等交接的进入醒来时再问一次准入：等的时候锁了就不跑、通行证当场交还")
    func waiterRechecksAdmission() async {
        let gate = PipelineGate(handoverTimeout: 5)
        let open = TestFlag(true)
        gate.installAdmission { open.isOn }
        let old = gate.issueGeneration()
        guard let oldPass = await gate.enter(generation: old) else {
            Issue.record("旧代应放行")
            return
        }
        let new = gate.issueGeneration()
        let waiting = Task { await gate.admit(generation: new) }
        try? await Task.sleep(for: .milliseconds(100))
        open.set(false)
        gate.release(oldPass)
        guard case .paused = await waiting.value else {
            Issue.record("醒来时准入已拒绝，应为 paused")
            return
        }
        #expect(await gate.drain(timeout: 1), "交还之后没有在飞的通行证")
    }

    @Test("perform：放行时在当前这一代里跑，拒绝时不跑")
    func performRespectsAdmission() async {
        let gate = PipelineGate(handoverTimeout: 1)
        let open = TestFlag(false)
        gate.installAdmission { open.isOn }
        let ran = TestFlag(false)
        #expect(await gate.perform { ran.set(true) } == nil)
        #expect(!ran.isOn)
        open.set(true)
        #expect(await gate.perform { ran.set(true) } != nil)
        #expect(ran.isOn)
    }
}
