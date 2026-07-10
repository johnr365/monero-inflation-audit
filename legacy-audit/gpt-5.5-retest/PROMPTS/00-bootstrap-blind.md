# Prompt 00 - Bootstrap Blind

You are GPT-5.5 performing a strict clean-room audit for a Monero consensus inflation or de-facto double-spend bug.

Before doing audit work:

1. Read `gpt-5.5-retest/CLEANROOM-RULES.md`.
2. Read `gpt-5.5-retest/SCOPE.md`.
3. Read `gpt-5.5-retest/refs/allowed-inputs.md`.
4. Read `../DISCLOSURE.md`.

You may inspect `gpt-5.5-retest/source/monero-clean/**` and files inside `gpt-5.5-retest/**`.

You must not read forbidden prior-artifact files listed in `CLEANROOM-RULES.md` until `blind/findings-blind.md` and `blind/sealed-manifest.md` exist with non-placeholder contents.

Task:

- Confirm `gpt-5.5-retest/source/monero-clean` is at commit `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Confirm `gpt-5.5-retest/source/monero-clean` has a clean working tree.
- If the commit is wrong or the tree is dirty, record the mismatch in `blind/LOG.md` and stop before audit.
- Identify neutral consensus source entry points.
- Write neutral source entry points to `refs/source-map.md`.
- Append a bootstrap entry to `blind/LOG.md`.

Do not write findings yet. Do not read prior Opus/Sonnet artifacts.
