# PadChat 0.2.4 Beta 1 for WoW Forever

Type with your controller, dictate a message, or start a whisper with a WoW or Battle.net friend. Use the keyboard to link items, pick a channel on the wheel or prepare an invitation.

## Getting started

- Keyboard only. Install the PadChat folder from the addon ZIP under Interface/AddOns. Open with F9 or the minimap button. Set your controller shortcuts in Options > Controls.
- Optional English voice typing requires the matching Windows x64 companion. Close WoW, run PadChat-Setup.exe and select the Forever folder containing Wow.exe. Install both components together for this beta. Repair voice only preserves an existing addon. The installer also keeps newer or unrecognised versions.
- Open Help > Guided setup. Check your microphone and push-to-talk shortcut. New installs follow the Windows default microphone. Save and reload, then use the mic test. A test sends nothing.
- Wait for the green READY cue before speaking. A tap cycles channels unless you set a separate shortcut. Choose an unused key if an action overlaps. Check Help > Voice diagnostics for conflicts. Resolve them and reload before using voice.

## If the microphone changes

Select Follow Windows default if you regularly switch headsets. If you chose a specific microphone and Windows renamed it, open /padchat voice, choose its current name, save and reload. Release push-to-talk and try the mic test again. PadChat never silently switches a pinned input to another microphone.

## Controller and channel wheel

In Options > Controls, choose Voice controller and Save & reload UI. Auto uses companion detection. PS5 DualSense, PS4 DualShock 4 and Xbox / XInput restrict voice to that input type. Pick the type Windows sees. If two controllers of the chosen type are connected, disconnect one for voice. WoW keeps its own gameplay bindings.

On the channel wheel, point with the right stick or rotate with the D-pad. Cross / A chooses the destination. Circle / B goes back. Selecting a destination keeps your draft.

## Shortcuts while typing in chat

Tap L1 / LB to cycle channels. Hold it for 0.4 seconds to open the channel wheel. Point with the right stick, then choose with Cross / A or back out with Circle / B. Releasing the shoulder does not choose a channel.

Tap R1 / RB for words. Hold it to see your menu shortcuts, then press one button.

- D-pad Left opens Friends and Right opens Battle.net.
- D-pad Up opens bag items and Down opens quick messages.
- Square / X opens Edit and Triangle / Y opens recent conversations.

Choose Options > Controls > Extra shortcuts > Keyboard combos to change these six menus, switch the shortcuts off or restore defaults. Changes save immediately. Reserved controls remain unavailable. Opening a menu keeps your draft. Choose Send yourself. Field entry, quantity adjustment and the six WoW shortcut slots keep their separate controls.

## Inspect and link bag items

Open Items on the PadChat keyboard (default R1 / RB + D-pad Up). WoW handles the Triangle / Y bag menu. With a PadChat draft open you can also Shift-click a bag item using a keyboard and mouse. Browse the icons with the D-pad or mouse for the WoW bag tooltip. Use L1 / R1 or LB / RB to change pages. Cross / A links the selected item. Choose Send yourself.

Links require a WoW channel or character whisper in PadChat. If a Battle.net conversation is selected, check the destination before sending. Closing PadChat removes links and keeps your text.

## Mail to a friend

On Send Mail, select To and open PadChat, or choose Mail To on the chat keyboard. Tap R1 / RB or choose Friends. Pick a WoW friend, including offline characters, or an available Battle.net friend's WoW character. The list uses character names for mail, never BattleTags. If To already contains a different address, check the replacement and choose Set To. Names is still available for editing a name or choosing a recent whisper.

If a Battle.net character is marked check realm, verify or edit the address and choose Set To. Unavailable entries can be selected to refresh the list.

Review the recipient, subject and attachments in WoW before sending. WoW decides whether the address can receive mail. PadChat only fills To.

## Controller battery

Look at the top right of the screen or beside the keyboard title. Four bars mean high, three medium, two low and one critical. A plug means WoW reports a wired controller. A question mark means the level is unavailable. Streamed or virtual controllers may report either. A disconnected controller hides the icon.

Choose Always, Low only or Off in Options > Appearance and save. PadChat shows a local warning at low and critical levels when enabled. Use /pc battery to check the current reading. The Windows voice companion is not required for this feature.




## Choose how to send

New setups use Review first. Speak, release and check the words, then press push-to-talk again. Escape cancels. Existing saved choices are kept. Options > Voice also offers Send on release and Draft in PadChat. Draft mode requires the keyboard outside combat. Choose Send yourself. An already focused supported field keeps its own behaviour, including whisper delivery. Check the destination before speaking.

An invitation starts in the keyboard's Invite menu. Select the recipient and confirm with Send. “Invite me” is ordinary chat with this helper. For repeated mistakes, select the wrong word in a draft, replace it and remember the correction under Edit > Voice editing & dictionary. Under Voice > Words & corrections choose Use in chat too, then Save and reload. English whole-word corrections apply before direct chat review. Save and reload again after changing the dictionary. Corrections leave field inputs, numbers and recipient addresses alone.

## Privacy and limitations

Speech recognition runs locally. The helper uses Windows clipboard text and simulated shortcuts to communicate with the addon. Clipboard managers and clipboard history may retain data. Copy plain text before using voice if an image, file or formatted document is on the clipboard. Voice review still uses the handoff. The keyboard works without the helper. No claim of Blizzard approval is made.

During combat WoW can still open ping on L2 + R3. Use an unused combination if needed. Confirm purchases, auction posts and mail yourself. In-game testing on physical controllers is pending. Report issues at https://github.com/JEMPAS-FORGE/PadChat/issues with the redacted report from Help > Voice diagnostics > Copy diagnostics. Do not include private messages or account names.
