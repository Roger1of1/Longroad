import AppCore
import AppPresentation
import SceneEngine
import SwiftUI

/// The Energy page (LP4 Step C, 10 November 2026; LP4-D7): what the figure's spirit follows now, in plain words. The headline card
/// (the band, and where it comes from: the answer to "How do you feel?" with its time, or "Estimated" from the body), then "How
/// it's figured" (an answer counts for 3 hours, until a recorded sleep or 4 AM; without one the figure follows the same forecast
/// as the sky; on a recovery day it is kept steady at most) and the data sources. No chart, no confidence (D-UI-10 rule 5). The
/// page reads the same readout as Home (`HomeReadouts.energy`).
struct EnergyDetailPage: View {
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    var body: some View {
        DetailSheetFrame(mark: .checkIn, label: Text(HomeLayout.Entry.energy.labelKey), stamp: stamp, close: close,
                         identifier: AccessibilityID.Detail.sheet) {
            VStack(alignment: .leading, spacing: 0) {
                DetailPiece(seed: DetailPieces.headline) {
                    DetailPageTitle(title)
                    DetailLead(lead)
                }
                DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                    HowItsFigured(Text("detail.energy.how \(Self.validityHours) \(scenedayEnd, format: .dateTime.hour().minute())"))
                }
                DetailSheetSection {
                    DataSourceSection(rows: model.dataSources(for: .energy), showsDataByWhoop: model.showsDataByWhoop(for: .energy))
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.energy.rawValue)))
        }
    }

    @Environment(\.calendar) private var calendar

    /// How long an answer counts (`SceneConstants.Scene.CurrentEnergy.validity`), in whole hours.
    private static let validityHours: Int = Int((SceneConstants.Scene.CurrentEnergy.validity / 3_600).rounded())

    /// The scene day's end as a time of day (`SceneConstants.Scene.horizonHour`, 4 AM), for the method's sentence.
    private var scenedayEnd: Date {
        calendar.date(bySettingHour: SceneConstants.Scene.horizonHour, minute: 0, second: 0, of: readouts.now) ?? readouts.now
    }

    private var stamp: Text? {
        switch readouts.energy {
        case .reading(let readout): ReadoutText.energyStamp(readout.source)
        case .unknown, .waiting: Text("detail.stamp.onHold")
        }
    }

    private var title: Text {
        switch readouts.energy {
        case .reading(let readout): Text(ReadoutText.energyBand(readout.band))
        case .unknown: Text("home.energy.unknown")
        case .waiting: Text("home.entry.pending")
        }
    }

    /// One sentence: until when the figure keeps this, or why there is nothing to follow.
    private var lead: Text {
        switch readouts.energy {
        case .reading(let readout):
            if readout.heldBack { return Text("detail.energy.lead.heldBack") }
            switch readout.source {
            case .reported: return Text("detail.energy.lead.reported")
            case .estimated: return Text("detail.energy.lead.estimated")
            }
        case .unknown(let lastAnswerAt):
            return lastAnswerAt == nil ? Text("detail.energy.lead.unknown") : Text("detail.energy.lead.expired")
        case .waiting:
            return Text("home.energy.wait.context")
        }
    }
}
