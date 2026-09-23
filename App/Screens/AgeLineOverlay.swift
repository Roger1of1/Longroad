import AppCore
import SwiftUI

/// 点小人三秒出现的年龄行（规格 10.2「点一下小人」）：画面上唯一出现年龄数字的地方。
///
/// 文案由年龄引擎一次定稿（`AgeLineFormatter`：「比实际 −3 岁 (35–39)」或「校准中」，负号 U+2212、区间 en dash、无 locale），
/// 组件与 app 屏读同一个字符串——这里不重新格式化、不重算任何数字（阶段 3 计划 Task 15「只在方法页解释，不重算」）。
struct AgeLineOverlay: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.callout.bold())
            .monospacedDigit()
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: .capsule)
            .privacySensitive()
            // 读屏读符号的读法（负号、区间），数字不变（`AgeLineSpeech`）。
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("年龄行：\(AgeLineSpeech.spoken(text))"))
    }
}

#if DEBUG
#Preview("年龄行") {
    VStack(spacing: 16) {
        AgeLineOverlay(text: "比实际 −3 岁 (35–39)")
        AgeLineOverlay(text: "校准中")
    }
    .padding()
}
#endif
