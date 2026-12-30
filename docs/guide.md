# SoundSplit for AirPlay: user guide

SoundSplit keeps your Mac's picture on an AirPlay TV and plays its sound on another AirPlay device. It can also send only the sound, without a TV.

- [What you need](#what-you-need)
- [Install](#install)
- [Set it up, once](#set-it-up-once)
- [Allow it to connect devices, once](#allow-it-to-connect-devices-once)
- [Every day](#every-day)
- [The TV as a second screen](#the-tv-as-a-second-screen)
- [One app on the TV](#one-app-on-the-tv)
- [Only sound, without a TV](#only-sound-without-a-tv)
- [It keeps them connected](#it-keeps-them-connected)
- [Start with the Mac](#start-with-the-mac)
- [A phone or tablet as the speaker](#a-phone-or-tablet-as-the-speaker)
- [When something is wrong](#when-something-is-wrong)
- [Permissions and privacy](#permissions-and-privacy)
- [Remove it](#remove-it)

## What you need

- A Mac with macOS 14 or later. SoundSplit was made and tried on macOS 27.3 only.
- **For the picture:** a TV that supports AirPlay, or an AirPlay box such as an Apple TV. Not needed for [only sound](#only-sound-without-a-tv).
- **For the sound:** another AirPlay device: a speaker, a hi-fi receiver, a second TV, or a phone, tablet or computer with an AirPlay receiver app.
- All of them on the same network.

## Install

1. Download `SoundSplit.zip` from the [latest release](https://github.com/hoahoang627/soundsplit/releases/latest) and open it.
2. Move **SoundSplit** to your Applications folder and open it.
3. macOS asks whether to open an app from the internet. Choose **Open**.

SoundSplit has no window of its own on the Dock. It lives in the menu bar at the top of the screen, as a small speaker icon.

## Set it up, once

The first time, the Settings window opens by itself. Later: click the icon, then **Settings…**.

<img src="settings.png" width="480" alt="The Settings window: Sound on, Picture on, Connect AirPlay devices, Keep them connected, Open SoundSplit when the Mac starts, Restart AirPlay, and Restart AirPlay without a password">

1. If macOS asks to let SoundSplit find devices on your network, choose **Allow**.
2. **Sound on:** choose your speaker.
3. **Picture on:** choose your TV, or **No TV, only sound** if you never use one.

Your choice is saved at once. You can change it at any time.

## Allow it to connect devices, once

macOS lets an app connect AirPlay devices only by pressing the buttons in Control Center, and only when you allow it. Without this, SoundSplit can move the sound between devices that are already connected, but it can't connect them.

In Settings, next to **Connect AirPlay devices**, click **Allow…**. What comes next depends on your macOS version (Apple menu › About This Mac).

**macOS 27.3 or later.** macOS doesn't ask by itself. SoundSplit opens the right page, **System & App Protection Override**, and you add SoundSplit there:

1. Click **+** and choose **SoundSplit**. If it isn't shown, press **Command-Shift-G**, paste with **Command-V** and press Return: **Allow…** has copied where SoundSplit is.
2. macOS asks how much SoundSplit may control. Choose **Override System Protections**.
3. macOS shows a list of warnings. Confirm each one, then click **Allow System & App Protection Override**. macOS may ask for your password or fingerprint.

The warnings are serious, and they are true for any app you add here: it could control your whole Mac and read what you type. SoundSplit uses it only to press the AirPlay buttons in Control Center, OK on macOS's "Could not connect" messages about your two devices, and to move a window to the TV when you choose that and keep it in front there. Its [source code](../Sources/SoundSplit) is open for you to check. If you don't want to allow this, connect the devices by hand in Control Center; SoundSplit can still move the sound between them.

macOS also offers **Choose Apps**, for single apps only. That would be enough for SoundSplit, but we haven't managed to add Control Center there yet.

**Before macOS 27.3.** macOS asks whether SoundSplit may control this computer. Open the page it offers and switch on **SoundSplit**.

When it worked, the line in SoundSplit's Settings shows a green **Allowed**.

## Every day

Click the icon. The menu has two parts, and a click in one leaves the other as it is.

**What the TV shows:**

| Menu | What it does |
|---|---|
| **Nothing** | Stops the picture. The TV leaves AirPlay. |
| **The same as the Mac** | Everything on the Mac's screen. |
| **"***app***" in full screen, the Mac stays free** | The app you are using goes to the TV, [a second screen](#the-tv-as-a-second-screen), and you use the Mac for other things. |
| **One window or app of your choice…** | macOS asks you which one, and the TV shows [only that](#one-app-on-the-tv). |

**Sound on:** your speaker, the TV while it is connected, and the Mac's other sound outputs. The picture stays as it is.

A tick in each part shows how it is now. Devices that aren't connected yet are connected, so after a restart one click on **The same as the Mac** brings the picture to the TV and the sound to your speaker. If you last chose the TV for the sound, it goes there instead; if you last chose the Mac's own speakers, it stays there. Headphones stay headphones.

While the TV shows one window of your choice, the first part has no tick: macOS doesn't tell SoundSplit what you picked.

The icon shows where the sound is: a filled speaker for your speaker, a TV for the TV, an empty speaker for anything else, and an hourglass while it connects.

**The picture goes dark for a moment when the speaker has to be connected first**, for example after the Mac restarted. The menu says so before you choose it. If SoundSplit isn't allowed to connect devices yet, its Settings window opens with the steps [above](#allow-it-to-connect-devices-once).

**Use SoundSplit to move the sound, not Control Center.** Choosing another AirPlay device for sound in Control Center can disconnect the TV.

## The TV as a second screen

For a film on the TV while you do something else on the Mac:

1. Go to the film's window, so that it is in front.
2. Click the icon and choose **"***app***" in full screen, the Mac stays free**.

SoundSplit connects the TV if it isn't connected yet, makes it a second screen and moves the window there, in full screen. It takes about 10 seconds. A film that is in full screen already stays so; otherwise click the film's own full-screen button once, on the TV. The Mac's own screen is free then, and the sound stays where it is.

- **The pointer** gets to the TV over the edge of the Mac's screen. macOS decides which edge: System Settings › Displays › **Arrange**.
- **Another app:** go to its window and choose **Move "***app***" there**.
- **To end it,** choose **Nothing**. macOS brings the windows back to the Mac.
- **If the speaker has to be connected first,** the TV goes dark for a moment. If the film was in full screen there, SoundSplit moves it back afterwards.
- While the TV connects, it shows your whole screen for a few seconds.

If the picture drops, SoundSplit doesn't bring it back by itself, because it would come back as a copy of your whole screen.

### With the lid closed

The TV is the Mac's only screen then, and macOS puts your usual desktop on it, in front of the film. SoundSplit brings the film back to the front after about two seconds. It does so once each time you close the lid, so you can still go to another window.

- **Keep the Mac plugged in.** With the lid closed, macOS needs the power adapter to stay awake.
- **Open the lid before you disconnect the TV.** Without the TV the Mac has no screen then, and it falls asleep. For the same reason SoundSplit asks you to open the lid when it would have to disconnect the TV for a moment.

## One app on the TV

Normally the TV shows everything on your Mac's screen. To show only a film's window, for example:

1. Click the icon and choose **One window or app of your choice…**. SoundSplit connects the TV if it isn't connected yet.
2. macOS asks what to show. Move the pointer over a window and click **Mirror Window** or **Mirror Application**.

The sound stays where it is. To pick another app, choose the line again.

**While the TV connects, it shows your whole screen for a few seconds,** until you have picked something: macOS starts that way. If you cancel, the whole screen stays on the TV. Choose **Nothing** to stop it.

If the picture drops, SoundSplit doesn't bring it back by itself, because it would come back as the whole screen. When SoundSplit has to connect the TV anew, for example for a speaker that wasn't connected, macOS asks you again what to show.

**The window has to stay visible on the Mac.** A window in full screen is on a desktop of its own: when you go to another one, the TV may show nothing. Leave full screen, and don't cover the window completely. To use the Mac for other things meanwhile, make the TV [a second screen](#the-tv-as-a-second-screen) instead.

This needs the [permission](#allow-it-to-connect-devices-once) to connect devices, and a macOS that offers it; it was tried on macOS 27.3.1. SoundSplit opens macOS's own window for it; what the TV shows is always your choice there.

## Only sound, without a TV

For music, or when somebody else wants the TV: click the icon, choose **Nothing** for the TV, and choose a device under **Sound on**.

- **Your speaker** comes first. SoundSplit connects it if it isn't connected yet.
- **The Mac's other outputs** follow: its own speakers, and headphones or other speakers that are connected now. For another AirPlay speaker, choose it under **Sound on** in Settings.

The TV leaves AirPlay and stays that way until you choose something for it again. Stopping the picture needs the same [permission](#allow-it-to-connect-devices-once) as connecting it.

You have no AirPlay TV at all? Choose **No TV, only sound** under **Picture on** in Settings. The menu then shows only the sound devices.

## It keeps them connected

SoundSplit watches the connection in the background and repairs it:

| What happens | What SoundSplit does |
|---|---|
| The TV connects and macOS takes the sound along to it | Moves the sound back to your speaker. |
| The picture drops | If SoundSplit had connected it (you chose **The same as the Mac** since SoundSplit started or the Mac woke up): waits 10 seconds, asks the TV whether it is switched on, and connects it again. It tries once. **This works with Samsung TVs only**: others don't say whether they are on, and SoundSplit never risks turning on a TV you switched off. With those, choose it in the menu again. |
| The speaker's connection is dead (its name is there, but no sound comes) | Asks whether to repair it, because the picture goes dark for about 20 seconds. It looks every 2 minutes while nothing plays. |
| macOS shows "Could not connect to" your speaker or TV after a try | Presses OK. |

What you change in Control Center stays: stop the picture there or choose another sound device, and SoundSplit leaves it alone. A picture you stop somewhere else, such as in System Settings › Displays, looks like a drop to SoundSplit and comes back once, if SoundSplit had connected it. To switch all of this off, switch off **Keep them connected** in Settings.

### Repair without a password, once

A dead connection only comes back when the Mac's AirPlay service restarts, and macOS wants an administrator's password for that each time. You can allow SoundSplit's small helper to do it instead:

1. In Settings, next to **Restart AirPlay without a password**, click **Allow…**.
2. System Settings opens at **Login Items & Extensions**. Switch on **SoundSplit** under **Background App Activity**. macOS asks for your password.
3. The line in SoundSplit's Settings shows a green **Allowed**.

The helper has administrator rights, so it is kept as small as possible: it can restart AirPlay and nothing else, at most once a minute, and it answers only to SoundSplit from the same developer. macOS starts it when it is needed. An app you build yourself without an Apple developer certificate can't use it.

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
| The right name, but no sound | Check the volume on the speaker and on the Mac. Then choose the speaker again under **Sound on**: SoundSplit restarts AirPlay if the connection is dead. |
| "The Mac's AirPlay is stuck" | Choose it again and let SoundSplit restart AirPlay: the picture stops for about 20 seconds. If that doesn't help, restart the Mac. |
| The picture comes back although I stopped it | Stop it in Control Center, or stop it once more: SoundSplit doesn't bring it back a second time within 2 minutes. Or switch off **Keep them connected**. |
| The picture on the TV didn't stop | Stop it in Control Center › Screen Mirroring. |
| The TV went dark and stays dark | Choose **The same as the Mac** again, or choose the TV in Control Center › Screen Mirroring. |
| The film is gone when I close the lid | See [With the lid closed](#with-the-lid-closed). Another window came to the front: open the lid, or go to the film's app with Command-Tab. |
| I choose something and only the Settings window opens | SoundSplit isn't allowed to connect devices yet: [allow it](#allow-it-to-connect-devices-once), then choose the line again. |
| It can't connect the speaker | Connect both once by hand in Control Center: first the speaker under Sound, then the TV under Screen Mirroring. From then on SoundSplit can move the sound. |
| The icon isn't there | In full screen, move the pointer to the top of the screen. On a Mac with a camera notch, other icons may hide it: close some of them. |
| The sound is a little early or late | Sound and picture travel separately, and SoundSplit doesn't correct that. Some receiver apps have a delay setting. |

Still wrong? [Open an issue](https://github.com/hoahoang627/soundsplit/issues) and say which macOS version and devices you have.

## Permissions and privacy

| macOS asks for | Why |
|---|---|
| Local Network | To list the AirPlay devices you can choose from. |
| Control of Control Center | To press its AirPlay buttons: macOS has no other way for an app to connect an AirPlay device. macOS gives this for all apps at once; SoundSplit uses only Control Center, macOS's AirPlay windows, and the window you move to a second screen, which it also brings to the front there when you close the lid. Moving the sound between connected devices doesn't need it. |
| An administrator's password | Only to restart AirPlay, or once to allow the helper that does it. macOS asks for it itself; SoundSplit never sees it. |
| Working in the background | Only for that helper, and only if you allow it. |

SoundSplit collects nothing and sends nothing out of your home. It asks your TV on your own network whether it is on.

## Remove it

1. In Settings, switch off **Open SoundSplit when the Mac starts**.
2. If you allowed the helper, switch off **SoundSplit** in System Settings › General › Login Items & Extensions.
3. Click the icon and choose **Quit SoundSplit**.
4. Move SoundSplit from your Applications folder to the Bin.
