#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.11.1
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=3ffb2063a75d1f467385822d8539a60053b0beabad1faf015c380abcd94cf39c ;;
  Linux-aarch64) platform=linux-aarch64; expected=038292b442b9ee2132b0a472efd6264801f6c08d318b2e1a63713af8458501da ;;
  Darwin-arm64) platform=macos-aarch64; expected=6b0e771a4ed6c35e096e0b6fb97546068a5789805df26eed98b501192a5eb943 ;;
  *) echo 'Unsupported host. Install Lin 0.11.1 manually.' >&2; exit 1 ;;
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
