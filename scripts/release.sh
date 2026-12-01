#!/bin/bash
# Builds a signed, notarized Ahoy DMG and a draft GitHub Release.
#   scripts/release.sh <version> [--dry-run]
# A dry run does everything except commit, tag, push and upload, and puts project.yml back.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${1:-}"
DRY_RUN=false
[[ "${2:-}" == "--dry-run" ]] && DRY_RUN=true
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "usage: scripts/release.sh <x.y.z> [--dry-run]" >&2; exit 1; }

NOTARY_PROFILE=ahoy-notary
REPO=bsando/ahoy
OUT="build/release/$VERSION"
DD=build/dd
SPARKLE_BIN="$DD/SourcePackages/artifacts/sparkle/Sparkle/bin"
DMG="$OUT/Ahoy-$VERSION.dmg"

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

step "Preflight"
[[ -z "$(git status --porcelain)" ]] || fail "working tree not clean"
if ! $DRY_RUN; then
    [[ "$(git branch --show-current)" == main ]] || fail "not on main"
    git fetch -q origin main
    [[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || fail "main isn't the same as origin/main; push or pull first"
    git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null && fail "tag v$VERSION already exists"
    gh auth status >/dev/null 2>&1 || fail "gh isn't signed in (gh auth login)"
fi
command -v create-dmg >/dev/null || fail "create-dmg isn't installed (brew install create-dmg)"
IDENTITY_LINE="$(security find-identity -v -p codesigning | grep 'Developer ID Application' | head -1 || true)"
[[ -n "$IDENTITY_LINE" ]] || fail "no Developer ID Application certificate in the keychain (Xcode → Settings → Accounts → Manage Certificates)"
TEAM_ID="$(sed -E 's/.*\(([A-Z0-9]{10})\)".*/\1/' <<<"$IDENTITY_LINE")"
xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 \
    || fail "no '$NOTARY_PROFILE' notary profile (xcrun notarytool store-credentials $NOTARY_PROFILE …)"
if [[ ! -x "$SPARKLE_BIN/generate_keys" ]]; then
    xcodebuild -resolvePackageDependencies -project Ahoy.xcodeproj -scheme Ahoy -derivedDataPath "$DD" >/dev/null
fi
PUBLIC_KEY="$("$SPARKLE_BIN/generate_keys" -p 2>/dev/null || true)"
[[ -n "$PUBLIC_KEY" ]] || fail "no Sparkle signing key in this Mac's keychain (restore it with generate_keys -f <backup>)"
grep -q "<string>$PUBLIC_KEY</string>" Ahoy/Info.plist || fail "the keychain's Sparkle key doesn't match SUPublicEDKey in Ahoy/Info.plist"

step "Set version $VERSION"
cp project.yml "${TMPDIR:-/tmp}/ahoy-project.yml.bak"
COMMITTED=false
restore() {
    local code=$?
    if ! $COMMITTED; then
        cp "${TMPDIR:-/tmp}/ahoy-project.yml.bak" project.yml
        xcodegen generate -q >/dev/null 2>&1 || true
    elif (( code != 0 )); then
        printf '\nThe release commit and tag v%s exist locally. Finish by hand:\n' "$VERSION" >&2
        printf '  git push --atomic origin main v%s\n' "$VERSION" >&2
        printf '  gh release create v%s --repo %s --draft --title "Ahoy %s" --generate-notes %s %s/appcast.xml\n' \
            "$VERSION" "$REPO" "$VERSION" "$DMG" "$OUT" >&2
    fi
}
trap restore EXIT
BUILD_NUMBER=$(( $(sed -nE 's/^ *CURRENT_PROJECT_VERSION: *([0-9]+).*/\1/p' project.yml) + 1 ))
sed -i '' -E "s/^( *MARKETING_VERSION: *).*/\1$VERSION/; s/^( *CURRENT_PROJECT_VERSION: *).*/\1$BUILD_NUMBER/" project.yml
xcodegen generate -q
rm -rf "$OUT"
mkdir -p "$OUT"

step "Test"
xcodebuild test -project Ahoy.xcodeproj -scheme Ahoy -destination 'platform=macOS' -derivedDataPath "$DD" \
    >"$OUT/test.log" 2>&1 || { tail -30 "$OUT/test.log"; fail "tests failed (log: $OUT/test.log)"; }

step "Archive"
xcodebuild archive -project Ahoy.xcodeproj -scheme Ahoy -configuration Release -derivedDataPath "$DD" \
    -archivePath "$OUT/Ahoy.xcarchive" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" DEVELOPMENT_TEAM="$TEAM_ID" \
    OTHER_CODE_SIGN_FLAGS=--timestamp \
    >"$OUT/archive.log" 2>&1 || { tail -30 "$OUT/archive.log"; fail "archive failed (log: $OUT/archive.log)"; }

step "Export with Developer ID"
cat >"$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>developer-id</string>
    <key>signingStyle</key><string>manual</string>
    <key>signingCertificate</key><string>Developer ID Application</string>
    <key>teamID</key><string>$TEAM_ID</string>
</dict>
</plist>
PLIST
xcodebuild -exportArchive -archivePath "$OUT/Ahoy.xcarchive" -exportOptionsPlist "$OUT/ExportOptions.plist" \
    -exportPath "$OUT/export" >"$OUT/export.log" 2>&1 || { tail -30 "$OUT/export.log"; fail "export failed (log: $OUT/export.log)"; }
APP="$OUT/export/Ahoy.app"
codesign --verify --deep --strict "$APP"

notarize() {
    local file="$1" result id status
    result="$(xcrun notarytool submit "$file" --keychain-profile "$NOTARY_PROFILE" --wait --timeout 30m --output-format json)" || true
    id="$(plutil -extract id raw - <<<"$result" 2>/dev/null || true)"
    [[ -n "$id" ]] || fail "notarytool couldn't submit $(basename "$file"): $result"
    status="$(plutil -extract status raw - <<<"$result" 2>/dev/null || echo unknown)"
    if [[ "$status" != Accepted ]]; then
        xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" || true
        fail "notarization of $(basename "$file") came back $status"
    fi
}

step "Notarize the app"
ditto -c -k --keepParent "$APP" "$OUT/Ahoy.zip"
notarize "$OUT/Ahoy.zip"
rm "$OUT/Ahoy.zip"
xcrun stapler staple "$APP"

step "Build the DMG"
STAGE="$OUT/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/Ahoy.app"
create-dmg --volname Ahoy --background scripts/dmg/background.tiff \
    --window-pos 200 140 --window-size 660 400 --icon-size 128 \
    --icon Ahoy.app 170 160 --hide-extension Ahoy.app --app-drop-link 490 160 \
    "$DMG" "$STAGE" >"$OUT/dmg.log" 2>&1 || { tail -20 "$OUT/dmg.log"; fail "create-dmg failed (log: $OUT/dmg.log)"; }
rm -rf "$STAGE"
codesign --sign "Developer ID Application" --timestamp "$DMG"

step "Notarize the DMG"
notarize "$DMG"
xcrun stapler staple "$DMG"
spctl -a -t open --context context:primary-signature -v "$DMG"
xcrun stapler validate "$DMG"

step "Generate the appcast"
FEED="$OUT/feed"
mkdir -p "$FEED"
cp "$DMG" "$FEED/"
"$SPARKLE_BIN/generate_appcast" --download-url-prefix "https://github.com/$REPO/releases/download/v$VERSION/" "$FEED"
mv "$FEED/appcast.xml" "$OUT/appcast.xml"
rm -rf "$FEED"
grep -q 'sparkle:edSignature' "$OUT/appcast.xml" || fail "appcast.xml has no update signature"

if $DRY_RUN; then
    step "Dry run done: nothing committed, tagged, pushed or uploaded"
    echo "DMG:     $DMG"
    echo "Appcast: $OUT/appcast.xml"
    exit 0
fi

step "Commit, tag and push v$VERSION"
git commit -q project.yml -m "chore: release v$VERSION"
COMMITTED=true
git tag "v$VERSION"
git push -q --atomic origin main "v$VERSION"

step "Draft GitHub Release"
gh release create "v$VERSION" --repo "$REPO" --draft --title "Ahoy $VERSION" --generate-notes "$DMG" "$OUT/appcast.xml"
echo "Draft ready: write the notes and publish it on GitHub."
