import AppCore
import AppPresentation
import SwiftUI

/// The one page between "Use my data" and Apple's own sheet (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`,
/// 3.1.1 and 3.10 f): what Longroad reads, in one sentence, and that it stays on this iPhone; everything it reads, folded; that it is no
/// medical device; one button. There is no "Allow access" and no "Not now" here: Apple asks for one button before its sheet and for no
/// second way out, and the way out is one step back, to the sample.
///
/// The second page of a first run that begins on the sample day (`OnboardingContent`), and full screen over the sample on Home and over
/// Settings, You (`UseMyDataScreen`). It has no page name and no number: it is a question, not a lesson. "About you" and the region stand
/// in Settings.
struct UseMyDataPage: View {
    let context: OnboardingPageContext
    /// "Continue": Apple's sheet, and what follows from it.
    let goOn: @MainActor () async -> Void

    @State private var showsReads = false
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.notebookMotion) private var motion

    var body: some View {
        OnboardingPage(context: context, label: nil, identifier: AccessibilityID.Onboarding.step("health")) {
            OnboardingTitle(
                title: Text("onboarding.health.own.title"), lead: Text("onboarding.health.own.lead"), focus: context.titleFocus
            )
            NotebookCard(seed: 2, top: 4, bottom: 4, endsWithRuledRow: true) {
                readsRow
                if showsReads {
                    HealthReasonsList(includesAppleWatchNights: environment.nightSource == .appleWatch, showsTitle: false)
                        .transition(.opacity)
                }
            }
            .padding(.top, NotebookMetrics.onboardingCardLead)
            Text(verbatim: MethodsContent.disclaimer.text(AppLanguage.current))
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
        } foot: {
            OnboardingActionRow {
                Button {
                    Task { await goOn() }
                } label: {
                    Text("common.continue")
                }
                .buttonStyle(.notebookPrimary)
                .accessibilityIdentifier(AccessibilityID.Onboarding.healthContinue)
            }
        }
    }

    /// "Everything it reads": a row that unfolds the full list under it, as the folded parts of a detail page do (`DetailDisclosure`).
    private var readsRow: some View {
        RuledRow(title: Text("onboarding.health.own.reads"), showsLeader: false, action: toggleReads) {
            LinkChevron()
                .foregroundStyle(NotebookColor.pen.color)
                .rotationEffect(.degrees(showsReads ? 90 : 0))
        }
        .accessibilityValue(Text(showsReads ? "detail.disclosure.open" : "detail.disclosure.closed"))
        .accessibilityIdentifier(AccessibilityID.Onboarding.healthReadsRow)
    }

    private func toggleReads() {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            showsReads.toggle()
        }
    }
}

/// The same page over Home's sample day, and over Settings, You, full screen. It closes by itself once Apple's sheet has gone; where that
/// went without an answer, the button that opened this page stands there again (`AppEnvironment.isHealthPutOff`). Back, and VoiceOver's
/// escape, close it with nothing asked.
struct UseMyDataScreen: View {
    let onClose: () -> Void

    @State private var access: HealthAccessModel
    @AccessibilityFocusState private var titleFocused: Bool

    init(environment: AppEnvironment, onClose: @escaping () -> Void) {
        _access = State(initialValue: HealthAccessModel(port: environment))
        self.onClose = onClose
    }

    var body: some View {
        UseMyDataPage(
            context: OnboardingPageContext(
                pageNumber: 1, canGoBack: !access.isRequesting, isBusy: access.isRequesting, titleFocus: $titleFocused, back: onClose
            )
        ) {
            await access.startUsing()
            onClose()
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) {
            if !access.isRequesting { onClose() }
        }
        .onAppear { titleFocused = true }
    }
}
