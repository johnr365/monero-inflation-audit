# Repository Instructions

This workspace is for defensive Monero consensus inflation research. Discovery and responsible disclosure are in scope; live-network exploitation is not.

## General Rules

- Preserve existing research artifacts unless the user explicitly asks to modify them.
- Do not use destructive cleanup commands such as `git clean`, `git reset --hard`, or broad recursive deletion unless explicitly approved.
- Never run against Monero mainnet, testnet, or stagenet.
- If a credible consensus inflation or double-spend candidate appears, stop normal work and follow `DISCLOSURE.md`.

## GPT-5.5 Retest

- GPT-5.5 clean-room retest work lives under `legacy-audit/gpt-5.5-retest/`.
- Follow `legacy-audit/gpt-5.5-retest/AGENTS.md` for all work in that subtree.
- Before the blind phase is sealed, do not expose GPT-5.5 retest work to historical audit/result files.
- Keep root-level guidance procedural and clean-room safe; do not add prior finding summaries here.

