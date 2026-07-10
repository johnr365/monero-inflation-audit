#!/usr/bin/env python3

def exact_predicate(width, base, fee_terms):
    mask = (1 << width) - 1
    fee_mod = sum(fee_terms) & mask
    allowance = (base + fee_mod) & mask
    true_allowance = base + sum(fee_terms)
    money = allowance
    return {
        "wrap": base + fee_mod > mask or sum(fee_terms) > mask,
        "accepted": True,
        "money": money,
        "true_allowance": true_allowance,
        "over_true": money > true_allowance,
    }


def legacy_partial_predicate(width, base, fee_terms, money):
    mask = (1 << width) - 1
    fee_mod = sum(fee_terms) & mask
    allowance = (base + fee_mod) & mask
    if allowance < money:
        return False
    # Mirrors the unsigned subtraction before the source-side <= base_reward check.
    adjusted_base = (money - fee_mod) & mask
    return adjusted_base <= base


def run_width(width):
    mask = (1 << width) - 1
    terms = [0, 1, 2, mask // 2, mask - 1, mask]
    exact_cases = 0
    exact_wrap = 0
    exact_bad = []
    legacy_cases = 0
    legacy_wrap_accept = 0
    legacy_bad = []

    for base in [0, 1, 2, mask // 4, mask // 2, mask - 1, mask]:
        for a in terms:
            for b in terms:
                for c in terms:
                    fees = [a, b, c]
                    true_allowance = base + sum(fees)
                    e = exact_predicate(width, base, fees)
                    exact_cases += 1
                    exact_wrap += int(e["wrap"])
                    if e["over_true"]:
                        exact_bad.append((base, fees, e))
                    fee_mod = sum(fees) & mask
                    allowance = (base + fee_mod) & mask
                    wrapped = sum(fees) > mask or base + fee_mod > mask
                    for money in range(mask + 1):
                        # The miner output sum is modeled only over non-wrapped totals.
                        accepted = legacy_partial_predicate(width, base, fees, money)
                        legacy_cases += 1
                        if accepted and wrapped:
                            legacy_wrap_accept += 1
                        if accepted and money > true_allowance:
                            legacy_bad.append((base, fees, fee_mod, allowance, money, true_allowance))

    print(f"width={width}")
    print(f" exact_cases={exact_cases} exact_wrap_cases={exact_wrap} exact_over_true={len(exact_bad)}")
    print(f" legacy_cases={legacy_cases} legacy_wrap_accept={legacy_wrap_accept} legacy_over_true={len(legacy_bad)}")
    if exact_bad or legacy_bad:
        print("bad_exact", exact_bad[:3])
        print("bad_legacy", legacy_bad[:3])


for width in (4, 8):
    run_width(width)
