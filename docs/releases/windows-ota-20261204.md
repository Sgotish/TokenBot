# Windows OTA delivery — 2026-12-04

Release: **2026120401**. Reviewed base remains **26.1111.21308**.

## Change

The previous feed made every component/model update prepare the desktop MSIX, even when the same base was already installed. Slow downloads could therefore prevent the updated model catalog from reaching a customer. This code path was confirmed; the exact cause on Leo's device was not established.

The signed desktop descriptor is now embedded in the signed file list. The previously shipped updater can bootstrap the transport and models without prefetching the desktop package. The new updater resolves and validates the same descriptor and skips a base download only after checking the custom installation marker, executable, archive, and actual application version. Older bases still require a verified package. Signature, origin, hash, version and rollback checks remain enabled.

Website links, installer repair, login repair, stable OTA ZIP alias and versioned OTA ZIP use the same published release. The private package generator reads its version from the descriptor, avoiding a stale hard-coded README.

## Evidence

- Local OTA/native-menu tests: 15 passed. Site-control tests: 8 passed.
- Existing-client Windows acceptance: https://github.com/Sgotish/TokenBot/actions/runs/47275076575 — passed. Previous transport from commit 659525e fetched and applied the candidate to an existing synthetic profile missing 6.2. No MSIX download; auth/history hashes preserved; catalog updated. Native UI selected 6.2 Astra and its highest effort; original Show Pet and Scheduled passed.
- General core checks: https://github.com/Sgotish/TokenBot/actions/runs/47275076847 — passed across Python 3.11/3.12/3.13 and macOS/Windows/Linux client tests.
- Website checks: https://github.com/Sgotish/AI-Token-/actions/runs/47275717711 — all passed.
- After deployment, a previous 2026112901 updater fetched the **real public feed**, verified the signature and public browser asset, and reached `ready` at 2026120401. Only the feed and browser ZIP were requested, no MSIX.
- All 12 deployed public files matched local SHA256 byte-for-byte. `/`, `/docs`, `/console` returned 200. Chrome displayed 2026120401 and matching versioned download links.
- Production package generator produced an in-memory synthetic ZIP containing version 2026120401, the current updater and 6.2 models. No customer credential or account mutation was used.
- Site-control, website and bridge services active. Deployment backed up the 16 affected files and required exact previous hashes before replacement. Source code: core 99ab4b8, website 8156a77.
- Google Doc “Tokenbot 开发计划” appended and confirmed saved to Drive on 2026-12-04.

Local evidence is retained under `.runtime/evidence-2026120401/` (Windows UI screenshots) and `.runtime/deploy-2026120401/` (public hashes and old-client receipt). Production rollback backup: `/opt/tokenbot-website/ota-backups/2026120401-1796362921`.

## Limits and remaining work

This verifies the previous updater and a Windows test machine, not Leo's individual device. It is not a live model-inference test. Existing users save work, download the update, fully quit and reopen their existing shortcut; no replacement Key or reinstall is required for the tested base.

Official Dot remains **not integrated**. It depends on official account eligibility and cloud services; Show Pet, Scheduled and local long-running tasks do not establish Dot parity. This release also does not claim all newer official desktop features. Session autopay is a separate project; no real payment or Session production release occurred here.
