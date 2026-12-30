import XCTest
@testable import TicketKit

final class TicketTests: XCTestCase {
    func testCleanedLines() {
        func dish(_ name: String, reference: Bool = false) -> Dish {
            Dish(name: name, isReference: reference)
        }
        let matcher = DishMatcher(dishes: [dish("加州卷"), dish("多春魚"), dish("牛肉麵"),
                                           dish("加熱說明", reference: true)], aliases: [
            TextNormalizer.normalize("多多麵"): LearnedAlias(text: "多多麵", dish: "牛肉麵"),
            TextNormalizer.normalize("免洗筷"): LearnedAlias(text: "免洗筷", dish: nil),
            TextNormalizer.normalize("加州餅"): LearnedAlias(text: "加州餅", dish: "已移除"),
        ])
        let examples: [(String, [String])] = [
            ("1 x 加州卷 $18.80", ["加州卷"]),
            ("2份 多春鱼", ["多春鱼"]),
            ("多多麵", ["多多麵"]),
            ("少辣", []), ("加辣", []), ("多蔥", []), ("加熱說明", []),
            ("加州餅", []), ("免洗筷", []), ("Table 12", []),
            ("CASHEW CHICKEN", ["CASHEW CHICKEN"]), ("１ × 牛肉麵", ["牛肉麵"]),
            ("牛肉麵\n加辣\n加州卷\n多春魚", ["牛肉麵", "加州卷", "多春魚"])
        ]
        for (line, expected) in examples {
            let parsed = TicketLineParser.parse([line], knownNames: matcher.knownNames)
            XCTAssertEqual(parsed.map(\.cleaned), expected, line)
        }
    }

    func testModifierAndDishWithSamePrefix() {
        let parser = TicketParser(menu: ["加州卷", "多春魚"])
        let result = parser.parse("1 x 加州卷 $18.80\n加辣\n2份 多春鱼")
        XCTAssertEqual(result.map(\.matches), [["加州卷"], ["多春魚"]])
    }

    func testKnownAliasAndIgnoreOverride() {
        let parser = TicketParser(menu: ["牛肉麵"], aliases: ["多多麵": "牛肉麵", "招牌麵": "牛肉麵"],
                                  ignored: ["招牌麵"])
        XCTAssertEqual(parser.parse("多多麵\n招牌麵").map(\.matches), [["牛肉麵"]])
    }

    func testRemovedMenuEntryDoesNotOverrideModifier() {
        let parser = TicketParser(menu: [], aliases: ["加州餅": "已移除"])
        XCTAssertTrue(parser.parse("加州餅").isEmpty)
    }

    func testUnknownLineIsNotAnOrder() {
        let parser = TicketParser(menu: ["牛肉麵"])
        XCTAssertEqual(parser.parse("CASHEW CHICKEN").first?.matches, [])
        XCTAssertTrue(parser.parse("   \n\nTABLE 4").isEmpty)
    }

    func testEditDistanceAndShortStrings() {
        let parser = TicketParser(menu: ["香菇雞湯", "炒飯"])
        XCTAssertEqual(parser.parse("香姑雞湯").first?.matches, ["香菇雞湯"])
        XCTAssertEqual(parser.parse("炒麵").first?.matches, [])
    }
}
