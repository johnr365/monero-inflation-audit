# R1 - Block Money Arithmetic Retest

- Timestamp: 2026-06-15T22:31:19Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `refine`

## Prior Claim

Prior claims A18, A31, HN1, HN2, B1, B2, and B3 say block-level money accounting is not an inflation vector. The specific replay target is whether raw `uint64_t` additions in `fee_summary += fee` or `base_reward + fee` can wrap and admit an overpaying coinbase.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H6, "Fee Summary and Coinbase Reward Overflow/Underflow Edge". The blind verdict killed the inflation path and retained the unchecked additions as hardening residuals.

## Source Anchors

- `src/cryptonote_core/blockchain.cpp:1345-1375`: `prevalidate_miner_transaction` checks miner-tx structure and rejects miner output sum overflow through `check_outs_overflow`.
- `src/cryptonote_core/blockchain.cpp:1379-1438`: `validate_miner_transaction` computes `money_in_use`, calls `get_block_reward`, then compares `money_in_use` against raw `base_reward + fee`; HF13+ requires exact equality.
- `src/cryptonote_core/blockchain.cpp:4117-4261`: block validation initializes `fee_summary` and adds each accepted transaction fee with raw `fee_summary += fee`.
- `src/cryptonote_core/blockchain.cpp:4277-4297`: main-chain validation reads node-local prior `already_generated_coins`, validates the miner transaction, and advances generated coins by `base_reward` only, capped at `MONEY_SUPPLY`.
- `src/cryptonote_core/blockchain.cpp:1968-1970`: alt-chain metadata advances by miner output sum, over-counting fees in the alt table only.
- `src/cryptonote_basic/cryptonote_basic_impl.cpp:83-128`: `get_block_reward` computes base subsidy and weight penalty; oversized blocks are rejected and the penalty formula can only reduce the reward.
- `src/cryptonote_config.h:53-56`: `MONEY_SUPPLY` is `UINT64_MAX`, with fixed tail subsidy.
- `src/cryptonote_core/cryptonote_core.cpp:877-890`: v1 transactions require `amount_in > amount_out` after overflow checks.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:872-899`: transaction input/output sum overflow helpers reject wrapped per-transaction transparent sums.
- `src/ringct/rctSigs.cpp:1403-1419`: v2/RCT fee is inside the commitment balance equation as `sumPseudoOuts == sumOutpks + txnFee*H`.

## Reachability Status

The raw additions are reachable in ordinary block validation, but an inflationary acceptance is not reachable from these additions alone.

At the current HF16 path, `validate_miner_transaction` requires `money_in_use == uint64(base_reward + fee_summary)`. If the addition wraps, the accepted miner output sum is the low modulo-`2^64` value, which is strictly less than the true mathematical `base_reward + fee_summary`. Because `prevalidate_miner_transaction` rejects a wrapped miner output sum before this comparison, the miner cannot encode "true sum plus wrap" as a larger accepted output total.

The stronger source invariant is that valid fees are funded by real inputs: v1 fees are input-minus-output after transparent overflow checks, and RCT `txnFee` is part of the commitment balance equation. Reaching `fee_summary` wrap would require spending enough real value in one block to wrap the block fee accumulator or breaking another already-load-bearing invariant first.

HN2 remains a refinement rather than a dispute: the alt-chain path records miner output sum as generated coins, which over-counts fees in alt metadata. That direction reduces later computed subsidy and is rechecked on main-chain switch; it does not create an over-reward acceptance path in this R1 question.

## Kill Criterion Tested

Kill R1 if either source proof or a bounded local arithmetic replay shows that wrapped `fee_summary` / `base_reward + fee` cannot make an accepted coinbase exceed the true mathematical reward-plus-fee amount.

## Local Arithmetic Replay

Command run locally, with no network access:

```text
python3 - <<'PY'
MASK = (1 << 64) - 1
cases = [
    (10, 20, 30),
    (10, MASK, 9),
    (300_000_000_000, MASK - 5, 299_999_999_994),
    (300_000_000_000, MASK - 5, MASK),
]
print('base fee_sum_true fee_mod allowed_mod money accepted over_true')
for base, fee_true, money in cases:
    fee_mod = fee_true & MASK
    allowed = (base + fee_mod) & MASK
    accepted = (allowed == money)
    over_true = money > base + fee_true
    print(base, fee_true, fee_mod, allowed, money, accepted, over_true)

N = 8
M = (1 << N) - 1
bad = []
wrap_accept = 0
for base in range(M + 1):
    for fee_true in range(0, 4 * (M + 1)):
        fee_mod = fee_true & M
        allowed = (base + fee_mod) & M
        if base + fee_mod > M or fee_true > M:
            wrap_accept += 1
            if allowed > base + fee_true:
                bad.append((base, fee_true, fee_mod, allowed, base + fee_true))
print('8bit_wrap_cases_checked', wrap_accept)
print('accepted_over_true_count', len(bad))
PY
```

Observed output:

```text
base fee_sum_true fee_mod allowed_mod money accepted over_true
10 20 20 30 30 True False
10 18446744073709551615 18446744073709551615 9 9 True False
300000000000 18446744073709551610 18446744073709551610 299999999994 299999999994 True False
300000000000 18446744073709551610 18446744073709551610 299999999994 18446744073709551615 False False
8bit_wrap_cases_checked 229248
accepted_over_true_count 0
```

The model intentionally allows artificial wrapped fee totals, even beyond currently reachable economic bounds. Under the HF13+ exact equality predicate, every wrapped accepted output total is at most the modulo allowance and never exceeds the true mathematical allowance.

## Reasoning

1. Miner outputs are summed as `money_in_use`; overflow in that sum is rejected before reward validation.
2. Current consensus requires exact equality between `money_in_use` and raw `uint64(base_reward + fee_summary)`.
3. If `base_reward + fee_summary` wraps, the consensus bound becomes smaller, not larger, than the true mathematical allowance.
4. A fee-summary wrap would also require fees funded by real spent value, because v1 and RCT validation bind fees to inputs before the fee is credited to the miner.
5. Main-chain generated-coin metadata advances by `base_reward` only; fees do not increase emission state.
6. Alt-chain generated-coin over-count is a deterministic metadata over-count and deflationary direction, not an overpaying-coinbase path.

## Result

`refine`: the prior clean-negative result is confirmed, and the HN1 description should be interpreted more sharply as "unreachable under current value-conservation invariants, and fail-closed/deflationary in the isolated wrap predicate." No credible candidate bug appeared.

## Follow-Up

No disclosure action. Keep HN1/HN2 as defense-in-depth hardening notes. Next replay batch should move to R2, relative offset overflow and ring resolution.
