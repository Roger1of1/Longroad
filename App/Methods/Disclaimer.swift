import AppCore
import SwiftUI

/// 免责一句（规格 10.6：首启页与方法页底部各一次）。
struct Disclaimer: View {
    var body: some View {
        Label(MethodsContent.disclaimer.text(AppLanguage.current), systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(ChromeColors.secondaryText)
    }
}
