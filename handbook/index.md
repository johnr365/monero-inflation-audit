# index.md — AI Codebase Handbook master index

Baseline pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418` (v0.18.0.0-1809-g101e60713). One row per component, projected mechanically from each page's YAML front-matter. Risk cells are the page's own `sev` label per bug class (a coverage/attention map, NOT a proof of correctness — see README). Dependency graph: see `relations.md`.

## Components (27) — risk heatmap

| component | path | depth | consensus | infl | dblsp | split | cDoS | theft | priv | rpc |
|---|---|---|---|---|---|---|---|---|---|---|
| [_src-root](components/_src-root.md) | `src/` | deep | true | low | · | low | · | · | · | · |
| [blockchain_db](components/blockchain_db.md) | `src/blockchain_db/` | deep | true | low | med | low | med | · | low | med |
| [checkpoints](components/checkpoints.md) | `src/checkpoints/` | deep | true | · | · | med | med | · | low | · |
| [crypto](components/crypto.md) | `src/crypto/` | deep | true | low | med | med | low | high | med | low |
| [cryptonote_basic](components/cryptonote_basic.md) | `src/cryptonote_basic/` | deep | true | med | low | med | med | low | low | low |
| [cryptonote_core](components/cryptonote_core.md) | `src/cryptonote_core/` | deep | true | high | high | high | med | low | low | med |
| [hardforks](components/hardforks.md) | `src/hardforks/` | deep | true | · | · | high | low | · | · | · |
| [ringct](components/ringct.md) | `src/ringct/` | deep | true | high | med | med | med | low | low | low |
| [serialization](components/serialization.md) | `src/serialization/` | deep | true | low | low | med | med | · | low | med |
| [blockchain_utilities](components/blockchain_utilities.md) | `src/blockchain_utilities/` | shallow | false | low | · | · | · | · | low | · |
| [blocks](components/blocks.md) | `src/blocks/` | shallow | false | · | · | · | · | · | · | · |
| [common](components/common.md) | `src/common/` | shallow | false | · | · | low | low | · | · | low |
| [cryptonote_protocol](components/cryptonote_protocol.md) | `src/cryptonote_protocol/` | shallow | false | low | low | med | med | · | low | low |
| [daemon](components/daemon.md) | `src/daemon/` | shallow | false | · | · | · | low | · | · | low |
| [daemonizer](components/daemonizer.md) | `src/daemonizer/` | shallow | false | · | · | · | · | · | · | · |
| [debug_utilities](components/debug_utilities.md) | `src/debug_utilities/` | shallow | false | · | · | · | · | low | low | low |
| [device](components/device.md) | `src/device/` | shallow | false | · | · | · | · | med | low | low |
| [device_trezor](components/device_trezor.md) | `src/device_trezor/` | shallow | false | · | · | · | · | med | low | med |
| [gen_multisig](components/gen_multisig.md) | `src/gen_multisig/` | shallow | false | · | · | · | · | med | low | · |
| [gen_ssl_cert](components/gen_ssl_cert.md) | `src/gen_ssl_cert/` | shallow | false | · | · | · | · | med | · | · |
| [mnemonics](components/mnemonics.md) | `src/mnemonics/` | shallow | false | · | · | · | · | med | · | low |
| [multisig](components/multisig.md) | `src/multisig/` | shallow | false | · | low | · | · | med | low | low |
| [net](components/net.md) | `src/net/` | shallow | false | · | · | · | low | · | med | low |
| [p2p](components/p2p.md) | `src/p2p/` | shallow | false | · | · | low | med | · | low | low |
| [rpc](components/rpc.md) | `src/rpc/` | shallow | false | · | · | · | med | · | med | high |
| [simplewallet](components/simplewallet.md) | `src/simplewallet/` | shallow | false | · | · | · | · | med | med | low |
| [wallet](components/wallet.md) | `src/wallet/` | shallow | false | · | · | · | · | high | med | med |

## Risk roll-up (count of components with non-`none` label, by class)

| class | crit | high | med | low |
|---|---|---|---|---|
| inflation | 0 | 2 | 1 | 6 |
| double_spend | 0 | 1 | 3 | 4 |
| chain_split | 0 | 2 | 6 | 4 |
| consensus_dos | 0 | 0 | 9 | 5 |
| theft_keycompromise | 0 | 2 | 7 | 4 |
| privacy_leak | 0 | 0 | 5 | 14 |
| rpc_wallet_rce_dos | 0 | 1 | 5 | 13 |

## Deep components (symbol annexes in `deep/`)

- **_src-root**
- **blockchain_db** — annex: `deep/blockchain_db.symbols.md`
- **checkpoints** — annex: `deep/checkpoints.symbols.md`
- **crypto** — annex: `deep/crypto.symbols.md`
- **cryptonote_basic** — annex: `deep/cryptonote_basic.symbols.md`
- **cryptonote_core** — annex: `deep/cryptonote_core.symbols.md`
- **hardforks** — annex: `deep/hardforks.symbols.md`
- **ringct** — annex: `deep/ringct.symbols.md`
- **serialization** — annex: `deep/serialization.symbols.md`
