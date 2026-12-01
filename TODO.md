# Xiaomi Pad 7 (uke) Linux — TODO and progress

Kept up to date as work goes on. Kernel: MCC45TR's `senemos-uke-linux-kernel-mainline`
7.3.6 plus our test layers (COPR `galaxyrac00n/uke-mcq-test`). Last update: 2 Dec 2026.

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
| Touch dead, every frame rejected (-74) | 🔧 cause narrowed 2 Dec 2026 | bits are lost when reading frames over SPI (27xx read as 07xx) while the front camera streams in the camera app; camera alone or screen updates alone give no errors, both together do (85 of 433 without the app). Not heat or CPU load. Frames at 19.2 MHz (stock clock, same pins and drive strength): 0 good, 290 bad; 16 MHz: 0/292; 12, 9.6, 8 and 4.8 MHz: 289/0 each; 12 MHz for 15 s in the app: 2160/0. Reads at 12 MHz are in the next test kernel; why stock works at 19.2 MHz is not known. Interleaved while failing, 5 rounds: 19.2 MHz 0–1 good of ~218 per sample, 12 MHz 217/0, with or without the stock qup-core vote of 51000 (no effect; one earlier run that suggested otherwise was chance). The failure changes between app starts: some starts at 19.2 MHz have no errors |
| Camera DMA after stop | ❓ | SMMU write faults of SID 0x800 when the camera app closes or switches; source not confirmed |
| Tablet unreachable from the LAN while its own internet works | ✅ COPR 11411716 (layer 13): broadcasts received (31 in 15 s, before 0), multicast ping answered; not tested over a group-key change yet |
| Slot-accept service `uke-userdata-accept` fails | ⏸ parked | 7.3.6-32 and 7.3.6-53: `uke-cdsp-pogo-firmware` refuses ("Current-kernel additions require an exact qualified source"; `check-auto` by hand: "Stock CDSP MDT identity is not admitted"), then "Read-only helper failed". The fallback service finds no trial, so no slot change or reboot. Effect: kernel updates are installed but not written to a boot slot. uke-control 2.17.3; newer versions not tried; to report to MCC45TR |
| Battery missing after a boot | ⏸ parked (2 Dec 2026) | our 7.3.6-53 build, 1 of 5 boots (the first RAM boot): no `qcom-battmgr-bat`, `uke-charge-protection` failed, `PMIC_RTR_ADSP_APPS ... rpmsg_dev_probe: failed: -517` in the log. Back after the next boot. Cause unknown; one boot of -32 was fine |
| Cameras | 🔧 | 2 Dec 2026, our 7.3.6-53 build COPR 11418564: both capture at boot without test modules. RAW 3280x2460 (front) and 4208x3120 (rear) at 30 fps, colour bars correct, libcamera and PipeWire list both. Fixed: PLL0 was not running when camcc sent the CRM CAMNOC vote (5 s timeout at boot), and the rear rail check compared a short node name with a full path. libcamera 0.8.0-3.uke1 adds the OV13B10 helper (COPR 11418591) |
| Cameras: system sleep | 🔧 | camcc never reached sync_state, so sleep failed with -16; with sync_state forced by a test module 4 of 4 sleeps worked. Patch written, not built into a kernel yet. Sleep is still refused for about 1 s after camera use |
| Cameras: missing | ⏳ | rear autofocus (CN3927V), photo flash, colour check in good light, pink clipped highlights, orientation, crop selection of the rear driver |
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
| Speakers | Dolby DAP + MiSound tuning | works, no tuning, quieter | 0.5 |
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
