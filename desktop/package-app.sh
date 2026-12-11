#!/bin/bash
# Build, assemble and ad-hoc sign a standalone Ikna.app for local use.
set -euo pipefail

usage() {
    printf 'Usage: %s [--debug | --release]\n\nBuild .build/Ikna.app next to this script (default: release).\n' "${0##*/}"
}

die() {
    printf 'package-app: %s\n' "$*" >&2
    exit 1
}

config=release
if (( $# > 1 )); then
    usage >&2
    exit 2
fi
case "${1:-}" in
    --debug|debug) config=debug ;;
    --release|release|'') ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

[[ $(uname -s) == Darwin ]] || die 'macOS with a Swift toolchain is required.'
desktop_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
repo_dir=${desktop_dir%/*}
packaging_dir="$desktop_dir/Packaging"
build_dir="$desktop_dir/.build"
app="$build_dir/Ikna.app"
[[ -f "$desktop_dir/Package.swift" ]] || die "Missing SwiftPM manifest: $desktop_dir/Package.swift"

swift_args=(--package-path "$desktop_dir" --scratch-path "$build_dir" --configuration "$config" --product Ikna)
/usr/bin/swift build "${swift_args[@]}"
bin_dir=$(/usr/bin/swift build "${swift_args[@]}" --show-bin-path)
executable="$bin_dir/Ikna"
[[ -x "$executable" ]] || die "SwiftPM did not produce $executable"

# Read the linker-recorded deployment target rather than duplicating Package.swift.
build_info=$(/usr/bin/vtool -show-build "$executable")
[[ "$build_info" =~ [[:space:]]minos[[:space:]]+([0-9]+\.[0-9]+(\.[0-9]+)?) ]] || die 'Could not determine the minimum macOS version.'
minimum_version=${BASH_REMATCH[1]}

# Leave the previous bundle intact until the replacement is built and verified.
stage=$(mktemp -d "$build_dir/.ikna-package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
staged_app="$stage/Ikna.app"
contents="$staged_app/Contents"
iconset="$stage/Ikna.iconset"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$resources" "$iconset"

install -m 0755 "$executable" "$contents/MacOS/Ikna"
install -m 0644 "$packaging_dir/Info.plist" "$contents/Info.plist"
/usr/bin/plutil -insert LSMinimumSystemVersion -string "$minimum_version" "$contents/Info.plist"
/usr/bin/plutil -lint -s "$contents/Info.plist"
install -m 0644 "$repo_dir/LICENSE" "$repo_dir/NOTICE" "$packaging_dir/AGPL-3.0.txt" "$resources/"

/usr/bin/sips -s format png "$packaging_dir/Ikna.svg" --out "$stage/Ikna.png" >/dev/null
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    /usr/bin/sips -z "$size" "$size" "$stage/Ikna.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    /usr/bin/sips -z "$retina" "$retina" "$stage/Ikna.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns -o "$resources/Ikna.icns" "$iconset"
/usr/bin/codesign --force --sign - "$staged_app"
/usr/bin/codesign --verify --strict "$staged_app"

rm -rf -- "$app"
mv "$staged_app" "$app"
printf 'Packaged %s (%s, macOS %s+)\n' "$app" "$config" "$minimum_version"
