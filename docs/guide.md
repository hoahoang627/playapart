# PlayApart for AirPlay: user guide

PlayApart keeps your Mac's picture on an AirPlay TV and plays its sound on any phone or speaker with AirPlay. It can also send only the sound, without a TV.

- [What you need](#what-you-need)
- [Install](#install)
- [Set it up, once](#set-it-up-once)
- [Allow it to connect devices, once](#allow-it-to-connect-devices-once)
- [Every day](#every-day)
- [One app on the TV](#one-app-on-the-tv)
- [Slides on the TV, notes on the Mac](#slides-on-the-tv-notes-on-the-mac)
- [Only sound, without a TV](#only-sound-without-a-tv)
- [Headphones: sound and picture together](#headphones-sound-and-picture-together)
- [It keeps them connected](#it-keeps-them-connected)
- [Start with the Mac](#start-with-the-mac)
- [A phone or tablet as the speaker](#a-phone-or-tablet-as-the-speaker)
- [When something is wrong](#when-something-is-wrong)
- [Permissions and privacy](#permissions-and-privacy)
- [Remove it](#remove-it)

## What you need

- A Mac with macOS 14 or later. PlayApart was made and tried on macOS 27.3 only.
- **For the picture:** a TV that supports AirPlay, or an AirPlay box such as an Apple TV. Not needed for [only sound](#only-sound-without-a-tv).
- **For the sound:** another AirPlay device: a speaker, a hi-fi receiver, a second TV, or a phone, tablet or computer with an AirPlay receiver app.
- All of them on the same network.

## Install

1. Download `PlayApart.zip` from the [latest release](https://github.com/hoahoang627/playapart/releases/latest) and open it.
2. Move **PlayApart** to your Applications folder and open it.
3. macOS asks whether to open an app from the internet. Choose **Open**.

PlayApart has no window of its own on the Dock. It lives in the menu bar at the top of the screen, as a small speaker icon.

## Set it up, once

The first time, the Settings window opens by itself. Later: click the icon, then **Settings…**.

<img src="settings.png" width="480" alt="The Settings window: Sound on, Picture on, Connect AirPlay devices, Keep them connected, Open PlayApart when the Mac starts, Restart AirPlay, and Restart AirPlay without a password">

1. If macOS asks to let PlayApart find devices on your network, choose **Allow**.
2. **Sound on:** choose your speaker.
3. **Picture on:** choose your TV, or **No TV, only sound** if you never use one.

Your choice is saved at once. You can change it at any time.

## Allow it to connect devices, once

macOS lets an app connect AirPlay devices only by pressing the buttons in Control Center, and only when you allow it. Without this, PlayApart can move the sound between devices that are already connected, but it can't connect them.

In Settings, next to **Connect AirPlay devices**, click **Allow…**. What comes next depends on your macOS version (Apple menu › About This Mac).

**macOS 27.3 or later.** macOS doesn't ask by itself. PlayApart opens the right page, **System & App Protection Override**, and you add PlayApart there:

1. Click **+** and choose **PlayApart**. If it isn't shown, press **Command-Shift-G**, paste with **Command-V** and press Return: **Allow…** has copied where PlayApart is.
2. macOS asks how much PlayApart may control. Choose **Override System Protections**.
3. macOS shows a list of warnings. Confirm each one, then click **Allow System & App Protection Override**. macOS may ask for your password or fingerprint.

The warnings are serious, and they are true for any app you add here: it could control your whole Mac and read what you type. PlayApart uses it only to press the AirPlay buttons in Control Center, OK on macOS's "Could not connect" messages about your two devices, and to move a window to the TV when you choose that and keep it in front there. Its [source code](../Sources/PlayApart) is open for you to check. If you don't want to allow this, connect the devices by hand in Control Center; PlayApart can still move the sound between them.

macOS also offers **Choose Apps**, for single apps only. That would be enough for PlayApart, but we haven't managed to add Control Center there yet.

**Before macOS 27.3.** macOS asks whether PlayApart may control this computer. Open the page it offers and switch on **PlayApart**.

When it worked, the line in PlayApart's Settings shows a green **Allowed**.

## Every day

Click the icon. The menu has two lists, and a click in one leaves the other as it is.

| Show on *TV* | |
|---|---|
| **Nothing** | The picture stops, and the TV leaves AirPlay. |
| **Whole desktop** | The TV shows the same as your Mac's screen: every window, and everything you do. |
| **Only one app** | Opens a list of your open apps. The one you pick goes to the TV in full screen, and [the Mac stays free](#one-app-on-the-tv) for other things. |

| Play sound on | |
|---|---|
| *Your speaker* | The device you chose in Settings. |
| *TV* | While the TV is connected. |
| *The Mac's other outputs* | The Mac's own speakers, headphones and the like. |

A tick in each list shows how it is now. What isn't connected yet is connected, so after a restart one click on **Whole desktop** brings the picture to the TV and the sound to your speaker. If you last chose the TV for the sound, it goes there instead; if you last chose the Mac's own speakers, it stays there. Headphones stay headphones.

The icon shows where the sound is: a filled speaker for your speaker, a TV for the TV, an empty speaker for anything else, and an hourglass while it connects.

**The picture goes dark for a moment when the speaker has to be connected first**, for example after the Mac restarted. The menu says so before you choose it. If PlayApart isn't allowed to connect devices yet, its Settings window opens with the steps [above](#allow-it-to-connect-devices-once).

**Use PlayApart to move the sound, not Control Center.** Choosing another AirPlay device for sound in Control Center can disconnect the TV.

## One app on the TV

For a film on the TV while you do something else on the Mac:

1. Click the icon and point at **Only one app**.
2. Pick the app with the film, for example your browser. If it has several windows, the one you used last goes to the TV.

PlayApart connects the TV if it isn't connected yet, makes it a second screen and moves the window there, in full screen. It takes about 10 seconds. The Mac's own screen is free then, and the sound stays where it is.

- **A film that is in full screen already** stays so. Otherwise click the film's own full-screen button once, on the TV.
- **The pointer** gets to the TV over the edge of the Mac's screen. macOS decides which edge: System Settings › Displays › **Arrange**.
- **Another app:** pick it in the same list. An app without an open window isn't in the list.
- **To end it,** choose **Nothing**. macOS brings the windows back to the Mac.
- **If the speaker has to be connected first,** the TV goes dark for a moment. If the film was in full screen there, PlayApart moves it back afterwards.
- While the TV connects, it shows your whole screen for a few seconds.

If the picture drops, PlayApart doesn't bring it back by itself, because it would come back as a copy of your whole screen.

### With the lid closed

The TV is the Mac's only screen then, and macOS puts your usual desktop on it, in front of the film. PlayApart brings the film back to the front; you may see the desktop for about a second. It does so once each time you close the lid, so you can still go to another window.

- **Keep the Mac plugged in.** With the lid closed, macOS needs the power adapter to stay awake.
- **Open the lid before you disconnect the TV.** Without the TV the Mac has no screen then, and it falls asleep. For the same reason PlayApart asks you to open the lid when it would have to disconnect the TV for a moment.

## Slides on the TV, notes on the Mac

For a meeting in a room whose TV supports AirPlay:

1. Open the presentation in PowerPoint.
2. Click the icon, point at **Only one app** and pick **Microsoft PowerPoint**.
3. Start the slide show as usual.

The slides fill the TV. PowerPoint's presenter view, with your notes, the timer and the next slide, opens on the Mac. If they are the wrong way round, click **Swap Displays** at the top of the presenter view.

The sound of a video in the slides plays on the speaker you chose. This was tried with PowerPoint; other apps for slides may behave differently.

In a new room, choose its TV and its speaker in PlayApart's Settings first. The Mac has to be on the same network, and the TV may ask for a code the first time.

## Only sound, without a TV

For music, or when somebody else wants the TV: click the icon, choose **Nothing** for the TV, and choose a device under **Play sound on**.

- **Your speaker** comes first. PlayApart connects it if it isn't connected yet.
- **The Mac's other outputs** follow: its own speakers, and headphones or other speakers that are connected now. For another AirPlay speaker, choose it under **Sound on** in Settings.

The TV leaves AirPlay and stays that way until you choose something for it again. Stopping the picture needs the same [permission](#allow-it-to-connect-devices-once) as connecting it.

You have no AirPlay TV at all? Choose **No TV, only sound** under **Picture on** in Settings. The menu then shows only the sound devices.

## Headphones: sound and picture together

A TV shows an AirPlay picture a little late. Headphones, Bluetooth speakers and the Mac's own speakers play at once, so voices come before the lips move. PlayApart can hold the sound back:

1. Choose the headphones in the menu under **Play sound on**.
2. Start a film on the TV.
3. Open **Settings…** and move **Sound delay** until voices match the lips: 0 to 5 seconds, in steps of 0.05.
4. The first time, macOS asks whether PlayApart may record the Mac's sound. PlayApart needs that to hold the sound back; it keeps and sends nothing. While the delay is on, macOS shows a violet dot beside the clock.

PlayApart remembers the delay for each output, and the menu shows it, for example "(0.30 s later)". It is used only while there is a picture on the TV. It is off:

- during a call or a recording: while another app listens to the microphone
- for AirPlay speakers and phones, and for the TV itself: most apps wait for those by themselves
- for outputs with more than two channels

So far this has been tried with the Mac's own speakers only. If something is wrong with your headphones, move the slider back to 0 and [tell us](https://github.com/hoahoang627/playapart/issues).

PlayApart listens first and takes the sound over only when it really arrives. If macOS doesn't allow it, you hear the sound as before, without a delay.

It needs macOS 14.2 or later. After a minute of silence PlayApart lets the output go, so that the Mac can sleep. The first moment of the next sound can then come undelayed, followed by a short gap.

## It keeps them connected

PlayApart watches the connection in the background and repairs it:

| What happens | What PlayApart does |
|---|---|
| The TV connects and macOS takes the sound along to it | Moves the sound back to your speaker. |
| The picture drops | If PlayApart had connected it (you chose **Whole desktop** since PlayApart started or the Mac woke up): waits 10 seconds, asks the TV whether it is switched on, and connects it again. It tries once. **This works with Samsung TVs only**: others don't say whether they are on, and PlayApart never risks turning on a TV you switched off. With those, choose it in the menu again. |
| The speaker's connection is dead (its name is there, but no sound comes) | Asks whether to repair it, because the picture goes dark for about 20 seconds. It looks every 2 minutes while nothing plays. |
| macOS shows "Could not connect to" your speaker or TV after a try | Presses OK. |

What you change in Control Center stays: stop the picture there or choose another sound device, and PlayApart leaves it alone. A picture you stop somewhere else, such as in System Settings › Displays, looks like a drop to PlayApart and comes back once, if PlayApart had connected it. To switch all of this off, switch off **Keep them connected** in Settings.

### Repair without a password, once

A dead connection only comes back when the Mac's AirPlay service restarts, and macOS wants an administrator's password for that each time. You can allow PlayApart's small helper to do it instead:

1. In Settings, next to **Restart AirPlay without a password**, click **Allow…**.
2. System Settings opens at **Login Items & Extensions**. Switch on **PlayApart** under **Background App Activity**. macOS asks for your password.
3. The line in PlayApart's Settings shows a green **Allowed**.

The helper has administrator rights, so it is kept as small as possible: it can restart AirPlay and nothing else, at most once a minute, and it answers only to PlayApart from the same developer. macOS starts it when it is needed. An app you build yourself without an Apple developer certificate can't use it.

## Start with the Mac

In Settings, switch on **Open PlayApart when the Mac starts**. The icon is then there after every restart; click it once to connect the sound and the picture.

## A phone or tablet as the speaker

An Android phone or tablet can play the Mac's sound when it runs an AirPlay receiver app. PlayApart was tried with [AirPlay Receiver for Android](https://github.com/jqssun/android-airplay-server), which is free and open source.

1. Install the receiver app and open it. It shows the name the phone has on your network.
2. Choose that name under **Sound on** in PlayApart's Settings.

Don't change the receiver app's settings while it is playing: that can leave the Mac's AirPlay stuck. If it has a setting to work over USB only, leave it off.

## When something is wrong

| Problem | What to do |
|---|---|
| A device isn't in the lists | Check that it is on and on the same network. Check System Settings › Privacy & Security › **Local Network**: PlayApart must be on. Then open Settings again. |
| The right name, but no sound | Check the volume on the speaker and on the Mac. Then choose the speaker again under **Play sound on**: PlayApart restarts AirPlay if the connection is dead. |
| "The Mac's AirPlay is stuck" | Choose it again and let PlayApart restart AirPlay: the picture stops for about 20 seconds. If that doesn't help, restart the Mac. |
| The picture comes back although I stopped it | Stop it in Control Center, or stop it once more: PlayApart doesn't bring it back a second time within 2 minutes. Or switch off **Keep them connected**. |
| The picture on the TV didn't stop | Stop it in Control Center › Screen Mirroring. |
| The TV went dark and stays dark | Choose **Whole desktop** again, or choose the TV in Control Center › Screen Mirroring. |
| The film is gone when I close the lid | See [With the lid closed](#with-the-lid-closed). Another window came to the front: open the lid, or go to the film's app with Command-Tab. |
| I choose something and only the Settings window opens | PlayApart isn't allowed to connect devices yet: [allow it](#allow-it-to-connect-devices-once), then choose the line again. |
| It can't connect the speaker | Connect both once by hand in Control Center: first the speaker under Sound, then the TV under Screen Mirroring. From then on PlayApart can move the sound. |
| The icon isn't there | In full screen, move the pointer to the top of the screen. When there is no room beside the camera, macOS hides icons: click the double arrow **«** in the menu bar to see them. To keep PlayApart in sight, hold Command and drag its icon to the right. |
| The sound is a little early or late | With headphones, Bluetooth or the Mac's speakers: move [Sound delay](#headphones-sound-and-picture-together). With an AirPlay speaker or phone, PlayApart can't correct it; some receiver apps have their own setting for that. |
| The sound delay does nothing | Look at the text under the slider: it says why, for example because an app is using the microphone. |
| "An app plays, but its sound doesn't reach PlayApart" | If you hear it, allow PlayApart in System Settings › Privacy & Security › **Screen & System Audio Recording**. |

Still wrong? [Open an issue](https://github.com/hoahoang627/playapart/issues) and say which macOS version and devices you have.

## Permissions and privacy

| macOS asks for | Why |
|---|---|
| Local Network | To list the AirPlay devices you can choose from. |
| Control of Control Center | To press its AirPlay buttons: macOS has no other way for an app to connect an AirPlay device. macOS gives this for all apps at once; PlayApart uses only Control Center, macOS's AirPlay windows, and the window you move to a second screen, which it also brings to the front there when you close the lid. Moving the sound between connected devices doesn't need it. |
| Recording the Mac's sound | Only if you use the sound delay: to hold the sound back. Nothing is kept or sent. The violet dot beside the clock is macOS's mark for it. |
| An administrator's password | Only to restart AirPlay, or once to allow the helper that does it. macOS asks for it itself; PlayApart never sees it. |
| Working in the background | Only for that helper, and only if you allow it. |

PlayApart collects nothing and sends nothing out of your home. It asks your TV on your own network whether it is on.

## Remove it

1. In Settings, switch off **Open PlayApart when the Mac starts**.
2. If you allowed the helper, switch off **PlayApart** in System Settings › General › Login Items & Extensions.
3. Click the icon and choose **Quit PlayApart**.
4. Move PlayApart from your Applications folder to the Bin.
