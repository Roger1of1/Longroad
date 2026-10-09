import SwiftUI

extension View {
    /// 表单段头与脚注的字色（阶段 6 Task 13 无障碍审计，Mac 第五轮）：系统段头、脚注的浅灰在分组底上只够大字号的 3:1，换成
    /// `ChromeColors.secondaryText`（≥ 4.5:1）。只改颜色，字号、大小写与排版仍按系统列表样式。方法页的段头另有 `MethodsSectionHeader`。
    func sectionCaption() -> some View {
        foregroundStyle(ChromeColors.secondaryText)
    }
}
