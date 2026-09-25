import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 标注的渲染键都在目录里（Task 23：`SeriesAnnotation.detailKey` = `series.annotation.<kind>`）。
@Suite("图表序列的标注句")
struct SeriesAnnotationCopyTests {

    @Test("每种标注的 detailKey 在目录里、两种语言、过三张禁用表、没有数字")
    func everyAnnotationHasCopy() {
        let catalog = ReportRenderer.catalog()
        for kind in AnnotationKind.allCases {
            let key = "series.annotation." + kind.rawValue
            let entry = catalog.first { $0.key == key }
            #expect(entry != nil, "\(key)")
            for language in CopyLanguage.allCases {
                let text = entry?.copy.text(language) ?? ""
                #expect(!text.isEmpty && CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(key)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(key)")
            }
        }
    }
}
