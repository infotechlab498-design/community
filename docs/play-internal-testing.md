# NeighborHub: Google Play Internal Testing

Existing Play app: **NeighborHub**, package `com.neighborhub1.app`. This setup does not create a new app, change Production, or deploy a backend. The Play workflow is manual. It must be present on the default branch before GitHub will show a **Run workflow** button.

## First pass: build without credentials

After the repo owner reviews and merges the setup, open **Actions → NeighborHub Play Internal Testing → Run workflow**. Start with `check`: it runs Flutter tests and builds a release-mode AAB with the project's fallback developer signing. This mode does not publish or retain that bundle and does not need credentials. It does not prove Play signing.

## First real upload: use a signed bundle and Play Console

1. Usama or someone with repository secret-management access adds these **Actions repository secrets** under **Settings → Secrets and variables → Actions**:
   - `ANDROID_UPLOAD_KEYSTORE_BASE64`: Base64 representation of the current private upload keystore file.
   - `ANDROID_UPLOAD_STORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS`, `ANDROID_UPLOAD_KEY_PASSWORD`.
2. Set the **Actions variable** `PLAY_UPLOAD_CERT_SHA256` from the app's **upload key certificate** on Play Console's App signing page. Use the current value from the console, not the app signing certificate or a historical repo copy. The job checks the signature of the produced AAB against it. Do not share the keystore, passwords or tokens in messages or commits.
3. On reviewed `main`, run `signed_bundle` with a version code higher than every prior Play upload (check all tracks and App bundle explorer). Keep the app package ID. Download the signed AAB from the run's artifacts.
4. In Play Console, open the existing **NeighborHub → Test and release → Testing → Internal testing**. Add a tester email, create a release, and add the signed AAB. Review and roll out on **Internal testing only**. Open the tester opt-in link with the tester Google account on Android, install or update, and check the displayed version and the change.

## Optional: stage an Internal Testing draft from Actions

Create a Google Cloud service account, enable Android Publisher API, and add the service account email in Play Console **Users and permissions**. Grant app access only to **NeighborHub**, with **View app information (read-only)** and **Release apps to testing tracks**. Don't grant production or account administrator permissions. Save a dedicated JSON credential securely as `PLAY_INTERNAL_SERVICE_ACCOUNT_JSON` in the repo's Actions secrets, only if your Google Cloud policy allows service-account keys. Repository secrets are not an approval gate; only trusted reviewers should merge workflow changes. Prefer keeping Play automation disabled if collaborators with write access are not all trusted with release credentials.

Run `internal_draft` from `main` with a new version code. It builds the signed AAB, keeps the artifact, and stages a **draft** on the **internal** track only. Run it while no one is editing a Play release, because parallel Console edits can invalidate API edits. It won't roll out or send changes for review. If Google refuses the draft commit or a draft already exists, don't retry with automatic review; use the signed artifact in Play Console after checking what's already pending. Before finishing in Console, make sure the release and any changes going for review are ones you intend. A successful build or draft is not a tester installation. Production remains a separate decision.

## Block D caution

This setup is independent of the Lilly Block D feature branch. The browser demo used sample dates; the app uses the actual configured backend when built normally. Before distributing Block D to residents, verify the correct backend accepts and serves Lilly D data and check the Android reminder flow. Use a test backend for that verification or pick a harmless UI-only change for the first CI/CD trial.

Google reference: [Release tracks](https://developers.google.com/android-publisher/tracks), [API setup](https://developers.google.com/android-publisher/getting_started), [App signing](https://support.google.com/googleplay/android-developer/answer/9842756), [Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334).
