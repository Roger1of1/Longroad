import Foundation
import Observation

/// 设置 › Data 的「Share Diagnostics」（阶段 6 Task 8；承接清单「分享诊断」，阶段 5 C 线留的按钮）：脱敏的运行报告
///（`DiagnosticsReportBuilder`：版本、计数与错误码，含每月发出的提醒与小结条数，不含健康读数、WHOOP 编号与令牌）。
///
/// 只在本人点按时生成（`generate()`）——构造与读状态都不生成，没有后台生成、没有自动上传；视图先在页里给本人看全文，本人点分享才经
/// 系统分享面板发出（隐私政策「先给你看报告全文……只有你自己发送才会分享出去」）。关掉预览即丢弃（`discard()`）。
///
/// 生成中再点不再调用端口。生成中关掉：那份结果到了也不显示；关掉之后马上又点开（端口还没回来）：不再调端口，在飞的那份照常显示。
@Observable @MainActor
public final class DiagnosticsModel {

    /// 生成好的报告全文；nil = 还没生成、生成中或已丢弃。
    public private(set) var report: String?
    public private(set) var isGenerating = false
    /// 生成中被关掉了：在飞的结果回来时丢掉。
    @ObservationIgnored private var discardsPending = false
    @ObservationIgnored private let port: any DataRightsPort

    public init(port: any DataRightsPort) {
        self.port = port
    }

    /// 生成一份新报告（本人点「Share Diagnostics」时）。
    public func generate() async {
        guard !isGenerating else {
            // 生成中再点（或关掉又点开）：不重复调端口，让在飞的那份照常显示。
            discardsPending = false
            return
        }
        isGenerating = true
        discardsPending = false
        report = nil
        let generated = await port.diagnosticsReport()
        isGenerating = false
        if !discardsPending {
            report = generated
        }
        discardsPending = false
    }

    /// 关掉预览：丢掉报告（生成中关掉的，结果回来时也丢）。
    public func discard() {
        report = nil
        if isGenerating {
            discardsPending = true
        }
    }
}
