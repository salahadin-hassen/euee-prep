# Offline protection of papers

Decision 046. What the encryption on the phone does, and what it cannot do.

## What is built

- **One key per install.** On first need, the app makes a random 256-bit content key. It is stored only wrapped (encrypted) by an AES-256-GCM key in the Android Keystore (`euee_content_kek_v1`, through the `com.sahelyon.eueeprep/keystore` channel in `MainActivity.kt`). The APK contains no universal key: every phone's key is different, and the Keystore key cannot be exported.
- **Every paper is sealed at rest, free ones included.** The question text, choices, explanation and figure of every downloaded paper are stored as `enc1:` + base64(nonce ‖ ciphertext ‖ tag), using AES-256-GCM (pointycastle). The associated data binds each value to `question|{sourcePackId}|{packLocalId}|{field}`, so a value cannot be moved to another question or field without failing.
- **Papers from older versions.** Papers that an earlier version stored in plain text are sealed once, in the background, at the first launch after the update (`QuestionLocalDataSource.sealExisting`). They keep opening throughout, and question ids do not change. If the app is closed midway, the pass continues at the next launch.
- **Integrity.** GCM authentication refuses any changed byte; a refused value shows a placeholder, never garbage. The pack's own SHA-256 checksum is still verified at import (the content-pack checksum contract is unchanged; nothing new is added to `content-pack.json`).
- **App-private storage.** The database is in the app's private data directory, as before.
- **Session.** The refresh token is sealed with the same key; the access token is kept only in memory.
- **No recurring online check.** A paper on the phone opens offline for as long as the cached entitlement is active.

## Phones without a Keystore

On Android older than 6, or if the Keystore refuses to create a key, the app stores content unsealed, as before this feature. Downloads never fail for lack of a Keystore. The server's entitlement check still applies.

## Backup and restore onto another phone

Android auto-backup can copy the database to a new phone; Keystore keys are never copied. On the new phone:
- every paper's questions show a placeholder ("This question can't be read on this phone. Download the paper again to restore it.");
- the stored session cannot be read, so the student signs in again;
- downloading the same paper again (free papers need no account; paid ones need sign-in) reseals it with the new phone's key, keeping question ids, so answers, saved questions and mistakes still point at the right questions.

## What this does not protect against

Be honest about the limits:
- **A student who can read a paper can copy it.** Screenshots, photos of the screen, retyping, and screen readers all work. Nothing on a phone can stop this.
- **A rooted phone or an instrumented app** can read the decrypted text from memory while it is displayed, or call the Keystore through the app itself. The Keystore stops the key from being exported, not from being used by a compromised app.
- **The cached entitlement can be edited on a rooted phone.** That reopens only papers already downloaded while entitled; new downloads still need the server.
- **This is not DRM**, and no form of DRM makes extraction impossible.

What it does achieve: copying the app's database or files off one phone, or out of a backup, does not give readable papers, free or paid; and paid papers cannot be downloaded at all without a paid account. Free papers can still be downloaded by anyone (that is what free means), so sealing them protects copies on a phone, not the free papers themselves.

## Tested

`test/core/security/content_cipher_test.dart` covers: round trip; random nonce; tamper refused; wrong question or field refused; another install's key refused; key reuse; key replaced when unwrap fails; no Keystore.

`test/features/exams/paid_paper_download_test.dart` covers: paid and free papers sealed at rest; read back identical; older plain-text papers sealed once with ids unchanged; no Keystore falls back to plain text; restore placeholder, then repair by re-download, with ids unchanged; interrupted download leaves nothing.

The Keystore code (`MainActivity.kt`) is compiled by the release build but is not exercised by automated tests; it needs a check on a real phone.
