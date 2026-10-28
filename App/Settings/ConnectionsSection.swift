import AppPresentation
import Ingestion
import SwiftUI

/// 设置的「Connections」一节（阶段 6 第 3.4 节；样稿 `p-set` 的 Connections）：夜间数据两选一（铅笔圈住生效的那个，换来源先问，R-P6-35）、
/// 跨源不一致时的提示（只在 `CrossSourceNotice.shows` 时，R-P6-14）、WHOOP ▸（连接状态）、Apple Health ▸（读什么）。
/// 脚注：夜间数据是什么、换来源基线从头建。
///
/// Public build (`environment.whoopAvailable == false`; docs/plans/2026-10-22-public-release-apple-watch-only.md): Apple Watch is the
/// only night-data source, so there is no night-source switch, no cross-source row (it compares Apple Watch with WHOOP) and no WHOOP
/// row; the section is Apple Health alone, and its footnote says the nights come from Apple Watch.
struct ConnectionsSection: View {
    let crossSource: CrossSourceRHRStatus?
    let open: (SettingsRoute) -> Void

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        IndexSection(
            mark: .link, title: Text("settings.connections.header"), footnote: footnote, style: .card(seed: SettingsCardSeed.connections)
        ) {
            if environment.whoopAvailable {
                NightSourceRow(model: NightSourceChoiceModel(whoop: environment, settings: environment))
                if CrossSourceNotice.shows(crossSource) {
                    CrossSourceNoticeRow {
                        open(.methodsTopic(.dataSources))
                    }
                }
                RuledRow(title: Text("settings.whoop.title"), showsChevron: true, action: { open(.whoop) }) {
                    Text(WhoopSettingsPage.statusKey(environment.whoopState))
                        .notebookText(.secondary)
                }
                .accessibilityIdentifier(AccessibilityID.Settings.whoopPage)
            }
            RuledRow(
                title: Text("settings.health.header"),
                subtitle: Text("settings.health.reads"),
                showsChevron: true,
                action: { open(.appleHealth) }
            )
            .accessibilityIdentifier(AccessibilityID.Settings.healthPage)
        }
    }

    private var footnote: Text {
        environment.whoopAvailable ? Text("settings.nightData.footer") : Text("settings.connections.footer.public")
    }
}
