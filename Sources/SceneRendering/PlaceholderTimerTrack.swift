import SwiftUI

/// 专注计时细线：`ProgressView(timerInterval:countsDown:)` 系统线性样式，沿坡线放在坡下（规格 10.6「组件里唯一能秒级
/// 连续动的是系统计时进度」）。读段倒计时（线在缩短）、走动段正计时（线在变长，覆盖小人这段要走的路）。
///
/// 用系统样式而不是自定义 `ProgressViewStyle`：iOS 26.2 模拟器实测，`timerInterval` 驱动的进度交给自定义样式时
/// `configuration.fractionCompleted` 恒为 nil、`makeBody` 不随时间重算（2026-09-23，Task 13；记入实机清单第 14 项），
/// 自定义样式画不出随时间走的东西。标签与当前值一律置空，**不显示数字**。
struct PlaceholderTimerTrack: View {
    let timer: SceneFocusTimer
    /// 读段细线的起点（小人当前位置）。
    let anchor: Double
    let layout: PlaceholderLayout
    let color: SceneColor

    var body: some View {
        let segment = layout.trackSegment(from: timer.travel?.from ?? anchor, to: timer.travel?.to ?? anchor)
        let length = hypot(segment.end.x - segment.start.x, segment.end.y - segment.start.y)
        ProgressView(timerInterval: timer.interval, countsDown: timer.countsDown) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .labelsHidden()
        .tint(color.color)
        .frame(width: length)
        .rotationEffect(.radians(-layout.slopeRadians))
        .position(x: (segment.start.x + segment.end.x) / 2, y: (segment.start.y + segment.end.y) / 2)
        .accessibilityHidden(true)
    }
}
