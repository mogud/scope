#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.20.0
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=9a69b633730b39b5c7476ca2f2f3ed387c8f5de9e5698dc0edd956a935237eec ;;
  Linux-aarch64) platform=linux-aarch64; expected=5767edfebf0a4502e9327e0a459e7c685128235ec8d4ad6d2d151e00676cf2ee ;;
  Darwin-arm64) platform=macos-aarch64; expected=51316424677cbb57f038fb639117453aea762cb3a6b8d18589b98aa1da437fd4 ;;
  *) echo 'Unsupported host. Install Lin 0.20.0 manually.' >&2; exit 1 ;;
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
