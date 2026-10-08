import SwiftUI
import UIKit

/// 界面字的颜色（阶段 6 Task 13 无障碍审计）。
///
/// 系统的 `.secondary` 在白底上约 3.4:1、在分组底上更低，只够大字号的 3:1；正文与脚注要 ≥ 4.5:1（WCAG AA）。表单、引导、付费墙、
/// 方法页与弹层里的次要字一律用 `secondaryText`：浅色 #5C5C63（白底 6.6:1、分组底 #F2F2F7 5.9:1、纸色 5.7:1），深色 #ABABB1
///（黑底 9.2:1、#1C1C1E 7.5:1）。直接叠在场景画面或玻璃上的字（叠层行、底部入口、落点卡片、锁定叠层的说明）底色随画面变，
/// 用 `.primary`，不用这个灰。
enum ChromeColors {
    static let secondaryText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? ChromeColors.rgb(171, 171, 177) : ChromeColors.rgb(92, 92, 99)
    })

    /// 链接样式的文字按钮（缺省按钮样式、字随强调色）：系统蓝在白底上只有 4.0:1（Mac 第六轮审计：锁定卡片的 What's Included 与 Settings）。
    /// 浅色 #0058D0（白底 6.4:1、分组底 5.7:1），深色 #4DA3FF（黑底 8.0:1、#1C1C1E 6.5:1）。只给放在不透明底上的文字按钮；
    /// 玻璃按钮、表单行这类样式自带底色的不用它。
    static let linkText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? ChromeColors.rgb(77, 163, 255) : ChromeColors.rgb(0, 88, 208)
    })

    /// 0–255 的三个通道（不透明）。
    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> UIColor {
        UIColor(red: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
    }
}
