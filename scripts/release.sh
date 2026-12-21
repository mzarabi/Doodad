#!/bin/bash
# Build, sign and publish a release, then point the Homebrew cask at it.
# Run through `make release`. `make release DRY_RUN=1` stops after the zip and publishes nothing.
set -euo pipefail
cd "$(dirname "$0")/.."

APP=$1
ARCHS_WANTED=$2
REPO="mzarabi/$APP"
TAP_DIR=${TAP_DIR:-../homebrew-tap}
CASK="$TAP_DIR/Casks/$(echo "$APP" | tr '[:upper:]' '[:lower:]').rb"
DRY_RUN=${DRY_RUN:-}

die() { echo "release: $*" >&2; exit 1; }

VERSION=$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)"/\1/p' project.yml)
[ -n "$VERSION" ] || die "no MARKETING_VERSION in project.yml"
[ "${SIGN_IDENTITY:--}" != "-" ] || die "set SIGN_IDENTITY in Local.mk; ad-hoc builds lose permissions on every update"

if [ -z "$DRY_RUN" ]; then
    command -v gh >/dev/null || die "install gh: brew install gh && gh auth login"
    gh auth status >/dev/null 2>&1 || die "run: gh auth login"
    [ "$(gh api user -q .login)" = mzarabi ] || die "gh is logged in as $(gh api user -q .login); run: gh auth switch --user mzarabi"
    [ -f "$CASK" ] || die "cask not found: $CASK"
    [ -z "$(git status --porcelain)" ] || die "commit or stash your changes first"
    git fetch -q --tags origin
    [ "$(git rev-parse HEAD)" = "$(git rev-parse '@{u}')" ] || die "push (or pull) first: HEAD differs from upstream"
    ! git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null ||
        die "v$VERSION already exists; bump MARKETING_VERSION in project.yml"
fi

make test

OUT=build.noindex/release
rm -rf "$OUT"
mkdir -p "$OUT"
xcodebuild -scheme "$APP" -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$OUT/derived" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$SIGN_IDENTITY" CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
    ARCHS="$ARCHS_WANTED" ONLY_ACTIVE_ARCH=NO build >"$OUT/build.log" 2>&1 || {
    grep -E "error:|\*\* BUILD" "$OUT/build.log" >&2
    die "build failed, see $OUT/build.log"
}

BUNDLE="$OUT/derived/Build/Products/Release/$APP.app"
codesign --verify --deep --strict "$BUNDLE"
SIGNATURE=$(codesign -dvv -r- "$BUNDLE" 2>&1)
[[ $SIGNATURE == *"certificate leaf"* ]] || die "not signed with a certificate"
[[ $SIGNATURE == *"Authority=$SIGN_IDENTITY"* ]] || die "not signed by $SIGN_IDENTITY"
BUILT=$(lipo -archs "$BUNDLE/Contents/MacOS/$APP")
for arch in $ARCHS_WANTED; do
    [[ " $BUILT " == *" $arch "* ]] || die "missing $arch (built: $BUILT)"
done

ZIP="$OUT/$APP-$VERSION.zip"
ditto -c -k --keepParent "$BUNDLE" "$ZIP"
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
echo "$ZIP ($BUILT)"
echo "sha256 $SHA"

if [ -n "$DRY_RUN" ]; then
    echo "Dry run: nothing published."
    exit 0
fi

gh release create "v$VERSION" "$ZIP" --repo "$REPO" --target "$(git rev-parse HEAD)" \
    --title "$APP $VERSION" --generate-notes
sed -i '' -e "s/^  version \".*\"/  version \"$VERSION\"/" -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$CASK"
echo "Released. Now publish the cask:"
echo "  git -C $TAP_DIR commit -am '$APP $VERSION' && git -C $TAP_DIR push"
