#!/bin/bash
# Builds, signs, (optionally) notarizes and packages SuperDock. One-time setup: docs/releasing.md.
#
#   scripts/release.sh 0.2.0              # build + DMG in build/dist (ad-hoc signed unless SIGNING_IDENTITY is set)
#   scripts/release.sh 0.2.0 --publish    # also create the GitHub release (requires Developer ID + notarization)
#   scripts/release.sh 0.2.0 --publish-unsigned   # GitHub release of an ad-hoc build; users must allow it once
#                                                 # in System Settings (the notes explain how)
#
# Environment:
#   SIGNING_IDENTITY  "Developer ID Application: Name (TEAMID)". Default "-" (ad-hoc, for local testing only).
#   NOTARY_PROFILE    keychain profile created with `xcrun notarytool store-credentials`. Notarization is skipped without it.
#   SPARKLE_PUBLIC_KEY  output of Sparkle's generate_keys. Without it the build has updates switched off and no appcast is made.
set -euo pipefail

VERSION="${1:?usage: scripts/release.sh <version> [--publish]}"
PUBLISH="${2:-}"
IDENTITY="${SIGNING_IDENTITY:--}"
NOTARY="${NOTARY_PROFILE:-}"
SPARKLE_KEY="${SPARKLE_PUBLIC_KEY:-}"
REPO="apurvamukherjee/SuperDoc"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/build/release"
DIST="$ROOT/build/dist"
cd "$ROOT"

if [[ "$PUBLISH" == "--publish" && ( "$IDENTITY" == "-" || -z "$NOTARY" ) ]]; then
  echo "hint: for a deliberately unsigned release use --publish-unsigned" >&2
  echo "error: publishing needs SIGNING_IDENTITY (Developer ID) and NOTARY_PROFILE; unsigned builds would be blocked by Gatekeeper" >&2
  exit 1
fi

echo "▸ Building SuperDock $VERSION"
xcodegen -q
BUILD_NUMBER="$(git rev-list --count HEAD)"
# Generic destination builds a universal (Apple silicon + Intel) app.
xcodebuild -project SuperDock.xcodeproj -scheme SuperDock -configuration Release -derivedDataPath "$BUILD" \
  -destination "generic/platform=macOS" \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" SPARKLE_PUBLIC_KEY="$SPARKLE_KEY" \
  CODE_SIGN_IDENTITY=- build -quiet

rm -rf "$DIST" && mkdir -p "$DIST"
APP="$DIST/SuperDock.app"
ditto "$BUILD/Build/Products/Release/SuperDock.app" "$APP"
# ditto keeps the bundle date of Xcode's first build, so every release had the same one. macOS keys its app caches
# on that date: after an in-place upgrade chronod kept the old version and drew every desktop widget black.
touch "$APP"
# The intermediate copy can't launch (Sparkle refuses its signature), but Xcode registered it with LaunchServices, so
# superdock:// links could be routed to it.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$BUILD/Build/Products/Release/SuperDock.app"

echo "▸ Signing with identity: $IDENTITY"
# Inside-out, as Sparkle documents: XPC services, helpers, the framework, then the app. Xcode's own signing
# leaves Sparkle with its upstream Team ID, which macOS refuses to load into an app signed by anyone else.
# Developer ID builds get the hardened runtime and a secure timestamp, both required for notarization. Ad-hoc test
# builds get neither: ad-hoc signatures carry no Team ID, so hardened-runtime library validation would refuse to
# load Sparkle into the app.
OPTIONS=()
[[ "$IDENTITY" != "-" ]] && OPTIONS=(--options runtime --timestamp)
# ${arr[@]+…} because macOS bash 3.2 treats an empty array as unbound under `set -u`.
sign() { codesign --force ${OPTIONS[@]+"${OPTIONS[@]}"} --sign "$IDENTITY" "$@"; }
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
sign "$SPARKLE/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/XPCServices/Downloader.xpc"
sign "$SPARKLE/Autoupdate"
sign "$SPARKLE/Updater.app"
sign "$APP/Contents/Frameworks/Sparkle.framework"
sign "$APP/Contents/Frameworks/MediaRemoteAdapter.framework"
# WidgetKit only loads a sandboxed extension, so it keeps its own entitlements when re-signed.
sign --entitlements SuperDockWidgets/SuperDockWidgets.entitlements "$APP/Contents/PlugIns/SuperDockWidgets.appex"
sign --entitlements SuperDock/Resources/SuperDock.entitlements "$APP"
codesign --verify --deep --strict "$APP"

notarize() {
  echo "▸ Notarizing $(basename "$1")"
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY" --wait
}

if [[ -n "$NOTARY" ]]; then
  ZIP="$DIST/SuperDock-notarize.zip"
  ditto -c -k --keepParent "$APP" "$ZIP"
  notarize "$ZIP"
  xcrun stapler staple "$APP"
  rm "$ZIP"
fi

echo "▸ Making DMG"
DMG="$DIST/SuperDock-$VERSION.dmg"
ART="$ROOT/build/dmgart"
mkdir -p "$ART"
swift packaging/dmg/make-background.swift "$ART" >/dev/null
tiffutil -cathidpicheck "$ART/background.png" "$ART/background@2x.png" -out "$ART/background.tiff" >/dev/null
# dmgbuild (a build-time Python tool, kept in build/) writes the window layout and background without scripting Finder.
DMGBUILD="$ROOT/build/dmgenv/bin/dmgbuild"
if [[ ! -x "$DMGBUILD" ]]; then
  python3 -m venv "$ROOT/build/dmgenv" && "$ROOT/build/dmgenv/bin/pip" install -q dmgbuild
fi
"$DMGBUILD" -s packaging/dmg/settings.py -D app="$APP" -D background="$ART/background.tiff" "SuperDock" "$DMG" >/dev/null
if [[ "$IDENTITY" != "-" ]]; then
  codesign --force --timestamp --sign "$IDENTITY" "$DMG"
  [[ -n "$NOTARY" ]] && notarize "$DMG" && xcrun stapler staple "$DMG"
fi

SHA="$(shasum -a 256 "$DMG" | cut -d' ' -f1)"
echo "▸ Updating Homebrew cask (sha256 $SHA)"
sed -i '' -E "s/^  version \".*\"/  version \"$VERSION\"/; s/^  sha256 \".*\"/  sha256 \"$SHA\"/" packaging/homebrew/superdock.rb

if [[ -n "$SPARKLE_KEY" ]]; then
  echo "▸ Generating appcast (signs the DMG with the EdDSA key in your keychain)"
  "$BUILD/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" \
    --download-url-prefix "https://github.com/$REPO/releases/download/v$VERSION/" "$DIST"
fi

if [[ "$PUBLISH" == "--publish" || "$PUBLISH" == "--publish-unsigned" ]]; then
  echo "▸ Publishing GitHub release v$VERSION"
  ASSETS=("$DMG")
  [[ -f "$DIST/appcast.xml" ]] && ASSETS+=("$DIST/appcast.xml")
  NOTES="$DIST/notes.md"
  sed "s/{VERSION}/$VERSION/g" packaging/release-notes.md > "$NOTES"
  if [[ "$IDENTITY" == "-" ]]; then
    sed "s/{VERSION}/$VERSION/g" packaging/release-notes-unsigned.md >> "$NOTES"
  fi
  gh release create "v$VERSION" "${ASSETS[@]}" --repo "$REPO" --title "SuperDock $VERSION" --notes-file "$NOTES"
fi

echo "✓ $DMG"
