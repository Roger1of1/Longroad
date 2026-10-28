import SceneEngine

extension SceneParameters {
    /// Whether the full-colour picture of these parameters paints any wash (D-UI-13): the sky's wash for the weather or the
    /// hill's under the ground line. A full sketch paints neither, only pencil: there is no weather to paint (an empty sky) and
    /// the ground is dashed (spec 10.6: no settlement yet, no sleep record, entitlement locked).
    ///
    /// Home asks it to decide how its picture meets the page (D-UI-15): a painting sinks into the pad along its wash edge, a full
    /// sketch is drawn on the pad itself (`SceneRenderContext.sketchesOnPage`). The renderers make the same call through
    /// `PlaceholderPalette`, so the two never disagree. Monochrome pictures (the Lock Screen, tinted widgets) paint nothing anyway.
    public var paintsWash: Bool {
        PlaceholderPalette(theme: .light, parameters: self, monochrome: false).paintsWash
    }
}
