import XCTest
@testable import NoScroll

/// Tests/cases.json : les mêmes adresses et les mêmes réponses que pour les filtres JS.
private struct SharedCases: Decodable {
    struct Verdict: Decodable {
        let site: String
        let url: URL
        let on: [String]?
        let off: [String]?
        let expect: String
    }

    struct Stay: Decodable {
        let site: String
        let url: URL
        let expect: Bool
    }

    let verdicts: [Verdict]
    let staysInApp: [Stay]

    static func load() throws -> SharedCases {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("cases.json")
        return try JSONDecoder().decode(SharedCases.self, from: Data(contentsOf: file))
    }
}

final class SiteTests: XCTestCase {
    func testEveryPlatformHasItsSite() {
        XCTAssertEqual(Set(Site.all.keys), Set(Platform.allCases.map(\.rawValue)))
    }

    func testVerdictsMatchSharedTable() throws {
        let cases = try SharedCases.load().verdicts
        XCTAssertGreaterThan(cases.count, 40)
        for item in cases {
            let site = try XCTUnwrap(Site.all[item.site])
            var enabled = Set(site.filters.filter(\.on).map(\.id))
            enabled.formUnion(item.on ?? [])
            enabled.subtract(item.off ?? [])

            let answer: String
            switch site.verdict(for: item.url, enabled: enabled) {
            case .allow: answer = "allow"
            case .block: answer = "block"
            case .redirect(let target): answer = target.absoluteString
            }
            XCTAssertEqual(answer, item.expect, "\(item.url) on:\(item.on ?? []) off:\(item.off ?? [])")
        }
    }

    func testStaysInAppMatchesSharedTable() throws {
        let cases = try SharedCases.load().staysInApp
        XCTAssertGreaterThan(cases.count, 25)
        for item in cases {
            let site = try XCTUnwrap(Site.all[item.site])
            XCTAssertEqual(site.staysInApp(item.url), item.expect, "\(item.site) : \(item.url)")
        }
    }

    func testEveryPatternIsValid() throws {
        for (name, site) in Site.all {
            let patterns = site.rules.flatMap { [$0.pattern, $0.except].compactMap { $0 } } + site.login.compactMap(\.path)
            for pattern in patterns {
                XCTAssertNoThrow(try NSRegularExpression(pattern: pattern), "\(name) : \(pattern)")
            }
        }
    }

    func testHomePagesOpenNormally() {
        for platform in Platform.allCases {
            let everything = Set(platform.site.filters.map(\.id))
            XCTAssertTrue(platform.site.staysInApp(platform.site.home))
            XCTAssertEqual(platform.site.verdict(for: platform.site.home, enabled: everything), .allow)
        }
    }

    func testARedirectionIsNeverBlockedOrRedirectedAgain() throws {
        for item in try SharedCases.load().verdicts {
            guard item.expect.hasPrefix("http"), let target = URL(string: item.expect) else { continue }
            let site = try XCTUnwrap(Site.all[item.site])
            XCTAssertEqual(site.verdict(for: target, enabled: Set(site.filters.map(\.id))), .allow, item.expect)
        }
    }
}
