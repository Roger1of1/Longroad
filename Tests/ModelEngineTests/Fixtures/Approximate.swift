/// 浮点近似比较（全局约束：`abs(a − b) <= tolerance`），容差在每处断言旁写明。本测试目标各文件共用这一份。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}
