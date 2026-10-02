import Foundation
import Storage

/// 建行用的硬件更换时刻（规格 5.7）：设置里登记的 WHOOP 更换 ∪ 库里 Apple 夜合成出来的换表时刻（车道 I T32 缺口 ③，裁定 R-P7-I16；
/// `AppleNightAssembler.deviceChanges`：主睡眠心率样本的手表型号与上一个已知型号不同的那一夜的入睡时刻），升序。
/// 引擎（`EngineService`）与读同一批行的地方（报告的「换了设备」说明、序列、行为关联）都从这里取，建出来的行在 `hardwareChanged` 上一致。
/// 没有 Apple 夜（WHOOP 用户）时就是登记的那些。
public enum HardwareChanges {

    public static func all(registered: [Date], store: VitalsStore) async throws -> [Date] {
        let apple = AppleNightAssembler.assemble(try await store.appleNights(from: .distantPast, to: .distantFuture)).deviceChanges
        return (registered + apple).sorted()
    }
}
