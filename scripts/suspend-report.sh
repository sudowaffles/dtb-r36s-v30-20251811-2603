#!/usr/bin/env bash
set -euo pipefail

log="${1:-/boot/suspend-matrix.log}"

python3 - "${log}" <<'PY'
import re, sys

text = open(sys.argv[1], encoding='utf-8', errors='replace').read()
cycles = re.findall(r'=== cycle (\d+) start .*?=== cycle \1 end .*?rc=(\d+) ===(.*?)(?==== cycle|=== suspend matrix done)', text, re.S)
suspended = text.count('Suspended for')
resumed = text.count('PM: resume of devices complete')
exited = text.count('PM: suspend exit')
md5 = re.search(r'dtb_md5=(\S+)', text)
print(f"dtb_md5={md5.group(1) if md5 else '?'}")
print(f"cycles={len(cycles)} suspended={suspended} resumed={resumed} exited={exited}")
fail = 0
for n, rc, body in cycles:
    ok = (rc == '0' and 'Suspended for' in body and 'PM: resume of devices complete' in body)
    print(f"  cycle {n}: rc={rc} {'PASS' if ok else 'FAIL'}")
    fail += 0 if ok else 1
if len(cycles) != 3 or suspended < 3 or resumed < 3 or exited < 3:
    fail += 1
print('PASS' if fail == 0 else 'FAIL')
sys.exit(0 if fail == 0 else 1)
PY
