import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// The rest of the day's sky at the top of the Energy page: now and the next two changes side by side (`EnergyPage.stretches`), each stretch
/// in its own weather, with how much energy there is and from when.
///
/// The skies are the picture's own, each drawn over the whole width with its sun, cloud or rain in the middle of its column, and cut to its
/// column with a soft edge; where Home has the coast, the same bay under each, in that stretch's light. The words stand under those pieces,
/// near the foot, in one ink, because every stretch is lit by the moment the page is read at. At a larger text size the picture grows with
/// them, and at the accessibility sizes, where a column cannot hold a word, the page lists the stretches under the box instead
/// (`EnergyStretchRows`).
struct EnergySky: View {
    let stretches: [EnergyPage.Stretch]
    let daylight: SceneDaylight
    /// The coast under the sky (`PageTop.coast`); nil: the painted wash.
    let coast: SceneCoast?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Where the coast's lighthouse stands, a share of the width: past the last column's words.
    private static let tower: Double = 0.9
    /// From the picture's foot to the words, over where it runs out into the paper.
    private static let labelsFoot: CGFloat = 26
    /// From the picture's top to where the words may begin: under the pieces, which hang in the upper half, and under the page's name.
    private static let labelsTop: CGFloat = 112

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .frame(height: PagePicture.height)
            if !dynamicTypeSize.isAccessibilitySize {
                labels
                    .padding(.top, Self.labelsTop)
                    .padding(.bottom, Self.labelsFoot)
            }
        }
        .frame(maxWidth: .infinity)
        .background { skies }
    }

    private var labels: some View {
        let ink = SceneInk(daylight: daylight, contrast: contrast, reduceTransparency: reduceTransparency, on: PageTop.lies)
        let words: SceneInk.Words = ink.words(in: .skyFoot)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(stretches.indices, id: \.self) { index in
                EnergyStretchLabel(stretch: stretches[index], isAlone: stretches.count == 1, ink: words.primary)
                    .sceneVeil(words)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: The skies

    private var skies: some View {
        ZStack {
            ForEach(stretches.indices, id: \.self) { index in
                sky(index)
            }
        }
        .environment(\.sceneCoast, coast)
        .environment(\.sceneCoastTower, Self.tower)
        // The page under the sheet holds its own picture still, and a sheet inherits what its page is told.
        .environment(\.sceneAnimationPaused, false)
        .accessibilityHidden(true)
    }

    private func sky(_ index: Int) -> some View {
        let count = Double(stretches.count)
        let start: Double = Double(index) / count
        let weather: Weather = stretches[index].weather
        // The clouds stand out to the right of their light: a little to the left the piece hangs in the middle of its words.
        let nudge: Double = weather == .clear ? 0 : 0.035
        let insets = SceneLayoutInsets(top: 0, leading: start, bottom: 0, trailing: 1 - start - 1 / count + nudge)
        let context: SceneRenderContext = .closeUp(.closeSky, layers: .backdrop, layoutInsets: insets, daylight: daylight)
        return SceneView(parameters: SceneSamples.sky(weather), context: context)
            .mask { EnergyStretchMask(start: start, isFirst: index == 0) }
    }
}

/// One stretch of the day on its sky: when it begins, and how much energy there is.
private struct EnergyStretchLabel: View {
    let stretch: EnergyPage.Stretch
    let isAlone: Bool
    let ink: Color

    var body: some View {
        VStack(spacing: 0) {
            stretch.begins(isAlone: isAlone)
                .notebookText(.secondary, ink: ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(ReadoutText.energyWord(stretch.energy))
                .notebookText(.entrySentence, ink: ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}

/// The same stretches as rows on a card, for the text sizes at which the sky holds no words.
struct EnergyStretchRows: View {
    let stretches: [EnergyPage.Stretch]

    var body: some View {
        if !stretches.isEmpty {
            PageCard {
                DetailRows(rows: stretches.map(row))
            }
        }
    }

    private func row(_ stretch: EnergyPage.Stretch) -> DetailRowItem {
        DetailRowItem(label: stretch.begins(isAlone: stretches.count == 1), value: Text(ReadoutText.energyWord(stretch.energy)))
    }
}

private extension EnergyPage.Stretch {
    /// "Now", "From 11:30 AM"; "For the rest of the day" where no other stretch follows.
    func begins(isAlone: Bool) -> Text {
        if let from { return Text("detail.energy.from \(ReadoutText.time(from))") }
        return Text(isAlone ? "home.energy.restOfDay" : "detail.chart.now")
    }
}

/// A stretch's own part of the sky: everything from where it begins, softly over the edge; the next one covers what comes after it.
private struct EnergyStretchMask: View {
    /// Where the stretch begins, as a share of the width.
    let start: Double
    let isFirst: Bool

    /// Half of the soft edge, as a share of the width.
    private static let soft: Double = 0.075

    var body: some View {
        if isFirst {
            Color.black
        } else {
            LinearGradient(
                stops: [
                    Gradient.Stop(color: .clear, location: max(start - Self.soft, 0)),
                    Gradient.Stop(color: .black, location: min(start + Self.soft, 1)),
                ],
                startPoint: .leading, endPoint: .trailing
            )
        }
    }
}
