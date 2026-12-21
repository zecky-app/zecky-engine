# Zecky engine

The Zcash light-client engine (`libzcashlc`) used by Zecky Lock it (iPhone and
Mac) and Zecky Pocket.

## What it is

- **All cryptography, key derivation, proofs and transaction building come from
  the official Zcash core, librustzcash**, as published on crates.io by the Zcash
  developers (MIT OR Apache-2.0). Zecky does not implement any of it.
- **The FFI (the C functions the apps call)** is the official one from
  [zcash-swift-wallet-sdk](https://github.com/zcash/zcash-swift-wallet-sdk) **4.0.0**
  (MIT), imported unchanged in the first commit (tag `upstream-4.0.0`).
- 4.0.0 is the final release of that SDK and does not support NU7. The second
  commit adapts **only the FFI connection code** to the NU7 releases of the
  librustzcash crates. `git diff upstream-4.0.0` shows every change.

## NU7

| | |
|---|---|
| Activation height (mainnet) | 3,543,405 |
| Consensus branch ID | `0x77190AD9` |
| Block spacing after NU7 | 25 seconds (ZIP 218) |
| Source of these values | `zcash_protocol` 0.11.0 (`consensus.rs`) |

Proven by the test `tests::branch_id_for_height_selects_nu7_from_its_mainnet_activation`
(rust/src/lib.rs): `zcashlc_branch_id_for_height` returns NU6.3 (`0x37A5165B`) at
3,543,404 and NU7 (`0x77190AD9`) from 3,543,405.

## Core versions (pinned in Cargo.lock, with crates.io checksums)

zcash_protocol 0.11.0 · zcash_primitives 0.31.0 · zcash_proofs 0.31.0 ·
zcash_client_backend 0.25.0 · zcash_client_sqlite 0.23.0 · zcash_keys 0.17.0 ·
zcash_address 0.14.0 · zcash_transparent 0.11.0 · orchard 0.16.0 ·
sapling-crypto 0.9.0 · pczt 0.10.0 · halo2_proofs 0.4.0 · redjubjub 0.9.0 ·
reddsa 0.6.1

## What the NU7 commit changes (connection code only)

- Dependency versions moved to the NU7 releases; the `[patch]` git pins to
  in-progress librustzcash revisions were removed. All Zcash crates come from
  crates.io releases, checked by checksum in Cargo.lock.
- Two dependencies still come from git, as in upstream 4.0.0: `ur` and
  `ur-registry` from Keystone (they read and write the QR codes of the Keystone
  hardware wallet). Both are pinned to an exact commit, not a tag.
- Community voting is removed: the `zcash_voting` dependency, its FFI functions
  (`zcashlc_voting_*`) and, in the Swift package, its wrapper and tests. Zecky
  does not use it, and it pulled in many crates of its own.
- `rust/src/rng_compat.rs`: `rand` 0.10 has no `OsRng`; the same operating-system
  generator (getrandom → `CCRandomGenerateBytes` on iOS, `getentropy` on macOS) is passed where the new
  APIs ask for an RNG. It panics rather than degrade if the OS generator fails.
- New explicit arguments the crates now require (RNG, clock, network block
  spacing), type conversions, and the ZIP 316 revision 2 address API (the engine
  still emits revision 0 addresses, readable by every wallet).
- The single-use transparent address check keeps a one-day window at the chain
  tip's block spacing, and counts its retry delay in 75-second reference
  blocks, so it checks at the same pace in time before and after NU7.
- Clearer errors: `RecipientAddressExpired` for an expired ZIP 316 revision 2
  address, and `NoSupportedReceivers` for an address with no payable receiver.
- No remaining C function changed its signature; the voting functions are gone.

- `libc` is held at 0.2.189, the version upstream 4.0.0 shipped. From 0.2.190
  libc declares `proc_pidinfo` for macOS only, and `sysinfo` (used by Tor's
  memory quota) then fails to compile for iOS. Check this before moving it.

- Dependency age: every crate in Cargo.lock was published at least 14 days
  before the build (checked against crates.io on November 5, 2026; cutoff
  October 22). 37 newer patch releases were pinned back with
  `cargo update -p <crate> --precise <version>`, among them bls12_381 0.9.0,
  pairing 0.24.0, halo2_proofs 0.4.0, equihash 0.3.0 and aes 0.9.3 (the newer
  ones only change performance). None had to stay new: the NU7 core crates
  themselves were released on October 21.

## Swift additions

- `SDKSynchronizer.scanOverview()` (from 4.0.0-zecky.4): a read-only view of
  the scan state for the apps' sync ring. It only calls the existing read-only
  backend functions `suggestScanRanges()`, `fullyScannedHeight()` and
  `maxScannedHeight()`. No Rust code changed, so 4.0.0-zecky.4 ships the
  4.0.0-zecky.3 library files byte for byte, with the same checksums.

## NU8 (for every app on this engine, 8 Dec 2026)

Rule: every existing `zcashlc_*` function keeps its name, parameters and
behaviour. NU8 only adds new functions. Lock it iPhone and Flip it use the
library and header only (through `fetch-engine.sh`); their Swift layer is
react-native-zcash plus their own patch, so nothing in this repository's
Swift reaches them unless they port it.

**Done, Swift only (`cf72705`, branch `tor-submit`, not tagged):** the
library and header are the 4.0.0-zecky.5 ones, byte for byte, with the same
checksums. Nothing changes for the two React Native apps. To mirror, if
wanted (each is a few lines):

- `LightWalletdInfo` passes on `upgradeName` and `upgradeHeight` (already
  in the protobuf).
- `SDKSynchronizer.serverInfoOverTor(from:)`: one server's GetLightdInfo,
  each over its own Tor circuit (same pattern as `treeStateOverTor`).
- `ValidateServerAction`: the NU8 safety net, with the decision in
  `ZeckyNextUpgrade.decide(remote:local:newest:)`: NU8 (0x42E13092) is
  accepted only when the engine is at its newest known upgrade; anything
  else still stops; kept in memory only. The iPhone patch (Onwards
  `844e4af`) already has the same logic.

The quorum and the allowlist live in each app, not in the engine (Lock it
Mac: `NetworkUpgrade.swift`, `NU8Check`): only "NU8", after NU7, nothing
stored; the owner's node decides alone, otherwise 2 of 3 servers over Tor
from zec.rocks, eu.zec.stardust.rest and rpc.fastz.cash must name the same
height.

**Planned, once zcash_protocol 0.12 is released (with `BranchId::Nu8`):**
how the NU8 height reaches Rust. This engine already has the pattern:
`zcashlc_set_custom_network` sets a process-wide value that `parse_network`
reads, and most functions that take a `network_id` go through
`parse_network` (counted 8 Dec: lib.rs 45 of 47, derivation.rs 11 of 11,
migration.rs 3 of 30; the rest needs check before writing, and code that
matches `NetworkParams::Standard(MainNetwork)`, as lib.rs does for the
anchor retention, must keep working). NU8 follows it:

- New: `zcashlc_set_nu8_activation_height(network_id: u32, height: i64) -> bool`.
  `height` is the agreed NU8 height, or -1 to clear it. Kept in memory only
  (a lock around one optional value per network), never written anywhere.
- `parse_network` wraps Mainnet/Testnet in a parameters type that answers
  NU8's activation with that height (None when cleared) and everything
  else exactly as before. NU8 can only be set after NU7 (forward only);
  any other upgrade cannot be set at all (allowlisted).
- When to call: right before building a payment (propose, create, PCZT),
  with the height the app's check agreed on, and with -1 when there is
  none. Nothing else changes: the same proposal and transaction functions,
  same parameters.
- Until it is called, the engine behaves exactly as today (NU8 unknown).

Not written yet. When it is: a new tag (library and header change), its
SwiftPM checksum, library and header SHA-256 here, and the two apps move
together.

**Releases with NU8 built in.** v4.0.0-zecky.6 (`9c06295`, 17 Dec 2026)
moved the core to the NU8 releases of librustzcash; it had no release file.
v4.0.0-zecky.7 is the same code with `Package.swift` naming its release
file (21 Dec 2026):

- `libzcashlc-swiftpm.xcframework.zip` (every slice): SHA-256
  `3e5abc490478c98d9d901354e412d6e6d8dfdfec26bb0890b03e426037c554de`
- macOS library inside it: SHA-256
  `df7b546a50fd6aabb44727914f91a19a6ccb05f58c52b060a958d5a88dc58648`
- header `zcashlc.h`: unchanged since zecky.5,
  `1d9cada2baa1c0f3c7f8035422e1feecd9f0bd696ce7b07ea686313d2844a2dc`

Built with `make ffi-all` on the owner's Mac (Xcode 27.3), the library Lock
it for Mac builds 23 to 25 ran with.

## Checkpoints

The bundled chain checkpoints seed a new wallet's birthday: a wallet starts
scanning at the newest checkpoint at or below its birthday. 4.0.0-zecky.5
adds mainnet 3,392,500 to 3,550,000 (every 2,500 blocks) and testnet
4,100,000 to 4,590,000 (every 10,000), fetched with the SDK's own
update-checkpoints tool from zec.rocks and checked by its verifier. Six of
the new mainnet checkpoints (3,392,500, 3,450,000, 3,500,000, 3,542,500,
3,545,000, 3,550,000) were compared with an independent node (the
maintainer's own Zaino) and were identical. Checkpoints are package
resources, not part of the Rust library, so the library files and their
checksums are those of 4.0.0-zecky.3.

## Build

On a Mac with Xcode and rustup:

```
make -C BuildSupport install
make ffi-all
```

The result is `BuildSupport/products/libzcashlc.xcframework`. Record its
SHA-256 in the apps' engine checksum tests together with the commit it was
built from. Builds use the committed Cargo.lock (`--locked`).

## Checks

The upstream GitHub workflows (CI on macOS, CodeQL, zizmor, proto sync) and
Dependabot were removed: they target the Zcash team's setup. Every engine
change is checked by `cargo test`, an independent review of the FFI diff and
a full Mac build before it is released.

## Updating

For each Zcash network upgrade or security release of librustzcash: bump the
crates, run `cargo test`, review the FFI diff independently, rebuild, update the
checksum pins in the apps, test on testnet, then one small mainnet send.

## Signing

Every commit and release tag is signed with an SSH key for
`dev@zecky.app`. `allowed_signers` in this repository lists the keys, so
anyone can check them:

```
git -c gpg.ssh.allowedSignersFile=allowed_signers log --show-signature
```

| Key fingerprint | Signs |
|---|---|
| `SHA256:32dP45eSMmVSt/G/CGvcxl/P+MO3Nwj9xeTh/GSA2wc` | the first commits, up to `3a69cb0` (Nov 5, 2026) |
| `SHA256:M6SEmM+7kCA/JG4CsMniVCf9xGJVV1DPGmGvvTZhsSw` | from `ffd2b22` (Nov 6, 2026) |

The first key was made in a temporary build environment and is no longer
available, so a new key, kept on the maintainer's Mac and registered on
GitHub as a signing key, took over on Nov 6, 2026. Nothing signed by the
first key changed.

## Licence

MIT, as the upstream SDK (see LICENSE). The librustzcash crates are MIT OR
Apache-2.0.
