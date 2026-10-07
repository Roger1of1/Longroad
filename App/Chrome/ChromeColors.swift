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
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xAB / 255, green: 0xAB / 255, blue: 0xB1 / 255, alpha: 1)
            : UIColor(red: 0x5C / 255, green: 0x5C / 255, blue: 0x63 / 255, alpha: 1)
    })
}
