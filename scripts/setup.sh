#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.9.1
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=fc7f88946e995f39fef65907478a302aecd4cbda6b74f1e346ed160605a0438c ;;
  Linux-aarch64) platform=linux-aarch64; expected=47fd3ad6c8bd0f2576b33df37f259e7d4927a7c42f9fff7f9d1e0913b9256d4e ;;
  Darwin-arm64) platform=macos-aarch64; expected=e183b2b4ee60ceb56a2c943ebedad1f91ed74b99c47e9816f3d2432eca079940 ;;
  *) echo 'Unsupported host. Install Lin 0.9.1 manually.' >&2; exit 1 ;;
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
  curl -fSL --retry 2 -o "$archive" "https://github.com/mogud/lin/releases/download/$version/$pkg.tar.gz"
fi
[ "$(checksum)" = "$expected" ] || { echo 'Lin SDK checksum mismatch' >&2; exit 1; }
tar -xzf "$archive" -C .lin/tmp/sdk
for dir in core std runtime; do cp -R ".lin/tmp/sdk/$pkg/$dir" .lin/; done
cp ".lin/tmp/sdk/$pkg/bin/lin" .lin/bin/lin
chmod +x .lin/bin/lin
.lin/bin/lin version
