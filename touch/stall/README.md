# Touch stall recorders (Xiaomi Pad 7, NT36532)

Used to catch the touchscreen when it stops reporting until the next wake.
Run as root on the tablet, for example:

```
sudo systemd-run --unit=touch-contacts python3 -I "$PWD/contacts.py"
sudo systemd-run --unit=touch-flight bash "$PWD/flight-recorder.sh"
```

When touch dies: tap 5 times, wait 10 seconds, press power, note the time.

| File | What it does |
|---|---|
| `contacts.py` | contacts sent to the desktop and driver state changes |
| `flight-recorder.sh` | panel-wide level jumps, changed frame headers, charger commands |
| `dump-matrix.sh`, `read-matrix.py` | all 2400 deltas and baseline values at one moment |
| `frame-headers.sh`, `read-headers.py` | raw frame headers and signal level over time |

How to read it: if the driver sees no contacts and most deltas are raised, the
baseline is stuck (30 November 2026, 18:07). If contacts are logged while the
screen ignores them, look above the driver.

The kprobe scripts read driver memory at fixed offsets that match COPR build
11407837 only. `dump-matrix.sh` and `frame-headers.sh` stop a running flight
recorder. The cause of the stall is not known yet.
