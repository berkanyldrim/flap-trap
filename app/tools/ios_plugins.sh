#!/usr/bin/env bash
# Fetches the two iPhone plugins that are too big for the repository: AdMob
# (its scripts are in addons/admob) and Apple's sign-in window and store. Not
# needed for Android. Pinned: raise a version together with its checksum.
set -euo pipefail
cd "$(dirname "$0")/../addons"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fetch() { # url sha256 folder
	curl -fsSL --retry 3 -o "$tmp/$3.zip" "$1"
	echo "$2  $tmp/$3.zip" | shasum -a 256 -c - >/dev/null
	unzip -q "$tmp/$3.zip" -d "$tmp/$3"
}

fetch https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/ios-template-v4.7.0.zip \
	d73b7f95f0160e48916278841164905457a35ce73cb7075b6e003897b9ad6d28 admob
apple=2d9c470e5ad3cddf49bc35f18a3defcd60f30a40
fetch "https://github.com/xibbon/GodotApplePlugins/releases/download/build-$apple/GodotApplePlugins-addons-$apple.zip" \
	befe7a1266c35fd8f040bb49beb0694ed4bee54222e23d8a2a11698d7f679a63 apple

rm -rf admob/ios/bin GodotApplePluginsAuthenticationServices GodotApplePluginsStoreKit GodotApplePluginsRuntime
mkdir -p admob/ios/bin
cp -R "$tmp/admob/package.gd" "$tmp/admob/ads" admob/ios/bin/
cp -R "$tmp"/apple/dist/addons/GodotApplePlugins{AuthenticationServices,StoreKit,Runtime} .
# Compiler notes that Godot would take for game data: 170 MB in the app.
find GodotApplePlugins* -name '*.abi.json' -delete
echo "iPhone plugins installed"
