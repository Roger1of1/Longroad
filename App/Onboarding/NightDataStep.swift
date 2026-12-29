import AppCore
import AppPresentation
import SwiftUI
import VitalsCore

/// 引导的「夜间数据从哪来」一页（Field Notebook 样稿 first-launch 第 4 页；阶段 6 附录 C 裁定 R-P6-34；R-P7-I2）：两条路必选一条，
/// 没有「以后再说」，设置里随时可换。
///
/// - **WHOOP 路**（缺省）：标题与导语，两条条目（WHOOP：夜间 HRV、睡眠心率与睡眠；Apple Watch：同样这些，来自睡觉时戴着的表），
///   然后按连接方式——开发者凭据（正式版本来的连接方式，样稿没画，D-UI-10 第 17 条）是凭据字段（`WhoopCredentialsFields`：小型大写的
///   字段名、Reddit Mono 的输入、钢笔蓝的下划线、可选中复制的回调地址），「Connect WHOOP」在页脚；凭据已存但没连上是页脚一个
///  「Connect / Reconnect WHOOP」与正文里的「Change credentials」；一键登录是页脚的「Sign in with WHOOP」墨色按钮，不放 WHOOP 标志（A7）。
///   没连上的原因写成状态行。页脚还有「Use Apple Watch at night instead ›」。
/// - **连上了**：WHOOP 那一条换成钢笔蓝的勾与「Connected」（不带时刻：端口没有连接时刻）、「Your nights will come from WHOOP.」，
///   Apple Watch 那一条说它照样算白天；页脚是 Continue。
/// - **Apple Watch 路**（「…instead」之后，同一页、页码不变）：标题「Using Apple Watch at night」，三行说明（睡觉戴着、睡前开「睡眠」专注、
///   没戴的夜按缺失），页脚 Continue（写 `nightSource = .appleWatch`）与「Use WHOOP instead」。
///
/// - **Public build** (`model.whoopAvailable == false`; public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md):
///   only the Apple Watch path. No credentials form, no Connect / Sign in with WHOOP, no "Use WHOOP instead" and no footnote about
///   switching to WHOOP; the footer is Continue alone.
///
/// 来源中立（R-P6-36）：标题与导语不假定用户有 WHOOP。WHOOP 那一块是容器 `onboarding.whoopConnect`、Apple Watch 那一块是
/// `onboarding.appleWatchExplainer`（UI 测试按它们判断走的是哪条路）。
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): each source on the WHOOP path is a card of its own (like Home's Notes entries),
/// the connection form and its notes stay on the pad under them; the Apple Watch path's three lines share one card.
///
/// "See an example" (31 October 2026, `ExampleEntry`): the Apple Watch path's footer carries the pen link that opens Home on
/// sample data (`ExampleHomeScreen`, full screen over this page; nothing is read or saved). It is the page that says nights come
/// from a watch worn to sleep, so it is where someone without those nights (an App Review reviewer, a new user) looks; it is in
/// the footer, on screen without scrolling, on the only path the App Store build has. Closing the example comes back here.
struct NightDataStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    @State private var showsExample = false

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.night.label"), identifier: AccessibilityID.Onboarding.step("whoop")) {
            switch model.nightPath {
            case .whoop:
                NightWhoopBody(connection: model.connection, focus: context.titleFocus)
            case .appleWatch:
                NightAppleWatchBody(focus: context.titleFocus)
            }
        } foot: {
            NightDataFoot(model: model, onSeeExample: { showsExample = true })
        }
        #if DEBUG
        // The classic Home's example, as this page is the classic first run's: the builds people get begin on the sample day.
        .fullScreenCover(isPresented: $showsExample) {
            ExampleHomeScreen(origin: .onboarding) {
                showsExample = false
            }
        }
        #endif
    }
}

/// WHOOP 路的正文：标题、导语、两条条目，没连上时另有凭据字段、「Change credentials」、没连上的原因与「在 WHOOP 自己的页面上登录」一句。
private struct NightWhoopBody: View {
    let connection: WhoopConnectionModel
    let focus: AccessibilityFocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnboardingTitle(title: Text("onboarding.night.title"), lead: Text("onboarding.night.lead"), focus: focus)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                    if connection.isConnected {
                        connectedRows
                    } else {
                        sourceRows
                    }
                }
                .padding(.top, NotebookMetrics.onboardingCardLead)
                if !connection.isConnected {
                    connectionDetails
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Onboarding.whoopConnect)
        }
        .task {
            await connection.refresh()
        }
    }

    /// The two sources' cards (WHOOP first, Apple Watch second; the same cards whether connected or not).
    private static let whoopSeed: Int = 2
    private static let appleWatchSeed: Int = 5

    @ViewBuilder
    private var sourceRows: some View {
        NotebookCard(seed: Self.whoopSeed, top: 4, bottom: 4) {
            OnboardingEntryRow(
                mark: .band,
                label: Text("onboarding.night.whoop.label"),
                sentence: Text("onboarding.night.whoop.detail"),
                lowercasesLabel: true
            )
        }
        NotebookCard(seed: Self.appleWatchSeed, top: 4, bottom: 4) {
            OnboardingEntryRow(
                mark: .watch,
                label: Text("onboarding.night.appleWatch.label"),
                sentence: Text("onboarding.night.appleWatch.detail")
            )
        }
    }

    @ViewBuilder
    private var connectedRows: some View {
        NotebookCard(seed: Self.whoopSeed, top: 4, bottom: 4) {
            OnboardingEntryRow(
                mark: .check,
                label: Text("onboarding.night.whoop.label"),
                stamp: Text("onboarding.night.connected.stamp"),
                sentence: Text("onboarding.night.connected.detail"),
                isDone: true,
                lowercasesLabel: true
            )
        }
        NotebookCard(seed: Self.appleWatchSeed, top: 4, bottom: 4) {
            OnboardingEntryRow(
                mark: .watch,
                label: Text("onboarding.night.appleWatch.label"),
                sentence: Text("onboarding.night.appleWatchDay.detail")
            )
        }
    }

    @ViewBuilder
    private var connectionDetails: some View {
        if connection.showsCredentialForm {
            WhoopCredentialsFields(model: connection)
                .padding(.top, 18)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
        }
        if connection.offersCredentialEditing {
            Button {
                connection.editCredentials()
            } label: {
                Text("onboarding.whoop.editCredentials")
            }
            .buttonStyle(.notebookLink(.regular))
            .disabled(connection.isWorking)
            .padding(.top, 8)
            .padding(.leading, NotebookMetrics.textLeading - 6)
            .accessibilityIdentifier(AccessibilityID.Onboarding.editCredentialsButton)
        }
        if let outcome = connection.outcome, outcome != .connected {
            StatusLine(Text(outcome.messageKey))
                .padding(.top, 12)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
        }
        OnboardingFinePrint(text: Text("onboarding.night.signInNote"))
    }
}

/// Apple Watch 路的正文：标题（没有导语）与三行说明，页边栏挂表、月亮与说明记号。The three lines share one card, ruled between
/// them (the card hides the last line's rule: its edge is enough).
private struct NightAppleWatchBody: View {
    let focus: AccessibilityFocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnboardingTitle(title: Text("onboarding.night.appleWatch.title"), focus: focus)
            NotebookCard(seed: 2, top: 4, bottom: 4, endsWithRuledRow: true) {
                RuledRow(mark: .watch, title: Text("onboarding.night.appleWatch.wear"), showsChevron: false)
                RuledRow(mark: .moon, title: Text("onboarding.night.appleWatch.sleepFocus"), showsChevron: false)
                RuledRow(mark: .info, title: Text("onboarding.night.appleWatch.missing"), showsChevron: false)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Onboarding.appleWatchExplainer)
            .padding(.top, NotebookMetrics.onboardingCardLead)
        }
    }
}

/// 夜间数据一页的页脚：按路与连接状态给小字、长链接与动作行（见 `NightDataStep`）。On the Apple Watch path the long link is
/// "See an example" (`onSeeExample`).
private struct NightDataFoot: View {
    let model: OnboardingModel
    let onSeeExample: () -> Void

    private var connection: WhoopConnectionModel { model.connection }

    var body: some View {
        switch model.nightPath {
        case .appleWatch where !model.whoopAvailable:
            // Public build: Apple Watch is the only source, so nothing to switch to.
            exampleLink
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
            }
        case .appleWatch:
            footnote("onboarding.night.appleWatch.footer")
            exampleLink
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
                Button {
                    model.chooseWhoop()
                } label: {
                    Text("onboarding.night.useWhoop")
                }
                .buttonStyle(.notebookSecondary)
                .accessibilityIdentifier(AccessibilityID.Onboarding.useWhoopButton)
            }
        case .whoop:
            if connection.isConnected {
                footnote("onboarding.night.whoopFooter")
                OnboardingActionRow {
                    OnboardingPrimaryButton(model: model, title: "common.continue")
                }
            } else {
                Button {
                    model.chooseAppleWatch()
                } label: {
                    // The chevron is drawn here rather than by the style (`showsChevron`) so the link text is offered the
                    // whole line (`LabelStampLayout`): in the style's HStack it got exactly its own size, and the audit's
                    // pseudo-language pass flagged the wrapped text as possibly clipped. Same look: text, 2 pt, chevron.
                    LabelStampLayout(alignment: .center, gap: 2) {
                        Text("onboarding.night.useAppleWatch")
                            .fixedSize(horizontal: false, vertical: true)
                        LinkChevron()
                    }
                }
                .buttonStyle(.notebookLink(.regular))
                .padding(.leading, -6)
                .accessibilityIdentifier(AccessibilityID.Onboarding.useAppleWatchButton)
                connectAction
            }
        }
    }

    /// 没连上时的主按钮：凭据表单开着是「Connect WHOOP」（与改凭据途中的「Cancel」）；凭据已存是「Connect / Reconnect WHOOP」；
    /// 一键登录是「Sign in with WHOOP」。进行中字换成「Opening WHOOP…」、按钮不可点（按钮件见 `WhoopConnectPanel.swift`）。
    @ViewBuilder
    private var connectAction: some View {
        switch connection.method {
        case .developerCredentials:
            if connection.showsCredentialForm {
                WhoopCredentialsActions(model: connection)
                    .frame(minHeight: NotebookMetrics.buttonHeight, alignment: .leading)
            } else if connection.offersConnect {
                OnboardingActionRow {
                    WhoopConnectButton(model: connection)
                }
            }
        case .oneTap:
            if connection.offersConnect {
                OnboardingActionRow {
                    WhoopSignInButton(model: connection)
                }
            }
        }
    }

    private func footnote(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .notebookText(.fine)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// "See an example ›", aligned with the footer's text as the other long link is (the style's 6 pt inset).
    private var exampleLink: some View {
        ExampleLink(identifier: AccessibilityID.Onboarding.exampleLink, action: onSeeExample)
            .padding(.leading, -6)
    }
}
