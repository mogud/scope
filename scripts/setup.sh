#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.10.0
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=bc99ae602880815e845919e7775facb827811c06b0e86adf0b053d59562911c0 ;;
  Linux-aarch64) platform=linux-aarch64; expected=a01d167d9dfbb1ba0763462d5868e3a43c01ccb9776f30c97fd1154fda2c0e90 ;;
  Darwin-arm64) platform=macos-aarch64; expected=952594b2cf0489731c70d7e51382198111856778ef07aff1fafdd99577343e99 ;;
  *) echo 'Unsupported host. Install Lin 0.10.0 manually.' >&2; exit 1 ;;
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
