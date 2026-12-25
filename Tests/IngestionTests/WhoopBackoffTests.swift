import Foundation
import Testing
import WhoopClient
@testable import Ingestion

/// 阶段 5 C 线（裁定 R-P5-C5）：指数退避 + 确定性的按安装抖动。
@Suite("WHOOP 退避与抖动")
struct WhoopBackoffTests {

    @Test("确定性：同一安装种子、同一序号永远同一个等待；不同安装各不相同（抖动把同时被限流的装机散开）")
    func deterministicPerInstall() {
        let a = WhoopBackoff(installSeed: 20_260_924)
        let again = WhoopBackoff(installSeed: 20_260_924)
        #expect(a == again)
        for n in 1...8 {
            #expect(a.gateDelay(consecutiveFailures: n, serverWait: 60) == again.gateDelay(consecutiveFailures: n, serverWait: 60))
        }
        #expect(a.inlineDelay(retry: 1) == again.inlineDelay(retry: 1))
        // 100 个装机在同一次 60 s 的 429 之后各自等多久：两两不同，且铺开在 [60, 90) 上（最早与最晚至少差 20 s）。
        let delays = (0..<100).map { WhoopBackoff(installSeed: UInt64($0)).gateDelay(consecutiveFailures: 1, serverWait: 60) }
        #expect(Set(delays).count == 100)
        #expect(delays.allSatisfy { $0 >= 60 && $0 < 90 })
        let longest: TimeInterval = delays.max() ?? 0
        let shortest: TimeInterval = delays.min() ?? 0
        #expect(longest - shortest > 20)
    }

    @Test("闸：≥ 服务端要求的等待、≥ 60 s·2^(n−1)（封顶 1 h）；抖动 < min(15 min, 50 %)；服务端要求更久照服务端")
    func gateBounds() {
        for seed in [UInt64(1), 7, 99, .max] {
            let backoff = WhoopBackoff(installSeed: seed)
            for n in 1...12 {
                let exponential = min(WhoopBackoff.gateCap, WhoopBackoff.gateBase * Double(1 << (n - 1)))
                let fiveXX = backoff.gateDelay(consecutiveFailures: n, serverWait: nil)
                #expect(fiveXX >= exponential && fiveXX < exponential + min(WhoopBackoff.jitterCap, exponential * 0.5), "n=\(n)")
                let daily = backoff.gateDelay(consecutiveFailures: n, serverWait: 7_200)
                #expect(daily >= max(7_200, exponential) && daily < max(7_200, exponential) + WhoopBackoff.jitterCap)
            }
            // 连续失败越多等得越久，直到封顶。
            let series = (1...8).map { backoff.gateDelay(consecutiveFailures: $0, serverWait: nil) }
            #expect(zip(series, series.dropFirst()).allSatisfy { $0.0 < $0.1 || $0.1 >= WhoopBackoff.gateCap })
            #expect(backoff.gateDelay(consecutiveFailures: 1_000, serverWait: nil) < WhoopBackoff.gateCap + WhoopBackoff.jitterCap)
            // 服务端要求（已夹到 24 h）总是被满足。
            #expect(backoff.gateDelay(consecutiveFailures: 1, serverWait: 1e9) >= RateLimitHeaders.maximumWait)
        }
    }

    @Test("原地重试：第 1 次等 [1, 1.5) s；提前闭闸的抖动 < 50 % × reset")
    func inlineAndProactive() {
        for seed in 0..<50 {
            let backoff = WhoopBackoff(installSeed: UInt64(seed))
            let delay = backoff.inlineDelay(retry: 1)
            #expect(delay >= 1 && delay < 1.5)
            let second = backoff.inlineDelay(retry: 2)
            #expect(second >= 2 && second < 3)
            let jitter = backoff.proactiveJitter(reset: 30)
            #expect(jitter >= 0 && jitter < 15)
        }
    }

    @Test("SplitMix64 输出函数：与参考实现的已知值一致（种子 0 的第一个输出 0xE220A8397B1DCDAF）")
    func splitMixReference() {
        // SplitMix64（Vigna 参考实现）：state 从 0 起，next() = mix(state += γ)；这里的 mix 自己先加 γ，所以 mix(0) 就是第一个输出。
        #expect(WhoopBackoff.mix(0) == 0xE220_A839_7B1D_CDAF)
    }
}
