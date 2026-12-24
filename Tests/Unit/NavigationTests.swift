import XCTest
@testable import NoScroll

final class NavigationTests: XCTestCase {
    private func decide(_ address: String, on platform: Platform = .instagram, linkTap: Bool = false,
                        method: String = "GET", from host: String? = "www.instagram.com") throws -> NavigationDecision {
        let url = try XCTUnwrap(URL(string: address))
        let enabled = Set(platform.site.filters.filter(\.on).map(\.id))
        return NavigationRequest(url: url, isLinkTap: linkTap, method: method, currentHost: host)
            .decision(on: platform.site, enabled: enabled)
    }

    func testOrdinaryPageIsAllowed() throws {
        XCTAssertEqual(try decide("https://www.instagram.com/marie/", linkTap: true), .allow)
    }

    func testReelIsBlocked() throws {
        XCTAssertEqual(try decide("https://www.instagram.com/reel/ABC/"), .block("Reels bloqués 🙂"))
    }

    func testShortBecomesOrdinaryVideo() throws {
        let watch = try XCTUnwrap(URL(string: "https://m.youtube.com/watch?v=ABC"))
        XCTAssertEqual(try decide("https://m.youtube.com/shorts/ABC", on: .youtube), .load(watch))
    }

    func testOtherSitesOpenInSafari() throws {
        let url = try XCTUnwrap(URL(string: "https://exemple.fr/article"))
        XCTAssertEqual(try decide(url.absoluteString), .openOutside(url))
    }

    func testMailAndPhoneLinksOpenOutside() throws {
        for address in ["mailto:marie@exemple.fr", "tel:0102030405"] {
            XCTAssertEqual(try decide(address), .openOutside(try XCTUnwrap(URL(string: address))))
        }
    }

    func testOfficialAppsAreNeverOpened() throws {
        for address in ["instagram://user?username=x", "vnd.youtube://watch?v=1", "youtube://x", "snapchat://x",
                        "itms-apps://apps.apple.com/app/id1", "intent://x"] {
            XCTAssertEqual(try decide(address), .cancel, address)
        }
    }

    func testInternalPagesOfTheBrowserAreAllowed() throws {
        for address in ["about:blank", "blob:https://www.instagram.com/1-2", "data:text/html,x"] {
            XCTAssertEqual(try decide(address), .allow, address)
        }
    }

    /// Un lien vers un autre sous-domaine pourrait ouvrir l'appli officielle : on le recharge nous-mêmes.
    func testLinkToAnotherSubdomainIsReloadedHere() throws {
        XCTAssertEqual(try decide("https://l.instagram.com/?u=x", linkTap: true), .reloadHere)
    }

    /// Le rechargement n'est plus une « touche sur un lien » : pas de boucle sans fin.
    func testReloadingHereDoesNotLoop() throws {
        XCTAssertEqual(try decide("https://l.instagram.com/?u=x", linkTap: false), .allow)
    }

    /// iOS refuse les pages non chiffrées, et YouTube passe parfois par une adresse http.
    func testUnencryptedAddressesAreUpgraded() throws {
        let secure = try XCTUnwrap(URL(string: "https://www.instagram.com/p/A/?x=1"))
        XCTAssertEqual(try decide("http://www.instagram.com/p/A/?x=1"), .load(secure))
        XCTAssertEqual(try decide("http://www.instagram.com/login", method: "POST"), .allow)
        let watch = try XCTUnwrap(URL(string: "https://m.youtube.com/watch?v=ABC"))
        XCTAssertEqual(try decide("http://www.youtube.com/shorts/ABC", on: .youtube), .load(watch))
    }

    /// YouTube renvoie certains visiteurs de /watch?v=ID vers /shorts/ID : il faut finir par bloquer.
    func testRefusedRedirectsEndUpBlocked() {
        var redirects = RedirectCounter()
        XCTAssertTrue(redirects.allowsAnother())
        XCTAssertTrue(redirects.allowsAnother())
        XCTAssertFalse(redirects.allowsAnother(), "on ne tourne pas en rond")
        XCTAssertTrue(redirects.allowsAnother(), "mais un nouvel essai reste possible plus tard")
    }

    func testOpeningAPageResetsTheRedirectCount() {
        var redirects = RedirectCounter()
        for _ in 0..<10 {
            XCTAssertTrue(redirects.allowsAnother())
            redirects.reset()
        }
    }

    /// Recharger un envoi de formulaire perdrait son contenu (mot de passe, par exemple).
    func testFormsAreNotReloaded() throws {
        XCTAssertEqual(try decide("https://www.facebook.com/login.php", linkTap: true, method: "POST"), .allow)
    }

    func testLoginPagesStayInApp() throws {
        XCTAssertEqual(try decide("https://accounts.google.com/v3/signin", on: .youtube, from: "m.youtube.com"), .allow)
        XCTAssertEqual(try decide("https://accounts.snapchat.com/v2/login", on: .snapchat, from: "www.snapchat.com"), .allow)
        XCTAssertEqual(try decide("https://www.facebook.com/dialog/oauth?client_id=1"), .allow)
    }
}
