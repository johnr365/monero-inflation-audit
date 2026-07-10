# Security policy

This repository is a **defensive** research artifact: an audit harness plus a
point-in-time negative result. It contains **no** live vulnerability and **no**
exploit proof-of-concept. Read this before opening anything.

## If your fork's run turns up a live inflation / double-spend candidate

A real inflation or double-spend candidate in Monero consensus is a **HIGH**
severity vulnerability. It goes **only** through Monero's private responsible-
disclosure channels, exactly as this repository's [`DISCLOSURE.md`](DISCLOSURE.md)
requires (it is aligned with Monero's
[VULNERABILITY_RESPONSE_PROCESS.md](https://github.com/monero-project/meta/blob/master/VULNERABILITY_RESPONSE_PROCESS.md)):

- **HackerOne:** https://hackerone.com/monero
- **or PGP-encrypted email** to the listed maintainers (luigi1111, moneromooo).

Include a working proof of concept and logs (Monero closes speculative reports
as spam), disclose all AI usage up front, and honour the embargo (~90 days).

## Do NOT, for a suspected live bug

- ❌ **Do not open a public GitHub issue or pull request** on this repository
  (or any fork) describing a suspected live inflation/double-spend bug. A public
  issue is an instant public disclosure — a worse VRP violation than a private
  slip, with a public-repo blast radius.
- ❌ Do not post it in the Monero Research Lab Matrix channel or anywhere else
  public. The Matrix share is only ever for this sanitized negative-result repo.
- ❌ Do not commit a proof-of-concept to a public fork. Per `DISCLOSURE.md`,
  exploit construction stays local-only; the `fixtures/`, `experiments/`, and
  `repro/` directories are gitignored precisely so a PoC cannot be pushed by
  reflex. If your run finds something real, stop, log a `safety-gate` blocker,
  keep the fork clean, and disclose privately.

## For issues with the repository itself

Ordinary problems with the **harness, docs, scripts, or index** (a broken link,
a wrong line anchor, a script bug) are not security issues — a normal GitHub
issue or PR is fine for those.
