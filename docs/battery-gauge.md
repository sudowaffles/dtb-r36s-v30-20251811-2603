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

## Release guidance

- Do not change DTB battery values to chase the percentage.
- Document the battery gauge as a known kernel/dArkOSen limitation.
- Do not claim accurate battery percentage in the DTB release.
- Keep the 3300 mV cutoff; do not lower it without measurement.
- Users who want better battery reporting should use dArkOSen's own Battery
  Calibration Tool; this project does not modify the OS.
