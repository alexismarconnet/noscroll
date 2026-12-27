import XCTest
@testable import NoScroll

final class FilterScriptsTests: XCTestCase {
    private func config(_ platform: Platform, _ enabled: Set<String>) throws -> [String: Any] {
        let script = FilterScripts(platform: platform, enabled: enabled).config
        let prefix = "window.__NOSCROLL__ = "
        XCTAssertTrue(script.hasPrefix(prefix) && script.hasSuffix(";\n"))
        let json = Data(script.dropFirst(prefix.count).dropLast(2).utf8)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
    }

    /// Ce que le JS attend, exactement (voir config() dans tools/filter-tester/lib.mjs).
    func testConfigGivenToThePages() throws {
        for platform in Platform.allCases {
            let enabled = Set(platform.site.filters.filter(\.on).map(\.id))
            let config = try config(platform, enabled)
            let keys: Set = ["home", "hosts", "rules", "filters", "css"]
            XCTAssertEqual(Set(config.keys), platform == .snapchat ? keys.union(["width"]) : keys)
            XCTAssertEqual(config["width"] as? Int, platform.site.width)
            XCTAssertEqual(config["home"] as? String, platform.site.home.absoluteString)
            XCTAssertEqual(config["hosts"] as? [String], platform.site.hosts)

            let filters = try XCTUnwrap(config["filters"] as? [String: Bool])
            XCTAssertEqual(Set(filters.keys), Set(platform.site.filters.map(\.id)))
            XCTAssertEqual(Set(filters.filter(\.value).keys), enabled)

            let rules = try XCTUnwrap(config["rules"] as? [[String: String]])
            XCTAssertEqual(rules.map { $0["pattern"] }, platform.site.rules.map(\.pattern))
            XCTAssertTrue(rules.allSatisfy { $0["block"] != nil || $0["redirect"] != nil })

            XCTAssertEqual(config["css"] as? String, Resources.text("app.css") + Resources.text(platform.rawValue + ".css"))
        }
    }

    func testCommonToolsComeBeforeTheSiteScript() throws {
        for platform in Platform.allCases {
            let logic = FilterScripts(platform: platform, enabled: []).logic
            let tools = try XCTUnwrap(logic.range(of: "window.NoScroll = {"))
            let start = try XCTUnwrap(logic.range(of: "NS.start()", options: .backwards))
            XCTAssertLessThan(tools.lowerBound, start.lowerBound)
        }
    }
}
