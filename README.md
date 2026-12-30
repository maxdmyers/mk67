# MK67

A small macOS menu bar app for the Zuoya GMK67 / MK67 keyboard. It replaces the stock software and the key shortcuts that nobody can remember.

![The MK67 window in dark and light mode](docs/screenshot.png)

## What it does

- **Effects:** choose one of the 19 built-in effects. Hover over an effect to see it on the picture of the keyboard before you choose it. Set the color, brightness, speed and direction.
- **Paint:** drag across the keys to give each one its own color, or color a group of keys with one click.
- **Remap:** change what a key sends, on its own or with Fn held.
- **Shortcuts:** see the shortcuts that only work on the keyboard, such as Bluetooth pairing.

The keyboard stores its own settings, so they stay when you close the app.

## Before you start

- You need macOS 15 or later. The app runs on Apple silicon and Intel Macs, but it was only tested on Apple silicon.
- Connect the keyboard with its USB cable. The app can't change settings over Bluetooth or the USB dongle.

## Install

1. Download the zip file from the [latest release](https://github.com/maxdmyers/mk67/releases/latest) and open it.
2. Move MK67 to your Applications folder and open it. A keyboard icon appears in the menu bar.
3. Allow **Input Monitoring** when macOS asks. The app needs it to open the keyboard. It does not record what you type.

## Build it yourself

You need Xcode 16 or later.

```sh
git clone https://github.com/maxdmyers/mk67.git
cd mk67
./build.sh
open MK67.app
```

If you have an Apple developer certificate, the build script uses it. If not, the app is signed for local use only, and macOS can ask for access again after each build.

## Status

The app was tested on one keyboard: USB ID `05AC:024F`, manufacturer `hfd.cn`. Lighting and Paint work on it, but not every effect was compared with the real keyboard. **Remap is not tested on a real keyboard yet**, and the media keys are the least certain part. If you try it, please open an issue and say what happened.

Other GMK67 versions can have a different controller. The app only connects to a keyboard that reports the manufacturer above.

Macros are not included, because the keyboard has very little space for them.

## Development

```sh
swift test
swift run MK67 --snapshot <folder>                  # save a picture of each tab
swift run MK67 --selftest <log file> --read-only    # read the current effect
```

Without `--read-only`, the self-test shows green on the keyboard for two seconds and then puts your effect back.

## Credits

These projects worked out how the keyboard communicates. This app would not exist without them:

- [aloran-dev/gmk67-rgb](https://github.com/aloran-dev/gmk67-rgb), which also showed that the LED colors need correction
- [bitten-security/zuoya-gmk67](https://github.com/bitten-security/zuoya-gmk67)
- [dogethememe3/gmk67ctl](https://github.com/dogethememe3/gmk67ctl)
- [thoikochoidau/gmk67-macos-controller](https://github.com/thoikochoidau/gmk67-macos-controller)

This project is not connected with Zuoya.

## License

[GPL-3.0](LICENSE)
