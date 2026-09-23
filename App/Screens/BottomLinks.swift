import AppCore
import SwiftUI

/// app 屏底部两个小入口（规格 10.6）：「去 WHOOP 看」（universal link，未装则落网页）、「去健康看」。深挖数据不在本 app 做。
struct BottomLinks: View {
    var body: some View {
        HStack(spacing: 20) {
            if let whoop = URL(string: AppCoreConstants.Links.whoop) {
                Link("去 WHOOP 看", destination: whoop)
            }
            if let health = URL(string: AppCoreConstants.Links.health) {
                Link("去健康看", destination: health)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}
