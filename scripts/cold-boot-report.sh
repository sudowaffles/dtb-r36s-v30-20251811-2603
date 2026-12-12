#!/usr/bin/env bash
set -euo pipefail

log="${1:-/boot/cold-boot-matrix.log}"
expected_md5="${2:-$(md5sum /boot/rk3326-r36s-linux.dtb 2>/dev/null | awk '{print $1}')}"

python3 - "${log}" "${expected_md5}" <<'PY'
import re, sys

log, expected = sys.argv[1], sys.argv[2]
text = open(log, encoding='utf-8', errors='replace').read()
blocks = [b for b in text.split('=== boot ') if b.strip()]

def field(block, name, anchored=False):
    pat = (r'^' if anchored else r'') + re.escape(name) + r'=(.*)$'
    m = re.search(pat, block, re.M)
    return m.group(1).strip() if m else ''

rows = []
for i, b in enumerate(blocks, 1):
    ts = b.split('\n', 1)[0].strip().replace(' ===', '')
    mode = field(b, 'mode')
    md5m = re.search(r'dtb_md5=(\S+)', b)
    md5 = md5m.group(1) if md5m else ''
    model = field(b, 'model')
    mmc0 = field(b, 'mmc0', anchored=True)
    errors = field(b, 'errors', anchored=True)
    checks = [
        mode == '640x480p60',
        md5 == expected,
        '150000000 Hz' in mmc0,
        'R36S-V30 2025-11-18 2603' in model,
        errors == '',
    ]
    verdict = 'PASS' if all(checks) else 'FAIL'
    rows.append((i, ts, mode or '-', md5[:8] or '-', 'yes' if '150000000 Hz' in mmc0 else 'no', errors or '-', verdict))

print(f"expected dtb md5: {expected}")
print(f"{'#':>3}  {'timestamp':<25}  {'mode':<12}  {'dtb':<8}  {'150MHz':<6}  {'errors':<20}  verdict")
for r in rows:
    print(f"{r[0]:>3}  {r[1]:<25}  {r[2]:<12}  {r[3]:<8}  {r[4]:<6}  {r[5][:20]:<20}  {r[6]}")

fails = [r for r in rows if r[6] != 'PASS']
print(f"\nboots={len(rows)} pass={len(rows)-len(fails)} fail={len(fails)}")
sys.exit(1 if fails else 0)
PY
