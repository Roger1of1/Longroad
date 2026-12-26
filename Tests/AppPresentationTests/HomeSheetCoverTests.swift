import AppPresentation
import Testing

/// What Home's sheets leave of the picture (D-UI-16): the figure stops walking only under a full-height sheet.
@Suite("HomeSheetCover")
struct HomeSheetCoverTests {

    @Test("No sheet: the picture is in sight")
    func noSheet() {
        let cover = HomeSheetCover.resolve(otherSheetPresented: false, endSheetPresented: false, endSheetAtFullHeight: false)
        #expect(cover == .none)
        #expect(!cover.hidesPicture)
    }

    @Test("Settings, check-in, a detail page or the paywall: full height, the figure stops")
    func otherSheet() {
        let cover = HomeSheetCover.resolve(otherSheetPresented: true, endSheetPresented: false, endSheetAtFullHeight: false)
        #expect(cover == .full)
        #expect(cover.hidesPicture)
    }

    /// The quick note is one of the other sheets (one at a time, `SceneScreenModel.otherSheetPresented`), and the only one that leaves him in
    /// sight. Until 26 December 2026 the check-in from the scene Home was a full page.
    @Test("The quick note, as high as its content: he stands in sight over it and walks on")
    func quickNote() {
        let cover = HomeSheetCover.resolve(
            otherSheetPresented: true, quickNotePresented: true, endSheetPresented: false, endSheetAtFullHeight: false
        )
        #expect(cover == .partial)
        #expect(!cover.hidesPicture)
    }

    @Test("The session-end sheet at 72 %: the top of the picture stays in sight and the figure walks on")
    func endSheetPartial() {
        let cover = HomeSheetCover.resolve(otherSheetPresented: false, endSheetPresented: true, endSheetAtFullHeight: false)
        #expect(cover == .partial)
        #expect(!cover.hidesPicture)
    }

    @Test("The session-end sheet dragged up, or opened at full height at the accessibility sizes: the figure stops")
    func endSheetFull() {
        let cover = HomeSheetCover.resolve(otherSheetPresented: false, endSheetPresented: true, endSheetAtFullHeight: true)
        #expect(cover == .full)
        #expect(cover.hidesPicture)
    }

    @Test("A full-height sheet wins over a partial one; a height left over from a closed session-end sheet is ignored")
    func precedence() {
        #expect(HomeSheetCover.resolve(otherSheetPresented: true, endSheetPresented: true, endSheetAtFullHeight: false) == .full)
        #expect(HomeSheetCover.resolve(otherSheetPresented: false, endSheetPresented: false, endSheetAtFullHeight: true) == .none)
    }
}
