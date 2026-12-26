import SwiftUI

/// Field Notebook 的手绘记号（D-UI-9）：图标、评分的脸、Live Activity 姿势与外框记号。
///
/// 资产由 `tools/notebook-icons/build.py` 生成在 `Shared/Notebook.xcassets/Notebook/`（app 与 widget 共用，D-UI-10 第 1 条），
/// 一律是模板矢量图——颜色跟 `foregroundStyle`（墨、钢笔蓝；锈红只在「删除全部数据」，A5）。rawValue 就是资产名，case 名是它的小驼峰；
/// 枚举与 imageset、`registry.json` 三者一一对应（`NotebookMarkCatalogTests` 在云端核对）。加记号先改生成器，见它的 README。
///
/// 本文件同时编进 widget：只许 import SwiftUI / Foundation（`project.yml` 里 widget 不链接 AppPresentation、Insights）。
enum NotebookMark: String, CaseIterable, Sendable {
    // 首页与详情页（32 格）。
    case settings
    case slope
    case weatherClear = "weather-clear"
    case weatherCloudy = "weather-cloudy"
    case weatherRain = "weather-rain"
    case todaysRoad = "todays-road"
    /// Two shoe prints: the steps' card in Details (D-UI-28).
    case steps
    /// The open book: where a walk leads back to (`RoadTimer`). Until 25 December 2026 it stood for focus itself; `timer` does now.
    case focus
    case checkIn = "check-in"
    case info
    case close
    case chevron

    // 引导与设置（32 格）。walk / run 是主角本人（D-UI-10 第 19 条）。
    case back
    case heart
    case walk
    case run
    case moon
    case person
    case watch
    /// WHOOP：平放的表带（A7：不放 WHOOP 标志）。
    case band
    case phone
    case globe
    case calendar
    case pulse
    case tag
    case pause
    case card

    // 会话与状态（32 格）。
    case bell
    /// Focus, by its minutes: the button that starts it ("Focus 40 min", D-UI-25) and its section in Settings.
    case timer
    /// 「End focus」按钮上的方块。
    case end
    /// 打勾（seed 331 那一版，D-UI-10 第 19 条）；灵动岛的「已结束」也用它。
    case check
    /// 「还没有」：四段虚线的圈。
    case pending

    // 付费墙、锁定与设置（32 格）。
    case lock
    case link
    case archive
    case export
    case `import`
    /// 只在「删除全部数据」上着锈红（A5）。
    case trash
    case page
    case minus
    case plus

    // 主角小人（36×46）：五张评分的脸用于专注结束自评、分段自评、打卡与 Live Activity（A3）；四个姿势给 Live Activity 与灵动岛。
    case figureRateDrag = "figure-rate-drag"
    case figureRateTired = "figure-rate-tired"
    case figureRateOkay = "figure-rate-okay"
    case figureRateGood = "figure-rate-good"
    case figureRateFull = "figure-rate-full"
    case figurePoseStand = "figure-pose-stand"
    case figurePoseRead = "figure-pose-read"
    case figurePoseWalk = "figure-pose-walk"
    case figurePoseRun = "figure-pose-run"

    // 外框记号：详情页抓手（40×6）、坡度四档（40×24）、铅笔圈（96×60，横向拉伸着用）、评分的脸外的高铅笔圈（60×92）。
    case grabber
    // The four kinds of slope (D-UI-24): downhill, flat, uphill, very steep.
    case tierDownhill = "tier-downhill"
    case tierFlat = "tier-flat"
    case tierUphill = "tier-uphill"
    case tierSteep = "tier-steep"
    case ring
    case ringTall = "ring-tall"

    // Hand-drawn note marks of the notebook layer (D-UI-14 item 3; `tools/notebook-icons/marks_notes.py`). Underlines and the brace
    // are drawn stretched along their length (`MarkImage(_, stretches: true)`); the bracket is the left one (mirror it for the right);
    // the arrow runs right from its top left and bends down to its tip at the bottom right.
    case underline
    case brace
    case bracket
    case arrowCurved = "arrow-curved"

    /// 资产目录里的名字：文件夹 `Notebook` 带 provides-namespace，所以要带前缀。
    var assetName: String { "Notebook/" + rawValue }
}

/// 一个记号的图：模板渲染、矢量、可缩放。用 `Image(decorative:)`——VoiceOver 不读资产名，标签属于整行或按钮（R-P6-4）。
/// 尺寸由调用方给（样稿：页边 26、标题与主按钮 24、次按钮与关闭 22、链接箭头 14；用 `@ScaledMetric` 跟随动态字体）。
struct MarkImage: View {
    let mark: NotebookMark
    /// 为真时不保持宽高比、铺满给定的框（样稿里铅笔圈 `ring` 是横向拉伸着画的，`preserveAspectRatio="none"`）。
    let stretches: Bool

    init(_ mark: NotebookMark, stretches: Bool = false) {
        self.mark = mark
        self.stretches = stretches
    }

    var body: some View {
        if stretches {
            image
        } else {
            image.scaledToFit()
        }
    }

    private var image: Image {
        Image(decorative: mark.assetName)
            .renderingMode(.template)
            .resizable()
    }
}

#if DEBUG
#Preview("Notebook marks") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 12)], spacing: 12) {
            ForEach(NotebookMark.allCases, id: \.self) { mark in
                MarkImage(mark)
                    .frame(width: 32, height: 32)
            }
        }
        .padding()
    }
}
#endif
