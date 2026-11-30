# uke-test-tools

Test and debugging helpers for Linux on the **Xiaomi Pad 7 (uke)**, used with
[MCC45TR's kernel](https://github.com/MCC45TR/uke-linux). Progress and open work: [TODO.md](TODO.md).

## 1. Turn on SSH on the tablet

Everything else is easier over SSH. On the tablet:

```
sudo systemctl --now enable sshd
```

or `./setup/enable-ssh.sh`, which also prints the address to connect to.

## 2. Collect logs for a bug report

```
sudo ./logs/collect-logs.sh
```

Writes `/var/tmp/uke-logs-<date>.tar.gz`: kernel and journal logs (this boot and the previous one),
failed units, pstore, display state, touch stats, UFS, charging, Wi-Fi, audio, sensors and thermals.
Read it before sharing: the journal can contain hostnames and network names.

## 3. Keyboard and mouse from the PC (Deskflow)

See [input-sharing/README.md](input-sharing/README.md). In short:

```
PC:      ./input-sharing/barrier-server-setup.sh install right
tablet:  ./input-sharing/deskflow-client-setup.sh install <PC-IP> <server-sha256>
PC:      ./input-sharing/barrier-server-setup.sh trust-client <client-sha256>
```

## Other tools

| Path | Runs on | What it does |
|---|---|---|
| `touch/wake-test.sh` | tablet | N screen-off/on cycles: touch-ready time, baseline-reuse stats, drift maps |
| `touch/touchready.c` | tablet | timer used by `wake-test.sh` (built automatically) |
| `touch/drift-analyse.py` | any | summary of the NT36532 per-wake drift maps |
| `touch/wake-trace.sh` | tablet (root) | function_graph trace of screen-on for chosen functions |
| `touch/wake-sched.sh`, `sched-analyse.py` | tablet (root) | who delays the touch boot worker (CPU, DMA, timers) |
| `touch/stall/` | tablet (root) | recorders for the touch stall, see its README |
| `display/ks.sh` | tablet | `kscreen-doctor` inside the Plasma session, usable over SSH |
| `display/tvmode.sh` | tablet | set an external-display mode with a clean output restart |
| `display/tvsweep.sh` | PC | test every mode, verified by asking a rooted LG webOS TV what it receives |
| `display/ctmtest.c` | tablet (root, desktop stopped) | CTM / gamma commits without a modeset |
| `display/nl-toggle.sh` | tablet | toggle Night Light, count panel power-ups and EBUSY failures |
| `desktop/battery-always.sh` | tablet | battery icon and percentage always visible: `tray-on`/`tray-off` (Plasma system tray), `lock-on`/`lock-off` (lock screen), `status`. Tested on Plasma 6.8.3 |
| `desktop/lockscreen-battery.patch` | tablet | the lock-screen change used by it; a `plasma-desktop` update undoes it |
| `desktop/keep-windows-inside/` | tablet | KWin script: fits windows into the screen after a rotation. Copy to `~/.local/share/kwin/scripts/` and reload KWin; it is on by default. Turn it off in System Settings → Window Management → KWin Scripts. Tested on Plasma 6.8.3. See `desktop/ROTATION.md` |
| `desktop/ROTATION.md` | - | how the rotation lag and the off-screen windows were found and fixed |
| `android/stock-snapshot.sh` | rooted HyperOS | hardware/driver snapshot of stock Android |
| `android/charger-log.sh` | rooted HyperOS | charger/PD timeline |
| `android/parse-android-wake.py` | any | stock touch/panel wake timing from dmesg |

Scripts never store passwords: they use `sudo` (asks once) and key-based SSH.
