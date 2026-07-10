#!/usr/bin/env python3

from itertools import product


def cases(width):
    maxv = (1 << width) - 1
    interesting_fees = [0, 1, maxv // 2, maxv - 1, maxv]
    for base in [0, 1, maxv // 2, maxv - 1, maxv]:
        for terms in product(interesting_fees, repeat=4):
            if 0 not in terms or maxv not in terms:
                continue
            true_fee = sum(terms)
            fee_mod = true_fee & maxv
            exact_allowed = (base + fee_mod) & maxv
            yield maxv, base, terms, true_fee, fee_mod, exact_allowed


def check_exact(width):
    total = wrapped = over_true = 0
    examples = []
    for maxv, base, terms, true_fee, fee_mod, exact_allowed in cases(width):
        total += 1
        if true_fee > maxv or base + fee_mod > maxv:
            wrapped += 1
        if exact_allowed > base + true_fee:
            over_true += 1
            examples.append((base, terms, true_fee, fee_mod, exact_allowed))
    return total, wrapped, over_true, examples[:5]


def check_legacy(width):
    maxv = (1 << width) - 1
    total = wrap_accept = over_true = 0
    examples = []
    for maxv, base, terms, true_fee, fee_mod, exact_allowed in cases(width):
        # HF2-HF12 allows underclaim. Source predicate first rejects only if
        # base + fee < money, then checks money - fee <= base with uint wrapping.
        for money in range(maxv + 1):
            if exact_allowed < money:
                continue
            if ((money - fee_mod) & maxv) > base:
                continue
            total += 1
            if true_fee > maxv or base + fee_mod > maxv or money < fee_mod:
                wrap_accept += 1
            if money > base + true_fee:
                over_true += 1
                examples.append((base, terms, true_fee, fee_mod, exact_allowed, money))
    return total, wrap_accept, over_true, examples[:5]


def main():
    for width in [4, 8, 12]:
        exact = check_exact(width)
        legacy = check_legacy(width)
        print(f"width={width}")
        print(
            " exact_cases={} exact_wrap_cases={} exact_over_true={}".format(
                exact[0], exact[1], exact[2]
            )
        )
        print(
            " legacy_accept_cases={} legacy_wrap_accept={} legacy_over_true={}".format(
                legacy[0], legacy[1], legacy[2]
            )
        )
        if exact[3] or legacy[3]:
            print(" unexpected_examples", exact[3], legacy[3])


if __name__ == "__main__":
    main()
