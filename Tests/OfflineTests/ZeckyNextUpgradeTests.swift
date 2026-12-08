//
//  ZeckyNextUpgradeTests.swift
//  OfflineTests
//
//  Zecky NU8 safety net: which server branch IDs keep syncing.
//

import XCTest
@testable import ZcashLightClientKit

final class ZeckyNextUpgradeTests: XCTestCase {
    let nu7: ConsensusBranchID = 0x7719_0ad9
    let nu63: ConsensusBranchID = 0x37a5_165b
    let nu8 = ZeckyNextUpgrade.nu8BranchID

    func testSameBranchMatches() {
        XCTAssertEqual(ZeckyNextUpgrade.decide(remote: nu7, local: nu7, newest: nu7), .match)
    }

    func testNU8AheadWhenEngineIsAtItsNewest() {
        XCTAssertEqual(ZeckyNextUpgrade.decide(remote: nu8, local: nu7, newest: nu7), .upgradeAhead)
    }

    func testNU8RefusedWhenEngineIsNotAtItsNewest() {
        // Forward only: the server claims NU8 where this engine expects an
        // older upgrade than its newest; something else is wrong.
        XCTAssertEqual(ZeckyNextUpgrade.decide(remote: nu8, local: nu63, newest: nu7), .mismatch)
    }

    func testAnyOtherBranchStillStops() {
        XCTAssertEqual(ZeckyNextUpgrade.decide(remote: 0x1234_5678, local: nu7, newest: nu7), .mismatch)
        XCTAssertEqual(ZeckyNextUpgrade.decide(remote: nu63, local: nu7, newest: nu7), .mismatch)
    }

    func testFlagIsClearedAgain() {
        ZeckyNextUpgrade.shared.set(nu8)
        XCTAssertEqual(ZeckyNextUpgrade.shared.seen, nu8)
        ZeckyNextUpgrade.shared.set(nil)
        XCTAssertNil(ZeckyNextUpgrade.shared.seen)
    }
}
