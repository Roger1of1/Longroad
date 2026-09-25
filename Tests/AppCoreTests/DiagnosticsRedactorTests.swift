import Foundation
import Testing
@testable import AppCore

/// 阶段 5 C 线：诊断报告的纵深防御——像标识符、时刻或令牌的片段一律换成 `[redacted]`；报告里正常出现的东西（代码标识、版本号、
/// 当地日、计数、限额策略）原样保留。
@Suite("诊断报告的纵深防御扫描")
struct DiagnosticsRedactorTests {

    @Test(
        "每条规则都换掉：Bearer 令牌、邮箱、UUID、ISO 时刻、钟点、JWT 与游标样的长串、≥ 7 位数字",
        arguments: [
            ("Authorization: Bearer abc.def", "Bearer abc.def"),
            ("contact roger@example.com now", "roger@example.com"),
            ("sleep 5f3c2a1e-9b8d-4c7e-a6f5-1b2c3d4e5f60 done", "5f3c2a1e-9b8d-4c7e-a6f5-1b2c3d4e5f60"),
            // 全是数字的 UUID：只有 UUID 这条规则能整个认出来（令牌规则要字母，长数字规则只认 ≥ 7 位的段）。
            ("sample 00000000-1111-2222-3333-444444444444 done", "00000000-1111-2222-3333-444444444444"),
            ("at 2026-09-24T07:31:12.203Z ok", "2026-09-24T07:31:12.203Z"),
            ("woke 07:31 today", "07:31"),
            ("woke 7:31:05 today", "7:31:05"),
            ("token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig end", "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig"),
            ("cursor MTc5MDIzNTA3Mi4yMDN8c2xlZXBz next", "MTc5MDIzNTA3Mi4yMDN8c2xlZXBz"),
            ("cycle 8391027455 left", "8391027455"),
        ]
    )
    func redactsEachRule(input: String, secret: String) {
        let (text, count) = DiagnosticsRedactor.redact(input)
        // 整段换成一个记号，前后文不动。
        #expect(text == input.replacingOccurrences(of: secret, with: DiagnosticsRedactor.marker))
        #expect(count == 1)
    }

    @Test("报告里正常的内容原样保留：驼峰标识、带点的 key、版本号、当地日、计数、限额策略、机型与系统版本")
    func keepsOrdinaryContent() {
        let ordinary = """
        | actionTriggerCalibration | 12 |
        | heartSampleCount.unavailable | 3 |
        - Components: AgeEngine 3.2.0, ModelEngine 2.9.0, Schema 4.0.0 (US-federal-observed.v1)
        - Today (2026-09-24): 7 of 12 budgeted requests
        - limit policy: 100;window=60, 10000;window=86400
        - Device: iPhone18,1, iOS 26.0 (23A341), cumulativeMemoryResourceLimitExitCount
        """
        let (text, count) = DiagnosticsRedactor.redact(ordinary)
        #expect(text == ordinary)
        #expect(count == 0)
    }
}
