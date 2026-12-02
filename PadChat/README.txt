PadChat Preview 18 brings the controller keyboard, push-to-talk and channel shortcuts together under Options > Controls. Assign a keyboard or mouse shortcut alongside a controller combo. Turn off tap-to-cycle and assign a separate channel key if you prefer.

With L2 + R3 configured for push-to-talk and tap-to-cycle enabled, tap R3 while holding L2 to cycle channels, or hold both to dictate. Plain R3 is reserved for WoW ping with this setup. The automatic PlayStation keyboard shortcut leaves the plain touchpad available for game prompts. Voice cleanup preserves focus on visible native panels such as Need/Greed.

Focus an editable field before dictating. Review Auction House text and activate Search yourself. Use a native whisper reply box for Battle.net or character whispers. The PadChat keyboard also supports slash emotes such as /lol.

Voice can follow the Windows default recording device or use a saved named input. Close WoW and run the matching Windows installer for voice. The CurseForge ZIP updates the addon only.

Test scope: automated checks on Forever 1.60.1.71139, interface 16001. Physical R3 ping suppression, touchpad loot prompts, Auction House dictation and Battle.net delivery still await in-game confirmation.

Focused-field dictation

Click an editable WoW text box, hold your usual push-to-talk shortcut, wait for READY, speak, then release. In a Battle.net conversation, open the reply box first. Release push-to-talk to send the whisper. In review-first mode, press push-to-talk again to confirm. Both character and Battle.net whispers use the open conversation. Other text fields receive the words at the caret. Auction House searches fill the item-name box for review. With no text box selected, push-to-talk uses your usual PadChat destination and send mode.

Field dictation works outside combat in ordinary editable boxes. Passwords, protected inputs and fields that close or change destinations during dictation are excluded.

PadChat 0.2.2-preview.18 for WoW Forever

* Type /lol, /wave or another WoW emote on the PadChat keyboard and press Send (Options on PlayStation). Plain text such as lol goes to your selected chat channel.

* To dictate an Auction House search, select the search text box, hold push-to-talk, speak the item name and release. Review the words and use the game's Search button. If you change fields while speaking, PadChat discards the delivery.
* After a blue Battle.net whisper, use /padchat reply or the PadChat reply key binding to select the sender. Your next dictation goes to that account. For a new whisper, use the game's Whisper action for the player when available.
* In Options > Controls, set a shortcut on the Cycle chat channel row. Turn off “Tap push-to-talk to change channels” to prevent accidental switches. Keyboard users can also assign the PadChat channel action in WoW Keybindings.
* Controller shortcuts respect the modifier that WoW exposes. Plain touchpad and stick clicks keep their native actions when PadChat owns only a modified shortcut. If the client does not expose the trigger as a modifier, a native action may still overlap.
* An interrupted voice delivery now releases PadChat's hidden text field after three seconds so the next attempt can start. Use the matching installer to update both parts.

PadChat - installation and voice setup

PadChat is a controller chat keyboard for WoW Forever with optional free, offline voice typing for keyboard, mouse and controller players.

Current release: 0.2.2-preview.18. Forever 1.60.x; Windows 10/11 x64; English voice.

Choose your download

- For voice: Download PadChat-Setup.exe: https://github.com/JEMPAS-FORGE/PadChat/releases/download/v0.2.2-preview.18/PadChat-Setup.exe. It includes the addon, Windows companion and speech models. No Python install, API key, ChatGPT subscription or paid speech service is needed.
- Complete ZIP: Preview 18 downloads: https://github.com/JEMPAS-FORGE/PadChat/releases/tag/v0.2.2-preview.18. Extract All, then run PadChat-Setup.exe.
- Addon only: CurseForge: https://www.curseforge.com/wow/addons/padchat. This does not install or update the Windows voice companion.
- Printable tutorial: Installation guide: https://github.com/JEMPAS-FORGE/PadChat/blob/main/docs/PadChat-Installation-Guide.pdf.
- Future releases: https://github.com/JEMPAS-FORGE/PadChat/releases and bug reports: https://github.com/JEMPAS-FORGE/PadChat/issues.

Install or update

1. Close WoW before installing, updating or repairing.
2. Run PadChat-Setup.exe. If using the ZIP, extract it first.
3. Select the Forever client folder containing Wow.exe, usually C:\Program Files (x86)\World of Warcraft\_forever_ or E:\World of Warcraft\_forever_.
4. Keep Install voice typing checked for speech. Choose whether the companion should start when you sign in to Windows, then install.
5. New installs follow the Windows default recording input. To pin a specific microphone, select its name in Voice and save. PTT pauses while Windows microphone/binding configuration windows are open.
6. Start WoW and enable PadChat at character selection. Disable older ControllerKeyboard addons and use one voice helper.

Do not select Interface\AddOns or a new folder named Padchat. Shared Data may remain in the parent World of Warcraft folder. Version-checked legacy Forever folders containing WowB.exe remain supported; setup prefers the launch folder when migrating an old beta installation. Retail and other Classic clients are not supported.

For manual addon-only installation, the result must be _forever_\Interface\AddOns\PadChat\PadChat.toc, without another nested PadChat folder. For voice, install both parts from the same release. Updating through CurseForge alone does not update the Windows companion. Updates preserve saved settings and other addons.

Set up inside WoW

Open PadChat's controller/chat-bubble minimap button. Keyboard users can also use /padchat voice.

- Controls: set keyboard/mouse and controller shortcuts side by side for Open PadChat keyboard, Push to talk and Cycle chat channel. Automatic PlayStation mode leaves a plain touchpad click to WoW; F9 is optional. Other controller identities receive an opening-control setup panel.
- Voice: choose the microphone, voice on/off, startup preference and sending mode. To change PTT, select its keyboard or controller button on the Controls page. New users prefer F10 or another unused key; use the key actually shown in Options. Existing F8/custom bindings are preserved.
- Appearance: text size, top/centre/bottom position, mic meter and optional ready sound. The sound defaults to Off. These changes preserve recognition settings and do not restart the model when voice settings are unchanged.
- Help: safe microphone/PTT test, restart voice, failed-message recovery and optional WoW word/name hints. Guided setup is on this page.

D-pad directions follow the visible button layout. X/A selects and Circle/B goes back. Choice lists show the current value with *; up/down chooses, left/right pages, X/A accepts and Circle/B cancels. Mouse and controller share the same selection.

Page switches preserve pending edits. Save & reload UI applies them when safe. Closing with edits offers Save, Discard or Stay. A fresh companion waits for a saved keyboard/mouse PTT choice. Binding-conflict notices help avoid occupying a game action. Finish dictation before saving or reloading. Controls also includes Reload UI.

Test without sending

1. Keep Options open, select Help > Test saved PTT / microphone, and close other chat/search boxes.
2. Hold your saved PTT, wait for green READY - SPEAK NOW, speak briefly, then release.
3. The test displays recognized text without sending chat or invitations. Test controller and keyboard/mouse inputs separately.

The ready cue means microphone samples have arrived, including silence. The meter shows signal level, not recognition accuracy. A connection error before recording does not establish a microphone fault.

Dictate normally

Close Options and keep WoW selected. Tap PTT to cycle channel. Hold PTT, wait for the green cue, speak, then release to send. Default controller voice is Share / Create / Back; a held modifier is optional. The overlay shows the destination, including Trade when available. Check the destination before speaking. Losing focus or changing destination during dictation cancels sending.

Review-first mode waits for another PTT press after recognition before sending. Escape or Circle/B cancels. WoW word/name hints can help but do not guarantee recognition. Spoken invite commands remain subject to destination and name checks.

If voice or sending fails

- Check Voice On, saved PTT and microphone. Close the Windows configuration windows and return focus to WoW.
- When safe, Help > Restart voice + reload UI restarts the companion. The Windows tray also has Restart voice. If it is closed, open PadChat Voice from the Start menu.
- Release PTT fully before retrying. In Windows default mode, check the default recording device in Windows Sound settings. For a pinned microphone, reconnect it or choose another input in Voice.
- Help > Copy last failed message asks for one PTT hold to retrieve it without recording. The companion copies it to the Windows clipboard; Use as draft opens it for editing without sending. The tray also has a copy action. Recovery lasts only in this companion session. An uncertain send may already be in chat: check first. There is no automatic resend or transcript file.
- If needed, close WoW and rerun the matching installer with voice enabled to repair.

Privacy, compatibility and testing

Speech is processed locally. No audio recordings or transcript history are written by normal operation; temporary failed-message recovery is memory-only. Diagnostics may record technical status. No personal streaming setup is required.

The published CPU models/defaults are retained; this release does not switch everyone to a smaller model or enable GPU speech. Speed/accuracy depend on the PC, microphone and speech.

Checked against Forever 1.60.1.71139, interface 16001. This is an unsigned preview. Live Auction House entry, Battle.net replies and controller shortcuts on this build still need confirmation.

For support, include both versions, controller model/USB or Bluetooth, saved PTT, microphone and exact failed step. Hide character names and private chat in screenshots. Report an issue: https://github.com/JEMPAS-FORGE/PadChat/issues.

Automatic startup and recovery

Keep Start with Windows enabled in Setup. A small launcher waits for your selected WoW Forever client, starts the matching voice companion when the game opens, and closes the speech helper after the game exits. It uses no microphone while waiting. If the companion exits unexpectedly, the launcher retries with a bounded delay; unfinished dictation is discarded, never sent again automatically.

Setup replaces the old direct-to-helper Startup and Start-menu shortcuts together. The in-game startup setting uses the same launcher. Your microphone, saved PTT, vocabulary and speech preferences are retained. When the model is ready, use PTT and wait for the green READY - SPEAK NOW cue before speaking.

If you choose Exit PadChat voice from the tray, automatic recovery stops for that Windows session. Open PadChat Voice from Windows Start to resume. If Windows has disabled PadChat under Task Manager > Startup apps, enable it there, or open PadChat Voice manually. No startup option can override a Windows-disabled startup entry.

CurseForge installs the addon only. Install or update the Windows companion using the matching PadChat-Setup.exe above. The addon cannot start or update a Windows program itself. A bridge error after an addon-only update can mean the old companion is still installed: close WoW and run the current installer with voice enabled. Avoid launching old retained installers or companion copies.

If startup still fails, open PadChat Voice from Windows Start. Run Setup again to repair a missing launcher or mismatched installation. Technical startup state is in %LOCALAPPDATA%\PadChat\launcher-status.json; another-companion-running means a different PadChat companion already owns the voice session. Exit that old companion from its tray menu, then use the current Start-menu entry. Do not delete your settings.

