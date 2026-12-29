#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.22.0-rc.1
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=61c08b2c53183998fefc1b8357476c111e081dd5fbbb2d72d3e4cbeff2c2f2fa ;;
  Linux-aarch64) platform=linux-aarch64; expected=e511f721291c10afd2d9a17be2e326b2be1265a1cc67e172e874059c94bce8ae ;;
  Darwin-arm64) platform=macos-aarch64; expected=cf239415fc42ad78090de82fe3dd3cf1b7459b3337e3ed72a0608fd076852575 ;;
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
