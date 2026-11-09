import SwiftUI

/// 专注按钮的标签：小号只放图标，中号图标加字。The mark centred on the words' line, 5 pt before them (the notebook mark is
/// drawn to its box's edges, where an SF Symbol carried its own side bearing).
struct FocusButtonLabelStyle: LabelStyle {
    let compact: Bool

    func makeBody(configuration: Configuration) -> some View {
        if compact {
            configuration.icon
        } else {
            HStack(alignment: .center, spacing: 5) {
                configuration.icon
                configuration.title
            }
        }
    }
}
