// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
        .library(name: "Storage", targets: ["Storage"]),
        .library(name: "HealthKitSource", targets: ["HealthKitSource"]),
        .library(name: "Ingestion", targets: ["Ingestion"]),
        .library(name: "ModelEngine", targets: ["ModelEngine"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
        .target(name: "Storage", dependencies: ["VitalsCore"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage"]),
        .target(name: "HealthKitSource", dependencies: ["VitalsCore"]),
        .testTarget(name: "HealthKitSourceTests", dependencies: ["HealthKitSource"]),
        .target(name: "Ingestion", dependencies: ["VitalsCore", "WhoopClient", "Storage", "HealthKitSource", "ModelEngine"]),
        .testTarget(name: "IngestionTests", dependencies: ["Ingestion", "Storage", "HealthKitSource", "ModelEngine"]),
        // 阶段 2 计算引擎。只依赖 VitalsCore；不 import SwiftData / HealthKit / os(Global Constraints)。
        .target(name: "ModelEngine", dependencies: ["VitalsCore"]),
        .testTarget(name: "ModelEngineTests", dependencies: ["ModelEngine", "VitalsCore"]),
    ]
)
