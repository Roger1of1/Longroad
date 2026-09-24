import Foundation

extension ActionConstants {

    /// 日动作的优先级（规格 8.3 第二层；裁定 R-A2）。
    public enum Priority {

        /// 同日多条候选时的取舍顺序 D > A > B > C：取第一个没被挡的，其余记 `lowerPriority`。
        // 裁定值，规格未给：规格 8.3 第二层原为「由第 9 节的随机化决定显示与否」，9.2 已于 2026-09-18 改为按读段随机化节奏、
        // 没有「不显示」的对照臂，第二层无所依托，多源同日也没有规则（裁定 R-A2）。D 在前：它是恢复不足或负荷过高时的护栏，
        // 说错方向的代价高于少一次走路提示；其余按 Roger 的杠杆顺序「日间活动 > 睡眠 > 运动」；B 先于 C：两者常同日（晚睡导致
        // 欠觉），B 指向原因且是具体钟点（规格 8.5「具体可完成」）。进校准清单第 27 条。
        public static let order: [ActionID] = [.easyDay, .walk, .bedtime, .extraSleep]
    }
}
