# Repository Instructions

This workspace is for defensive Monero consensus inflation research. Discovery and responsible disclosure are in scope; live-network exploitation is not.

## General Rules

- Preserve existing research artifacts unless the user explicitly asks to modify them.
- Do not use destructive cleanup commands such as `git clean`, `git reset --hard`, or broad recursive deletion unless explicitly approved.
- Never run against Monero mainnet, testnet, or stagenet.
- If a credible consensus inflation or double-spend candidate appears, log it as a `safety-gate` entry in the active audit's `BLOCKERS.md` and follow `DISCLOSURE.md`. An **unattended static-analysis loop continues** independent static work on the remaining targets after logging — it never files a report, touches any live network, builds a PoC, or shares an artifact; disclosure stays a human decision. (Authorized 2026-07-11; supersedes the prior blanket "stop normal work" for unattended static runs. The hard prohibitions are unchanged.)

## GPT-5.5 Retest

- GPT-5.5 clean-room retest work lives under `legacy-audit/gpt-5.5-retest/`.
- Follow `legacy-audit/gpt-5.5-retest/AGENTS.md` for all work in that subtree.
- Before the blind phase is sealed, do not expose GPT-5.5 retest work to historical audit/result files.
- Keep root-level guidance procedural and clean-room safe; do not add prior finding summaries here.

