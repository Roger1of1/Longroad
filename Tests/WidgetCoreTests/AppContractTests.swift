import AppCore
import Foundation
import Testing
@testable import WidgetCore

/// 组件与主 app 之间只靠字面量对上的约定（两边不互相链接，由这里核对）。
@Suite("组件与主 app 的约定")
struct AppContractTests {

    @Test("组件的唯一深链落在 app 的「回到场景屏」")
    func deepLinkLandsOnScene() throws {
        #expect(WidgetCoreConstants.sceneURLString == AppCoreConstants.Links.scene)
        let url = try #require(WidgetCoreConstants.sceneURL)
        #expect(AppLink.parse(url) == .scene)
    }
}
