# Git Strategy & Release Workflow

## Branch Structure

```
main          ← Production (App Store / Google Play)
  ↑
develop       ← TestFlight / Internal testing
  ↑
feature/*     ← New features
bug/*         ← Bug fixes
```

## Workflow

### 1. Feature/Bug Development

```bash
git checkout develop
git pull origin develop
git checkout -b feature/my-feature

# Work, commit, push
git push origin feature/my-feature
# Create PR to develop
```

### 2. TestFlight Release

```bash
git checkout develop

# Automated: picks fastlane lane, builds iOS, syncs pubspec, commits, tags, pushes
release tf
```

### 3. Production Release

If you need a fresh iOS + Android build:

```bash
git checkout develop

# Automated: builds iOS (fastlane prod) + Android, commits, tags, pushes develop
# Then prompts to merge develop → main
release prod
```

If the TF build is already tested and production-ready (no new iOS build needed):

```bash
git checkout develop

# Android-only: syncs pubspec.yaml, builds Android, commits, tags, pushes
# Then prompts to merge develop → main
release android
```

### 4. Hotfix

```bash
git checkout main
git checkout -b hotfix/2.1.1-fix
# Fix, commit
git checkout main && git merge hotfix/2.1.1-fix
git tag -a v2.1.1 -m "Hotfix 2.1.1"
git push origin main --tags

# Back-merge to develop
git checkout develop && git merge main && git push
```

---

## Tags

| Environment | Pattern                 | Example        |
| ----------- | ----------------------- | -------------- |
| TestFlight  | `tf-<version>-b<build>` | `tf-2.1.0-b42` |
| Production  | `v<version>`            | `v2.1.0`       |

---

## Quick Commands

```bash
# TestFlight release (iOS only, automated)
release tf

# Production release (iOS + Android, then merge to main)
release prod

# Android-only production release (reuse TF-tested iOS build)
release android

# List releases
./scripts/list-releases.sh
```

> **Tip:** `release` is a shell alias for `./scripts/release.sh` (defined in `~/.zshrc`).
>
> When using the `tf` track, the script prompts for the fastlane lane (`prod` default, or `dev`).
> The `prod` and `android` tracks merge develop → main at the end.

---

## Manual Tagging

If the release script fails partway through (e.g. after fastlane succeeds but before tagging), you can create and push the tag manually:

```bash
# For TestFlight (use iOS version & build from Info.plist)
git tag -a tf-<version>-b<build> -m "Release <version>"
# Example:
git tag -a tf-2.1.0-b42 -m "Release 2.1.0"

# For Production
git tag -a v<version> -m "Release <version>"
# Example:
git tag -a v2.1.0 -m "Release 2.1.0"

# Push the tag
git push origin --tags
```

To find the current iOS version and build number:

```bash
/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" ios/Runner/Info.plist
/usr/libexec/PlistBuddy -c "Print CFBundleVersion" ios/Runner/Info.plist
```

---

## Branch Protection (Optional)

For GitHub, consider protecting `main`:

- Settings → Branches → Add rule for `main`
- ✅ Require PR before merging
- ✅ Do not allow force pushes
- ✅ Do not allow deletions

Keep `develop` unprotected for quick iteration.
