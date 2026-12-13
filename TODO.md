# Xiaomi Pad 7 (uke) Linux — TODO and progress

Kept up to date as work goes on. Kernel: MCC45TR's `senemos-uke-linux-kernel-mainline`
7.3.7 plus our test layers (COPR `galaxyrac00n/uke-mcq-test`). Last update: 3 Dec 2026.

Legend: ✅ done · 🔧 in progress · ⏳ planned · ❌ blocked/not possible · ❓ not tested yet

## 1. Screen and touch wake time

Goal: screen on and touch usable as fast as stock HyperOS after the power key.

### Progress (touch ready after "screen on", 10-wake means)

| Kernel / change | Touch ready | First report | Notes |
|---|---|---|---|
| MCC45TR 7.3.6-32 original | 1506 ms | 1294 ms | |
| + resume without read-back / mode queries (01) | 1100 ms | 888 ms | touch boot 895 → 338 ms |
| + panel sleeps, charger filter delay, OEM batches option (02–04) | 977–990 ms | 742–756 ms | |
| + averaged row/column reuse, 8-frame recalibration (06), COPR 11407245 | **862 ms** | 768 ms | reuse still rejected; fast calibration works |
| + per-node reuse, unbound touch work, exact waits, batching default, short DSI reset (08–11), COPR 11407837 | **610 ms** (563–710) | 575 ms | mean of 20 wakes; saved baseline reused on 9 of the first 10; first frame 305 ms (10 wakes); RAM boot; driven by `kscreen-doctor` |
| Stock HyperOS (rooted, same tablet) | ~339 ms (IRQ on) | | measured from the power key |

Our times include ~200 ms of `kscreen-doctor` start-up before KWin commits; a real power-button press skips it.

### Where the time went (traced wake, COPR 11407245)

| Step | Linux | Stock | Fix |
|---|---|---|---|
| DSI controller reset, 2 links | 47 ms (`msleep(20)` each) | — | ⏳ 1 ms hold (patch 11) |
| Panel prepare, serial commands | 250 ms (80 ms of 344 transfers + 121 ms sleep-out wait) | ~165–180 ms | ⏳ OEM batches by default: 181 ms (patch 10) |
| Panel first frame | 51 ms | — | batches: ~19 ms (patch 10) |
| Touch worker waiting for CPU 7 | 147 ms (behind real-time `card2-crtc0`) | — | ⏳ unbound workqueue (patch 09) |
| Touch firmware download | ~100 ms of transfers | 100 ms | same as stock |
| Touch waits/polls | ~120 ms of sleeps (fsleep slack, 10 ms polls) | — | ⏳ exact sleeps, 1 ms polls (patch 09) |
| Calibration | 32 frames ≈ 210 ms → 8 frames ≈ 100 ms | none visible | ⏳ per-node reuse ≈ 26 ms (patch 09) |

### Next

- [x] Measure COPR 11407837 (20 wakes): 610 ms touch ready.
- [ ] Check colours by eye with batching on.
- [ ] Measure with a real power-button press instead of `kscreen-doctor` (evdev timestamp → first touch report).
- [ ] If still slower than stock: move the NT36532 coordinate-mode command (~92 ms) after IRQ enable, as stock does.
- [x] Draft PRs opened: touch (MCC45TR/senemos-uke-kernel-mainline#63), panel/DSI (#64).
- [ ] Before marking them ready: wake with a finger on the screen, power-key wakes, drop the `wake_drift` attribute.

## 2. Miracast (wireless display to the LG C2)

**What is needed**

1. **Wi-Fi Direct (P2P) in the Wi-Fi driver.** The WCN6750 runs `ath11k`; its hardware table listed only
   station and AP. The firmware supports P2P (stock HyperOS has a `p2p0` interface on the same firmware).
2. **A valid, separate MAC address for the P2P device.** `ath11k` only builds an address list for dual-station
   chips, and the Pad 7 has no MAC address for the driver to start from, so the P2P device very likely got an
   all-zero address and the firmware asserted (`wlan_alloc_new_peer`).
3. **wpa_supplicant + NetworkManager P2P** (Fedora ships both; NM creates `p2p-dev-wlan0`).
4. **A Miracast source:** GNOME Network Displays (Fedora package `gnome-network-displays`), which works
   under Plasma: screen capture through xdg-desktop-portal-kde + PipeWire, H.264 encode, RTSP.
5. **The TV as a sink:** LG C2 "Screen Share".

**How it is being implemented**

| Step | Status |
|---|---|
| Patch: advertise P2P device/client/GO for WCN6750 (layer 08) | ✅ in COPR 11407245: `iw list` shows P2P modes, `p2p-dev-wlan0` appears |
| Firmware crash when P2P device is created | 🔧 layer 07 was not enough: the device has no MAC address, so the first list entry is all zero. A P2P device created by hand with a valid address starts and stays up without a crash. Fix = random address when there is none (layer 12, compiled, not booted) |
| Normal Wi-Fi with P2P enabled | ✅ connected, 2.7 ms ping after the firmware restart |
| COPR 11407837 with both patches | ❌ firmware still asserted once at boot (13.7 s), then recovered; `p2p-dev-wlan0` listed but not usable |
| `p2p-dev-wlan0` stays up, no WPSS crash | ✅ COPR 11411716 (layer 12): no crash at boot, random address, no workaround |
| Wi-Fi Direct connection to the TV | ✅ with test module (layer 16): the firmware crashes on a third station-type vdev, so WCN6750 does without a separate P2P device |
| GNOME Network Displays finds the TV, stream starts | ✅ 1 Dec 2026 05:28: 1080p30 to the LG C2, about 130 % CPU (software H.264). Needs a stable wlan0 MAC before wpa_supplicant starts; first try fails on the firewall prompt timeout, the second works |
| TV-side check over SSH | 🔧 resolution confirmed by the TV (1920x1080); lock time and frame rate not measured |
| Hardware H.264 encoder | 🔧 works alone (stock `odm` firmware `vpu30_2v.mbn`, 260 fps at 1080p, frames verified); patched gnome-network-displays being built |
| TV remote pointer on the tablet (UIBC) | ⏳ after the hardware encoder; the app has no UIBC support |
| MCC45TR PR #66 (Wi-Fi Direct) | ✅ merged 1 Dec 2026; rewritten as one Uke-only patch in 7.3.6-53 |
| Our 7.3.6-53 build (COPR 11414701), dummy display | ✅ 2 Dec 2026: 1080p30 H.264 + AAC, hardware encoder, rotation both ways, correct shape, 21–32 % CPU with a still screen; three Wi-Fi Direct groups started without a firmware crash |
| Our 7.3.6-53 build, real cast to the TV | ⏳ only discovery tested |
| Upstream: send both ath11k patches to linux-wireless/ath11k after testing | ⏳ |

## 3. Other open items

| Item | Status | Notes |
|---|---|---|
| UFS MCQ queue depth (bQueueDepth) | ✅ | MCC45TR PR #59 merged; LKML patch sent |
| CTM / Night Light without modeset (DSPP) | 🔧 | MCC45TR PR #61; DSI-only version tested with the TV (all 4 mixers in use) |
| External display via USB-C hub | ✅ | all 38 EDID modes work; 4K30 max on a 2-lane hub; 30-bit modes lock slowly on this hub/TV |
| Offline charging goes to emergency mode | 🔧 | issue #60 (`systemctl switch-root --unit` rejected) |
| KWin "Atomic commit failed: EBUSY" display freeze | ⏳ | seen once; needs drm.debug capture |
| Low-battery 45 W charging test on stock HyperOS | ⏳ | deferred; at 100 % the adapter offered PPS 33 W |
| Horizontal blank lines in a Firefox video at play/pause | ❓ | 30 Nov 2026; 0 display underruns in a 5-minute trace that included it; cause unknown |
| Battery icon and percentage always visible | ✅ | `desktop/battery-always.sh`; the lock-screen part is for KDE upstream |
| Windows outside the screen after a rotation | ✅ | KWin script `desktop/keep-windows-inside` |
| Choppy screen rotation | ✅ | leftover screen-share previews from a Miracast attempt; see `desktop/ROTATION.md` |
| Touch stops until the next wake | ⏸ parked (2 Dec 2026) | captured once (30 Nov 2026 18:07): whole panel about 74 counts above the baseline, every frame discarded; trigger unknown, see MCC45TR/senemos-uke-kernel-mainline#63. Not fixed in our 7.3.6-53 build |
| Touch dead, every frame rejected (-74) | ✅ fixed 3 Dec 2026 | cause: the QUP serial engine clocks use firmware DFS, but `gcc-cliffs` registered them with static tables, so GENI picked the wrong DFS level and the touch SPI ran at 48 MHz instead of 19.2 MHz (also every QUP I2C bus about 2.5× too fast, IR carrier ~79 kHz instead of 38 kHz). Fix: register them as DFS clocks (MCC45TR/senemos-uke-kernel-mainline#75, asked to be on by default). Our build COPR 11427887: frame read 2.59 ms (stock 2.47 ms), Plasma Camera 40 s at 144 Hz 0 rejected of ~5770, GNOME Camera 4 of ~2900; pogo keyboard controller WN8030 now probes |
| Camera DMA after stop | ❓ | SMMU write faults of SID 0x800 when the camera app closes or switches; source not confirmed |
| Tablet unreachable from the LAN while its own internet works | ✅ COPR 11411716 (layer 13): broadcasts received (31 in 15 s, before 0), multicast ping answered; not tested over a group-key change yet |
| Slot-accept service `uke-userdata-accept` fails | ⏸ parked | 7.3.6-32 and 7.3.6-53: `uke-cdsp-pogo-firmware` refuses ("Current-kernel additions require an exact qualified source"; `check-auto` by hand: "Stock CDSP MDT identity is not admitted"), then "Read-only helper failed". The fallback service finds no trial, so no slot change or reboot. Effect: kernel updates are installed but not written to a boot slot. uke-control 2.17.3; newer versions not tried; to report to MCC45TR |
| Battery missing after a boot | ⏸ parked (2 Dec 2026) | our 7.3.6-53 build, 1 of 5 boots (the first RAM boot): no `qcom-battmgr-bat`, `uke-charge-protection` failed, `PMIC_RTR_ADSP_APPS ... rpmsg_dev_probe: failed: -517` in the log. Back after the next boot. Cause unknown; one boot of -32 was fine |
| Cameras | 🔧 | 2 Dec 2026, our 7.3.6-53 build COPR 11418564: both capture at boot without test modules. RAW 3280x2460 (front) and 4208x3120 (rear) at 30 fps, colour bars correct, libcamera and PipeWire list both. Fixed: PLL0 was not running when camcc sent the CRM CAMNOC vote (5 s timeout at boot), and the rear rail check compared a short node name with a full path. libcamera 0.8.0-3.uke1 adds the OV13B10 helper (COPR 11418591) |
| Cameras: system sleep | ✅ 2 Dec 2026 | test kernel COPR 11418896 (image only): camcc reaches sync_state, 3 of 3 sleeps worked with both cameras fine after each. Sleep is still refused for about 1 s after camera use |
| Cameras: missing | 🔧 | see section 6 |
| Casting app crash after the client was killed | ⏸ parked, low priority | gnome-network-displays uke10, 2 Dec 2026: SIGSEGV in `gtk_list_box_size_allocate` some time after a local test client (dummy sink) was killed; no crash after a normal close in 1 try. Only the app closes. Not the same as the earlier abort on a failed stream |
| Casting app abort when a stream fails | ⏳ | earlier SIGABRT (1 Dec 2026) |
| All CPU cores at EL2 (MCC45TR wish) | ❌ | see section 5 |

## 4. Is the kernel stable? (estimate)

**Rough estimate only.** It counts what was seen working in this testing; you can still hit bugs that
did not show up here. Scoring: works = 1, partly = 0.5, broken = 0; untested items are left out.

| Feature | Stock HyperOS | Linux (MCC45TR kernel + our layers) | Score |
|---|---|---|---|
| Boot, UFS storage | works | works (MCQ fix) | 1 |
| Panel 3200×2136 @ 144 Hz, 10-bit P3 | works | works | 1 |
| Colour management (Night Light, calibration) | works | works with the DSPP patch | 1 |
| External display (USB-C DP alt mode, MST) | works | works (4K30 on 2-lane hub, 4K60 on 4 lanes per MCC45TR) | 1 |
| GPU acceleration (Plasma) | works | works | 1 |
| Wi-Fi | works | works | 1 |
| Battery reporting | works | works | 1 |
| Ambient light / sensors | works | works (MCC45TR's sensor fusion) | 1 |
| Power button | works | works with the logind drop-in | 1 |
| Touch | works, ~339 ms wake | works, wake 862 ms (improving) | 0.5 |
| Speakers | Dolby DAP + MiSound tuning | works at the safe gain 223, no tuning, ~9 dB quieter (see section 7) | 0.5 |
| Online charging | PD PPS, Xiaomi auth | charges; 45 W not verified | 0.5 |
| Display stability | stable | one KWin EBUSY freeze seen | 0.5 |
| Offline charging | works | emergency mode (#60) | 0 |
| Wi-Fi Direct / Miracast | works | in progress | 0 |
| Cameras | front + rear | both capture, no autofocus or photo flash | 0.5 |
| Virtualisation (KVM at EL2) | not available (Gunyah) | not available | 0 |
| Bluetooth | works | ❓ not tested | — |
| Stylus | works | ❓ | — |
| Keyboard cover | works | ❓ | — |
| Double-tap to wake | works | ❓ (driver has gesture mode) | — |
| Suspend / screen-off power | 0.14 W median | ❓ not measured | — |

**Score: 11 of 17 tested features ≈ 65 %.** Usable as a daily tablet for display, Wi-Fi, browsing and
external monitors. Not yet for: offline charging, cameras, wireless display, or anyone relying on the
untested items above.

## 5. EL2 on all CPU cores (MCC45TR)

On stock HyperOS every core starts at **EL1**: `CPU: All CPU(s) started at EL1`,
`Running under Gunyah hypervisor`, `KVM is not available`. Qualcomm's **Gunyah** hypervisor owns EL2
and is loaded by the signed boot chain, so Linux cannot start at EL2 by changing anything we control
(kernel, DTB, boot image).

Getting EL2 would need Gunyah replaced or bypassed in signed firmware, i.e. a **secure-boot / TrustZone
exploit** or a vendor-provided mechanism. The closest known approach is `slbounce`, which uses
Qualcomm's Secure Launch path on some Snapdragon Windows laptops; whether anything similar exists for
SM7675 is unknown. Not pursued: high risk to the device and outside normal driver work.

## 6. Cameras: what is left (checked 3 Dec 2026, COPR 11427887 = MCC45TR 7.3.7-14 + our layers)

Both cameras stream at 30 fps through libcamera (`cam -c1/-c2`, 30 of 30 frames).
MCC45TR has since added the rear lens driver, rear torch, calibration readout and a
hardware ISP path (IFE860, 7.3.7-15 to -17), so the earlier list has changed.

| Item | Status | Notes |
|---|---|---|
| 1. Rear auto exposure: libcamera helper for the OV13B10 gain | ⏳ | still needed: Fedora libcamera 0.8.0-3 says "Failed to create camera sensor helper for ov13b10" and shows the gain as raw register values (128–1984). Our libcamera 0.8.0-3.uke1 (COPR 11418591) has the helper but is not installed after the reinstall; the helper should go upstream to libcamera |
| 2. Basic colour tuning (black level, colour) | ⏳ | no `ov13b10.yaml` / `ov08d10.yaml`; softISP uses `uncalibrated.yaml`. MCC45TR's ISP path starts at unity white balance (7.3.7-17), not a tuning |
| 3. Photo test in the camera app | ⏳ | needs good light and a person |
| 4. Sleep/resume with both cameras | ✅ 2 Dec 2026 (3 of 3) | on the 7.3.6-53 test build; repeat on 7.3.7 |
| 5. Rear sensor size info | ✅ kernel side (MCC45TR: crop offsets kept) | libcamera no longer logs errors, only warnings: no static properties for `ov13b10` (sensor delays, unit cell size). That is a libcamera database entry, no kernel build needed |
| 6. Manual focus for the rear lens | 🔧 | kernel side done by MCC45TR: `uke-cn3927v` with `focus_absolute` 267–549 and a focus calibration cell. libcamera does not offer a lens position control yet (no lens linked to the sensor) |
| Autofocus | ⏳ | after manual focus works in libcamera; softISP has no autofocus algorithm |
| Photo flash | 🔧 | MCC45TR exposes the rear flash as a guarded torch LED `uke:white:torch` (2 brightness steps). Flash during a photo is not linked to any camera app |
| Stock-quality pictures | ❌ | Qualcomm's tuning only works with its closed camera stack |

## 7. Speaker gain and AudioReach protection

Recorded 3 Dec 2026. Stock HyperOS uses FS19xx gain **243**; Linux starts at **223** (about 9 dB quieter).

- On Android, 243 is never used alone. The audio DSP always runs the speaker protection (coil current and
  voltage feedback, coil temperature and excursion estimate, limiter). Xiaomi tuned 243 assuming the limiter
  is always on.
- Without protection nothing turns the signal down: 243 is about 8.5× the power of 223 at full scale.
  Ordinary speech and music at normal volume are probably fine; long loud, compressed or bass-heavy playback
  can overheat the coil or bottom out the cone. That damage is permanent, and the speaker ratings are unknown.
- On Linux the protection readback (coil temperature Q12, BSG monitor) still reads 0 or a placeholder, so it
  cannot yet show what the speakers go through.
- Our first PR (MCC45TR/senemos-uke-kernel-mainline#73) raised the gain without that guarantee. MCC45TR merged
  it as 3da548a with their commit 8a59b49: start at 223; above 223 only with
  `CONFIG_SND_SOC_FS19XX_UKE_QUALIFIED_GAIN` (off by default) **and** the AudioReach protection graph
  configured (muted) or running (unmuted). Losing protection stops the output. We agree with this.
- Tablet, 3 Dec 2026: option off, both `Digital Volume` controls 223, no old 243 module or PipeWire upmix left.
- Next (safe route to stock loudness): a test build with the option on, then check that the protection
  readback changes with load and that the limiter reduces the signal. That is the evidence MCC45TR's README
  asks for before 243 can be the default.


## 8. Battery charge limit and time to full (10 Dec 2026)

- **Charge limit (e.g. stop at 80 %): blocked, waiting for MCC45TR.**
  - UPower and KDE don't offer a charge limit on the Pad 7, for two reasons:
    - UPower's hardware database (`60-upower-battery.hwdb`) only matches PCs with DMI, so the Pad 7 battery (`qcom-battmgr-bat`, model `O82_8850mah_45w`) isn't covered.
    - MCC45TR's kernel only accepts `charge_control_end_threshold` writes while `uke-control` holds a reviewed charger lease that lets standard clients in. Their Kconfig marks the threshold backend as not qualified against the charging firmware, and nothing gives UPower that permission today.
  - Don't add the hwdb entry until MCC45TR confirms charge limits are safe and lets UPower set them. Before that, KDE would show a switch that fails or does nothing. Afterwards it's a 2-line hwdb entry matching `battery:qcom-battmgr-bat:O82_8850mah_45w:*`.
  - Next: ask MCC45TR whether charge limits are planned.
- **UPower time to full with a charge limit: patch ready, not sent.**
  - The patch fixes the FIXME in `up_device_battery_report()`: with a limit on, it counts to the limit, and shows 0 above it. It also records the enabled state before refreshing.
  - It adds a new integration test, and all 103 tests pass on UPower `master`.
  - Saved in `upower-time-to-full/0001-up-device-battery-Count-time-to-full-to-the-charge-e.patch` in the MIPad7_Linux workspace, not in this repo.
  - Next: open a merge request on gitlab.freedesktop.org/upower/upower. It needs a freedesktop.org account; choose which email goes on it.
- **Charging screen (powered off):**
  - Fixed: the screen stuck on "WAITING FOR BATTERY" ([uke-linux-hardware-support#34](https://github.com/MCC45TR/uke-linux-hardware-support/pull/34)), tested on the tablet.
  - Done, tested on the tablet 10 Dec: show time to full using the same straight-line estimate as KDE, since the battery firmware reports none (`time_to_full_avg` = ENODATA on Linux, -1 on Android). Test package `uke-control 3.55.1-1.2` (COPR 11468231); local branch `feature/offline-charge-time-estimate` (commit `dcae300`, on top of #34). Next: PR to MCC45TR.

## 9. Browsers and Google Meet (11 Dec 2026)

- Browsers find the cameras only through PipeWire. Fedora's Firefox enables this by default
  (`media.webrtc.camera.allow-pipewire`). Helium (`chrome://flags/#enable-webrtc-pipewire-camera`)
  and Waterfox (same Firefox pref) do not; enabled by hand on the tablet for now.
- Idea: ship browser defaults for common browsers, or a v4l2loopback virtual webcam that works in
  every app (needs a signed v4l2loopback module from MCC45TR).
- Meet mirrors the self-view of every camera on desktop, including the rear one. Tested: Meet
  ignores `facingMode: "environment"`, so a Firefox patch would not help. The feed itself is
  correct; others see the rear camera the right way round.
- Idea (not started): small browser extension that removes Meet's self-view mirroring when the
  selected camera is "Rear Camera".

## 10. Camera video recording (11 Dec 2026)

- Fixed and tested on the tablet: recordings were empty and upside down.
  - Auto size was the full 4208×3120 sensor frame, too large for both encoders → uke-plasma-camera PR #2.
  - Recorded frames weren't rotated (Qt ignores frame rotation and orientation metadata) → PR #2.
  - Iris VA-API driver refused I420 surfaces, so `h264_vaapi` always failed → uke-linux-hardware-support PR #36.
- Open: fixed resolutions stretch 4:3 into 16:9 → uke-plasma-camera issue #3.
- Tablet runs test builds until merged: uke-plasma-camera 1.13.0-1.3, and a replaced `/usr/lib64/dri/v4l2_drv_video.so` (original in `/var/tmp/v4l2_drv_video.so.orig`; `sudo dnf reinstall uke-core-meta` restores it).

## 11. Tablet stuck in fastboot: boot never accepted (13 Dec 2026)

- **What happened:** the tablet stopped in fastboot. `fastboot getvar` showed `slot-unbootable:a: yes`, `slot-retry-count:a: 0`.
  `uke-userdata-accept` fails on every boot, so slot A is never marked successful. After 7 boots the bootloader gave up on it.
- **Recovery:** `fastboot set_active a`, then `fastboot reboot` (this resets the retries to 7).
  **Don't use slot B:** it holds the stock Android kernel (6.1.138-android14) and bootloops.
- **Blocker 1, CDSP firmware (fixed, draft PR):** this tablet's stock CDSP firmware isn't on MCC45TR's allowlist.
  Its program tables match the OS4 cohort, but the complete MDT files differ, and `devauth` isn't admitted either.
  - Fix: leave the optional CDSP/pogo firmware unprovisioned instead of failing: [uke-linux-hardware-support #37](https://github.com/MCC45TR/uke-linux-hardware-support/pull/37).
  - Tested on the tablet: the helper prints "not an admitted cohort" and exits 0.
- **Blocker 2, AVB-wrapped boot image (open):** acceptance then fails with "Current slot requires a unique matching running Image".
  - The bootloader passes no `androidboot.slot_suffix`, so the updater matches the running kernel against each slot's image.
  - `boot_image::inspect` refuses AVB footers ("Unexpected AVB/signature/trailing payload"), but the Pad 7 only boots images that have one.
  - Needs AVB support in MCC45TR's updater; asked in #37 whether to open an issue.
  - Until then the retries still run out after about 7 boots. Workaround: the fastboot recovery above.
    The lasting option is setting the success bit on `boot_a` with sgdisk; not done, waiting for a decision.
- **Test state on the tablet:**
  - `uke-control` 3.55.1-1.4 (COPR 11480095) is installed. It ships the patched helper as `/usr/libexec/uke-control/uke-cdsp-pogo-firmware.test`.
  - That helper replaces `/usr/libexec/uke-cdsp-pogo-firmware`.
  - The original is at `/var/tmp/uke-cdsp-pogo-firmware.orig`; `sudo dnf reinstall uke-firmware` restores it.
