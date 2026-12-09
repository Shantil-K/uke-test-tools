# Build and flash a Fedora image for the Xiaomi Pad 7

This builds MCC45TR's Fedora Rawhide KDE image on GitHub's ARM64 runners, then flashes it.
The image only contains MCC45TR's signed packages, so it is a clean, stock install.

> **Flashing wipes the tablet.** Everything on Linux (and Android, if it is still there) is erased.
> The bootloader must be unlocked. Charge the tablet first: it cannot charge while switched off.

## 1. One-time setup

1. Fork [MCC45TR/uke-fedora-builder](https://github.com/MCC45TR/uke-fedora-builder) on GitHub.
   It must stay **public**: the ARM64 runners are free only for public repositories.
2. In the fork, open the **Actions** tab and enable workflows.
3. Add a branch that accepts the kernel you want. For 7.3.8 kernels, use
   `build/rawhide-738` from [Shantil-K/uke-fedora-builder](https://github.com/Shantil-K/uke-fedora-builder/tree/build/rawhide-738)
   (MCC45TR's `fix/rawhide-737-fastboot` plus one commit that admits 7.3.8).
4. On the PC, install the GitHub CLI and run `gh auth login`.

## 2. Start the build

```
image/start-image-build.sh                # kernel 7.3.8-8.fc46
image/start-image-build.sh 7.3.8-9.fc46   # another kernel (also set UKE_SOURCE, see the script)
```

Or by hand: fork → **Actions** → **Image source contracts** → **Run workflow**, branch
`build/rawhide-738`, and fill in:

| Field | Value |
|---|---|
| Exact signed normal COPR kernel RPM EVR | `7.3.8-8.fc46` |
| Exact uname -r | `7.3.8-8-unstable` |
| Source commit | `717f7d6c8fd26d3c066f936101b8c2011391cbf2` |
| Signed COPR package channel | `unstable` |
| Desktop / shell | `kde-plasma` / `zsh` (or your choice) |
| Add boot AVB footers | **ticked** (the Pad 7's bootloader refuses boot images without one) |

It takes about 1–2 hours. When it is green, download the `fedora-rawhide-uke-*.zip` artifact
from the run page, or:

```
gh run download RUN_ID -R YOUR_NAME/uke-fedora-builder -p 'fedora-rawhide-uke-*.zip' -D image
```

`gh` unpacks the artifact into the `image` folder. Check the files, then pack them
back into a zip for `fastboot update` (`-0` stores them uncompressed, which is quick):

```
cd image && sha256sum -c SHA256SUMS
zip -0 ../fedora-rawhide-uke.zip *
```

The run page's download button gives the zip directly; use that instead of the
two steps above if you prefer.

Artifacts are deleted after 14 days.

## 3. Flash

Use fastboot 37.0.1 or newer from Google's
[Platform-Tools](https://developer.android.com/tools/releases/platform-tools)
(older distribution packages fail).

1. Put the tablet in fastboot mode: power off, then hold **Volume down + Power**
   (or `sudo reboot bootloader` from Linux, `adb reboot bootloader` from Android).
2. Connect USB and check that it is seen: `fastboot devices`
3. From the folder with the zip:
   ```
   fastboot update ./fedora-rawhide-uke.zip
   ```
   It takes about 7 minutes and reboots by itself. These messages are harmless:
   `Fetching super ... FAILED (remote: 'unknown command')`, missing `.sig` files,
   "skip copying ... avb footer due to sparse image".

If the tablet stays in fastboot after flashing, the boot image has no AVB footer:
rebuild with the AVB box ticked.

## 4. First boot

1. Finish the KDE setup on the tablet and create your user.
2. Update right away (required):
   ```
   sudo dnf update --refresh
   ```
3. Optional, for work over Wi-Fi: `sudo systemctl enable --now sshd`
