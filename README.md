# PadChat 0.2.4 Beta 4 for WoW Forever 1.60.1

[Download Beta 4](https://github.com/JEMPAS-FORGE/PadChat/releases/download/v0.2.4-beta.4/PadChat-0.2.4-beta.4.zip)


## New in Beta 4

When a WoW player menu opens, PadChat steps aside. If controls stay stuck after you close the menu, finish combat and type /pc release in WoW chat. This releases PadChat's temporary controls and keeps your saved shortcuts. It cannot reset another add-on or WoW's own controller focus.

Chat and settings hints follow the last input you used. Click with the mouse or start typing for keyboard and mouse instructions. Use a controller button or move the stick for controller prompts. You can leave the controller connected.

No controller or voice companion is needed for chat. Outside combat, press F9 (or your saved shortcut) or right-click the PadChat minimap icon. Left-click the icon for settings. Click the message area to type or paste a single line. You can also type /pc type in WoW chat. PadChat only takes keyboard focus when you ask it to.

Press Enter to finish editing. Check the recipient at the top and click Send. Press Esc or click Close to keep the draft without sending. Click the channel at the top to change destinations. You can still click the on-screen keys or use a controller. Finish typing before dictating or adding item links.

In Recipes, click any Top 5 result to see the recipe and its ingredients. If the current filter hides it, PadChat switches to All. Use Search AH separately to look up listings.

On the Auction House Buy page, choose Market beside the other tabs. You can switch between Market and WoW search above the keys without losing what you typed. Search checks prices in Market. Apply fills the WoW search box. Switching views alone never runs a search.

Beta 4 adds direct typing to ordinary chat and whisper drafts. Other panels, including the Auction House, use their existing controls. Live gameplay verification is still needed.

## Previous changes in Beta 3

- PadChat leaves the native controller chat box in WoW's hands. Finish any text you have already typed there. To switch from an empty character whisper, press Esc, open PadChat within six seconds and check the recipient before sending.
- After a whisper closes, select the recipient or channel in PadChat before dictating. This helps prevent a delayed voice request from going to your previous channel.
- Reload UI now tells you what is blocking it. A popup, an active text box or pending dictation can stop a reload even outside combat.

If controls stop responding, close any WoW popup first. When out of combat and safe, type /reload in WoW chat. Controller conflicts and blocked actions can still occur. These changes were tested offline and still need live gameplay verification.

## Getting started

[Optional Beta 3 Windows voice installer and guide](https://github.com/JEMPAS-FORGE/PadChat/releases/tag/v0.2.4-beta.3)

- Addon only. Install the PadChat folder from the addon ZIP under Interface/AddOns. Set your shortcuts in Options > Controls.
- Optional English voice typing requires the matching Windows x64 companion. Close WoW, run PadChat-Setup.exe and select the Forever folder containing Wow.exe. If you already use the Beta 3 companion, keep it. For a new voice setup, run the Beta 3 installer first, then update the addon to Beta 4. Repair voice only preserves an existing addon. The installer also keeps newer or unrecognised versions.
- Open Help > Guided setup. Check your microphone and push-to-talk shortcut. New installs follow the Windows default microphone. Save and reload, then use the mic test. A test sends nothing.
- Wait for the green READY cue before speaking. With shared tap controls, tap your voice shortcut to open the wheel while typing in chat or Market. Outside PadChat a tap cycles channels. Separate channel bindings keep their own behaviour. Choose an unused key if an action overlaps. Check Help > Voice diagnostics for conflicts. Resolve them and reload before using voice.

## Everyday shortcuts

Open Options from the keyboard for Basics. Use the controller test, guided voice setup, screen size, sending preference or connection check. The other tabs have the full settings.

If Jump or other buttons stop responding after leaving the Auction House, close the game windows first. In PadChat Settings > Controls, choose Release controls to close Settings and release temporary PadChat inputs. Your saved shortcuts stay intact. If needed, choose Reload UI at the bottom of any Settings tab when safe. With unsaved changes the same button reads Save & reload UI. Help > Restart voice + reload UI also restarts the Windows companion.

With an empty chat draft and another player targeted, choose Target to whisper, review a group invite, link an item or choose a quick message. Check the recipient and use Send yourself. Items > Equipped gear lets you link a weapon without moving it.

## Returning to gameplay

After closing PadChat or Settings, PadChat checks for leftover controls belonging to its closed windows. In supported addon windows, moving vertically through wide rows remembers your column. Moving sideways chooses a new column.

After clicking a player in chat, close the empty Tell with Esc and use your normal shortcut. Check the name on Confirm whisper. If you came back later, look for From chat on the empty keyboard or in Whisper for up to a minute. Verify the name before sending.

At the personal bank the craft list shows the first known slot when available. Check the stack size before pressing Square / X. PadChat flags extra items on withdrawal and shows how many you can spare when depositing. Use WoW's split control for an exact quantity.

## Auctionator Selling

Highlight Quantity or a gold, silver or copper box on Selling. Open PadChat with your normal shortcut. Check the field name, enter the number and choose Apply or press Options / Start. Silver and copper each take 0 to 99. When all buyout fields are available, the keypad previews the unit price, quantity and total before fees as you edit. Check the price and total in Auctionator before choosing Post yourself.

In Recipes, tap Cross / A on Filter recipes to type. Hold Square / X to request voice. Wait for the normal green microphone prompt before speaking. If the request times out, use your configured voice shortcut in Recipes.

## Getting back to what you were doing

On Buy, highlight Price, Name or Available above a completed search and press your PadChat shortcut to browse the results. With On Search enabled, a separate D-pad Down tap on that heading also works. The ordinary shortcut elsewhere still opens the Market wheel or the selected text field.

After combat, reopen PadChat with your normal shortcut to continue your draft. Check the recipient before sending. During a trade, use the same shortcut to review both sides by slot and see the net gold you would pay or receive. Use WoW for item placement, money entry and acceptance. A change to a stack or item can flag the slot number even when only the first item fits in the summary. Check the full offer and accept in WoW.

## Open an addon with your controller

Open PadChat and choose AddOns above the letters. If a chat shortcut is already there, use Edit > AddOns. Aim the right stick at the icon and release to open it. The D-pad and Cross / A also work. L1 / R1 or LB / RB turns pages. Circle / B backs out. The full name and action are shown beneath the wheel.

The wheel finds launchers in loaded addons through the WoW addon compartment, minimap and DataBroker. PadChat also knows selected menu commands. Settings entries open the addon's options. The launcher for an addon may have a different action configured by its author or the player. Data packs, disabled addons and features with no independent launcher may have no entry. PadChat never enables an addon or guesses a command.

## Navigate the actual window

A recognised window gets a gold outline automatically when launched. Choose Navigate on the keyboard or in Edit to return to an open window. Other addons use their own controls.

PadChat can remember the last visible button for two minutes in the same addon window. Moving back across an uneven row returns to the previous control when it is still available. The gold outline follows the actual controls. Move with the D-pad and use Cross / A to click the highlighted button. A click has the same consequences as a left click, including actions such as posting a request. Check the selected button first. With the gold outline visible, press Circle / B to close Odd Jobs. A dropdown or price dialog closes first. Press again to close the window. If there is no outline, open PadChat and choose Navigate on the keyboard or under Edit. Other supported windows that register for Escape also show Close. Exit navigation leaves the window open. L1 / R1 or LB / RB changes windows when more than one is available. The regular PadChat shortcut exits navigation.

In Odd Jobs, select the note box to type or dictate. Apply returns to the form. For custom prices or other unsupported fields, use the addon's original input. Navigation stops for combat, trade, the Auction House or a disconnected controller.

Direct navigation targets standard controls in Odd Jobs, Craft Services, Gear Finder Classic, Gear Guide, GearQuest, OneForAll, Coinwarden, Forever Profit, Fishing Coach, Waylaid Helper, Keep or Toss, Herbsense, Dungeon Nav, RareScanner, Details options, HeadHunter, Grudgekeeper, Forever Dungeon Journal, AtlasLoot Classic and DBM options. Some windows, custom drawings, secure actions and controls with no standard click handler may still require a mouse.

## Messages and trade

When available, Messages or Edit > Messages previews the last three incoming whispers for the current conversation. Only plain text previews are shown. Some links or long messages may be omitted or shortened. Previews are held in memory for recent contacts and cleared on leaving the world or reloading. They are excluded from saved settings, drafts and reports.

Market > Sales > Sell check lists items from your bags. From Sales press Left once for Sell check and again for Listed. Choose an item to compare asking prices and see proceeds after the displayed fee. For commodities with a tracked cost, If sold compares proceeds with the next unit's cost. It is a projection. Last paid is historical and may cover a different variant. Open Sell in WoW to check eligibility and post. Open WoW's Auctions tab to refresh active listings. No purchase, cancellation or posting is performed by the comparison.

Bank counts in Recipes can include a location from your last visit. Main #2 means main bank slot 2. A plus means more stacks were seen. Revisit the bank if you move items. Trade review highlights an enchant change or removal after one has been seen. Always confirm the item, enchant and payment in WoW.

## Quick controls

Click the channel name above your draft to change conversations. On a controller, hold L1 / LB to open the channel wheel, or move up to Options and press Left to select the channel. Check the recipient before sending. When voice is enabled, the empty message area shows your voice shortcut.

In chat, type "looking", then tap R1 / RB and choose "for group". Tap Triangle / Y for a space or hold it for punctuation. When the gold cursor is visible, Triangle / Y fixes the nearest word instead. In the Friends and Battle.net whisper lists, Triangle / Y pins or unpins the highlighted contact. Quick messages remembers the last phrase you highlighted during this session.

When Retry voice appears, shorten your draft if needed. Choose Retry voice to append the missed words within two minutes. Check the text before you send. For other failures, choose Edit > More tools > Recover voice and follow the prompt.

Choose Edit > More tools > Voice & dictionary to turn on Draft commands. Say "delete last word" by itself, or say "new sentence" at the end of a draft. When Remember? appears after repeated corrections, Save correction + speech hint also gives the local speech helper a spelling hint after your next reload.

Open Options > Help > Voice diagnostics. Connections shows binding conflicts, device status and the last reply from the helper. Last block shows recent steps when available. Finish any transaction and save your work before a UI reload. After a disconnect, release the controls, reconnect the device, then press push-to-talk again. A named microphone must be available under the same name.

## Edit your text with the controller

Move up from the top keyboard row to highlight your text. Press Cross (A on Xbox) to show the gold cursor. Hold Left or Right to move through the text. With the cursor showing, tap L1 or R1 (LB or RB) to jump between words. The channel and menu shortcuts return when you leave the cursor. Up jumps to the start and Down to the end. Press Cross again to return to your last key, or hold push-to-talk to dictate at the cursor. In a chat message, press Triangle (Y on Xbox) at the cursor to correct the nearest word. Circle (B) cancels the move. To reach Options or Close, press Up from the highlighted text before starting the cursor.

Suggestions follow the cursor while you type. Choose one to complete a partial word without adding another space before existing punctuation. With the keyboard active, Triangle (Y) steps over an existing space in chat. Left, Right and Delete keep common accents, Japanese voicing marks and modern Korean syllables together.

If a dictated chat draft contains a recognised name mix-up such as “Whaling Caverns”, highlight Fix name to see the proposed spelling. Cross or A changes just that phrase. Undo fix restores the original. For a different word, use Edit > Fix word.

For a whole word, choose Fix word after dictating a chat draft, or open Edit > Fix word. Pick a word and choose a suggestion, type or dictate. Check the draft before choosing Send. Fix word can suggest spellings from friends, guild members, bag items and saved recipes. After the same correction twice, choose Remember? to review it. Keep this change only is selected by default. Saving a correction applies it to dictated drafts and, if direct chat corrections are enabled, shares the saved word pair with the local voice companion.

Chat starts a sentence with a capital letter. Tap Shift to reverse the case for one letter. Holding a direction speeds up movement on the keyboard. Repeated spaces and spaces before punctuation are tidied in ordinary chat.

Hold L1 (LB on Xbox) and choose Recent on the channel wheel. The default shortcut from the keyboard is R1 + Triangle (RB + Y). The number beside Recent counts available unfinished drafts. Drafts appear first, newest first. Choose one with Cross (A) to resume writing. Review the destination before sending. Changing channels in the keyboard keeps up to 12 other drafts in memory during this session. Only the active chat draft survives a reload. For an item link, invite or command, check the destination before you send.

If dictation fails, open Options > Help > Recover last voice message. Follow the prompt to retrieve the last available message from this helper session. Choose Add to draft to keep both pieces of text. Check chat for a possible duplicate before sending.

The controller shortcut appears in gold at the bottom of the keyboard. Press Options on PlayStation or Start on Xbox to use Send, Apply or Search while typing. In a mail address, Set To only fills the recipient. Check the destination or field first.

Tap Triangle (Y on Xbox) or choose Space to add a space. Options and Close are at the top. Choose Edit > More tools for channels, quick messages or an invite.

Edit > Select & copy works inside PadChat. More tools includes recent messages, spelling, settings and Clear draft. If you clear the draft by mistake, choose Undo.

## Auction House

Market prices use the backpack's gold, silver and copper icons in that order. Each number comes before its coin, including zeroes. Check the total before confirming a purchase.

Opening the Auction House leaves PadChat closed. A large green prompt in the centre of the screen shows your shortcut for three seconds, fading out at the end. On Buy, press your saved PadChat shortcut to open the auction wheel. Point the right stick at Market and release it to choose. You can also rotate with the D-pad and confirm with Cross / A. Circle / B cancels. Hold your voice shortcut and speak, or type. Review the name and press Options / Start to search. If a supported field is already focused, your shortcut edits that field directly.

Manual is the default. Under Options > Help > Auction keyboard, choose On Search if you also want selecting the Buy search box to open PadChat and D-pad Down on a stuck results heading to open results. Neither mode opens PadChat on entry. Hold Circle / B to reach the wheel while typing. Tap Circle / B to go back.

Choose Market to look up prices in PadChat. Type or dictate a name and choose Search. When a suggestion appears, hold Triangle / Y for half a second and release to finish the name or view matches. A quick tap adds a space. To use the game's own search box, choose WoW search on the Market keyboard, then Apply. Choose Search in WoW to run it.

To find a recipe by name, enter part of the name in Market and select Find recipe above the keys. This looks through loaded professions without starting an auction search. Circle / B returns to the matches.

The Market wheel has five choices. Start at the top and go clockwise through Market, Sales, Recent, Recipes and Bags. Market opens results after a search. R1 / RB returns to an available results list from the wheel. Triangle / Y opens shopping help. Recent shows the last observed listing and time for exact matches this session. Partial search terms use a search icon.

## Sales and purchases

Open the mailbox as usual before collecting items or gold. PadChat reads visible auction invoices without taking mail. Choose Sales on the wheel. Left / Right switches between Sales, Purchases, Overview, Listed and Sell check. You can also click the tabs. Overview starts with the last 30 days. Click the period or use L1 / R1 (LB / RB) to switch between 30 days, 7 days and 24 hours. Net gold change is gross sales minus auction fees and all purchases recorded in the period, including unsold stock. Profit on sold items deducts only the matched or manually entered costs of those sales, even when bought earlier. The count shows how many sales have known costs. Select the profit row with Up / Down to see the calculation. Periods start when PadChat first saw each receipt. Returned deposits are excluded and lost deposits are not tracked automatically.

Listed shows the last active listings reported this visit. Open WoW's Auctions tab to refresh them. The list cannot distinguish a cancelled listing from an expired one after it disappears. A missing listing never counts as income.

Each purchase gets a local PO number for this character. PadChat compares item ID, quantity, total copper and delivery timing with confirmed orders. Split deliveries must add up to the quantity and price. Purchases through WoW can also appear from buyer invoices. Identical letters are counted separately when visible together. There is no shared transaction ID. Identical mail replaced between checks can be missed.

PadChat assigns the oldest tracked materials first. It uses paid amounts from buyer invoices and known fixed recipes when it sees you craft. A partial sale uses only its share of the batch cost. Crafted means PadChat saw the craft. Resale means it matched bought stock. Inferred means a known recipe and paid ingredients fit but the craft was missed. These are accounting matches. WoW cannot identify which interchangeable units you used. Materials obtained elsewhere, missing invoices and past crafts may leave gaps. PadChat cannot reconstruct mail already collected.

Sales shows 30 days of gold received after auction fees, including receipts with no cost record. The bottom line shows gross sales, fees and profit coverage. For example, Profit 2/3 means that only two of the three receipts contributed to profit. A row marked Received has proceeds only. Sold counts without invoices, returned deposits and expired listing fees are excluded.

For a unique fixed recipe without a matched cost, PadChat estimates ingredient cost using your average recorded purchase prices where available, then the closest saved AH ingredient prices within 24 hours of seeing the receipt. Est. profit includes those comparisons. They stay separate from matched costs. Overview excludes estimates and shows Cost unknown when none of the sales have confirmed costs. Select a sale to enter a known total cost or leave the estimate alone. Matching starts with new invoices. History retains up to 500 receipts and 1,000 tracked lots per character for up to 30 days.

To make an optional adjustment, select a sale to review its total cost. An average purchase price suggestion, when shown, needs confirmation. Up / Down picks gold, silver or copper. Left / Right adjusts by one, shoulders by ten. Square / X resets the amount. Save total cost changes this sale only. Circle / B cancels.

## Bank and price history

Visit your personal bank to save its contents. A brief prompt shows your PadChat binding when a search field is available. Use that shortcut, type or dictate an item, then choose Apply to use the bank's own filter. The displayed value covers only items with observed asking prices from the past seven days. It excludes unpriced items. The bank snapshot excludes account and guild storage.

Set Crafts on each recipe you plan to make. At your personal bank, highlight a stack with the yellow arrow. PadChat shows the amount to collect and each recipe's share after counting bags and auction mail. Earlier plans have first claim. With the personal bank open, highlight a stack in the bank or your bags. Check the destination on the prompt. Press and release Square (Xbox X) to move the entire stack to the other side. Use WoW's split control for smaller amounts. PadChat shows how many to keep for crafting. It leaves dedicated controller shortcuts and account and guild banks alone.

Market remembers recent asking prices for this character, separating neutral and local auctions. It compares materials against the median of the last observed price on each of up to seven previous days. With no previous days, it can use an earlier observation from today at least 15 minutes apart. A new item needs a second observation. These are listings, so an actual sale can differ.

## Recipes and profit

Choose Recipes on the auction wheel. A long name appears below the rows when highlighted. Read the gold, silver and copper amounts beside their coins. A plus or minus shows whether the craft gains or loses money at the listed prices. From the first row press Up to browse all categories with Left and Right. Cross / A opens the highlighted category. Circle / B returns without changing it. Use Up and Down for recipes, L1 / R1 for pages and Square / X for another profession. Choose Options / Start to set crafts. Left / Right changes the count by one, L2 / R2 by ten. Cross / A saves the count and takes you to ingredients. Save zero to clear that recipe's count.

In Recipes, Have / Need checks the selected batch against your bags first. Other saved recipes do not subtract their ingredients from this preview or its cash profit. Bags cover shows how many crafts you can make from carried items. The combined shopping list and bank still share each stack across plans, so do not add up individual previews. Bank and Mail indicate supplies to collect. Highlight a material for the breakdown. PadChat uses saved personal bank counts, remaining auction mail and confirmed orders to reduce suggested purchases. Saved counts stop reducing an order after 24 hours or an incomplete scan. Revisit the bank and mailbox if stock changes. Review the quantity before paying.

Missing ingredients come first. The combined bank list assigns shared supplies to earlier plans first. Choose an ingredient to see listings. For eligible commodities, Check total requests a fresh quote for the shortfall. Review the quantity, cost and expiry. To spend gold, press Down to select Buy, then Cross / A to confirm. Circle / B returns to ingredients. Check your mail before buying more. PadChat blocks repeat orders of the same material in one visit.

Recipes checks missing prices in the open category automatically, starting with the selected recipe and the visible page. Use L2 / R2 to switch categories. Tap Square / X to change professions and stop the previous profession's check. Open a missing profession once in WoW to let PadChat learn its recipes.

Choose Check all or press Triangle / Y from either column to check the open profession. The same controls expand a category check or resume an interrupted check. Pressing again during a full check will leave it running. You can browse categories while it works. A disconnected controller no longer stops a price check. Leave Recipes to stop. Watch the count above the list and the status below it. Slow items get one retry after the other items.

PadChat saves recipe price levels for each character, profession and local or neutral market. Reopening Recipes restores the last prices and Top 5, including after a reload. With saved prices, opening All does not start a full scan. Choose Refresh all or press Triangle / Y to update the open profession. Previously checked prices stay visible while new ones arrive. Resume continues an interrupted check during this visit. A confirmed empty result replaces an older price. Failed requests leave the previous price and its original age intact. Always check live listings before buying or posting. The count checked includes recipes without usable listings. The priced count requires enough listings for one craft with a fixed yield. Each recipe row uses your chosen number of crafts. Material cost, AH sell price, auction fee and net profit stay below the ingredients. Move up or down through longer ingredient lists. Use the shoulder buttons or mouse wheel to jump a page.

Under Options > Appearance, PadChat UI size changes the keyboard, Market and settings. Move the slider with Left or Right, or drag with a mouse, to preview the text and see how many recipes and ingredients fit. Choose Use size to apply it to the settings preview. Smaller sizes show more rows in Market, auction results, friends, linked items and other long lists. Normal (100%) usually shows seven recipes and five ingredients. Use Save & reload to keep changes. Top 5 compares one craft.

In Market Recipes, click the profession heading or press Square / X to switch professions. Click in Filter recipes and type to filter immediately. Enter leaves the matches open. Escape clears them. Highlight Filter recipes and press Cross / A to type. To dictate from Recipes with the matching Windows helper, hold Square / X, wait for the green microphone cue, speak and release. Review the words and choose Filter. The helper checks the colours of the centre voice indicator during a hold and requires a fresh recipe destination. No screen image is stored. Your usual push-to-talk shortcut also works. Options / Start or Filter shows the closest names first across this profession. Clear or Circle / B from the recipe list restores the previous category.

Search AH follows the highlighted recipe. Press Left, then Cross / A to see Auction House listings for the finished item. With Search AH selected, Up and Down change the recipe. With a mouse, click a recipe, then Search AH beside it. Circle / B returns from results. Press Cross / A or Right on the recipe to see ingredients. From Search AH, Left again goes to Bags.

Top 5 includes profitable recipes in the open profession. The default is Best investment, which ranks by net profit divided by ingredient cost. A 50% return means 50 silver profit for each gold spent on ingredients. Profit per craft ranks by net coins earned. Highest margin ranks by net profit divided by the sale price. All three use one craft and deduct the auction fee. The percentage alongside the ranking is return on cost for Best investment and sale margin for the other two.

The last button on the Crafts row changes the ranking for this character. From the first recipe press Up twice, then Left once. Press Cross / A to cycle and Circle / B to return. No new price check is needed. Highlight the ranking button and press Triangle / Y to view Top 5, or right-click it with the mouse. The age shown uses the oldest price in the calculation. Each profession saves up to 1,024 items per market and the cheapest 64 price levels per item. Refresh for larger quantities if prompted. Listings from a shared auction snapshot can include your own auctions and group variants by item ID. Verify the exact item before trading.

Below Top 5, Your top seller ranks products by the number of units this character sold, using sold auctions PadChat saw in the last 30 days (up to 1,000 records). Check your Auctions tab to load your own sales. PadChat only counts sales WoW reports as sold. If a fresh matching Wowfah Sync list is already available, Top seller / Est. per day instead shows the highest estimated daily sales among covered products in this profession. This optional figure never changes prices or profit.

When you have materials, Cash cost includes tracked purchases and the listed cost of missing supplies. Cash profit shows the estimated proceeds after that cost and the displayed fee. Existing stock in bags or the personal bank with no purchase record counts as zero additional spending. Identical items use the oldest tracked costs first. Pending purchases of the same item use their average price. Refresh your bank and mail counts after moving supplies. This preview leaves the Sales ledger unchanged.

The Buy all column and Top 5 compare recipes at full market cost. Profit uses the lowest listed unit price for the output times the number produced, less the auction fee and the cost of buying all required ingredients at the available price tiers, including materials in your bags. Margin is profit after the sale cut divided by gross sale value. PadChat checks the auctioneer and location each visit. Faction houses take 5% and neutral Blackwater takes 15%. If the location is unknown, PadChat marks its 5% assumption. Longer listings increase the up-front deposit. A successful sale returns that deposit. Listings can change and sales are not guaranteed. Lost deposits and relisting costs are excluded. Price scans never buy or post items.

For View prices, Cross / A opens the item's price page in WoW. If a listing changes, refresh with Triangle / Y and review it again. Use Up / Down for items and L1 / R1 for pages.

Opening the Auction House puts your existing chat draft or settings aside. Reopen PadChat to continue. If you were editing spelling hints, return to Edit hints before saving.

Finish at the Auction House before saving settings or reloading. If a popup or a window change interrupts a button press, release it and press again in the new window.

Select a supported field and use your PadChat shortcut. On Sell, check the heading for Buyout, Starting bid or Price per item and the currency unit. Apply changes only the selected value. Use WoW to review and post. Auctionator Shopping and Cancelling support their item filters while the tab is visible. Applying a filter never selects a listing for cancellation.

If you switch auction pages, change the item or open a confirmation while editing, select the field again before applying a new value. Always review quantities and prices in WoW.

Keep the same field selected until dictation finishes. If you open PadChat settings mid-message, check for unsent text, then start a fresh recording. Opening or closing the Auction House can cancel a pending whisper. Check the conversation before starting a fresh message.

When leaving the Auction House, let WoW return control before opening PadChat or holding push-to-talk. If a shortcut was pressed during that change, release it and try again. You can still edit a search box in a different window once WoW has selected it.

Select Search in PadChat before dictating an item. While the Auction House is visible, dictation without a selected field cannot fall back to sending to the last chat channel. Close the Auction House before starting a new voice chat message. If the window changes mid-message, check the destination and start again.

## If the microphone changes

Select Follow Windows default if you regularly switch headsets. If you chose a specific microphone and Windows renamed it, open /padchat voice, choose its current name, save and reload. Release push-to-talk and try the mic test again. PadChat never silently switches a pinned input to another microphone.

## Controller and channel wheel

In Options > Controls, choose Voice controller and Save & reload UI. Auto uses companion detection. PS5 DualSense, PS4 DualShock 4 and Xbox / XInput restrict voice to that input type. Pick the type Windows sees. If two controllers of the chosen type are connected, disconnect one for voice. WoW keeps its own gameplay bindings.

On the channel wheel, point with the right stick or rotate with the D-pad. Cross / A chooses the destination. Circle / B goes back. Changing conversations parks ordinary chat drafts in Recent for this session.

## Shortcuts while typing in chat

Tap L1 / LB to cycle channels. Hold it for 0.4 seconds to open the channel wheel. Point with the right stick, then choose with Cross / A or back out with Circle / B. Releasing the shoulder does not choose a channel.

Tap R1 / RB for words. Hold it to see your menu shortcuts, then press one button.

- D-pad Left opens Friends and Right opens Battle.net.
- D-pad Up opens bag items and Down opens quick messages.
- Square / X opens Edit and Triangle / Y opens recent conversations.

Choose Options > Controls > Extra shortcuts > Keyboard combos to change these six menus, switch the shortcuts off or restore defaults. Changes save immediately. Reserved controls remain unavailable. Opening a menu keeps your draft. Choose Send yourself. Field entry, quantity adjustment and the six WoW shortcut slots keep their separate controls.

## Whisper from Trade chat

Click a player's name. If you already typed a draft in WoW, finish it there. For an empty Tell, press Esc and open PadChat. If Confirm whisper appears, choose the player's name with Cross / A. Check the name in PadChat before typing or dictating, then choose Send.

If WoW closes an empty Tell during the switch, open PadChat within six seconds and confirm the name. If the name has disappeared, hold L1 / LB, choose Whisper and look for From chat. An empty character whisper can appear there for up to a minute. You can also type just the full character name, open the same wheel and choose Whisper, then Use typed name. Check the recipient before writing your message.

## Trading an enchant

Put the weapon in your bottom Will Not Be Traded slot. The six regular slots give items away. Use WoW to enter any agreed fee. Review the enchant, both offers and the final confirmation in WoW. PadChat pauses keyboard entry and dictation during a trade. Start a fresh recording after closing it. If a trade interrupted Options, reopen Options to continue your unsaved changes.

If a trade or popup interrupted your Buy search, reopen the PadChat keyboard within two minutes on the same visit. PadChat restores the unfinished search if the original field is unchanged. Review the text and choose Search or Apply yourself. Closing the Auction House discards the interrupted search.

The trade reminder shows your partner, coin offers, enchant and a short item summary when available. Changed flags revised coin offers. Check all slots in WoW. It stays up for eight seconds. Use your PadChat shortcut to check the offers again while Trade is open. Compare with WoW before accepting.

After closing Trade, look for Whisper trader on the empty chat keyboard or under Whisper on the chat wheel. The name is available for two minutes, including after a cancelled trade. Choose the player and check the destination before writing.

## Party, raid and instance chat

On an empty chat keyboard, choose Group in the top row. Choose a channel to address the group or a character to whisper privately. In a raid, Party goes to your subgroup. The leader appears first among the available players. Highlight a player for their role and raid subgroup when available. Check the audience below the list before choosing a channel. In an instance group, you can also choose Group on the channel wheel. Check the heading before sending.

## Whisper a dungeon leader before joining

Select a group in Group Finder and leave Browse open. Open the PadChat keyboard. Tap R1 / RB to reach Leader, then press Cross / A. Choose the leader's name. If no group is selected, pick a name from the current listings. Hold push-to-talk to draft your message or type it. Check the whisper destination and choose Send. You can start the conversation yourself.

If the name is unavailable, check the listing and choose Refresh leaders. PadChat can only use names WoW makes available. You can also hold L1 / LB and choose Whisper from the wheel.

## Inspect and link bag items

Open Items on the PadChat keyboard (default R1 / RB + D-pad Up). WoW handles the Triangle / Y bag menu. With a PadChat draft open you can also Shift-click a bag item using a keyboard and mouse. Browse the icons with the D-pad or mouse for the WoW bag tooltip. Use L1 / R1 or LB / RB to change pages. Cross / A links the selected item. Choose Send yourself.

Links require a WoW channel or character whisper in PadChat. If a Battle.net conversation is selected, check the destination before sending. Closing PadChat removes links and keeps your text.

## Mail to a friend

On Send Mail, select To and open PadChat, or choose Mail To on the chat keyboard. Tap R1 / RB or choose Friends. Pick a WoW friend, including offline characters, or an available Battle.net friend's WoW character. The list uses character names for mail, never BattleTags. If To already contains a different address, check the replacement and choose Set To. Names is still available for editing a name or choosing a recent whisper.

If a Battle.net character is marked check realm, verify or edit the address and choose Set To. Unavailable entries can be selected to refresh the list.

When To is empty, choosing a verified friend continues to Subject if available. If you enter a name yourself, choose Next: Subject. Choose Next: Body to fill the subject and write the message. Choose Apply to finish the body. To edit just one field, select it in WoW and open PadChat. Use Set To or Apply to fill just that field.

Choose Send Money or C.O.D. in WoW before editing a mail amount. Check who pays, the recipient, attachments and the total in WoW before sending. WoW decides whether the address can receive mail. PadChat never sends mail.

## Controller battery

Look at the top right of the screen or beside the keyboard title. Four bars mean high, three medium, two low and one critical. A plug means WoW reports a wired controller. A question mark means the level is unavailable. Streamed or virtual controllers may report either. A disconnected controller hides the icon.

Choose Always, Low only or Off in Options > Appearance and save. PadChat shows a local warning at low and critical levels when enabled. Use /pc battery to check the current reading. The Windows voice companion is not required for this feature.




## Choose how to send

New setups use Review first. Speak, release and check the words, then press push-to-talk again. Escape cancels. Existing saved choices are kept. Options > Voice also offers Send on release and Draft in PadChat. Draft mode requires the keyboard outside combat. Choose Send yourself. For controller chat, finish editing in WoW first and select a destination in PadChat before speaking.

Choose Edit > More tools > Invite. Select the recipient and confirm with Send. “Invite me” is ordinary chat with this helper. For repeated mistakes, select the wrong word in a draft, replace it and remember the correction under Edit > More tools > Voice & dictionary. Under Voice > Words & corrections choose Use in chat too, then Save and reload. English whole-word corrections apply before direct chat review. Save and reload again after changing the dictionary. Corrections leave field inputs, numbers and recipient addresses alone.

## Privacy and limitations

For recipe dictation, while the game is in front and the recipe button is held, the Windows helper checks a single 193-pixel line across the middle of the client for the PadChat signal. It discards the pixels immediately. The helper requires confirmation of the recipe destination before starting that recording.

Sales and purchase history uses available auction invoices. Overview separates money received, purchases and profit on sales with known costs. A cash balance includes purchases you may still have in inventory. Unknown costs and estimates cannot establish actual profit.

Speech recognition runs locally. The helper uses Windows clipboard text and simulated shortcuts to communicate with the addon. Clipboard managers and clipboard history may retain data. Copy plain text before using voice if an image, file or formatted document is on the clipboard. Voice review still uses the handoff. The keyboard works without the helper. No claim of Blizzard approval is made.

During combat WoW can still open ping on L2 + R3. Use an unused combination if needed. Confirm purchases, auction posts and mail yourself. In-game testing on physical controllers is pending. Report issues at https://github.com/JEMPAS-FORGE/PadChat/issues with the redacted report from Help > Voice diagnostics > Copy diagnostics. Do not include private messages or account names.
