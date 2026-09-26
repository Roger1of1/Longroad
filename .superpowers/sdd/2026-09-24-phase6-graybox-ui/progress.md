阶段 6（灰盒 UI，2026-09-24，基于 main 4706523）；分支 ui-foundation；Q1–Q5 按推荐缺省。
- T1 6db79b8：AppPresentation 包与十个端口、根路由、displayLocale、AppRootView、11 个视图桩。裁定 R-P6-25、26（横竖屏用 ~ipad 四向，不用已弃用的 UIRequiresFullScreen）。
- T2 2e24ff3：strings.py、.gitattributes、UIStringCatalogTests / XcodeCatalogTests；SceneVocabulary（SceneRendering 3.1.0）；legacy 清单 26 个。裁定 R-P6-27、28、29。
- T3 aa5b8be：组合根可注入、App/Debug/UITest、DualVitalsUITests 冒烟 3/3、check-release-harness.sh。裁定 R-P6-30、31、32。
- 合并 baecdb6（冲突：诊断接线取 metricKitArchive + healthSources、README 合并）；2489 全绿；模拟器 0 warning；已配 merge.xcstrings.driver。
- 注意：在 Xcode IDE 里构建会自动把界面字面量抽进 xcstrings（本次已丢弃）；以后以命令行与 strings.py 为准。
- 地基闸待办：R-P6-2/10/12/20/21 过目（Roger）、契约冻结、守门亲手红一次。
