#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.18.0
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=2df65eef4a6c84e5762f2bf7d67537cce925345795131d9f1cd46edb70ee6ea8 ;;
  Linux-aarch64) platform=linux-aarch64; expected=dfce3be0e1608336c4d100cd3204238f1a7a0ae4d1a86a15c1913a1f2a54682d ;;
  Darwin-arm64) platform=macos-aarch64; expected=129f05882c72708102cd3c9015a1c599f20ba793c2d4d50a56455f3ca70036bc ;;
  *) echo 'Unsupported host. Install Lin 0.18.0 manually.' >&2; exit 1 ;;
esac
pkg=lin-$version-$platform
archive=.lin/tmp/$pkg.tar.gz
mkdir -p .lin/tmp/sdk .lin/bin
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
tar -xzf "$archive" -C .lin/tmp/sdk
for dir in core std runtime; do cp -R ".lin/tmp/sdk/$pkg/$dir" .lin/; done
cp ".lin/tmp/sdk/$pkg/bin/lin" .lin/bin/lin
chmod +x .lin/bin/lin
.lin/bin/lin version
