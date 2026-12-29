#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.22.0-beta.3
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=7bfae7984b340c4a7242694dbb49b4ec3176c993580b0723d9f34b46434f255e ;;
  Linux-aarch64) platform=linux-aarch64; expected=60922636810c0e2e54171c810cb6ef5af34d3c2b10a7e665d56eb01f57c12a7c ;;
  Darwin-arm64) platform=macos-aarch64; expected=5ae3b31d97fa4cbf94fa0407051b8760f8219f3eebeb926c18b59cc14dc8d6a2 ;;
  *) echo "Unsupported host. Install Lin $version manually." >&2; exit 1 ;;
esac
pkg=lin-$version-$platform
archive=.lin/tmp/$pkg.tar.gz
sdk=.lin/sdk/$version
mkdir -p .lin/tmp .lin/bin "$sdk"
checksum() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$archive" | awk '{print $1}'
  else
    shasum -a 256 "$archive" | awk '{print $1}'
  fi
}
if [ ! -f "$archive" ] || [ "$(checksum)" != "$expected" ]; then
  curl -fSL --retry 2 -o "$archive" "https://github.com/linlang-dev/lin/releases/download/$version/$pkg.tar.gz"
fi
[ "$(checksum)" = "$expected" ] || { echo 'Lin SDK checksum mismatch' >&2; exit 1; }
tar -xzf "$archive" --strip-components=1 -C "$sdk"
chmod +x "$sdk/bin/lin"
"$sdk/bin/lin" version
