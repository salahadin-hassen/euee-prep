# Release process — Android

How to produce a Play Store build of EUEE Prep. Nothing here has been run against a real upload key yet: the founder holds the key, and no Play Console account exists so far.

## 1. Create the upload key (once, founder only)

Run this on your own machine, not in CI and not in a shared folder:

```bash
keytool -genkeypair -v \
  -keystore ~/keys/euee-upload.jks \
  -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

- Pick a strong password and store it in a password manager. The same tool should hold a backup copy of the `.jks` file.
- Never commit the `.jks` file or the passwords. `.gitignore` already covers `*.jks` and `key.properties`.
- With Play App Signing (step 4), losing this key is recoverable: Google can reset the upload key. Losing it without Play App Signing means you can never update the app again.

## 2. Tell the build where the key is

Either create `android/key.properties` (git-ignored):

```properties
storeFile=/home/you/keys/euee-upload.jks   # absolute, or relative to android/
storePassword=…
keyAlias=upload
keyPassword=…
```

or set these environment variables (CI does this):

```
EUEE_UPLOAD_STORE_FILE
EUEE_UPLOAD_STORE_PASSWORD
EUEE_UPLOAD_KEY_ALIAS
EUEE_UPLOAD_KEY_PASSWORD
```

If none of these are set, any release build stops with "Release signing is not configured". This is on purpose (see [security-review.md](security-review.md) S-1).

For a test APK on your own phone without the key:

```bash
flutter build apk --release -Pallow-debug-signing=true \
  --dart-define=API_BASE_URL=https://euee-prep-ajd8.vercel.app \
  --dart-define=SUPPORT_TELEGRAM=<username, without the @> \
  --dart-define=CHANNEL_TELEGRAM=<public channel, without the @> \
  --dart-define=SHARE_LINK=<the app's Google Play address>
```

That APK is debug-signed. It installs by USB, but it must never be uploaded or shared as the real app.

## Before any build: the free notes

The free notes and mind maps are not in this repository. In the private content repository run:

```bash
python3 tools/notes.py app <path to this repository>
```

It fills `assets/trial/`, which git ignores. A signed release stops without it. The GitHub job for the signed bundle stops too, so build the bundle on the machine that has both repositories.

## 3. Version numbers

`pubspec.yaml` holds `version: <name>+<code>`, currently `1.0.0+1`.

- **versionName** (`1.0.0`) is what students see. Raise it by hand for each public release.
- **versionCode** must go up with every upload to Play, and Play refuses a code it has seen before. Don't edit it by hand; pass it at build time:

```bash
flutter build appbundle --release --build-number=<n> \
  --dart-define=API_BASE_URL=https://euee-prep-ajd8.vercel.app \
  --dart-define=SUPPORT_TELEGRAM=<username, without the @> \
  --dart-define=CHANNEL_TELEGRAM=<public channel, without the @> \
  --dart-define=SHARE_LINK=<the app's Google Play address>
```

CI uses the GitHub run number (`--build-number=${{ github.run_number }}`), which only increases. For a local build, use a number above the last one uploaded; Play Console → App bundle explorer shows it.

## 4. First upload to Play

1. Create the app in Play Console, package `com.sahelyon.eueeprep`.
2. Turn on **Play App Signing**, and let Google generate and keep the app signing key. The key from step 1 becomes the upload key.
3. Build the bundle (step 3) and upload `build/app/outputs/bundle/release/app-release.aab` to **Internal testing** first.
4. Fill in the store listing from [store-listing.md](store-listing.md), the Data safety form (the app collects no data and shares nothing), the content rating, and the privacy policy URL.
5. Target API: the app targets API 36, which Play has required for new apps and updates since 31 August 2026. Raise it when Play announces the next level.

## 5. Checks before every upload

Run these from the repository root. All must pass:

```bash
bash tools/release/check-app.sh
(cd content-studio && npm test && npm run typecheck && npm run build)
```

`check-app.sh` runs `flutter analyze` and every Flutter test, and stops when a test was skipped. Run it on the machine that builds the bundle: GitHub has no `assets/trial`, so its run leaves out the tests that need the free notes.

Then on a real phone:

1. Install the build. If it replaces a previous version, use `adb install -r` so existing data stays.
2. Open it with no network. It should start, and downloaded papers should open.
3. Download a paper with the network on.
4. Answer a few questions, close the app, and reopen it. The answers should still be there.
5. Start a timed exam, leave the app, and come back. The draft and clock should still be there.

## 6. CI

`.github/workflows/app.yml`:

- **Test APK job.** Debug-signed (`-Pallow-debug-signing=true`), for testers only.
- **Bundle job.** Writes `android/upload.jks` and `key.properties` from repository secrets, then builds a signed AAB with the run number as versionCode. It needs two repository secrets (GitHub → Settings → Secrets and variables → Actions) and one variable:
  - `ANDROID_KEYSTORE_BASE64`: the output of `base64 -w0 euee-upload.jks`.
  - `ANDROID_KEY_PROPERTIES`: the four lines of `key.properties`, with `storeFile=upload.jks` (CI writes the key to `android/upload.jks`, and paths are read relative to `android/`).
  - Variable `API_BASE_URL`: `https://euee-prep-ajd8.vercel.app`.
