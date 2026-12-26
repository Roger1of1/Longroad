import SwiftUI

/// Field Notebook 的颜色令牌（D-UI-9；D-UI-10 第 20 条）：浅色取样稿 `field-notebook.html` 的 `:root`，深色取 `night-and-home-states.html`
/// 的 `.night`，样稿里没有深色的几个（锈红、`edge`、索引卡横格……）在令牌表里写明了怎么推出来的。
///
/// - 唯一来源是 `tools/notebook-icons/tokens.json`：生成器写出 `Shared/Notebook.xcassets/NotebookColor/<name>.colorset`（浅、深两种外观；
///   `ink-3` 与 `edge` 另有「增强对比度」的值），系统按外观自己切换，视图里不判 `colorScheme`。`-DVColorScheme` 照常生效（根上的
///   `.preferredColorScheme`）。
/// - 枚举、colorset、令牌表三者一一对应，值与对比度（正文与按钮字 ≥ 4.5:1、控件外框 ≥ 3:1）由云端测试 `NotebookColorTests` 核对。
///   加令牌：先改 `tokens.json` 运行生成器，再在这里加同名的 case（rawValue 是资产名，case 名是它的小驼峰）。
/// - 珊瑚只在画里的人身上，不是令牌；锈红只用于「删除全部数据」（A5）。
///
/// 本文件同时编进 widget：只 import SwiftUI。
enum NotebookColor: String, CaseIterable, Sendable {
    // 纸与墨。Since D-UI-15 (27 October 2026) the paper is an aged notebook pad and the sheet one step lighter.
    case paper
    case sheet
    case ink
    case ink2 = "ink-2"
    case ink3 = "ink-3"
    case pen

    // 印上去的线与格。
    case rule
    case grid
    case margin
    case marginSheet = "margin-sheet"
    case cardRule = "card-rule"

    // The cards that carry the information on Home and the detail pages (D-UI-15 v3, `NotebookPiece`): the card, its soft
    // fringe (the card colour at the fringe's opacity), its contact shadow's two copies, the tint of its ambient shadow image,
    // and its faint lighter top edge at night; and the tints of the picture's recess (`HomePicture`).
    case piece
    case pieceFringe = "piece-fringe"
    case pieceContact1 = "piece-contact-1"
    case pieceContact2 = "piece-contact-2"
    case pieceAmbient = "piece-ambient"
    case pieceLip = "piece-lip"
    case recessShadow = "recess-shadow"
    case recessLip = "recess-lip"

    // 数据色块与虚线（取自画面：晴 = 杏、多云 = 淡紫、雨 = 灰蓝）。
    case washClear = "wash-clear"
    case washCloud = "wash-cloud"
    case washRain = "wash-rain"
    case washBand = "wash-band"
    case markBand = "mark-band"
    case dashline

    // 按下的底（iPhone 没有悬停）。
    case inkWash = "ink-wash"
    case penWash = "pen-wash"
    case penWashStrong = "pen-wash-strong"

    // What is chosen, on a card (D-UI-25): opaque and clearly blue, where a pen wash comes out gray.
    case penChosen = "pen-chosen"

    // The grounds of the tiles before the readings in Details (D-UI-30, `NotebookHubTile`), each from its top to its foot.
    case tileSkyTop = "tile-sky-top"
    case tileSkyFoot = "tile-sky-foot"
    case tileNightTop = "tile-night-top"
    case tileNightFoot = "tile-night-foot"
    case tileSandTop = "tile-sand-top"
    case tileSandFoot = "tile-sand-foot"
    case tileRoseTop = "tile-rose-top"
    case tileRoseFoot = "tile-rose-foot"

    // Buttons: the rust ink of "Delete everything" (A5) and the printed outline of controls.
    case rust
    case edge

    /// 资产目录里的名字：文件夹 `NotebookColor` 带 provides-namespace，所以要带前缀。
    var assetName: String { "NotebookColor/" + rawValue }

    /// 随外观（浅、深、增强对比度）切换的颜色。
    var color: Color { Color(assetName) }
}
