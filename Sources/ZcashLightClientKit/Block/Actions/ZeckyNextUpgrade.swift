//
//  ZeckyNextUpgrade.swift
//
//  Zecky (NU8, Dec 2026): what Lock it needs to stay safe when the network
//  upgrades before the wallet does. Swift only; the Rust library is unchanged.
//

import Foundation

/// The network upgrade the server reports that this engine does not know yet
/// (only NU8 is accepted), from the latest server check. In memory only:
/// another server, or a later check that matches, clears it.
public final class ZeckyNextUpgrade: @unchecked Sendable {
    public static let shared = ZeckyNextUpgrade()
    /// NU8, as given in Zcash Labs' wallet guidance (Dec 2026).
    public static let nu8BranchID: ConsensusBranchID = 0x42E1_3092

    public enum Decision: Equatable { case match, upgradeAhead, mismatch }

    /// `remote`: the server's branch at its tip; `local`: this engine's branch
    /// for that height; `newest`: this engine's newest known branch.
    public static func decide(remote: ConsensusBranchID, local: ConsensusBranchID, newest: ConsensusBranchID) -> Decision {
        if remote == local { return .match }
        if remote == nu8BranchID, local == newest { return .upgradeAhead }
        return .mismatch
    }

    private let lock = NSLock()
    private var branch: ConsensusBranchID?

    func set(_ value: ConsensusBranchID?) {
        lock.lock(); defer { lock.unlock() }
        branch = value
    }

    /// Non-nil while the network runs an upgrade this engine cannot send in.
    public var seen: ConsensusBranchID? {
        lock.lock(); defer { lock.unlock() }
        return branch
    }
}

/// One server's answer to GetLightdInfo, as far as the upgrade check needs it.
public struct ZeckyServerInfo: Equatable, Sendable {
    public let chainName: String
    public let consensusBranchID: String
    public let blockHeight: UInt64
    public let upgradeName: String
    public let upgradeHeight: UInt64

    public init(chainName: String, consensusBranchID: String, blockHeight: UInt64, upgradeName: String, upgradeHeight: UInt64) {
        self.chainName = chainName
        self.consensusBranchID = consensusBranchID
        self.blockHeight = blockHeight
        self.upgradeName = upgradeName
        self.upgradeHeight = upgradeHeight
    }
}
