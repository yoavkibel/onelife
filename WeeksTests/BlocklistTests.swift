import XCTest
@testable import Weeks

final class BlocklistTests: XCTestCase {
    func testAddressesReduceToADomain() {
        for input in ["instagram.com", " https://www.Instagram.com/reels?x=1 ", "http://instagram.com:443/"] {
            XCTAssertEqual(Blocklist.domain(from: input), "instagram.com", input)
        }
        XCTAssertEqual(Blocklist.domain(from: "m.tiktok.com"), "m.tiktok.com")
    }

    func testRejectsThingsThatAreNotWebsites() {
        for input in ["", "instagram", "two words.com", "a..com", "192.168.0.1", ".com"] {
            XCTAssertNil(Blocklist.domain(from: input), input)
        }
    }

    func testAddRemoveAndStorageRoundTrip() {
        var list = Blocklist()
        XCTAssertTrue(list.add("tiktok.com"))
        XCTAssertTrue(list.add("www.tiktok.com"))
        XCTAssertTrue(list.add("x.com"))
        XCTAssertEqual(Blocklist(stored: list.stored).domains, ["tiktok.com", "x.com"])
        list.remove("tiktok.com")
        XCTAssertEqual(list.domains, ["x.com"])
    }

    func testStatusOnlyClaimsABlockThatIsInForce() {
        let off = Blocklist.status(enabled: false, authorized: true, mode: .always, gateEnabled: true)
        let noAccess = Blocklist.status(enabled: true, authorized: false, mode: .always, gateEnabled: true)
        let noGate = Blocklist.status(enabled: true, authorized: true, mode: .untilChallenge, gateEnabled: false)
        for status in [off, noAccess, noGate] {
            XCTAssertTrue(status.hasPrefix("Not blocked"), status)
        }
        XCTAssertEqual(Blocklist.status(enabled: true, authorized: true, mode: .always, gateEnabled: false),
                       "Always blocked")
    }

    func testStopsAtTheLimit() {
        var list = Blocklist()
        for i in 0..<Blocklist.limit { XCTAssertTrue(list.add("site\(i).com")) }
        XCTAssertFalse(list.add("one-more.com"))
    }

    func testWhenTheBlockApplies() {
        let list = Blocklist(stored: "x.com")
        XCTAssertEqual(list.active(enabled: true, mode: .always, gateLocked: false), ["x.com"])
        XCTAssertEqual(list.active(enabled: true, mode: .untilChallenge, gateLocked: true), ["x.com"])
        XCTAssertEqual(list.active(enabled: true, mode: .untilChallenge, gateLocked: false), [])
        XCTAssertEqual(list.active(enabled: false, mode: .always, gateLocked: true), [])
    }
}
