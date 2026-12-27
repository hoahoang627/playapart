# SoundSplit user guide

SoundSplit keeps your Mac's picture on an AirPlay TV and plays its sound on another AirPlay device.

- [What you need](#what-you-need)
- [Install](#install)
- [Set it up, once](#set-it-up-once)
- [Allow it to connect devices, once](#allow-it-to-connect-devices-once)
- [Every day](#every-day)
- [Start with the Mac](#start-with-the-mac)
- [A phone or tablet as the speaker](#a-phone-or-tablet-as-the-speaker)
- [When something is wrong](#when-something-is-wrong)
- [Permissions and privacy](#permissions-and-privacy)
- [Remove it](#remove-it)

## What you need

- A Mac with macOS 14 or later. SoundSplit was made and tried on macOS 27.3 only.
- **For the picture:** a TV that supports AirPlay, or an AirPlay box such as an Apple TV.
- **For the sound:** another AirPlay device: a speaker, a hi-fi receiver, a second TV, or a phone, tablet or computer with an AirPlay receiver app.
- All of them on the same network.

## Install

1. Download `SoundSplit.zip` from the [latest release](https://github.com/hoahoang627/soundsplit/releases/latest) and open it.
2. Move **SoundSplit** to your Applications folder and open it.
3. macOS asks whether to open an app from the internet. Choose **Open**.

SoundSplit has no window of its own on the Dock. It lives in the menu bar at the top of the screen, as a small speaker icon.

## Set it up, once

The first time, the Settings window opens by itself. Later: click the icon, then **Settings…**.

<img src="settings.png" width="480" alt="The Settings window: Sound on, Picture on, Open SoundSplit when the Mac starts, and Restart AirPlay">

1. If macOS asks to let SoundSplit find devices on your network, choose **Allow**.
2. **Sound on:** choose your speaker.
3. **Picture on:** choose your TV.

Your choice is saved at once. You can change it at any time.

## Allow it to connect devices, once

macOS lets an app connect AirPlay devices only by pressing the buttons in Control Center, and only when you allow it. Without this, SoundSplit can move the sound between devices that are already connected, but it can't connect them.

In Settings, next to **Connect AirPlay devices**, click **Allow…**. What comes next depends on your macOS version (Apple menu › About This Mac).

**macOS 27.3 or later.** macOS doesn't ask by itself. SoundSplit opens the right page, **System & App Protection Override**, and you add SoundSplit there:

1. Click **+** and choose **SoundSplit**. If it isn't shown, press **Command-Shift-G**, paste with **Command-V** and press Return: **Allow…** has copied where SoundSplit is.
2. macOS asks how much SoundSplit may control. Choose **Override System Protections**.
3. macOS shows a list of warnings. Confirm each one, then click **Allow System & App Protection Override**. macOS may ask for your password or fingerprint.

The warnings are serious, and they are true for any app you add here: it could control your whole Mac and read what you type. SoundSplit uses it only to press the AirPlay buttons in Control Center, and its [source code](../Sources/SoundSplit) is open for you to check. If you don't want to allow this, connect the devices by hand in Control Center; SoundSplit can still move the sound between them.

macOS also offers **Choose Apps**, for single apps only. That would be enough for SoundSplit, but we haven't managed to add Control Center there yet.

**Before macOS 27.3.** macOS asks whether SoundSplit may control this computer. Open the page it offers and switch on **SoundSplit**.

When it worked, the line in SoundSplit's Settings shows a green **Allowed**.

## Every day

Click the icon and choose:

| Menu | What it does |
|---|---|
| **Sound on** *speaker*, **picture on** *TV* | The picture stays on the TV and the sound moves to the speaker. Devices that aren't connected yet are connected. |
| **Sound and picture on** *TV* | The sound goes back to the TV. |

The icon shows where the sound is: a filled speaker for your speaker, a TV for the TV, an empty speaker for anything else, and an hourglass while it connects.

**The picture goes dark for a moment when the speaker has to be connected first**, for example after the Mac restarted. The menu says so before you choose it. If SoundSplit isn't allowed to connect devices yet, its Settings window opens with the steps [above](#allow-it-to-connect-devices-once).

**Use SoundSplit to move the sound, not Control Center.** Choosing another AirPlay device for sound in Control Center can disconnect the TV.

## Start with the Mac

In Settings, switch on **Open SoundSplit when the Mac starts**. The icon is then there after every restart; click it once to connect the sound and the picture.

## A phone or tablet as the speaker

An Android phone or tablet can play the Mac's sound when it runs an AirPlay receiver app. SoundSplit was tried with [AirPlay Receiver for Android](https://github.com/jqssun/android-airplay-server), which is free and open source.

1. Install the receiver app and open it. It shows the name the phone has on your network.
2. Choose that name under **Sound on** in SoundSplit's Settings.

Don't change the receiver app's settings while it is playing: that can leave the Mac's AirPlay stuck. If it has a setting to work over USB only, leave it off.

## When something is wrong

| Problem | What to do |
|---|---|
| A device isn't in the lists | Check that it is on and on the same network. Check System Settings › Privacy & Security › **Local Network**: SoundSplit must be on. Then open Settings again. |
| The right name, but no sound | Check the volume on the speaker and on the Mac. Then use **Restart AirPlay…** in Settings, wait a few seconds, and choose your menu line again. |
| "The Mac's AirPlay is stuck" | **Restart AirPlay…** in Settings. macOS asks for an administrator's password, and the picture stops for a moment. If that doesn't help, restart the Mac. |
| The TV went dark and stays dark | Choose **Sound and picture on** *TV*, or choose the TV in Control Center › Screen Mirroring. |
| I choose a menu line and only the Settings window opens | SoundSplit isn't allowed to connect devices yet: [allow it](#allow-it-to-connect-devices-once), then choose the line again. |
| It can't connect the speaker | Connect both once by hand in Control Center: first the speaker under Sound, then the TV under Screen Mirroring. From then on SoundSplit can move the sound. |
| The icon isn't there | In full screen, move the pointer to the top of the screen. On a Mac with a camera notch, other icons may hide it: close some of them. |
| The sound is a little early or late | Sound and picture travel separately, and SoundSplit doesn't correct that. Some receiver apps have a delay setting. |

Still wrong? [Open an issue](https://github.com/hoahoang627/soundsplit/issues) and say which macOS version and devices you have.

## Permissions and privacy

| macOS asks for | Why |
|---|---|
| Local Network | To list the AirPlay devices you can choose from. |
| Control of Control Center | To press its AirPlay buttons: macOS has no other way for an app to connect an AirPlay device. macOS gives this for all apps at once; SoundSplit uses only Control Center. Moving the sound between connected devices doesn't need it. |
| An administrator's password | Only when you choose Restart AirPlay…. macOS asks for it itself; SoundSplit never sees it. |

SoundSplit collects nothing and sends nothing anywhere.

## Remove it

1. In Settings, switch off **Open SoundSplit when the Mac starts**.
2. Click the icon and choose **Quit SoundSplit**.
3. Move SoundSplit from your Applications folder to the Bin.
