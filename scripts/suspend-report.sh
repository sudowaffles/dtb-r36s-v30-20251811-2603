#!/usr/bin/env bash
set -euo pipefail

log="${1:-/boot/suspend-matrix.log}"

python3 - "${log}" <<'PY'
import re, sys

text = open(sys.argv[1], encoding='utf-8', errors='replace').read()
expected_m = re.search(r'cycles=(\d+)', text)
expected = int(expected_m.group(1)) if expected_m else 0
md5_m = re.search(r'dtb_md5=(\S+)', text)

pattern = r'=== cycle (\d+) start .*?=== cycle \1 end .*?rc=(\d+) ===(.*?)(?==== cycle|=== suspend matrix done)'
cycles = re.findall(pattern, text, re.S)

print(f"dtb_md5={md5_m.group(1) if md5_m else '?'}")
fail = 0
for n, rc, body in cycles:
    lines = body.strip().splitlines()
    sus = [l for l in lines if 'Suspended for' in l]
    res = [l for l in lines if 'PM: resume of devices complete' in l]
    sus_s = sus[-1].split('Suspended for')[1].split('seconds')[0].strip() if sus else '?'
    res_ms = res[-1].split('after')[1].split('msecs')[0].strip() if res else '?'
    ok = (rc == '0' and bool(sus) and bool(res))
    print(f"  cycle {n}: rc={rc} suspended={sus_s}s resume={res_ms}ms {'PASS' if ok else 'FAIL'}")
    fail += 0 if ok else 1

done = '=== suspend matrix done' in text
print(f"cycles_expected={expected} cycles_seen={len(cycles)} done={done}")
if len(cycles) != expected or not done:
    fail += 1
print('PASS' if fail == 0 else 'FAIL')
sys.exit(0 if fail == 0 else 1)
PY
