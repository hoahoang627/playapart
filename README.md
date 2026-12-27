# SoundSplit

[![test](https://github.com/hoahoang627/soundsplit/actions/workflows/test.yml/badge.svg)](https://github.com/hoahoang627/soundsplit/actions/workflows/test.yml)

A small macOS menu bar app that keeps your Mac's **picture on one AirPlay device** and sends its **sound to another**: a film on the TV, its sound on a speaker, a stereo or a phone.

macOS can do this, but it doesn't make it easy: choosing another AirPlay device for sound in Control Center can disconnect the TV. SoundSplit connects the two in the order that works, and afterwards moves only the sound.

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

Without an Apple developer certificate on your Mac the app is signed for this Mac only, and macOS asks for the Accessibility permission again after every new install.

## Use

1. Turn on your AirPlay TV and your AirPlay speaker, on the same network as the Mac.
2. Open SoundSplit. The first time, its Settings window opens by itself; later, click the speaker icon in the menu bar and choose **Settings…**. macOS may ask to let SoundSplit find devices on your network: allow it.
3. Choose the speaker under **Sound on** and the TV under **Picture on**. Your choice is saved at once.
4. If you like, switch on **Open SoundSplit when the Mac starts**.
5. Click the icon and choose **Sound on …, picture on …**. **Sound and picture on …** brings the sound back to the TV.

If a device isn't in the lists: check that it is on and on the same network, and that SoundSplit is allowed under System Settings › Privacy & Security › Local Network.

**The first time, and whenever the sound device has dropped off the Mac's list, the picture goes dark for a moment** while both are connected. macOS then also asks for the Accessibility permission (System Settings › Privacy & Security › Accessibility). SoundSplit needs it to press Control Center's AirPlay buttons, because macOS has no other way for an app to connect an AirPlay device. It reads and presses only those. Moving the sound between devices that are already connected needs no permission.

SoundSplit collects nothing and sends nothing anywhere.

## If there is no sound

- **"The Mac's AirPlay is stuck"**: the Mac holds on to a dead connection, for example after the receiver restarted while it was playing. Choose **Settings…**, then **Restart AirPlay…**, wait a few seconds and choose your sound device again. macOS asks for an administrator's password, which SoundSplit never sees, and the picture drops for a moment. The same from Terminal: `sudo killall -9 AirPlayXPCHelper`.
- **A phone as the sound device**: don't change the receiver app's settings while it plays.
- **Nothing happens after choosing a device that wasn't connected**: connect both once by hand in Control Center, the sound device first and the TV second. From then on SoundSplit can move the sound. Please report it as an issue.
- Sound and picture travel separately, so the sound can be slightly early or late. SoundSplit doesn't correct that.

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
$APP --login on     # open with the Mac; off: don't
```

Started from Terminal, these use Terminal's Accessibility permission.

Tried with real devices for version 1.0.0: moving the sound both ways, and reconnecting the TV. Not yet tried from start to end: connecting a sound device that is missing from the Mac's list, the messages for a stuck connection, and restarting AirPlay from Settings (the same command from Terminal did help).

## Contribute

Pull requests are welcome. Please add a unit test for every new rule, keep `SoundSplitCore` free of macOS calls, and say which macOS version and devices you tried it with.

## Licence

[GPL-3.0](LICENSE). AirPlay, Mac and macOS are trademarks of Apple Inc. This project has no connection with Apple.
