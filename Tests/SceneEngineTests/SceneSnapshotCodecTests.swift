import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// `SceneSnapshotCodec` 改为 `CanonicalJSON` 的薄包装后，已落库的快照字节与解码结果都不变。
@Suite("场景快照编码：逐字节不变")
struct SceneSnapshotCodecTests {

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }

    /// 各字段都有值（含小数、负数、非空时刻表与可选日期）的固定快照。时刻都取整秒：非整秒的日期经 1970 纪元秒往返会差末位，与本测试无关。
    /// 字幕里带 `/`：编码器选项多了 `.withoutEscapingSlashes` 这类只影响特定字符的改动，样本里没有那个字符就比不出来。
    private static let snapshot = SceneSnapshot(
        base: SceneParameters(
            slopeTier: .recover, position: 0.4213, projectedPosition: 0.61, weather: .rain,
            body: BodyShape(spineCurvature: 0.12, strideScale: 0.95, backpackWeight: 0.7, usesCane: false),
            spirit: Spirit(eyeBrightness: 0.8, headPitchDegrees: -3.5, footLift: 0.85, cadenceScale: 1),
            posture: .walking, keyframePhase: 0.25, sketch: [.figureSketch], figureOpacity: 0.6,
            subtitle: "今晨待打分 / 线稿", ageLine: "比实际 −3 岁 (35–39)", sceneVersion: SceneEngine.version
        ),
        generatedAt: at(10.0625),
        weatherTimeline: [WeatherTransition(at: at(7), weather: .cloudy), WeatherTransition(at: at(13.5), weather: .rain)],
        postureTimeline: [PostureInterval(start: at(10), end: at(10.75), posture: .reading, positionDelta: 0)],
        eveningEntryAt: at(20),
        ageLineUntil: at(10.0625).addingTimeInterval(3),
        eveningSubtitle: nil
    )

    @Test("编码与改前的编码器配置（.sortedKeys + .secondsSince1970）逐字节相同；改前的字节照样解得开")
    func bytesMatchLegacyEncoder() throws {
        // 改前 `SceneSnapshotCodec` 的配置，原样抄一份。
        let legacyEncoder = JSONEncoder()
        legacyEncoder.outputFormatting = [.sortedKeys]
        legacyEncoder.dateEncodingStrategy = .secondsSince1970
        let legacyDecoder = JSONDecoder()
        legacyDecoder.dateDecodingStrategy = .secondsSince1970

        let legacy = try legacyEncoder.encode(Self.snapshot)
        #expect(try SceneSnapshotCodec.encode(Self.snapshot) == legacy)
        #expect(try SceneSnapshotCodec.decode(legacy) == Self.snapshot)
        #expect(try legacyDecoder.decode(SceneSnapshot.self, from: try SceneSnapshotCodec.encode(Self.snapshot)) == Self.snapshot)
    }
}
