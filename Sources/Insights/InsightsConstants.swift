import Foundation

/// `Insights` 的常量集中处（计划 Global Constraints「常量集中」）：子枚举一个文件一个（Coverage、Confidence、Readiness、OffSignal、Series、
/// Digest、Associations、CheckIn、Export）。每条带规格章节号或裁定号；规格没给的写「裁定值，规格未给」并进计划的校准清单。
/// Task 3 只填本任务用到的与裁定表已定死的值；其余子枚举由各自的任务（T19–T25）往里加。
public enum InsightsConstants {}
