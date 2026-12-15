import SwiftUI

@main
struct SceneryLab: App {
    var body: some Scene { WindowGroup { SceneReview() } }
}

private struct SceneReview: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var section = 0
    @State private var start = Date()
    @State private var moving = true
    @State private var timers = false
    @State private var date = Date()
    private let ink = Color(red: 0.14, green: 0.29, blue: 0.26)

    var body: some View {
        VStack(spacing: 16) {
            Picker("预览", selection: $section) {
                Text("App").tag(0)
                Text("小组件").tag(1)
            }
            .pickerStyle(.segmented)
            if section == 0 {
                shot
            } else {
                widgets
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(red: 0.967, green: 0.96, blue: 0.933))
        .preferredColorScheme(.light)
        .tint(ink)
        .onChange(of: section) { _, next in
            if next == 0 { start = Date(); moving = true }
        }
        .onChange(of: reduced) { _, value in
            if value { timers = false }
        }
    }

    private var shot: some View {
        VStack(spacing: 12) {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduced || !moving)) { tick in
                let elapsed = reduced ? 0 : max(0, tick.date.timeIntervalSince(start))
                CoastalWalk(seconds: min(elapsed, 12))
                    .aspectRatio(460.0 / 1000.0, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Longroad").font(.headline)
                            Text("走 25 分钟就好").font(.title2.weight(.medium))
                        }
                        .foregroundStyle(ink)
                        .padding(22)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .onChange(of: elapsed >= 12) { _, finished in
                        if finished { moving = false }
                    }
            }
            if reduced {
                Text("已开启减弱动态效果").font(.footnote)
            } else {
                Button {
                    start = Date()
                    moving = true
                } label: {
                    Label("重新播放这段路", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var widgets: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("海岬灯塔").font(.system(.title, design: .serif, weight: .bold))
                HStack(spacing: 18) {
                    tile(medium: false)
                        .containerRelativeFrame(.horizontal) { length, _ in min(170, (length - 24) / 2) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("小号组件").font(.headline)
                        Toggle("行走", isOn: $timers).disabled(reduced || !LRInk.ready)
                        Text("只控制这里的预览").font(.caption).foregroundStyle(.secondary)
                    }
                }
                tile(medium: true)
                Text("中号组件").font(.headline)
                if !LRInk.ready {
                    Text("缺少动画字体，已显示静态画面。").foregroundStyle(.red)
                } else if reduced {
                    Text("已开启减弱动态效果。")
                }
                Divider()
                Text("在主屏幕验证").font(.title3.bold())
                Text("添加小组件时搜索 Road Lab，选择全彩外观，放入同样大小的 A 和 B。")
                Text("A 保持静止。B 尝试让脚下的小路、草坡和前景一起后移。请留意鞋底是否打滑、是否有闪烁或停帧。")
                Text("这里使用示例数据，未连接健康信息。系统可能暂停桌面动效。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: 420)
        }
    }

    private func tile(medium: Bool) -> some View {
        Color.clear.aspectRatio(medium ? 364.0 / 170.0 : 1, contentMode: .fit)
            .overlay {
                ZStack {
                    LRPlate(route: .cape, medium: medium)
                    LRSceneryActor(route: .cape, medium: medium, moving: timers && !reduced, date: date)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .accessibilityLabel("海岬灯塔")
    }
}
