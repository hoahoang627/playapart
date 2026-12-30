# SoundSplit

[![test](https://github.com/hoahoang627/soundsplit/actions/workflows/test.yml/badge.svg)](https://github.com/hoahoang627/soundsplit/actions/workflows/test.yml)

A small macOS menu bar app that keeps your Mac's **picture on one AirPlay device** and sends its **sound to another**: a film on the TV, its sound on a speaker, a stereo or a phone.

macOS can do this, but it doesn't make it easy: choosing another AirPlay device for sound in Control Center can disconnect the TV. SoundSplit connects the two in the order that works, and afterwards moves only the sound. It can also use the TV as a second screen for a film while the Mac stays free, show just one app there, or send only the sound, without a TV.

## What it works with

| | Any device that supports AirPlay, for example |
|---|---|
| **Picture** | an Apple TV, or a smart TV with AirPlay built in (many models from Samsung, LG, Sony, Roku and others) |
| **Sound** | a HomePod, an AirPlay speaker or hi-fi receiver, another AirPlay TV, or a phone, tablet or computer running an AirPlay receiver app |

To check yours: if the Mac shows the TV under Control Center › **Screen Mirroring** and the other device under Control Center › **Sound**, SoundSplit can use them. A TV without AirPlay needs an AirPlay box or stick plugged into it.

So far it has been tried with one smart TV and one Android phone running an AirPlay receiver app. If yours works, or doesn't, please [open an issue](https://github.com/hoahoang627/soundsplit/issues) and say which devices and macOS version you have.

## Install

You need macOS 14 or later, on Apple silicon or Intel (Intel not tried yet). It was made and tried on macOS 27.3 only. Connecting devices depends on how Control Center is built, so on other versions that part may not work, and moving the sound between connected devices may not either.

### Download

1. Download `SoundSplit.zip` from the [latest release](https://github.com/hoahoang627/soundsplit/releases/latest), open it, and move SoundSplit to your Applications folder.
2. Open it. macOS asks once whether to open an app from the internet. The app is signed and checked by Apple (notarized).

To check your download: `shasum -a 256 SoundSplit.zip` must match `SoundSplit.zip.sha256` in the release.

### Build it yourself

You need Xcode or its command line tools.

```sh
git clone https://github.com/hoahoang627/soundsplit.git
cd soundsplit
./install.sh
```

This runs the tests, builds the app, puts it in `~/Applications` and opens it. `./install.sh --remove` takes it off again; switch off **Open SoundSplit when the Mac starts** in its Settings first.

Without an Apple developer certificate on your Mac the app is signed for this Mac only, and macOS forgets the permission to connect devices after every new install.

## Use

1. Turn on your AirPlay TV and speaker, and open SoundSplit.
2. In **Settings**, choose the speaker under **Sound on** and the TV under **Picture on**, or **No TV, only sound**.
3. Click **Allow…** and follow the steps, so that SoundSplit may connect the devices. On macOS 27.3 and later you add it by hand; the [guide](docs/guide.md#allow-it-to-connect-devices-once) shows each step.
4. Click the speaker icon in the menu bar and choose **Sound on …, picture on …**, or a device under **Only sound**.

The **[user guide](docs/guide.md)** has every step with a picture, starting with the Mac, using a phone as the speaker, and what to do when there is no sound.

It also keeps the connection: a dropped picture comes back, and a dead AirPlay connection is repaired. With your permission a small helper does that without a password.

SoundSplit collects nothing and sends nothing out of your home.

## Test

```sh
./test.sh
```

The unit tests cover the rules (`Sources/SoundSplitCore`) and need no AirPlay device. GitHub runs them and builds the app for every pull request and every change to `main`. The parts that talk to macOS (`Sources/SoundSplit`) need real devices:

```sh
APP=~/Applications/SoundSplit.app/Contents/MacOS/SoundSplit
$APP --status       # where sound and picture are now
$APP --devices      # the AirPlay devices on the network
$APP --look         # opens Control Center's pages and says what it finds; presses no device
$APP --go speaker   # sound on the sound device, picture on the picture device
$APP --go screen    # both on the picture device
$APP --go second-screen "Safari"    # makes the picture device a second screen and moves that app's window there
$APP --go one-app                   # connects the picture device and opens macOS's choice of one app or window for it
$APP --go sound-only                # sound on the sound device, no picture on the picture device
$APP --go sound-only "Headphones"   # the same on another output of the Mac, by its name in the menu
$APP --login on     # open with the Mac; off: don't
$APP --tv-power     # whether the TV says it is on
$APP --helper       # whether the admin helper is allowed; on: ask for it, off: remove it
$APP --restart-airplay   # through the helper, else with macOS's password question
```

Started from Terminal, these use Terminal's permission, not SoundSplit's own. This one starts the app as a click does and says whether it is allowed itself:

```sh
./test-permission.sh
```

Tried with real devices: moving the sound both ways, reconnecting the TV, the TV as a second screen, and restarting a stuck AirPlay. Tried with [UxPlay](https://github.com/FDH2/UxPlay) as the TV: only sound, and one app. It is a handy stand-in: `uxplay -n TestTV -vs fakesink -as 0` accepts a picture without showing it. Not yet tried: the admin helper, and a dropped picture that comes back by itself.

## Contribute

Pull requests are welcome. Please add a unit test for every new rule, keep `SoundSplitCore` free of macOS calls, and say which macOS version and devices you tried it with.

## Licence

[GPL-3.0](LICENSE). AirPlay, Mac and macOS are trademarks of Apple Inc. This project has no connection with Apple.
