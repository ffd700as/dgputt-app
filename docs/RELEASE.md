# Releases

Builds and uploads run on GitHub Actions (`.github/workflows/deploy.yml`). Anyone with write access can ship a test build. A merge to `main` is a production release; there is no separate approval step, so only merge to `main` when the release is ready. No local keys are needed.

## Overview

| When | What happens |
| ---- | ------------ |
| Push to `develop` (a merged PR) | iOS → TestFlight (prod scheme), Android → Play internal, Wear → Wear internal |
| PR labelled `deploy:dev` merged to `develop` | Also the iOS dev app (`com.erlendjohnsen.dgputt.dev`) → TestFlight |
| *Actions → Deploy → Run workflow* | Test build from any branch. Choose platforms (both/ios/android) and iOS scheme (prod/dev/both). |
| Push to `main` (a merged release PR) | iOS → App Store Connect, Android and Wear → production drafts, tag `v<version>`, GitHub Release, PR `main → develop` |

Changes to docs, Cloud Functions, rules and scripts do not trigger a build. Neither does a push that only changes `pubspec.yaml` (a version bump), so bumping the version before a release does not cause an extra test build.

## Versions and build numbers

- **Version** (`x.y.z`) comes from `pubspec.yaml` and is set by a person.
- **Build number** is `BUILD_OFFSET + run number` of the workflow, the same for iOS and Android. Wear uses build + 900000. CI never commits version numbers.
- **Test builds** use the pubspec version if it is newer than the latest `v*` tag, otherwise the next patch (with a warning in the run summary).
- **Production** requires the pubspec version to be newer than the latest `v*` tag, otherwise the run stops before building.

Bump `pubspec.yaml` on `develop` as soon as the next version is decided (for example right after a release), so testers get the right version name.

## Releasing a version

1. On `develop`, make sure `pubspec.yaml` has the new version (for example `5.11.0+1`; the `+build` part is ignored). A PR that only bumps the version does not start a deploy.
2. Make sure the latest test build from `develop` is green and tested.
3. Open a PR `develop → main` titled `Release 5.11.0` and merge it with a regular merge (not squash or rebase). The production deploy starts right away.
4. When it is green:
   - **App Store Connect:** create version 5.11.0, pick the build, add *What's New*, submit for review.
   - **Play Console:** open the production drafts (phone and Wear), add release notes, roll out.
5. Merge the PR `main → develop` the workflow opened (if any).

## Hotfix

Branch from `main` (`hotfix/...`), bump the patch version in `pubspec.yaml`, PR to `main` and merge it. The back-merge PR brings the fix to `develop`.

## One-time setup (admins)

**Repository settings**
- *Settings → Actions → General → Workflow permissions*: allow GitHub Actions to create pull requests (for the back-merge PR).
- *Settings → Environments*:
  - `testing`: no protection rules.
  - `production`: no required reviewers; deployment branches: `main` only.

**Variables** (*Settings → Secrets and variables → Actions → Variables*)

| Name | Value |
| ---- | ----- |
| `BUILD_OFFSET` | Start of the build numbers, above the last build in the stores (default `400`). Raise it if the repo is ever recreated. |
| `WEAR_INTERNAL_TRACK` / `WEAR_PROD_TRACK` | Wear OS track names in Play (defaults `wear:internal` / `wear:production`) |
| `XCODE_VERSION` | Optional. Pins the Xcode version on the iOS runner (`macos-26-intel` image). Unset means the latest stable Xcode on that image. |

**Secrets** (*Settings → Secrets and variables → Actions → Secrets*)

| Name | Content |
| ---- | ------- |
| `APP_STORE_CONNECT_API_KEY_KEY_ID`, `APP_STORE_CONNECT_API_KEY_ISSUER_ID` | App Store Connect API key (role App Manager) |
| `APP_STORE_CONNECT_API_KEY_KEY` | Contents of the `.p8` file |
| `MATCH_PASSWORD` | Passphrase of the match repo |
| `MATCH_GIT_BASIC_AUTHORIZATION` | `base64("<user>:<token>")`, token with read access to `FFD700AS/ios-deploy-stuff` |
| `ANDROID_KEYSTORE_BASE64` | `base64 -i upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | From `android/key.properties` |
| `PLAY_SERVICE_ACCOUNT_JSON` | Contents of the Play service account JSON |
| `GOOGLE_MAPS_API_KEY` | Maps key (also used by `ci.yml`) |

## Local builds (fallback)

The fastlane lanes still work locally with the keys from `ios/fastlane/.env`, `android/key.properties` and the Play JSON. Pass the version and a build number above the latest one in the stores:

```bash
cd ios && bundle exec fastlane prod version:5.11.0 build_number:999
cd android && bundle exec fastlane internal version:5.11.0 build_number:999
```

`scripts/release.sh` is retired and only runs with `RELEASE_SH_LEGACY=1`.

## Certificates

The iOS distribution certificate expires **2027-12-11**. Renew it locally with an Admin API key:

```bash
cd ios && APP_STORE_CONNECT_API_KEY_KEY_ID=... ASC_P8_FILE=~/path/AuthKey.p8 bundle exec fastlane renew_certs
```
