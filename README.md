# PlayApart for Mac and AirPlay

**Film or slides on your TV, sound on any phone or speaker with AirPlay, and your Mac stays free.**

![A Mac sends the picture to a TV and the sound to a phone or a speaker, while the Mac stays free](docs/playapart.png)

[**Download for Mac**](https://github.com/hoahoang627/playapart/releases/latest) · [User guide](docs/guide.md) · free and open source

[![test](https://github.com/hoahoang627/playapart/actions/workflows/test.yml/badge.svg)](https://github.com/hoahoang627/playapart/actions/workflows/test.yml)

PlayApart (its first name was SoundSplit) is a small macOS menu bar app that keeps your Mac's **picture on one AirPlay device** and sends its **sound to another**: a film on the TV, its sound on any phone or speaker with AirPlay; or slides on the meeting room's TV and your notes on the Mac.

macOS can do this, but it doesn't make it easy: choosing another AirPlay device for sound in Control Center can disconnect the TV. PlayApart connects the two in the order that works, and afterwards moves only the sound. It can also put just one app on the TV in full screen while the Mac stays free, also with the lid closed, or send only the sound, without a TV.

## Questions people ask

**Can a Mac AirPlay video to the TV and audio to a different speaker?** Yes. macOS can keep both connections, but only when they are made in the right order. PlayApart does that with one click.

**Why does my TV disconnect when I change the sound output?** Control Center can treat a new AirPlay speaker as a replacement for the TV and end the mirroring. PlayApart connects the speaker first and the TV second, then moves only the sound.

**Can I use my Mac while a film plays on the TV?** Yes. Choose **Only one app** in PlayApart's menu and pick the app with the film. The film goes to the TV in full screen, and the Mac's screen is free.

**Can I show PowerPoint slides on the TV and keep my notes on the Mac?** Yes: [slides on the TV, notes on the Mac](docs/guide.md#slides-on-the-tv-notes-on-the-mac).

**Can my phone be the speaker?** Yes, if it can receive AirPlay. An Android phone does with a [receiver app](docs/guide.md#a-phone-or-tablet-as-the-speaker).

## What it works with

| | Any device that supports AirPlay, for example |
|---|---|
| **Picture** | an Apple TV, or a smart TV with AirPlay built in (many models from Samsung, LG, Sony, Roku and others) |
| **Sound** | a HomePod, an AirPlay speaker or hi-fi receiver, another AirPlay TV, or a phone, tablet or computer running an AirPlay receiver app |

To check yours: if the Mac shows the TV under Control Center › **Screen Mirroring** and the other device under Control Center › **Sound**, PlayApart can use them. A TV without AirPlay needs an AirPlay box or stick plugged into it.

So far it has been tried with one smart TV and one Android phone running an AirPlay receiver app. If yours works, or doesn't, please [open an issue](https://github.com/hoahoang627/playapart/issues) and say which devices and macOS version you have.

## Install

You need macOS 14 or later, on Apple silicon or Intel (Intel not tried yet). It was made and tried on macOS 27.3 only. Connecting devices depends on how Control Center is built, so on other versions that part may not work, and moving the sound between connected devices may not either.

### Download

1. Download `PlayApart.zip` from the [latest release](https://github.com/hoahoang627/playapart/releases/latest), open it, and move PlayApart to your Applications folder.
2. Open it. macOS asks once whether to open an app from the internet. The app is signed and checked by Apple (notarized).
3. If you have **SoundSplit**, this app under its first name: delete it. Your settings and the permission stay. If it opened together with your Mac, or restarted AirPlay without a password, switch that on again in PlayApart's Settings.

To check your download: `shasum -a 256 PlayApart.zip` must match `PlayApart.zip.sha256` in the release.

### Build it yourself

You need Xcode or its command line tools.

```sh
git clone https://github.com/hoahoang627/playapart.git
cd playapart
./install.sh
```

This runs the tests, builds the app, puts it in `~/Applications` and opens it. `./install.sh --remove` takes it off again; switch off **Open PlayApart when the Mac starts** in its Settings first.

Without an Apple developer certificate on your Mac the app is signed for this Mac only, and macOS forgets the permission to connect devices after every new install.

## Use

1. Turn on your AirPlay TV and speaker, and open PlayApart.
2. In **Settings**, choose the speaker under **Sound on** and the TV under **Picture on**, or **No TV, only sound**.
3. Click **Allow…** and follow the steps, so that PlayApart may connect the devices. On macOS 27.3 and later you add it by hand; the [guide](docs/guide.md#allow-it-to-connect-devices-once) shows each step.
4. Click the speaker icon in the menu bar. Choose what the TV shows and where the sound goes.

The **[user guide](docs/guide.md)** has every step with a picture, starting with the Mac, using a phone as the speaker, and what to do when there is no sound.

With headphones or the Mac's own speakers, a slider holds the sound back until voices match the picture on the TV.

It also keeps the connection: a dropped picture comes back, and a dead AirPlay connection is repaired. With your permission a small helper does that without a password.

PlayApart collects nothing and sends nothing out of your home.

## Test

```sh
./test.sh
```

The unit tests cover the rules (`Sources/PlayApartCore`) and need no AirPlay device. GitHub runs them and builds the app for every pull request and every change to `main`. The parts that talk to macOS (`Sources/PlayApart`) need real devices:

```sh
APP=~/Applications/PlayApart.app/Contents/MacOS/PlayApart
$APP --status       # where sound and picture are now
$APP --devices      # the AirPlay devices on the network
$APP --look         # opens Control Center's pages and says what it finds; presses no device
$APP --go tv same                      # the picture device shows the same as the Mac; also: nothing, one-app
$APP --go tv second-screen "Safari"    # makes it a second screen and moves that app's window there, in full screen
$APP --go sound "Headphones"           # the sound to an output, by its name in the menu
$APP --login on     # open with the Mac; off: don't
$APP --tv-power     # whether the TV says it is on
$APP --helper       # whether the admin helper is allowed; on: ask for it, off: remove it
$APP --restart-airplay   # through the helper, else with macOS's password question
```

Started from Terminal, these use Terminal's permission, not PlayApart's own. This one starts the app as a click does and says whether it is allowed itself:

```sh
./test-permission.sh
```

This one plays noise too quiet to hear, holds it back with PlayApart's own code and compares both, sample by sample:

```sh
./test-delay.sh "MacBook Air Speakers"
```

Tried with real devices: moving the sound both ways, reconnecting the TV, the TV as a second screen, a PowerPoint slide show with the notes on the Mac, and restarting a stuck AirPlay. Tried with [UxPlay](https://github.com/FDH2/UxPlay) as the TV: only sound, and one app. It is a handy stand-in: `uxplay -n TestTV -vs fakesink -as 0` accepts a picture without showing it. Not yet tried: the admin helper, and a dropped picture that comes back by itself.

## Contribute

Pull requests are welcome. Please add a unit test for every new rule, keep `PlayApartCore` free of macOS calls, and say which macOS version and devices you tried it with.

## Licence

[GPL-3.0](LICENSE). AirPlay, Mac and macOS are trademarks of Apple Inc. This project has no connection with Apple.
