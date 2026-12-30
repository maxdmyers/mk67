<div align="center">

<img src="docs/icon.png" width="128" alt="">

# MK67

**Control your Zuoya GMK67 / MK67 keyboard from the Mac menu bar.**<br>
Lighting, key colors, remapping and every shortcut you keep forgetting, in one small window.

<a href="https://github.com/maxdmyers/mk67/releases/latest"><img src="docs/download.svg" width="264" alt="Download for macOS"></a>

Free and open source. Requires macOS 15 or later.

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/effects-dark.png">
  <img src="docs/effects-light.png" width="560" alt="The Effects tab, with a picture of the keyboard above 19 lighting effects, a row of colors, and sliders for brightness and speed">
</picture>

</div>

## Features

- **See an effect before you choose it.** Point at any of the 19 lighting effects and it plays on the picture of the keyboard.
- **Paint your keys.** Drag across the keys to color them, or color a group such as WASD or the arrows with one click.
- **Remap keys.** Change what a key sends, on its own or with Fn held. One switch puts Option and Command where a Mac user expects them.
- **Look up shortcuts.** Bluetooth pairing, the hidden Home and End keys, and factory reset are all listed. Point at one to see its keys on the board.
- **Close it and forget it.** The keyboard stores its own settings, so they stay when the app is closed.

<table>
  <tr>
    <th width="33%">Paint</th>
    <th width="33%">Remap</th>
    <th width="33%">Shortcuts</th>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/paint-dark.png"><img src="docs/paint-light.png" alt="The Paint tab, with colored keys and buttons for groups of keys"></picture></td>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/remap-dark.png"><img src="docs/remap-light.png" alt="The Remap tab, with Caps Lock changed to Control"></picture></td>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/shortcuts-dark.png"><img src="docs/shortcuts-light.png" alt="The Shortcuts tab, with the keys for Bluetooth marked on the keyboard"></picture></td>
  </tr>
</table>

## Install

1. [Download the latest release](https://github.com/maxdmyers/mk67/releases/latest) and open the zip file.
2. Move **MK67** to your Applications folder and open it. A keyboard icon appears in the menu bar.
3. Connect the keyboard with its USB cable.
4. Click the icon, then **Allow access**, and turn on MK67 under **Input Monitoring**.

The app is signed, and Apple has checked it for malware, so it opens like any other app.

## Compatibility

| Requirement | Supported |
|---|---|
| **macOS** | 15 or later |
| **Mac** | Apple silicon. Intel is included but not tested. |
| **Connection** | USB cable. Settings can't be changed over Bluetooth or the USB dongle. |
| **Keyboard** | GMK67 / MK67 with USB ID `05AC:024F` and manufacturer `hfd.cn` |

> [!NOTE]
> The app was tested on one keyboard. Lighting and Paint work on it. **Remap is not tested on a real keyboard yet**, and the media keys are the least certain part. If you try it, please [open an issue](https://github.com/maxdmyers/mk67/issues) and say what happened.

## Questions

**Why does it need Input Monitoring?**<br>
macOS asks for this permission before any app can open a keyboard, even to change its lights. MK67 does not read or record what you type, and it does not connect to the internet.

**Why can't the app find my keyboard?**<br>
Check that it is connected by cable, and that the cable carries data as well as power. Some GMK67 versions have a different controller. To protect them, the app only connects to the one in the table above.

**Can it record macros?**<br>
No. The keyboard has very little space for them.

## Build from source

You need Xcode 16 or later.

```sh
git clone https://github.com/maxdmyers/mk67.git
cd mk67
./build.sh
open MK67.app
```

The build script uses your Apple developer certificate if you have one. If not, macOS can ask for access again after each build.

<details>
<summary>Commands for development</summary>

```sh
swift test
swift run MK67 --selftest <log file> --read-only    # read the current effect from the keyboard
scripts/screenshots.sh                              # redraw the pictures in docs/
scripts/release.sh --trial                          # make a release without sending it to Apple
```

Without `--read-only`, the self-test shows green on the keyboard for two seconds and then puts your effect back.

</details>

## Contributing

Bug reports and pull requests are welcome. If your keyboard behaves differently, include its USB ID and manufacturer, which you can find in **System Information → USB**.

## Credits

These projects worked out how the keyboard communicates. MK67 would not exist without them:

- [aloran-dev/gmk67-rgb](https://github.com/aloran-dev/gmk67-rgb), which also showed that the LED colors need correction
- [bitten-security/zuoya-gmk67](https://github.com/bitten-security/zuoya-gmk67)
- [dogethememe3/gmk67ctl](https://github.com/dogethememe3/gmk67ctl)
- [thoikochoidau/gmk67-macos-controller](https://github.com/thoikochoidau/gmk67-macos-controller)

MK67 is an independent project and is not connected with Zuoya.

## License

[GPL-3.0](LICENSE)
