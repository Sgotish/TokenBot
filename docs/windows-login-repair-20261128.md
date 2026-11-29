# Windows 401 repair and release — 2026-11-28 Toronto

Release identifier: `2026112901` (UTC release date). Reviewed desktop base remains `26.1111.21308`.

## Repair behavior

- `repair-login.cmd` works without the original private installer or a new desktop download. It locates the currently selected TokenBots installation, reads its existing Key privately and checks the fixed TokenBots usage endpoint without invoking a model or following redirects.
- A rejected Key produces a non-secret fingerprint and a console recovery link. After website authentication, only the current owner's Keys are matched. OAuth navigation preserves the lookup. Restoring a disabled Key still requires the owner's explicit action; knowing a fingerprint grants no account access.
- A valid Key with inconsistent credentials in its existing dedicated profile is repaired after the application is closed. The original configuration is backed up; the tool only changes the provider endpoint and bearer credential. Models, project settings and conversation files remain untouched. Missing or ambiguous profiles are reported, not replaced by an empty profile.
- The native usage menu now offers the original-Key recovery link on a 401. Public packages and diagnostic reports contain no complete Key, password, account email or conversation content.

## Validation and distribution

- Windows acceptance [46220923711](https://github.com/Sgotish/TokenBot/actions/runs/46220923711), implementation `2a2403b`, passed. This includes actual PowerShell 5.1 installer and login repair tests, signed base preparation, goal create/read/clear without inference, and real desktop menu, Show Pet and Scheduled checks with synthetic usage.
- Five login-repair tests cover credential repair with preserved model/project/history, idempotent rerun, disabled/network/redirect refusal without mutation, ambiguous configuration, read-only checks, missing profile and Windows CRLF preservation.
- Eight control-plane tests, seven native bridge/menu tests, two OTA verification tests and 24 website JavaScript tests passed. Website tests include exact owner-bound fingerprint matching and carrying the lookup through OAuth navigation.
- Production private package generation was verified using a synthetic credential only. It includes the new command, PowerShell helper and matching release descriptor.
- Public website pages, manifests, both Windows repair archives, signed OTA feed, one-time update package and unchanged current Linux installer were fetched and compared byte-for-byte with release artifacts (10 resources).
- Chrome homepage → 客户端下载 → login repair and installer repair both downloaded successfully and matched the release SHA256.

Public login repair: 3,764 bytes, SHA256 `d1d171bbf600e60fc5b0545d94f716237332fe754571c7145b0665e88aa042bb`.

Public installer repair: 173,918 bytes, SHA256 `e1e24e4f6a16341b4edab59f349adae89b2ec74160fab5cbd305436e996d216a`.

## Remaining customer acceptance

The affected account remains enabled with 30 active / 100 lifetime Keys allowed. Its precise Windows Key has not yet been identified; four Keys were previously disabled. No disabled customer Key was restored in this release. The user confirmed the customer can run the tool and has been given its download URL; their `Result` and `Fingerprint` are still required to close their specific 401 incident.

The 6.2 model catalog and native Goal/Scheduled/Show Pet controls are available in this release. This does not assert complete parity with every official cloud connector entitlement or a newer unreviewed desktop binary. Existing Linux version `2026112801` remains current and its public bytes were reverified.

Production backups: `/opt/tokenbot-pilot/backups/login-repair-20261129` and `/opt/tokenbot-website/backups/client-release-2026112901`. Revert individual website/control files from the backup if necessary; a signed OTA rollback must use a higher release number.
