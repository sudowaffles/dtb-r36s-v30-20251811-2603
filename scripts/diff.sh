#!/usr/bin/env bash
set -euo pipefail

ref="${1:?usage: diff.sh <reference.dtb> <candidate.dtb>}"
cand="${2:?usage: diff.sh <reference.dtb> <candidate.dtb>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

dtc -I dtb -O dts -o "${tmp}/ref.dts" "${ref}" 2>/dev/null
dtc -I dtb -O dts -o "${tmp}/cand.dts" "${cand}" 2>/dev/null

# Phandles are compile-order dependent; normalize them before diffing.
sed -E 's/phandle = <0x[0-9a-f]+>;/phandle = <0xPH>;/' "${tmp}/ref.dts" > "${tmp}/ref.norm"
sed -E 's/phandle = <0x[0-9a-f]+>;/phandle = <0xPH>;/' "${tmp}/cand.dts" > "${tmp}/cand.norm"

diff -u "${tmp}/ref.norm" "${tmp}/cand.norm" || true
