#!/bin/sh
set -eu
cd "$(dirname "$0")"
test "$(uname -sm)" = "Darwin arm64" || { echo "Apple Silicon Mac required" >&2; exit 1; }
for tool in swiftc node python3 sandbox-exec; do
  command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
tmp=$(mktemp -d "${TMPDIR:-/tmp}/blood-lab.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
curl -fsSL https://github.com/context-dot-dev/blood-browser/releases/download/v0.1.13/blood-browser-macos-arm64.gz -o "$tmp/blood.gz"
printf '%s  %s\n' 6674566a99cc9cb6281ff1d41730f16f9cdbfd57c659cea3025d3b0fd34c5c8e "$tmp/blood.gz" | shasum -a 256 -c -
gzip -dc "$tmp/blood.gz" > "$tmp/blood-browser"
chmod +x "$tmp/blood-browser"
mv "$tmp/blood-browser" ./blood-browser
swiftc main.swift -o BarcLab
