import AppPresentation
import Testing

/// 计时进度的三档定性说法（裁定 R-P6-4）：旁白读档，不读百分比。
@Suite("ProgressBucket")
struct ProgressBucketTests {

    @Test("ProgressBucket：0、0.33、0.34、0.66、0.67、1、−0.1、1.2 的分档（[0, 1/3) / [1/3, 2/3) / [2/3, 1]，越界钳住）")
    func buckets() {
        let cases: [(Double, ProgressBucket)] = [
            (0, .justStarted), (0.33, .justStarted), (0.34, .midway), (0.66, .midway), (0.67, .almostDone), (1, .almostDone),
            (-0.1, .justStarted), (1.2, .almostDone), (1.0 / 3.0, .midway), (2.0 / 3.0, .almostDone), (.nan, .justStarted),
        ]
        for (fraction, expected) in cases {
            #expect(ProgressBucket.bucket(fraction: fraction) == expected, "\(fraction)")
        }
        #expect(ProgressBucket.allCases.map(\.rawValue) == ["justStarted", "midway", "almostDone"], "原始值是目录键 focus.progress.<档> 的尾段")
    }
}
