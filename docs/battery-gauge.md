# Battery Gauge: Known Limitation

## Summary

The battery percentage jump is **not a DTB problem**. The exposed
`POWER_SUPPLY_CAPACITY` comes from a vendor kernel patch in
`drivers/power/rk817_battery.c`, not from the DTB OCV table. dArkOSen adds a
userspace voltage mapper (`batteryplus`) and a separate Battery Calibration
Tool. The hardware also contributes because the gauge is voltage-based and the
1S battery has significant load sag.

This project is **DTB-only**. It does not modify `batteryplus`, the LED
scripts, or the kernel. Battery calibration is dArkOSen-specific and out of
scope.

## Runtime evidence

| Condition | Native capacity | Voltage | Current |
|---|---:|---:|---:|
| Charging | 94-98% | 3.88 V | +1.05 A |
| Unplug | 47% | 3.586 V | -0.586 A |
| Charging again | 97% | 3.885 V | +1.07 A |
| Discharging | 25-26% | 3.518 V | -0.553 A |

- `POWER_SUPPLY_CHARGE_COUNTER=0`.
- `POWER_SUPPLY_CHARGE_FULL=3380000` uAh (DTB `design_capacity`).
- `batteryplus` reports a different voltage-mapped percentage at the same time.

### Single charge cycle, 2026-12-13

| Condition | Native capacity | Voltage | Current |
|---|---|---:|---:|
| Discharging (idle) | 59% | 3.656 V | -0.640 A |
| Charging | 60% | 3.663 V | -0.604 A |
| Charging | 100% | 3.938 V | +0.765 A |
| Unplug | 62% | 3.672 V | -0.608 A |

59% -> 100% happened within 33 s while charging, and the value fell back to
62% immediately on unplug. `ac/online` tracked correctly (1 while charging,
0 after unplug), so the charger detection is sound; only the percentage is
wrong.

## Verification: capacity is linear in voltage

The exposed percentage is a straight line, not a coulomb count. Substituting
the measured voltages into the RG351P function reproduces every reported value:

| `VOLTAGE_NOW` | `(V - 3300) / 6` | Expected | Reported |
|---:|---:|---:|---:|
| 3656 mV | 59.3 | 59% | 59% |
| 3672 mV | 62.0 | 62% | 62% |
| 3938 mV | 106.3 | capped | 100% |

Note the function consumes `voltage_avg`, while `VOLTAGE_NOW` is instantaneous,
so exact agreement is expected only when the two are close. The match above is
close enough to confirm the model.

A direct consequence: the reading is a voltmeter, not a gas gauge. Charge
current lifts the terminal voltage, so charging drives the reading to 100%
long before the cell is full; removing the load drops it again immediately.


## Driver evidence

The vendor kernel contains an RG351P-specific capacity function:

```c
#define RG351_BAT_MAX_VOLTAGE 3900
#define RG351_BAT_MIN_VOLTAGE 3300

static int rk817_battery_rg351p_capacity_get(int voltage, int charge_status)
{
    ...
    return (pre_voltage - MIN) / ((MAX - MIN) / 100);
}
```

`POWER_SUPPLY_PROP_CAPACITY` calls that function; the original `dsoc` path is
commented out:

```c
case POWER_SUPPLY_PROP_CAPACITY:
    /*
    val->intval = (battery->dsoc + 500) / 1000;
    if (battery->pdata->bat_mode == MODE_VIRTUAL)
        val->intval = VIRTUAL_SOC;
    */
    val->intval = rk817_battery_rg351p_capacity_get(
        battery->voltage_avg, rk817_bat_get_charge_state(battery));
    break;
```

Consequences:

- The percentage is linear from 3300 mV (0%) to 3900 mV (100%).
- `pre_voltage` follows charge voltage while charging and only decreases during
  discharge, producing the 94% -> 47% -> 97% jump.
- `POWER_SUPPLY_PROP_CHARGE_COUNTER` returns `battery->charge_count`, which is
  never updated in this driver, hence always 0.
- `energy_mode`, `fb_temperature`, and `zero_reserve_dsoc` are parsed but only
  affect the disabled `dsoc` path; missing them only produces warnings.

## What the DTB does and does not control

| DTB property | Effect |
|---|---|
| `ocv_table` | Used by `rk817_bat_vol_to_soc()` for the disabled dsoc path |
| `design_capacity` / `design_qmax` | `POWER_SUPPLY_CHARGE_FULL` and internal dsoc |
| `power_off_thresd` | Shutdown threshold (3300 mV in the validated DTB) |
| `zero_algorithm_vol` / `max_soc_offset` | Internal dsoc correction |
| `bat_res` / `sample_res` | Internal algorithm/charger current calculation |
| `energy_mode` / `fb_temperature` / `zero_reserve_dsoc` | Only the disabled dsoc path |

Changing `ocv_table` cannot remove the 94->47->97 jump. The DTB's role is to
keep a safe cutoff and plausible charge-full/internal values.

## OS and hardware

- dArkOSen's `batteryplus` is a userspace voltage mapper; its calibration tool
  can create a per-unit curve. Both are outside this DTB project.
- The RK817 charger driver has SOC registers, but the battery driver bypasses
  them for the exposed capacity.
- A voltage-only gauge on a 1S battery with ~1 A load and ~180 mOhm internal
  resistance can move tens of percent when the load changes.

## Assessment of commonly repeated explanations

Community write-ups about the R36S battery indicator circulate widely. Their
accuracy is mixed when checked against this unit:

| Claim | Status | Notes |
|---|---|---|
| No dedicated fuel-gauge chip | Mostly true | No external gauge. The RK817 has a coulomb counter, but this kernel has no `rk817_fg` driver and `charge_count` is never updated, so the reading falls back to voltage. |
| Voltage sag under heavy load | True, separate cause | Load drops terminal voltage and the percentage follows immediately. It explains mid-game drops, but not the 59% -> 100% jump observed here, which happened while charging. |
| Generic OS voltage-to-percentage curve | Partly true | The curve is not in the OS; it is the vendor kernel's RG351P function (3300-3900 mV). It is generic in the sense that one curve serves all units. |
| Wrong, generic, or cloned DTB | **Not true here** | This DTB's battery node is identical to the stock V30: same `ocv_table` (3300...4046 mV), same `design_capacity` (3380), same thresholds. Only the dead `"rk817_fg"` compatible differs. Editing the DTB cannot fix the percentage. |
| Cell ageing | Plausible, unverified | Would steepen the real curve, but cannot be confirmed without cell data. |

The single most important point for this repository: the battery node matches
stock byte-for-byte in every value the driver actually uses, so DTB tuning is
not a viable fix.

## Release guidance

- Do not change DTB battery values to chase the percentage.
- Document the battery gauge as a known kernel/dArkOSen limitation.
- Do not claim accurate battery percentage in the DTB release.
- Keep the 3300 mV cutoff; do not lower it without measurement.
- Users who want better battery reporting should use dArkOSen's own Battery
  Calibration Tool; this project does not modify the OS.
