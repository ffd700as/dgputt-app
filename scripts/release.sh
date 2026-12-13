#!/bin/bash
# Release script for dgputt
# Usage: ./scripts/release.sh [tf|prod|android]

set -e

# Releases now run on GitHub Actions (.github/workflows/deploy.yml, see
# docs/RELEASE.md). Build numbers come from the workflow; a local release would
# reuse old ones and be rejected by the stores. Kept only as an emergency
# fallback: run with RELEASE_SH_LEGACY=1 and set a build number above the
# latest one in the stores first.
if [ "${RELEASE_SH_LEGACY:-}" != "1" ]; then
    echo "Releases run on GitHub Actions now - see docs/RELEASE.md."
    echo "Emergency fallback only: RELEASE_SH_LEGACY=1 ./scripts/release.sh ..."
    exit 1
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_usage() {
    echo -e "${BLUE}Usage:${NC}"
    echo "  ./scripts/release.sh tf      - TestFlight release (iOS only)"
    echo "  ./scripts/release.sh prod    - Production release (iOS + Android)"
    echo "  ./scripts/release.sh android - Android-only (use TF-tested iOS build)"
}

get_pubspec_version() {
    grep "^version:" pubspec.yaml | sed 's/version: //' | cut -d'+' -f1
}

get_pubspec_build() {
    grep "^version:" pubspec.yaml | sed 's/version: //' | cut -d'+' -f2
}

highest_version() {
    printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1
}

bump_patch() {
    local v=$1
    echo "${v%.*}.$(( ${v##*.} + 1 ))"
}

get_ios_version() {
    /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" ios/Runner/Info.plist
}

get_ios_build() {
    /usr/libexec/PlistBuddy -c "Print CFBundleVersion" ios/Runner/Info.plist
}

update_pubspec_version() {
    local new_version=$1
    local new_build=$2
    sed -i '' "s/^version: .*/version: ${new_version}+${new_build}/" pubspec.yaml
}

# Builds the Wear OS companion AAB so it ships in the same Play release as the
# phone AAB (fastlane uploads both). Version is synced from pubspec.yaml and it
# is signed with the shared upload key. wear/ is a standalone Gradle project, so
# JDK 21 is pinned explicitly. wear/local.properties is gitignored and nothing
# generates it, so the SDK path is passed in instead - reusing the one Flutter
# writes into android/local.properties.
build_wear_aab() {
    echo -e "${BLUE}Building Wear OS companion AAB...${NC}"
    local jh sdk
    jh=$(/usr/libexec/java_home -v 21 2>/dev/null)
    sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
    if [ -z "$sdk" ]; then
        sdk=$(sed -n 's/^sdk\.dir=//p' android/local.properties 2>/dev/null | head -1)
    fi
    if [ -z "$sdk" ] && [ -d "$HOME/Library/Android/sdk" ]; then
        sdk="$HOME/Library/Android/sdk"
    fi
    if [ ! -d "$sdk" ]; then
        echo -e "${RED}Error: Android SDK not found - set ANDROID_HOME or sdk.dir in android/local.properties${NC}"
        exit 1
    fi
    ( cd wear && JAVA_HOME="$jh" ANDROID_HOME="$sdk" ./gradlew :app:bundleProdRelease )
    if [ ! -f "wear/app/build/outputs/bundle/prodRelease/app-prod-release.aab" ]; then
        echo -e "${RED}Error: Wear OS AAB not found - build failed${NC}"
        exit 1
    fi
    echo -e "${GREEN}Wear OS AAB built (version synced from pubspec).${NC}"
}

# Release builds must start from a clean tree. Flutter's incremental build
# reused a stale AOT snapshot (.dart_tool/flutter_build/*/app.so) compiled
# against an older firebase_core_platform_interface for 5.9.5, which made
# Firebase.initializeApp throw before runApp and froze Android on the splash.
clean_flutter_build() {
    echo -e "${BLUE}Cleaning Flutter build artifacts...${NC}"
    flutter clean >/dev/null
    flutter pub get
    echo ""
}

confirm() {
    read -p "$1 [Y/n] " response
    case "$response" in
        [yY][eE][sS]|[yY]|"") return 0 ;;
        *) return 1 ;;
    esac
}

if [ $# -lt 1 ]; then
    print_usage
    exit 1
fi

TYPE=$1

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  dgputt Release Script${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

CURRENT_BRANCH=$(git branch --show-current)

case $TYPE in
    tf)
        EXPECTED_BRANCH="develop"
        TAG_PREFIX="tf"
        
        echo -e "${YELLOW}Which fastlane lane for TestFlight?${NC}"
        echo "  1) prod (default)"
        echo "  2) dev"
        read -p "Choice [1]: " lane_choice
        case "$lane_choice" in
            2|dev) FASTLANE_CMD="dev" ;;
            *)     FASTLANE_CMD="prod" ;;
        esac
        echo -e "${GREEN}Using fastlane lane: ${FASTLANE_CMD}${NC}"
        echo ""
        ;;
    prod)
        EXPECTED_BRANCH="develop"
        FASTLANE_CMD="prod"
        TAG_PREFIX="v"
        ;;
    android)
        EXPECTED_BRANCH="develop"
        TAG_PREFIX="v"
        ;;
    *)
        echo -e "${RED}Error: Unknown release type '${TYPE}'${NC}"
        print_usage
        exit 1
        ;;
esac

# Check branch
if [ "$CURRENT_BRANCH" != "$EXPECTED_BRANCH" ]; then
    echo -e "${RED}Error: Should be on '${EXPECTED_BRANCH}' branch (currently on '${CURRENT_BRANCH}')${NC}"
    exit 1
fi

# Check for uncommitted changes
if ! git diff-index --quiet HEAD --; then
    echo -e "${YELLOW}Warning: You have uncommitted changes${NC}"
    git status --short
    echo ""
    if ! confirm "Continue anyway?"; then
        exit 1
    fi
fi

IOS_VERSION_BEFORE=$(get_ios_version)
IOS_BUILD_BEFORE=$(get_ios_build)
PUBSPEC_VERSION=$(get_pubspec_version)
PUBSPEC_BUILD=$(get_pubspec_build)

echo -e "${YELLOW}iOS Info.plist:${NC}  ${IOS_VERSION_BEFORE} (${IOS_BUILD_BEFORE})"
echo -e "${YELLOW}pubspec.yaml:${NC}   ${PUBSPEC_VERSION}+${PUBSPEC_BUILD}"
echo ""

# ── Android-only flow (skip fastlane, just build Android) ──
if [ "$TYPE" == "android" ]; then
    # Android-only releases can move ahead of iOS, so the version comes from
    # pubspec.yaml (with a prompt to override), not from the iOS Info.plist.
    echo -e "${BLUE}Step 1: Set version & build Android${NC}"
    read -p "Version for Android release [${PUBSPEC_VERSION}]: " REL_VERSION
    REL_VERSION=${REL_VERSION:-$PUBSPEC_VERSION}
    NEXT_BUILD=$((PUBSPEC_BUILD + 1))

    TAG="v${REL_VERSION}"
    if git rev-parse "$TAG" >/dev/null 2>&1; then
        echo -e "${RED}Error: Tag '${TAG}' already exists${NC}"
        exit 1
    fi

    update_pubspec_version "$REL_VERSION" "$NEXT_BUILD"
    echo -e "${GREEN}Updated pubspec.yaml:${NC} ${REL_VERSION}+${NEXT_BUILD}"
    echo ""

    clean_flutter_build
    echo -e "Running: ${GREEN}flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons${NC}"
    flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons
    AAB_PATH="build/app/outputs/bundle/prodRelease/app-prod-release.aab"
    if [ ! -f "$AAB_PATH" ]; then
        echo -e "${RED}Error: Android build failed - .aab not found${NC}"
        exit 1
    fi
    # Sanity check: a complete bundle must contain both libflutter.so and libapp.so.
    # Flutter 3.44 could silently drop libapp.so (flutter/flutter#186810).
    for lib in libflutter.so libapp.so; do
        if ! unzip -l "$AAB_PATH" | grep -q "base/lib/arm64-v8a/${lib}"; then
            echo -e "${RED}Error: ${lib} missing from .aab - broken bundle, aborting${NC}"
            exit 1
        fi
    done
    echo ""
    echo -e "${GREEN}Android build complete!${NC}"
    build_wear_aab
    if confirm "Upload to Google Play (production draft) via fastlane?"; then
        pushd android > /dev/null
        bundle exec fastlane prod skip_build:true
        popd > /dev/null
        echo -e "${YELLOW}Remember: add release notes and roll out in Play Console.${NC}"
    else
        echo -e "${YELLOW}Skipped upload. Upload to Google Play Console manually.${NC}"
    fi

    echo ""
    echo -e "${BLUE}Step 2: Commit, tag and push${NC}"

    if ! git diff-index --quiet HEAD --; then
        echo "Changes detected:"
        git status --short
        echo ""
        git add -A
        git commit -m "chore: release ${REL_VERSION}"
        echo -e "${GREEN}Committed: chore: release ${REL_VERSION}${NC}"
    fi

    git tag -a "$TAG" -m "Release ${REL_VERSION}"
    echo -e "${GREEN}Tag created: ${TAG}${NC}"
    
    echo ""
    if confirm "Push develop and tag to origin?"; then
        git push origin develop --tags
    fi
    
    echo ""
    echo -e "${BLUE}Step 3: Merge develop → main${NC}"
    if confirm "Merge develop into main and push?"; then
        git checkout main
        git pull origin main
        git merge develop
        git push origin main
        git checkout develop
        echo -e "${GREEN}main is now up to date with develop${NC}"
    else
        echo -e "${YELLOW}Don't forget to merge develop into main${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}  Release ${TAG} complete! (Android-only)${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    exit 0
fi

# Prod releases put both platforms on the same version: the version chosen here
# is written to Info.plist by fastlane and mirrored into pubspec.yaml in step 2.
# Defaults to a patch bump of whichever platform is furthest ahead, so a drift
# between iOS and Android (or an Android-only release) is closed automatically.
if [ "$TYPE" == "prod" ]; then
    DEFAULT_VERSION=$(bump_patch "$(highest_version "$IOS_VERSION_BEFORE" "$PUBSPEC_VERSION")")
    read -p "Version for this release [${DEFAULT_VERSION}]: " REL_VERSION
    REL_VERSION=${REL_VERSION:-$DEFAULT_VERSION}
    echo -e "${GREEN}Releasing iOS + Android as:${NC} ${REL_VERSION}"
    echo ""
fi

# Pre-step: Run Flutter iOS config to update SPM deployment target
# Flutter generates the SPM Package.swift with a default iOS 13.0, and only
# updates it to match the project's deployment target during `flutter build ios`.
# Since fastlane calls xcodebuild directly, we need this config step first.
clean_flutter_build
echo -e "${BLUE}Configuring iOS build...${NC}"
flutter build ios --config-only --flavor prod --no-codesign --no-tree-shake-icons
echo ""

# Step 1: Run fastlane (builds iOS and sets the version in Info.plist)
echo -e "${BLUE}Step 1: Build iOS with fastlane${NC}"
if [ "$TYPE" == "tf" ]; then
    echo -e "Running: ${GREEN}cd ios && bundle exec fastlane ${FASTLANE_CMD}${NC}"
    echo ""
    pushd ios > /dev/null
    bundle exec fastlane "$FASTLANE_CMD"
    popd > /dev/null
    echo ""
else
    if confirm "Run 'cd ios && bundle exec fastlane ${FASTLANE_CMD} version:${REL_VERSION}'?"; then
        echo ""
        pushd ios > /dev/null
        bundle exec fastlane "$FASTLANE_CMD" version:"$REL_VERSION"
        popd > /dev/null
        echo ""
    else
        echo -e "${YELLOW}Skipped fastlane. Run it manually if needed.${NC}"
    fi
fi

# Re-read iOS version (fastlane bumps it)
IOS_VERSION=$(get_ios_version)
IOS_BUILD=$(get_ios_build)

echo ""
echo -e "${GREEN}iOS version after fastlane:${NC} ${IOS_VERSION} (${IOS_BUILD})"

# Info.plist is the source of truth for what pubspec.yaml is synced to below, so
# flag it if fastlane was skipped and the two platforms would drift again.
if [ "$TYPE" == "prod" ] && [ "$IOS_VERSION" != "$REL_VERSION" ]; then
    echo -e "${YELLOW}Warning: Info.plist is ${IOS_VERSION}, not the ${REL_VERSION} you asked for.${NC}"
    echo -e "${YELLOW}Android will be released as ${IOS_VERSION} to stay in sync with iOS.${NC}"
    if ! confirm "Continue?"; then
        exit 1
    fi
fi

# Step 2: Sync pubspec.yaml (& build Android for prod)
if [ "$TYPE" == "tf" ]; then
    echo ""
    echo -e "${BLUE}Step 2: Sync pubspec.yaml${NC}"
    PUBSPEC_BUILD=$(get_pubspec_build)
    NEXT_BUILD=$((PUBSPEC_BUILD + 1))
    
    update_pubspec_version "$IOS_VERSION" "$NEXT_BUILD"
    echo -e "${GREEN}Updated pubspec.yaml:${NC} ${IOS_VERSION}+${NEXT_BUILD}"
elif [ "$TYPE" == "prod" ]; then
    echo ""
    echo -e "${BLUE}Step 2: Sync pubspec.yaml & build Android${NC}"
    PUBSPEC_VERSION=$(get_pubspec_version)
    PUBSPEC_BUILD=$(get_pubspec_build)
    NEXT_BUILD=$((PUBSPEC_BUILD + 1))
    
    echo -e "${YELLOW}Current pubspec.yaml:${NC} ${PUBSPEC_VERSION}+${PUBSPEC_BUILD}"
    echo ""
    
    update_pubspec_version "$IOS_VERSION" "$NEXT_BUILD"
    echo -e "${GREEN}Updated pubspec.yaml:${NC} ${IOS_VERSION}+${NEXT_BUILD}"
    echo "(iOS build is ${IOS_BUILD}, Android build is ${NEXT_BUILD})"
    echo ""
    
    if confirm "Run Android build?"; then
        flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons
        AAB_PATH="build/app/outputs/bundle/prodRelease/app-prod-release.aab"
        if [ ! -f "$AAB_PATH" ]; then
            echo -e "${RED}Error: Android build failed - .aab not found${NC}"
            exit 1
        fi
        # Sanity check: a complete bundle must contain both libflutter.so and libapp.so.
        # Flutter 3.44 could silently drop libapp.so (flutter/flutter#186810).
        for lib in libflutter.so libapp.so; do
            if ! unzip -l "$AAB_PATH" | grep -q "base/lib/arm64-v8a/${lib}"; then
                echo -e "${RED}Error: ${lib} missing from .aab - broken bundle, aborting${NC}"
                exit 1
            fi
        done
        echo ""
        echo -e "${GREEN}Android build complete!${NC}"
        build_wear_aab
        if confirm "Upload to Google Play (production draft) via fastlane?"; then
            pushd android > /dev/null
            bundle exec fastlane prod skip_build:true
            popd > /dev/null
            echo -e "${YELLOW}Remember: add release notes and roll out in Play Console.${NC}"
        else
            echo -e "${YELLOW}Skipped upload. Upload to Google Play Console manually.${NC}"
        fi
    fi
fi

# Determine tag (based on iOS version from Info.plist)
if [ "$TYPE" == "tf" ]; then
    TAG="tf-${IOS_VERSION}-b${IOS_BUILD}"
else
    TAG="v${IOS_VERSION}"
fi

# Check if tag exists
if git rev-parse "$TAG" >/dev/null 2>&1; then
    echo -e "${RED}Error: Tag '${TAG}' already exists${NC}"
    exit 1
fi

# Step 3: Commit & tag
echo ""
echo -e "${BLUE}Step 3: Commit and tag${NC}"

# Check if there are changes to commit
if ! git diff-index --quiet HEAD --; then
    if [ "$TYPE" == "tf" ]; then
        echo "Changes detected:"
        git status --short
        echo ""
        git add -A
        git commit -m "chore: release ${IOS_VERSION}"
        echo -e "${GREEN}Committed: chore: release ${IOS_VERSION}${NC}"
    else
        echo "Changes detected:"
        git status --short
        echo ""
        if confirm "Commit changes with message 'chore: release ${IOS_VERSION}'?"; then
            git add -A
            git commit -m "chore: release ${IOS_VERSION}"
        fi
    fi
fi

echo ""
if [ "$TYPE" == "tf" ]; then
    git tag -a "$TAG" -m "Release ${IOS_VERSION}"
    echo -e "${GREEN}Tag created: ${TAG}${NC}"
else
    if confirm "Create tag '${TAG}'?"; then
        git tag -a "$TAG" -m "Release ${IOS_VERSION}"
        echo -e "${GREEN}Tag created: ${TAG}${NC}"
    else
        echo -e "${YELLOW}Tag skipped${NC}"
        exit 0
    fi
fi

# Step 4: Push
echo ""
echo -e "${BLUE}Step 4: Push to origin${NC}"
if [ "$TYPE" == "tf" ]; then
    git push origin develop --tags
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}  Release ${TAG} complete!${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
else
    # prod flow
    if confirm "Push develop and tag to origin?"; then
        git push origin develop --tags
    fi
    
    echo ""
    echo -e "${BLUE}Step 5: Merge develop → main${NC}"
    if confirm "Merge develop into main and push?"; then
        git checkout main
        git pull origin main
        git merge develop
        git push origin main
        git checkout develop
        echo -e "${GREEN}main is now up to date with develop${NC}"
    else
        echo -e "${YELLOW}Don't forget to merge develop into main${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}  Release ${TAG} complete!${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
fi
