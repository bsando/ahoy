#!/bin/bash
# Points the Homebrew cask at a published release.
#   scripts/bump-cask.sh <version>
# Run after publishing the GitHub release. Commits in the tap clone; pushing is left to you.
set -euo pipefail

VERSION="${1:-}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "usage: scripts/bump-cask.sh <x.y.z>" >&2; exit 1; }

TAP="${AHOY_TAP:-$HOME/dev/homebrew-tap}"
CASK="$TAP/Casks/ahoy-app.rb"
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ -f "$CASK" ]] || fail "no cask at $CASK (git clone https://github.com/bsando/homebrew-tap.git $TAP)"
[[ -z "$(git -C "$TAP" status --porcelain)" ]] || fail "the tap clone has uncommitted changes"

DOWNLOAD="$(mktemp -d)"
trap 'rm -rf "$DOWNLOAD"' EXIT
gh release download "v$VERSION" --repo bsando/ahoy -p "Ahoy-$VERSION.dmg" -D "$DOWNLOAD" \
    || fail "couldn't download Ahoy-$VERSION.dmg from release v$VERSION (published yet? gh signed in?)"
SHA="$(shasum -a 256 "$DOWNLOAD/Ahoy-$VERSION.dmg" | cut -d' ' -f1)"

sed -i '' -E "s/^(  version \").*(\")$/\1$VERSION\2/; s/^(  sha256 \").*(\")$/\1$SHA\2/" "$CASK"
grep -qx "  version \"$VERSION\"" "$CASK" && grep -qx "  sha256 \"$SHA\"" "$CASK" || {
    git -C "$TAP" checkout -q -- Casks/ahoy-app.rb
    fail "the cask's version or sha256 line isn't in the expected form; update it by hand"
}
if [[ -z "$(git -C "$TAP" status --porcelain)" ]]; then
    echo "The cask already points at $VERSION."
    exit 0
fi

brew style "$CASK" || { git -C "$TAP" checkout -q -- Casks/ahoy-app.rb; fail "brew style failed; cask left as it was"; }

git -C "$TAP" commit -q -m "chore: ahoy $VERSION" Casks/ahoy-app.rb
echo "Committed ahoy $VERSION. Push with: git -C $TAP push"
# Homebrew only audits casks it loads from a tap, so this runs once the push has landed.
echo "Then check it with: brew update && brew audit --cask --strict --online bsando/tap/ahoy-app"
