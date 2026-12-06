# Windows model catalog encoding repair — 2026-12-05 (Toronto)

Release **2026120501**, reviewed desktop base **26.1111.21308**. Core change: `42c24dd`; website: `be5b178`.

## Problem and correction

The customer supplied two distinct failures: the running-app guard and, after progressing past it, `enable-models.ps1:12` failing at `ConvertFrom-Json`. Restart advice did not address the latter. The BOM-less UTF-8 catalog was read with `Get-Content` and Windows PowerShell 5.1's ANSI default. Reproducing its decode with code pages 936 and 950 causes the JSON parse failure. Code page 1252 permits parsing but still changes instruction text. Previous acceptance did not cover this locale dependency.

Read catalog bytes as explicit strict UTF-8 and reuse the same validated text when writing the profile. Also read native access JSON as UTF-8. Invalid catalogs stop before changing the profile without dumping the full catalog into the error. Existing process guards, signatures, rollback, credentials and session history remain intact; no automatic process termination was added.

## Evidence

- Windows PowerShell **5.1.26100.33822**: legacy 936/950 parse failures reproduced, fixed catalog hash equals source, Chinese paths, repeated repair and credential/history preservation passed. Evidence: `windows-ota-20261205-test.json`.
- Old-client native Windows acceptance passed: https://github.com/Sgotish/TokenBot/actions/runs/47605844977 . Previous shipped transport applied the signed candidate; existing config and auth/history hashes preserved. Real native menu selected 6.2 Astra and highest effort; Show Pet and Scheduled checks passed. Same-base MSIX download skipped.
- Local OTA/native unit checks: **15 passed**. Website catalog/portal checks: **26 passed**.
- Core general checks: https://github.com/Sgotish/TokenBot/actions/runs/47605845072 ; browser acceptance: https://github.com/Sgotish/TokenBot/actions/runs/47605845014 ; OTA menu: https://github.com/Sgotish/TokenBot/actions/runs/47605845011 ; website: https://github.com/Sgotish/AI-Token-/actions/runs/47605979575 . All passed.
- Production installed **13 files** with preflight prior-hash checks and rollback backup `/opt/tokenbot-website/ota-backups/2026120501-1796529890`. **11 public files** downloaded and matched local SHA256. `/`, `/docs`, `/console` returned 200.
- Previous 2026112901 updater fetched the real public feed, verified the signature and reached ready at 2026120501 without downloading an MSIX. Browser runtime was reused byte-for-byte from the previously verified public bundle.
- Production private package generator checked in memory using synthetic identity; version 2026120501 and fixed UTF-8 script included. No customer account was changed.
- Chrome verified 2026120501 with matching versioned download links. Google Doc “Tokenbot 开发计划” appended with change, evidence, limitations, and next step; confirmed saved to Drive.

## Customer acceptance still needed

Download `https://tokenbots.top/static/TokenBots-Windows-Update-2026120501.zip`, fully extract, save tasks and exit the app, run `更新现有客户端.cmd`, then reopen the original TokenBots shortcut. Check installed custom version 2026120501 and the 6.2 model menu. The successful isolated Windows test is not a result from the customer's own device. No live inference billing test, payment, Dot integration, or Session autopay release occurred here.
