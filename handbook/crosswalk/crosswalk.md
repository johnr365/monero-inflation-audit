# crosswalk.md — component × bug-class coverage matrix

Join of the BLIND handbook (sealed pre-exposure, commit `3d9e5f9`) against the inflation audit (I1–I8/B1–B6, A1–A57, AA1–AA38, H1–H46, checks-coverage, FINDINGS §5). One row per non-`none` handbook cell. **Join key** = each audit element's cited `file::symbol`, bucketed into the component that owns it (`component-map.json`). **Classification is in-charter-first**: only inflation/double_spend (and supply-enabling chain_split/consensus_dos) can be COVERED/PARTIAL/UNCOVERED; theft/privacy/rpc → OUT-OF-CHARTER; non-supply split/DoS → OUT-OF-INFLATION-CHARTER. Coverage of an in-charter element counts only when its charter is `in`. This is a coverage map, **not** a correctness proof.

## Tally

| classification | cells |
|---|---|
| COVERED | 25 |
| PARTIAL | 0 |
| UNCOVERED | 0 |
| OUT-OF-CHARTER | 52 |
| OUT-OF-INFLATION-CHARTER | 17 |
| **total non-none cells** | 94 |

In-charter cells (COVERED+PARTIAL+UNCOVERED): **25** — 25 COVERED, 0 PARTIAL, 0 UNCOVERED.

## Matrix

| component | bug_class | sev | like | conf | I/B | A | AA | H | chk | F§5 | classification |
|---|---|---|---|---|---|---|---|---|---|---|---|
| _src-root | chain_split | low | rare | med | - | - | AA13 | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| _src-root | inflation | low | rare | med | - | A50,A54 | - | H33,H45 | no | no | **COVERED** |
| blockchain_db | chain_split | low | rare | low | - | A24,A26,A27,A43 | - | - | yes | no | **COVERED** |
| blockchain_db | consensus_dos | med | poss | med | - | - | - | H16,H39 | yes | no | **COVERED** |
| blockchain_db | double_spend | med | rare | med | B5,B6 | A12,A23,A33,A46,A52 | - | H11,H37,H38,H41 | yes | no | **COVERED** |
| blockchain_db | inflation | low | rare | med | B6 | A20,A28 | AA25,AA28,AA32,AA35,AA38 | - | yes | no | **COVERED** |
| blockchain_db | privacy_leak | low | poss | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| blockchain_db | rpc_wallet_rce_dos | med | poss | med | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| blockchain_utilities | inflation | low | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| blockchain_utilities | privacy_leak | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| checkpoints | chain_split | med | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| checkpoints | consensus_dos | med | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| checkpoints | privacy_leak | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| common | chain_split | low | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| common | consensus_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| common | rpc_wallet_rce_dos | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| crypto | chain_split | med | rare | low | - | - | - | H26 | yes | no | **COVERED** |
| crypto | consensus_dos | low | rare | low | - | - | - | - | yes | no | **OUT-OF-INFLATION-CHARTER** |
| crypto | double_spend | med | rare | med | - | A19,A23,A29,A36,A37 | AA1 | H7,H14,H18,H25 | yes | no | **COVERED** |
| crypto | inflation | low | rare | med | - | A2,A34,A35,A39,A55 | - | H1,H23,H24,H28,H43 | yes | no | **COVERED** |
| crypto | privacy_leak | med | poss | med | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| crypto | rpc_wallet_rce_dos | low | rare | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| crypto | theft_keycompromise | high | rare | med | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| cryptonote_basic | chain_split | med | poss | med | I8 | A24,A25,A27,A43,A57 | AA23 | H15 | yes | no | **COVERED** |
| cryptonote_basic | consensus_dos | med | poss | med | - | - | - | H16 | yes | no | **COVERED** |
| cryptonote_basic | double_spend | low | rare | med | - | A23,A29,A36,A46,A52 | AA27 | H8 | yes | no | **COVERED** |
| cryptonote_basic | inflation | med | rare | med | B2,B4,I8 | A1,A3,A15,A16,A18,A20,A22,A28,A31,A32,A40,A41,A42,A50,A54 | AA7,AA8 | H4,H12,H20,H21,H29,H30,H31,H40,H46 | yes | no | **COVERED** |
| cryptonote_basic | privacy_leak | low | rare | low | - | - | - | - | yes | yes | **OUT-OF-CHARTER** |
| cryptonote_basic | rpc_wallet_rce_dos | low | rare | low | - | - | - | - | yes | yes | **OUT-OF-CHARTER** |
| cryptonote_basic | theft_keycompromise | low | rare | low | - | - | - | - | yes | yes | **OUT-OF-CHARTER** |
| cryptonote_core | chain_split | high | rare | med | I8 | A24,A25,A26,A27,A43,A56,A57 | AA4,AA16 | H32 | yes | no | **COVERED** |
| cryptonote_core | consensus_dos | med | poss | med | - | - | AA10,AA26 | H16,H39 | yes | no | **COVERED** |
| cryptonote_core | double_spend | high | rare | med | I1,I2,I3 | A6,A8,A9,A11,A12,A19,A23,A29,A30,A33,A36,A37,A46,A51,A52 | AA6,AA9,AA24 | H6,H7,H8,H14,H19,H37,H38,H41 | yes | no | **COVERED** |
| cryptonote_core | inflation | high | rare | med | B1,B2,B3,B4,I3,I7,I8 | A11,A15,A16,A18,A20,A22,A28,A31,A32,A34,A40,A41,A42,A47,A50,A53,A54 | AA5,AA18,AA22,AA29,AA30,AA31,AA34,AA36 | H5,H10,H12,H17,H20,H21,H22,H29,H30,H31,H34,H40,H42,H44,H46 | yes | no | **COVERED** |
| cryptonote_core | privacy_leak | low | rare | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| cryptonote_core | rpc_wallet_rce_dos | med | poss | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| cryptonote_core | theft_keycompromise | low | rare | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| cryptonote_protocol | chain_split | med | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| cryptonote_protocol | consensus_dos | med | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| cryptonote_protocol | double_spend | low | rare | med | - | A8,A11,A30 | - | - | no | no | **COVERED** |
| cryptonote_protocol | inflation | low | rare | med | - | A11,A44 | - | - | no | no | **COVERED** |
| cryptonote_protocol | privacy_leak | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| cryptonote_protocol | rpc_wallet_rce_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| daemon | consensus_dos | low | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| daemon | rpc_wallet_rce_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| debug_utilities | privacy_leak | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| debug_utilities | rpc_wallet_rce_dos | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| debug_utilities | theft_keycompromise | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| device | privacy_leak | low | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| device | rpc_wallet_rce_dos | low | rare | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| device | theft_keycompromise | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| device_trezor | privacy_leak | low | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| device_trezor | rpc_wallet_rce_dos | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| device_trezor | theft_keycompromise | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| gen_multisig | privacy_leak | low | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| gen_multisig | theft_keycompromise | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| gen_ssl_cert | theft_keycompromise | med | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| hardforks | chain_split | high | rare | med | - | A57 | - | - | no | no | **COVERED** |
| hardforks | consensus_dos | low | rare | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| mnemonics | rpc_wallet_rce_dos | low | rare | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| mnemonics | theft_keycompromise | med | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| multisig | double_spend | low | rare | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| multisig | privacy_leak | low | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| multisig | rpc_wallet_rce_dos | low | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| multisig | theft_keycompromise | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| net | consensus_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| net | privacy_leak | med | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| net | rpc_wallet_rce_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| p2p | chain_split | low | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| p2p | consensus_dos | med | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| p2p | privacy_leak | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| p2p | rpc_wallet_rce_dos | low | poss | med | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| ringct | chain_split | med | rare | med | - | A26 | - | - | yes | no | **COVERED** |
| ringct | consensus_dos | med | poss | med | - | - | - | - | yes | no | **OUT-OF-INFLATION-CHARTER** |
| ringct | double_spend | med | rare | med | I3 | A7,A11,A19,A23,A29,A36 | AA2 | H13,H18,H25 | yes | no | **COVERED** |
| ringct | inflation | high | rare | med | I3,I4,I5,I6,I7 | A1,A2,A3,A4,A5,A10,A11,A13,A14,A15,A16,A21,A28,A31,A34,A35,A38,A39,A42,A47,A50,A54,A55 | AA11,AA19,AA20 | H1,H2,H3,H4,H5,H9,H10,H17,H20,H23,H24,H27,H28,H34,H35,H42,H43,H44 | yes | no | **COVERED** |
| ringct | privacy_leak | low | rare | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| ringct | rpc_wallet_rce_dos | low | rare | low | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| ringct | theft_keycompromise | low | rare | med | - | - | - | - | yes | no | **OUT-OF-CHARTER** |
| rpc | consensus_dos | med | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| rpc | privacy_leak | med | poss | high | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| rpc | rpc_wallet_rce_dos | high | likely | high | - | - | - | - | no | no | **OUT-OF-CHARTER** |
| serialization | chain_split | med | poss | med | I8 | A24,A25,A56 | AA3 | H15,H26,H32 | no | no | **COVERED** |
| serialization | consensus_dos | med | poss | med | - | - | - | - | no | no | **OUT-OF-INFLATION-CHARTER** |
| serialization | double_spend | low | rare | med | - | A29,A37 | - | - | no | no | **COVERED** |
| serialization | inflation | low | rare | med | I8 | - | - | - | no | no | **COVERED** |
| serialization | privacy_leak | low | rare | low | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| serialization | rpc_wallet_rce_dos | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| simplewallet | privacy_leak | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| simplewallet | rpc_wallet_rce_dos | low | rare | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| simplewallet | theft_keycompromise | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| wallet | privacy_leak | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| wallet | rpc_wallet_rce_dos | med | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |
| wallet | theft_keycompromise | high | poss | med | - | - | - | - | no | yes | **OUT-OF-CHARTER** |

## Notes on PARTIAL / reclassified cells

- **_src-root / chain_split** (OUT-OF-INFLATION-CHARTER, sev=low): config-divergence is a non-supply split; related AA13 (difficulty/timestamp) is out-of-charter; constants themselves compile-time, attacker-immutable.
- **blockchain_utilities / inflation** (OUT-OF-INFLATION-CHARTER, sev=low): --dangerous-unverified-import corrupts LOCAL DB emission counter only; not a network supply break (A22: already_generated_coins node-local, attacker-uninfluenceable).
- **hardforks / chain_split** (COVERED, sev=high): RESOLVED by A57 (cross-walk G1): well-formedness is RUNTIME-ENFORCED (add_fork rejects non-monotonic version/height/time + threshold>100), the mainnet schedule is source-pinned with HF16 corroborated by FINDINGS§5 last-legacy 2,689,607 = HF16-1, all 16 boundaries sit below the last hardcoded checkpoint height 3,661,900, HF_VERSION_* macros are consistent, and a wrong constant is fail-closed for inflation (silently-dropped row -> missing fork -> non-supply split, checkpoint-caught). Transition LOGIC also covered (A32/H21/A20/A54/AA8). -> COVERED.
- **multisig / double_spend** (OUT-OF-CHARTER, sev=low): FINDINGS §5: multisig tx byte-identical to single-signer at consensus (same CLSAG verifier A19); flaw = theft-between-cosigners, not network double-spend.

## Per-component roll-up

| component | cells | COV | PART | UNCOV | OOC | OOIC |
|---|---|---|---|---|---|---|
| _src-root | 2 | 1 | 0 | 0 | 0 | 1 |
| blockchain_db | 6 | 4 | 0 | 0 | 2 | 0 |
| blockchain_utilities | 2 | 0 | 0 | 0 | 1 | 1 |
| blocks | 0 | 0 | 0 | 0 | 0 | 0 |
| checkpoints | 3 | 0 | 0 | 0 | 1 | 2 |
| common | 3 | 0 | 0 | 0 | 1 | 2 |
| crypto | 7 | 3 | 0 | 0 | 3 | 1 |
| cryptonote_basic | 7 | 4 | 0 | 0 | 3 | 0 |
| cryptonote_core | 7 | 4 | 0 | 0 | 3 | 0 |
| cryptonote_protocol | 6 | 2 | 0 | 0 | 2 | 2 |
| daemon | 2 | 0 | 0 | 0 | 1 | 1 |
| daemonizer | 0 | 0 | 0 | 0 | 0 | 0 |
| debug_utilities | 3 | 0 | 0 | 0 | 3 | 0 |
| device | 3 | 0 | 0 | 0 | 3 | 0 |
| device_trezor | 3 | 0 | 0 | 0 | 3 | 0 |
| gen_multisig | 2 | 0 | 0 | 0 | 2 | 0 |
| gen_ssl_cert | 1 | 0 | 0 | 0 | 1 | 0 |
| hardforks | 2 | 1 | 0 | 0 | 0 | 1 |
| mnemonics | 2 | 0 | 0 | 0 | 2 | 0 |
| multisig | 4 | 0 | 0 | 0 | 4 | 0 |
| net | 3 | 0 | 0 | 0 | 2 | 1 |
| p2p | 4 | 0 | 0 | 0 | 2 | 2 |
| ringct | 7 | 3 | 0 | 0 | 3 | 1 |
| rpc | 3 | 0 | 0 | 0 | 2 | 1 |
| serialization | 6 | 3 | 0 | 0 | 2 | 1 |
| simplewallet | 3 | 0 | 0 | 0 | 3 | 0 |
| wallet | 3 | 0 | 0 | 0 | 3 | 0 |
