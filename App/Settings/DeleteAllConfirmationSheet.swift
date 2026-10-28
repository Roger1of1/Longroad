import AppPresentation
import SwiftUI

/// 删除全部数据的确认弹层（阶段 6 Task 8；裁定 R-P5-B11、R-P6-9；样稿 `p-del`，锈红只在这里与数据页那一行，A5）：页边栏 `trash`、标签「Data」+
/// 小注「this iPhone」、关闭键；标题「Delete all data?」、导语（删掉存在这台 iPhone 上的一切、回到第一次打开时的样子、不可撤销）、一句提醒
///（想留一份先取消、导出加密备份）；两张清单——「Deleted」（库里的历史、设置、WHOOP 凭据——不假定连过 WHOOP、留在 app 里的备份文件）与
/// 「Not affected」（Apple 健康、WHOOP 账户、存到别处的备份、可恢复的 App Store 购买），表头右边是条数。页脚：锈红的「Delete everything」
/// （删除中换成「Deleting…」、不可再点）与「Cancel」。
///
/// 只有点了确认才调端口（`DeleteAllModel.confirm`，一次）；取消、关闭键或下滑收起什么也不删；删除中收不起、关闭键与取消都不可用。
/// Public build (`AppEnvironment.whoopAvailable == false`; public release scope): neither list has its WHOOP line (credentials,
/// account), so the counts are three and three. Purchase-free build (`purchasesAvailable == false`): "Not affected" has no App Store
/// purchase line (there is none to restore), so the Beta's counts are three and two.
///
/// 用自建的页而不是 `confirmationDialog`：两张清单放得下，确认与取消都带无障碍标识符（XCUITest 只按标识符定位）。
///
/// On the sheet, two cards (D-UI-15 carried to the sheets, 28 October 2026): the title, the lead and the reminder, then both
/// lists; the footer with the rust outlined "Delete everything" stays on the sheet below them.
struct DeleteAllConfirmationSheet: View {
    let model: DeleteAllModel

    @Environment(AppEnvironment.self) private var environment

    private var removes: [LocalizedStringKey] {
        let whoop: [LocalizedStringKey] = environment.whoopAvailable ? ["settings.data.deleteAll.removes.whoop"] : []
        return ["settings.data.deleteAll.removes.history", "settings.data.deleteAll.removes.settings"]
            + whoop + ["settings.data.deleteAll.removes.backups"]
    }

    private var keeps: [LocalizedStringKey] {
        let whoop: [LocalizedStringKey] = environment.whoopAvailable ? ["settings.data.deleteAll.keeps.whoop"] : []
        let purchase: [LocalizedStringKey] = environment.purchasesAvailable ? ["settings.data.deleteAll.keeps.purchase"] : []
        return ["settings.data.deleteAll.keeps.health"] + whoop + ["settings.data.deleteAll.keeps.savedBackups"] + purchase
    }

    /// The sheet's cards (constants per place): what deleting does, then the two lists.
    private static let leadSeed: Int = 3
    private static let listsSeed: Int = 6

    var body: some View {
        DetailSheetFrame(
            mark: .trash,
            label: Text("settings.data.title"),
            stamp: Text("settings.data.deleteAll.stamp"),
            close: closeAction,
            identifier: AccessibilityID.Settings.deleteAllSheet
        ) {
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                NotebookCard(seed: Self.leadSeed, placement: .sheetColumn, top: 16, bottom: 18) {
                    DetailPageTitle(Text("settings.data.deleteAll.title"))
                    Text("settings.data.deleteAll.lead")
                        .notebookText(.lead)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 10)
                    Text("settings.data.deleteAll.exportFirst")
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NotebookCard(seed: Self.listsSeed, placement: .sheetColumn, top: 16, bottom: 4, endsWithRuledRow: true) {
                    CountedList(heading: Text("settings.data.deleteAll.removes.header"), items: removes, color: .ink)
                    CountedList(heading: Text("settings.data.deleteAll.keeps.header"), items: keeps, color: .ink2)
                        .padding(.top, 22)
                }
            }
        } footer: {
            DetailSheetFooter {
                // Side by side or stacked, one set of buttons (`RowOrColumnLayout`): in the `ViewThatFits` this replaced, the
                // audit's pseudo-language pass flagged "Delete everything" in the stacked copy (Mac close-outs of 22 and 23
                // October 2026).
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4) {
                    buttons
                }
            }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(model.phase == .deleting)
    }

    /// 关闭键：删除中没有（收不起）。
    private var closeAction: NotebookCloseAction? {
        guard model.phase != .deleting else { return nil }
        return NotebookCloseAction(identifier: AccessibilityID.Settings.deleteAllClose) {
            model.cancel()
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button {
            Task { await model.confirm() }
        } label: {
            Text(confirmKey)
        }
        .buttonStyle(NotebookPrimaryButtonStyle(tone: .rust))
        .disabled(model.phase != .confirming)
        .accessibilityIdentifier(AccessibilityID.Settings.deleteAllConfirm)
        Button {
            model.cancel()
        } label: {
            Text("common.cancel")
        }
        .buttonStyle(.notebookSecondary)
        .disabled(model.phase == .deleting)
        .accessibilityIdentifier(AccessibilityID.Settings.deleteAllCancel)
    }

    private var confirmKey: LocalizedStringKey {
        model.phase == .deleting ? "settings.data.deleteAll.deleting" : "settings.data.deleteAll.confirm"
    }
}

/// 一张清单（样稿 `h3.plain` + `.plainlist`）：小型大写的表头左、条数右（Reddit Mono 10.5，最淡的墨），下面每条一行（15.5），上下横线。
private struct CountedList: View {
    let heading: Text
    let items: [LocalizedStringKey]
    let color: NotebookColor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                heading
                    .notebookText(.sectionCaption)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(items.count, format: .number)
                    .notebookText(.stamp)
                    .accessibilityHidden(true)
            }
            .padding(.bottom, 8)
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
            ForEach(items.indices, id: \.self) { index in
                Text(items[index])
                    .notebookText(.body, color: color)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(NotebookColor.rule.color)
                            .frame(height: NotebookMetrics.hairline)
                            .accessibilityHidden(true)
                    }
            }
        }
    }
}
