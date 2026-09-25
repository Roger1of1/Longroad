import SwiftUI
import WidgetCore

/// 锁屏 accessoryInline：天气 SF Symbol + 坡度词（规格 10.6 家族表；判定在 `SceneWidgetInline`）。
struct AccessoryInlineView: View {
    let entry: SceneWidgetEntry

    var body: some View {
        let line = SceneWidgetInline(entry: entry, language: WidgetLanguage.current)
        if let symbol = line.symbol {
            Label(line.text, systemImage: symbol)
        } else {
            Text(line.text)
        }
    }
}
