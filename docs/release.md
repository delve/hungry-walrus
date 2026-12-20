# Releasing Hungry Walrus

Releases are signed APKs for sideloading only. There is no Play Store publishing.
The signing key is never stored in the repository; it lives in a GitHub Actions
secret (and in your own backup).

## 1. Generate a signing key

Run once, on a trusted machine, outside the repository (JDK 17 provides `keytool`):

```bash
keytool -genkeypair -v \
  -keystore ~/hungry-walrus-release.jks \
  -storetype PKCS12 \
  -alias hungry-walrus \
  -keyalg RSA -keysize 4096 \
  -validity 10000 \
  -dname "CN=Hungry Walrus"
```

Parameters:

| Parameter | Meaning |
|---|---|
| `-keystore` | Output file. Keep it outside the repository. |
| `-storetype PKCS12` | Standard keystore format. With PKCS12 the key password is the same as the keystore password. |
| `-alias` | Name of the key inside the keystore. Used as `HW_KEY_ALIAS`. |
| `-keyalg RSA -keysize 4096` | Key algorithm and size (2048 is also acceptable). |
| `-validity 10000` | Validity in days (about 27 years). |
| `-dname` | Certificate subject. Adjust as you wish. |

`keytool` prompts for a keystore password. Choose a strong one and store it in a
password manager.

Inspect the result:

```bash
keytool -list -v -keystore ~/hungry-walrus-release.jks -alias hungry-walrus
```

### Back up the keystore

Store copies of the `.jks` file and its password in at least two safe places
(for example a password manager attachment and an encrypted offline drive).

**If the keystore is lost, you cannot publish updates that install over existing
installs.** Android refuses to update an app signed with a different key, so
every user would have to uninstall first, which deletes their local data (all
data is stored on the device only). Never commit the keystore, and never paste
its contents or passwords into issues, logs or chat.

## 2. Configure GitHub Actions secrets

Encode the keystore as a single-line base64 string:

```bash
base64 -w0 ~/hungry-walrus-release.jks > ~/hungry-walrus-release.jks.base64
```

On macOS use `base64 -i ~/hungry-walrus-release.jks -o ~/hungry-walrus-release.jks.base64`.

In GitHub, open the repository, then Settings > Secrets and variables > Actions >
New repository secret, and add these four secrets:

| Secret name | Value |
|---|---|
| `HW_KEYSTORE_BASE64` | Contents of `hungry-walrus-release.jks.base64` |
| `HW_KEYSTORE_PASSWORD` | The keystore password chosen above |
| `HW_KEY_ALIAS` | `hungry-walrus` (the `-alias` value) |
| `HW_KEY_PASSWORD` | The key password; the same as the keystore password for PKCS12 |

Alternatively, with the GitHub CLI:

```bash
gh secret set HW_KEYSTORE_BASE64 < ~/hungry-walrus-release.jks.base64
gh secret set HW_KEYSTORE_PASSWORD
gh secret set HW_KEY_ALIAS
gh secret set HW_KEY_PASSWORD
```

Afterwards delete the `.base64` file (`rm ~/hungry-walrus-release.jks.base64`).
The release workflow fails immediately with a clear message if any secret is
missing.

## 3. Cut a release

1. Set `versionCode` (increase by one every release) and `versionName` in
   `app/build.gradle.kts`, and merge that change to `main`.
2. Tag and push:

   ```bash
   git tag v1.0
   git push origin v1.0
   ```

   The `Release` workflow (`.github/workflows/release.yml`) runs
   `./gradlew build test`, builds `assembleRelease` signed with the secrets,
   verifies the signature with `apksigner`, uploads the APK as a workflow
   artifact and attaches `hungry-walrus-v1.0.apk` to a GitHub Release.

To build without a release, run the workflow manually: Actions > Release > Run
workflow. This produces the signed APK as a workflow artifact only (named after
the branch and commit) and creates no GitHub Release.

### Building locally

The release build reads these environment variables; if any is absent the
release APK is built unsigned:

```bash
export HW_KEYSTORE_PATH=~/hungry-walrus-release.jks
export HW_KEYSTORE_PASSWORD='<keystore-password>'
export HW_KEY_ALIAS=hungry-walrus
export HW_KEY_PASSWORD='<key-password>'
./gradlew assembleRelease
```

The output is `app/build/outputs/apk/release/app-release.apk`.

## 4. Verify the signature

Use `apksigner` from the Android SDK build-tools:

```bash
$ANDROID_HOME/build-tools/<version>/apksigner verify --verbose --print-certs hungry-walrus-v1.0.apk
```

It should report `Verified using v2 scheme (APK Signature Scheme v2): true`
(or a later scheme) and print the certificate. Compare the SHA-256 digest with
the one from `keytool -list -v` to confirm the APK was signed with your key.

## 5. Sideload onto a device

Requires Android 10 or later.

1. Download the APK from the GitHub Release (or the workflow artifact, which is
   a zip containing the APK) and get it onto the phone, either by opening the
   download directly in the phone's browser, or by copying it over USB file
   transfer.
2. Allow installs from the app you will open the APK with: on Android 10 and
   later, tap the APK; when prompted, choose Settings and enable "Allow from
   this source" for that app (for example Files or Chrome). Disable it again
   afterwards.
3. Tap the APK and choose Install.

Alternatively, install over USB with `adb`:

1. On the phone enable Developer options (Settings > About phone > tap Build
   number seven times), then enable USB debugging.
2. Connect the phone, accept the debugging prompt, and check it is listed:

   ```bash
   adb devices
   ```

3. Install (`-r` replaces an existing install and keeps its data):

   ```bash
   adb install -r hungry-walrus-v1.0.apk
   ```

A release APK can only update an install signed with the same key. A debug
build, or a build signed with a different key, must be uninstalled first
(`adb uninstall com.delve.hungrywalrus`), which deletes its data. To keep data
when changing phone or build type, see `scripts/migrate_phone.sh`, which works
with debug builds only.

The `make install_via_adb` target installs the debug APK and does not apply to
release APKs.
