# Screen rotation on Plasma (Xiaomi Pad 7)

Tested on 1 December 2026: Plasma 6.8.3, kernel 7.3.6-32 test build, one tablet.

## Windows outside the screen after a rotation

KWin left normal windows where they were. In portrait, 6 of 6 normal windows
were partly outside the 806x1208 screen; maximised windows were fine.

Fix: the KWin script `keep-windows-inside/`. After the screen geometry changes
it moves windows into the work area, shrinks the ones that are too large, and
puts them back when the screen is rotated back. Maximised, full-screen and
tiled windows are left alone.

```
mkdir -p ~/.local/share/kwin/scripts
cp -r desktop/keep-windows-inside ~/.local/share/kwin/scripts/
qdbus-qt6 org.kde.KWin /KWin reconfigure
```

It is on by default. To turn it off: System Settings > Window Management >
KWin Scripts, or:

```
kwriteconfig6 --file kwinrc --group Plugins --key keep-windows-insideEnabled false
qdbus-qt6 org.kde.KWin /KWin reconfigure
```

Result: 0 windows outside in 5 rotation positions (first version of the script;
the timing was changed afterwards). Size and position after rotating back were
confirmed by using the tablet.

## Rotation lag

Symptom: screen updates stalled for about 300 ms at a time after a rotation.

| Checked | Result |
|---|---|
| Panel restart (modeset) | none |
| Display underruns | 0 |
| GPU at 950 MHz, CPU governor `performance` | no clear difference |
| Blur, rotation animation and uke resolution effects off | no clear difference |
| Window script off | no clear difference |
| `perf` on KWin | screencast recording about 23 %, writing theme images as PNG about 27 %; other work overlapped |

Cause found: the "choose what to share" window of a Miracast attempt was still
open and minimised. It kept live previews of five windows and the screen, which
KWin recorded on its main thread.

Fix: close that window (quit GNOME Network Displays). No code was changed.

| Per rotation, screen off in both runs | Previews open | Closed |
|---|---|---|
| KWin CPU time | 591 ms | 12 ms |

Afterwards rotation was smooth by eye. Frame times were not measured again with
the screen on.

To check for leftover previews:

```
pw-cli ls Node | grep -c Stream/Output/Video
```

It was 7 with the window open and 1 after closing it.

Not fixed: KWin compresses theme graphics to its disk cache during rotations
(seen with the ChromeOS Plasma theme), and memory was tight (about 5 GB of swap
in use).
