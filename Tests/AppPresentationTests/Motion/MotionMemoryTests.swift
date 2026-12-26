import Foundation
import Testing
@testable import AppPresentation

/// The pure parts behind the notebook's primitives (docs/specs/notebook-motion.md): the memory of what was already written, when a
/// card counts as in view, and the Notes section's two beats. Foundation only, so tools/linux-check runs them on Linux.
@Suite("Notebook motion: the written-once memory, in view, the Notes unfold")
struct MotionMemoryTests {

    // MARK: - Written once

    @Test("The ledger: the first time a place is written, the same content again, other content")
    func ledgerEntries() {
        var ledger = MotionLedger()
        #expect(!ledger.holds("detail.slope.chart", 7) && ledger.fingerprint(at: "detail.slope.chart") == nil)
        #expect(ledger.entry("detail.slope.chart", 7) == .first && !ledger.holds("detail.slope.chart", 7), "looking records nothing")
        #expect(ledger.record("detail.slope.chart", 7) == .first)
        #expect(ledger.entry("detail.slope.chart", 7) == .same && ledger.entry("detail.slope.chart", 9) == .changed(from: 7))
        #expect(ledger.holds("detail.slope.chart", 7) && !ledger.holds("detail.slope.chart", 8))
        #expect(ledger.record("detail.slope.chart", 7) == .same, "scrolled back, or the sheet opened again: already written")
        #expect(ledger.record("detail.slope.chart", 8) == .changed(from: 7), "another night: it writes again")
        #expect(ledger.record("detail.slope.chart", 8) == .same)
        #expect(ledger.record("detail.slope.chart", 7) == .changed(from: 8), "and back counts as a change too")
        #expect(ledger.fingerprint(at: "detail.slope.chart") == 7)
    }

    @Test("Places keep their own memory; a forgotten place starts over")
    func ledgerPlaces() {
        var ledger = MotionLedger()
        ledger.record("home.verdict", 1)
        #expect(ledger.record("home.summary", 1) == .first)
        #expect(ledger.record("home.verdict", 1) == .same)
        ledger.forget("home.verdict")
        #expect(!ledger.holds("home.verdict", 1))
        #expect(ledger.record("home.verdict", 1) == .first)
        #expect(ledger.holds("home.summary", 1))
    }

    @Test("What an entry means for ink (it writes unless the same is there) and for a change of words (only something else replaces)")
    func ledgerEntryMeaning() {
        #expect(MotionLedger.Entry.first.writes && !MotionLedger.Entry.first.replaces)
        #expect(MotionLedger.Entry.changed(from: 3).writes && MotionLedger.Entry.changed(from: 3).replaces)
        #expect(!MotionLedger.Entry.same.writes && !MotionLedger.Entry.same.replaces)
    }

    @Test("A fingerprint is the same for the same parts in the same order, within a process")
    func fingerprints() {
        #expect(MotionFingerprint.of(28, "2026-11-09", 46.2) == MotionFingerprint.of(28, "2026-11-09", 46.2))
        #expect(MotionFingerprint.of(28, "2026-11-09", 46.2) != MotionFingerprint.of(28, "2026-11-10", 46.2))
        #expect(MotionFingerprint.of(1, 2) != MotionFingerprint.of(2, 1))
        #expect(MotionFingerprint.of("a") == MotionFingerprint.of("a"))
    }

    // MARK: - In view

    @Test("A card is in view with 40 % of its height on screen, or 64 pt of a tall one; outside a scroll view it is in view once laid out")
    func inView() {
        let viewport = CGRect(x: 0, y: 0, width: 402, height: 700)
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: 100, width: 370, height: 172), viewport: viewport))
        #expect(!MotionViewport.isInView(frame: CGRect(x: 16, y: 760, width: 370, height: 172), viewport: viewport), "below the fold")
        #expect(!MotionViewport.isInView(frame: CGRect(x: 16, y: 660, width: 370, height: 172), viewport: viewport), "40 of 172 pt")
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: 636, width: 370, height: 172), viewport: viewport), "64 of 172 pt")
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: 631.2, width: 370, height: 172), viewport: viewport), "40 % of it")
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: -100, width: 370, height: 172), viewport: viewport), "leaving at the top")
        #expect(!MotionViewport.isInView(frame: CGRect(x: 16, y: -140, width: 370, height: 172), viewport: viewport))
        // A small mark needs 40 % of itself.
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: 692, width: 80, height: 12), viewport: viewport))
        #expect(!MotionViewport.isInView(frame: CGRect(x: 16, y: 696, width: 80, height: 12), viewport: viewport))
        // A card taller than the screen shows needs 64 pt, not 40 % of itself.
        #expect(MotionViewport.isInView(frame: CGRect(x: 16, y: 630, width: 370, height: 2_000), viewport: viewport))
        #expect(MotionViewport.isInView(frame: CGRect(x: 0, y: 0, width: 300, height: 120), viewport: nil), "no scroll view")
        #expect(!MotionViewport.isInView(frame: CGRect(x: 0, y: 0, width: 300, height: 0), viewport: nil), "not laid out yet")
        #expect(!MotionViewport.isInView(frame: CGRect(x: 0, y: 0, width: 0, height: 120), viewport: viewport))
        #expect(!MotionViewport.isInView(frame: CGRect(x: 0, y: 0, width: 300, height: 120), viewport: .zero), "nothing shows")
        #expect(MotionViewport.isInView(frame: CGRect(x: 0, y: 0, width: 300, height: 400), viewport: CGRect(x: 0, y: 0, width: 300, height: 40)),
                "a viewport smaller than 64 pt is filled")
    }

    // MARK: - The Notes unfold

    @Test("Notes opens in two beats: the rows are placed, then told to arrive; folding keeps them where they are")
    func notesUnfold() {
        var notes = HomeNotesUnfold()
        #expect(!notes.isOpen && !notes.rowsArrived)
        notes.rowsAppeared()
        #expect(!notes.rowsArrived, "closed: nothing arrives")
        notes.toggle()
        #expect(notes.isOpen && !notes.rowsArrived, "the rows are on the page, not yet arrived")
        notes.rowsAppeared()
        #expect(notes.isOpen && notes.rowsArrived)
        notes.rowsAppeared()
        notes.open()
        #expect(notes.rowsArrived, "rows rebuilt while the section stays open are simply there")
        notes.toggle()
        #expect(!notes.isOpen && notes.rowsArrived, "folding has no order: the rows keep their place while the section leaves")
        notes.open()
        #expect(notes.isOpen && !notes.rowsArrived, "the next opening starts over")
        notes.close()
        notes.close()
        #expect(!notes.isOpen)
        #expect(HomeNotesUnfold(isOpen: true).rowsArrived && HomeNotesUnfold(isOpen: true).isOpen, "a section that starts open is there")
    }
}
