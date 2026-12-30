#!/bin/sh
# Install an unmodified Lin SDK under .lin without touching PATH.
set -eu
version=0.22.0-rc.2
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64; expected=eba7829421fdf086e5a181d85244a606c0cbc815f8c4f9404c2662c3a0a18281 ;;
  Linux-aarch64) platform=linux-aarch64; expected=e4266c349faec532699e7f19bed1ef845a63e81cd18cfdc45075c69f7a8f986e ;;
  Darwin-arm64) platform=macos-aarch64; expected=e4979228a3a7fd5ce964bb244c1911614c101f71abe50887c61fb2a6eda26d61 ;;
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
