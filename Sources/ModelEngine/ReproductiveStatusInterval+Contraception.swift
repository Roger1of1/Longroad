import Foundation
import VitalsCore

extension ReproductiveStatusInterval.Kind {
    /// 口服 / 贴片 / 环 / 植入 / 注射，以及没写方式的避孕记录：按激素避孕不建周期（R-P7-18；未写方式按安全方向处理，裁定 R-P7-M3）。
    var isHormonalContraception: Bool {
        switch self {
        case .contraceptionOral, .contraceptionPatch, .contraceptionRing, .contraceptionImplant, .contraceptionInjection,
             .contraceptionUnspecified:
            true
        case .contraceptionIntrauterine, .pregnancy, .lactation:
            false
        }
    }
}
