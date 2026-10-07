import SwiftUI

/// 引导每一步的标题与一句说明（大标题、读屏标为标题；说明次要色、不限行数）。字是目录里的语义键。
struct OnboardingHeader: View {
    let title: LocalizedStringKey
    let lead: LocalizedStringKey?

    init(title: LocalizedStringKey, lead: LocalizedStringKey? = nil) {
        self.title = title
        self.lead = lead
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text(title)
                .font(.largeTitle)
                .bold()
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                Text(lead)
                    .foregroundStyle(ChromeColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
