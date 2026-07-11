# T-ISOG — Unaudited isogeny / field constants (leaf-encoding arithmetic)

**Verdict: REFUTED — Phase-A static + independent arithmetic recompute + behavioral round-trip.**
The inflation-critical constants (the Ed25519→Wei25519 *leaf-encoding coordinate map* that puts
output/commitment points into the curve tree) are **byte-exact correct**. **All 6 audited constants
now verified:** 5 by exact field arithmetic against their documented definitions, and the 6th
(`fe_msqrt2b`) by a behavioral port of `torsion_check_vartime` that correctly classifies known
points (closure recorded below). The earlier scoped residual on `fe_msqrt2b` is **CLOSED**.

Pins: FORK `8ed2f78` (beta.2.0). Constants live in `src/crypto/crypto-ops-data.c` and carry the dev
`// TODO: double check these consts`. Verification done with a standalone big-integer field
calculator (no Monero code executed, no network). **Both scripts are committed verbatim (with
expected output) in `research/tisog-repro-scripts.md`** — they are pure public-constant arithmetic
(zero-risk), so embedded there as audit artifacts; the runnable copies also live in the gitignored
`fcmp-audit/repro/` for local execution.

---

## Risk hypothesis (from the plan)

A wrong isogeny/field constant maps leaf inputs to the wrong curve points. If the map is still
bijective over the wrong domain, a membership proof could verify for a leaf that does not correspond
to any real on-chain commitment → spend of a non-existent output = direct inflation, silent at
verify and NOT catchable by the C++ balance check. Kill criterion: independently recompute the six
constants from the Ed25519↔Wei25519 isogeny params and confirm byte-equality; confirm
`point_to_ed_derivatives` / `fe_ed_derivatives_to_wei_x_y` implement the correct injective map.

## The six constants and where they are used

| const | definition (comment) | consensus consumer | role |
|---|---|---|---|
| `fe_a_sub_d` | a − d | `torsion_check_vartime` (e,u,w setup); `check_e_u_w` B=(a−d)² | (e,u,w) curve coeff |
| `fe_a0` | A0 = 2(a+d) | same; `inv_psi1` A·e² term | (e,u,w) curve coeff |
| `fe_ap` | Ap = −2·A0 | `inv_psi2` | isogeny step |
| `fe_a_inv_3` | A/3 | **`fe_ed_derivatives_to_wei_x_y` (crypto-ops.c:4060)** | **leaf-encoding x-shift** |
| `fe_c` | √(−(A+2)) | **`fe_ed_derivatives_to_wei_x_y` (crypto-ops.c:4071)** | **leaf-encoding y-scale** |
| `fe_msqrt2b` | −√(2b) | **only** `inv_psi1` inside `torsion_check_vartime` | torsion optimization |

A = the Montgomery coefficient of Ed25519 = `2(a+d)/(a−d)` = **486662** (confirmed numerically).

## Independent recompute (6/6 verified: 5 byte-exact + 1 behavioral)

Decoder validated first against 5 trusted (non-audited) constants — `fe_d` = −121665/121666,
`fe_d2` = 2d, `fe_sqrtm1`² = −1, `fe_one` = 1, `fe_inv2` = 1/2 — all decode correctly under the
ref10 radix-2²⁵·⁵ limb convention, and `A_mont == 486662`. Then:

```
fe_a_sub_d == a − d            ✓   (also exact by limbs: −fe_d with limb[0]−1)
fe_a0      == 2(a + d)         ✓   (also exact by limbs: fe_d2 with limb[0]−2)
fe_ap      == −2·A0           ✓
fe_a_inv_3 == A_mont / 3       ✓   ← leaf-encoding (inflation-critical)
fe_c²      == −(A_mont + 2)    ✓   ← leaf-encoding (inflation-critical)
fe_msqrt2b² == 2·(4/(a−d))     ✗   (no simple closed-form b-convention matched — closed behaviorally instead)
```

**`fe_msqrt2b` closed by behavioral round-trip (`fcmp-audit/repro/tisog_torsion.py`).** A faithful pure-arithmetic
port of `torsion_check_vartime` (incl. `sqrt_ext`, `inv_iso`, `inv_psi1` with the `fe_msqrt2b`
non-QR branch, `inv_psi2`, and the `check_e_u_w` curve invariant) classifies known Ed25519 points
correctly: the basepoint and `kB` (k=1..7) → torsion-free=`true`; `B+(0,−1)` and `kB+(0,−1)`
(k=1..7, mixed 2ℓ-torsion) → `false`. The `fe_msqrt2b` (non-QR) branch was exercised, and the
`check_e_u_w` invariant `u·w² = u² + A0·u·e² + (a−d)²·e⁴` held at **every** iteration after that
branch — an identity a wrong `fe_msqrt2b` would break for generic inputs. This confirms `fe_msqrt2b`
is the correct `−√(2b)` for the isogeny, completing 6/6. (No Monero build, no network — a calculator.)

**Both leaf-encoding constants are exactly the standard Curve25519→Wei25519 short-Weierstrass
transform** (`x ↦ x + A/3`, `y`-scale `√(−(A+2))`, A=486662). The map
`point_to_ed_derivatives` → `fe_ed_derivatives_to_wei_x_y` is the textbook birational Ed→Mont→Wei
map (`Mont u = (1+y)/(1−y)`, `Mont v = u/x` via the `(1−y)x` derivative; then the affine Weierstrass
shift) — injective off the exceptional points (`y=1`, `x=0`, identity), and those are rejected
upstream (`point_to_ed_derivatives` returns false on identity; `(1−y)`/`(1−y)x` are batch-inverted
so a zero denominator is structurally excluded for valid non-identity points). So the original
T-ISOG inflation hypothesis — a wrong leaf-encoding map admitting a forged, non-existent-output
leaf — is **refuted**: the map constants are correct and the map is injective on its valid domain.

## Why `fe_msqrt2b` does NOT carry the inflation verdict

`fe_msqrt2b` is consumed **only** in the non-quadratic-residue branch of `inv_psi1`, reached **only**
from `torsion_check_vartime` (`fcmp_pp_crypto.cpp:266`), itself self-labeled *"this approach needs
to be carefully vetted academically and audited before it can be used in production."* Consensus use
is `get_valid_torsion_cleared_point_fast` at `curve_trees.cpp:102,104` (building leaf O and C).
Failure modes are asymmetric:

- **False-negative** (declares a torsion-free point as *not* torsion-free): harmless — the caller
  falls back to `clear_torsion` (`fcmp_pp_crypto.cpp:343-344`), which is the safe ×inv8 then ×8 path;
  on an already-torsion-free point it is the identity on the prime-order component. **Fail-safe.**
- **False-positive** (declares a torsion-bearing point torsion-free): the point enters the tree with
  its torsion component. This is a **double-spend / key-image-malleability** concern, NOT inflation,
  and it is backstopped by the **unconditional** key-image subgroup gate
  `scalarmultKey(ki, l) == identity` (T-DS anchor, `cryptonote_core.cpp:1117`) that runs for every
  `txin_to_key` before any proof. Tracked under **T-DS** and **T-HASHTOPOINT**.

`fe_msqrt2b` is now verified correct (behavioral round-trip above); even independent of that, its
square is a fixed deterministic field value, so it is not an attacker-tunable knob.

## Residual

1. **Exact closed form of `fe_msqrt2b`** — **CLOSED** (behavioral round-trip, option (b) above;
   `fcmp-audit/repro/tisog_torsion.py`). No longer open.
2. **Re-validation caveat (HANDOFF):** beta.2.0 not frozen; re-run against the release/RC tag.

## Anchors

- `src/crypto/crypto-ops-data.c:42-46,880-884` — the six constants + the `double check` TODO.
- `src/crypto/crypto-ops.c:4060,4071` — `fe_ed_derivatives_to_wei_x_y` uses `fe_a_inv_3`, `fe_c`.
- `src/fcmp_pp/fcmp_pp_crypto.cpp:115-200` (inv_iso/inv_psi1/inv_psi2), `:202-242` (check_e_u_w),
  `:266-306` (torsion_check_vartime), `:336-348` (get_valid_torsion_cleared_point_fast),
  `:350-387` (point_to_ed_derivatives / ed_derivatives_to_wei_x_y).
- `src/fcmp_pp/curve_trees.cpp:102,104` — torsion fast-check on leaf O and C (the only consensus
  caller of the `fe_msqrt2b` path).
- Recompute script: `fcmp-audit/repro/tisog_check.py` (standalone, big-int field calculator).
