import Foundation
import ModelEngine
import Testing
@testable import InspectCore

@Suite("dv-inspect 参数解析")
struct InspectArgumentsTests {

    @Test("只给目录：默认生产口径（快照档案、生产校准预算、做扫描）")
    func directoryOnlyUsesDefaults() throws {
        let parsed = try InspectArguments.parse(["/tmp/store"])
        #expect(parsed.storeDirectory == "/tmp/store")
        #expect(parsed.options == InspectOptions())
        #expect(parsed.options.calibrationSimulations == EngineParameters.CUSUM.calibrationSimulations)
    }

    @Test("选项与目录可以任意顺序；年龄向下取整")
    func optionsParse() throws {
        let parsed = try InspectArguments.parse([
            "--sex", "female", "--age", "36.8", "/tmp/store", "--trained", "--seed", "18446744073709551615",
            "--simulations", "500", "--no-sweep",
        ])
        #expect(parsed.storeDirectory == "/tmp/store")
        #expect(parsed.options.sex == .female)
        #expect(parsed.options.ageYears == 36)
        #expect(parsed.options.isRegularlyTrained == true)
        #expect(parsed.options.seed == UInt64.max)
        #expect(parsed.options.calibrationSimulations == 500)
        #expect(!parsed.options.includesForecastSweep)
    }

    @Test("错误：缺目录、缺值、非法值、未知选项、多余参数、求助")
    func errors() {
        #expect(throws: InspectArguments.ParseError.missingStoreDirectory) { try InspectArguments.parse([]) }
        #expect(throws: InspectArguments.ParseError.missingValue("--age")) { try InspectArguments.parse(["/tmp/a", "--age"]) }
        #expect(throws: InspectArguments.ParseError.invalidValue(option: "--sex", value: "x")) {
            try InspectArguments.parse(["/tmp/a", "--sex", "x"])
        }
        #expect(throws: InspectArguments.ParseError.invalidValue(option: "--age", value: "-3")) {
            try InspectArguments.parse(["/tmp/a", "--age", "-3"])
        }
        #expect(throws: InspectArguments.ParseError.invalidValue(option: "--simulations", value: "0")) {
            try InspectArguments.parse(["/tmp/a", "--simulations", "0"])
        }
        #expect(throws: InspectArguments.ParseError.unknownOption("--bogus")) { try InspectArguments.parse(["/tmp/a", "--bogus"]) }
        #expect(throws: InspectArguments.ParseError.extraArgument("/tmp/b")) { try InspectArguments.parse(["/tmp/a", "/tmp/b"]) }
        #expect(throws: InspectArguments.ParseError.help) { try InspectArguments.parse(["--help"]) }
    }
}
