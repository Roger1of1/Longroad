import AppPresentation
import Testing

/// 设置「You」页睡眠 RHR 参照点那一行的值（规格 16 第 4 条；D-UI-10 第 13 条）：改过的优先（四舍五入），否则按性别的规格参照，
/// 性别没读过或没填时没有值。
@Suite("睡眠 RHR 参照点的值")
struct SleepRHRReferenceValueTests {

    @Test("改过的值优先，四舍五入；性别不知道时照样给改过的值")
    func overrideWins() {
        #expect(SleepRHRReferenceValue.bpm(override: 57.6, sex: .value(.male)) == 58)
        #expect(SleepRHRReferenceValue.bpm(override: 55.4, sex: .value(.female)) == 55)
        #expect(SleepRHRReferenceValue.bpm(override: 52, sex: .notRead) == 52)
        #expect(SleepRHRReferenceValue.bpm(override: 50, sex: .missing) == 50)
    }

    @Test("没改过：男 60、女 64（AgeParameters 的规格参照）；性别没读过或没填时没有值")
    func defaultsBySex() {
        #expect(SleepRHRReferenceValue.bpm(override: nil, sex: .value(.male)) == 60)
        #expect(SleepRHRReferenceValue.bpm(override: nil, sex: .value(.female)) == 64)
        #expect(SleepRHRReferenceValue.bpm(override: nil, sex: .notRead) == nil)
        #expect(SleepRHRReferenceValue.bpm(override: nil, sex: .missing) == nil)
    }
}
