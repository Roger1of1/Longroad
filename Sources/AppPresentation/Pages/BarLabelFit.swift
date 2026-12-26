/// Labels under a bar, each under the mark it names: centred on it, never past either end of the bar, never into its neighbour
/// (`docs/plans/2026-12-25-coast-and-pages.md`, 4.5, the Steps page's bar: 0, where the day is heading, the goal). Pure.
public enum BarLabelFit {
    /// The leading edge of each of the labels `widths` wide, whose marks stand at `shares` of a bar `width` long, in order from its start; nil
    /// when they do not fit on one line `gap` apart, and the caller puts them under one another.
    public static func leading(shares: [Double], widths: [Double], width: Double, gap: Double) -> [Double]? {
        guard shares.count == widths.count, !shares.isEmpty else { return shares.isEmpty ? [] : nil }
        let taken: Double = widths.reduce(0, +) + gap * Double(widths.count - 1)
        guard taken <= width else { return nil }
        var places: [Double] = zip(shares, widths).map { share, own in min(max(share * width - own / 2, 0), width - own) }
        for index in places.indices.dropFirst() {
            places[index] = max(places[index], places[index - 1] + widths[index - 1] + gap)
        }
        // Pushed past the bar's end, they close up from there.
        var end: Double = width
        for index in places.indices.reversed() {
            places[index] = min(places[index], end - widths[index])
            end = places[index] - gap
        }
        return places
    }
}
