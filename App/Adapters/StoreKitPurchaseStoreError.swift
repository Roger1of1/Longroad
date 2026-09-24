import Foundation

/// StoreKit 适配器自己的失败。
enum StoreKitPurchaseStoreError: Error, Equatable {
    /// App Store 没返回这件商品（App Store Connect 没配、没审过、或本地 StoreKit 配置没挂上）。
    case productUnavailable(String)
}
