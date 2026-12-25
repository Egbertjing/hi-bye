#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/render"; rmdir "$tmp"' EXIT
swiftc -parse-as-library Sources/HiBye.swift Sources/Preview.swift -o "$tmp/render"
"$tmp/render"
