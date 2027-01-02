"""Real draft handling and profile selection with simulated controller input."""
from pathlib import Path
test=Path(__file__).with_name('test-voice-polish.py')
env={'__file__':str(test)}
exec(test.read_text(encoding='utf8').split("print('Voice polish')")[0],env)
l=env['addon']()
l.execute("P:Open();P:SetText('Ready!')")
env['stage'](l,'Meet me in ore grommet, then iron forge.')
env['commit'](l,'ISSUED')
l.execute(r"""
local function accept() P:Act('suggest'); P:Act('right'); P:Act('select') end
local m=P.model
assert(m.voiceUndo.nameFix.name=='Orgrimmar')
assert(m.text=='Ready! Meet me in ore grommet, then iron forge.')
accept(); assert(m.text=='Ready! Meet me in Orgrimmar, then iron forge.',m.text)
accept(); assert(m.text=='Ready! Meet me in Orgrimmar, then Ironforge.',m.text)
P:Act('suggest');P:Act('select');assert(m.text=='Ready! Meet me in Orgrimmar, then iron forge.')
local function check(input,draft,fixed)
 P:SetText('');assert(P:DraftPhrase(input));assert(m.text==draft,m.text)
 if fixed then
  assert(m.voiceUndo.nameFix,input)
  P:AcceptNameFix();assert(m.text==fixed,m.text)
 else assert(not m.voiceUndo.nameFix,input) end
 assert(#sent==0 and P.open)
end
local function offer(input,want) check(input,input,want) end
local function literal(input) check(input,input) end
check('Truid.','Druid.')
check('The Fearl Druid is waiting in Orgrimor.', 'The Feral Druid is waiting in Orgrimor.', 'The Feral Druid is waiting in Orgrimmar.')
offer('I need a rope for Scarlet Monastery.', 'I need a Rogue for Scarlet Monastery.')
check('Do we have time to run razor-vendowns?', 'Do we have time to run Razorfen Downs?')
check('Our shaman needs a monopotion.', 'Our shaman needs a Mana Potion.')
check('Who wants to run Zolforak?', "Who wants to run Zul'Farrak?")
literal('I need a rope for climbing.')
check('We still need a rogue for shadow fankeep.', 'We still need a rogue for Shadowfang Keep.')
offer('We are going to sell for rock after lunch.', "We are going to Zul'Farrak after lunch.")
check('The inn in Strangle Thorne Vale.', 'The inn in Stranglethorn Vale.')
offer('Our resto drew wood is here.', 'Our resto Druid is here.')
literal('I drew wood in pencil.')
literal('What can I sell for rock bottom prices?')
offer('Need a rope for Blackrock Depths.', 'Need a Rogue for Blackrock Depths.')
check('Use Intervate on the priest.','Use Innervate on the priest.')
check('Fural Druid or balance drew it?','Feral Druid or Balance Druid?')
check('I play a resto  drew it.','I play a Resto Druid.')
check('Truid, restoration drew it, night elf drew it and a dreWid.','Druid, Restoration Druid, Night Elf Druid and a Druid.')
check('Is the tour and drew it online?','Is the Tauren Druid online?')
check('Try Fane Death.','Try Feign Death.')
offer('Ask the drew it to heal.','Ask the Druid to heal.')
offer('Tell the rope to use Sap.','Tell the Rogue to use Sap.')
offer('In bare form?','In Bear Form?')
offer('Can you battle rest the tank?','Can you Battle Rez the tank?')
offer('Cast fairy fire.','Cast Faerie Fire.')
offer('Looking for d p s.','Looking for DPS.')
offer('Need night scape head band.','Need Nightscape Headband.')
offer('Can I buy heart seeker?','Can I buy Heartseeker?')
offer('Trade me shadoweaveboots.','Trade me Shadoweave Boots.')
local locale=GetLocale
GetLocale=function() return 'deDE' end
literal('Need night scape head band.')
GetLocale=locale
P:SetText('Shadweave')
P:FixWords(nil,0)
local choice=false
for _,entry in ipairs(m.fix.choices) do if entry.replacement=='Shadoweave' then choice=true end end
assert(choice);P:Act('close')
for _,body in ipairs({
 'I drew it yesterday.', 'She drew it by hand.', 'We drew it on the board.', 'It took a while but I drew it.',
 'I need some rest before dinner.', 'I saw a droid on television.', 'That dryad is friendly.',
 'They asked for rouge.', 'Do not touch the rope.', 'Feral, drew it.', 'Resto drew it-Realm',
 'Truid-Realm','Truid123','the_truid','éTruid', 'truid@example.com','https://example.com/Truid','Truid#1234',
 'I rolled a Druid.','Please invite the warrior, rogue and priest.', 'Nightscape Headband',
 'I am selling a Bronze Warhammer.', 'Mithril Warhammer', 'Chipped Quarterstaff', "Winter's Bite",
 'Darkrune Breastplate', 'Plans: Darkrune Gauntlets', "Recipe: Elixir of Ogre's Strength", 'Whirlwind Warhammer'
}) do literal(body) end
local pref=P.db.voiceOptions
do
 local previous,enabled=P.speakers,pref.autoHints
 pref.autoHints=true
 P.speakers={{name='Silverthorn-Realm',untilTime=GetTime()+60},{name='Ironbark-Realm',untilTime=GetTime()+60}}
 offer('Could you invite Silverthurn to the party?', 'Could you invite Silverthorn to the party?')
 offer('Please whisper iron bark about the raid.', 'Please whisper Ironbark about the raid.')
 literal('I need more iron bark.')
 literal('Invite Silverthorn to the party.')
 literal('Invite Silverthurn-Realm.')
 literal('Invite, Silverthurn.')
 P.speakers[3]={name='Moonwhisper-Realm',untilTime=GetTime()+60}
 offer('Whisper, moon whisper after we finish.', 'Whisper, Moonwhisper after we finish.')
 offer('Whisper, moon, whisper after we finish.', 'Whisper, Moonwhisper after we finish.')
 literal('Whisper, moon, whispr after we finish.')
 literal('Whisper, moon. Whisper after we finish.')
 P.speakers[4]={name='Moonwhisper-Other',untilTime=GetTime()+60}
 literal('Whisper, moon, whisper after we finish.')
 P.speakers[4]=nil
 P.speakers[3]={name='Silverthorm-Realm',untilTime=GetTime()+60}
 literal('Ask Silverthorm about the raid.')
 P.speakers[3]={name='Silvertharn-Realm',untilTime=GetTime()+60}
 literal('Ask Silverthurn about the raid.')
 P.speakers[3]=nil;pref.autoHints=false
 literal('Ask Silverthurn about the raid.')
 pref.autoHints=true;P.speakers[1].untilTime=GetTime()
 literal('Ask Silverthurn about the raid.')
 P.speakers,pref.autoHints=previous,enabled
end
check('Can I get a summon to the dead mines?', 'Can I get a summon to the Deadmines?')
check('Need a healer for Whaling Caverns.', 'Need a healer for Wailing Caverns.')
check('Meet outside or grimmer.', 'Meet outside Orgrimmar.')
offer('The dead minds of the past.', 'The Deadmines of the past.')
offer('Whisper Zolforak please.', "Whisper Zul'Farrak please.")
check('Run Zolforak-Realm.', 'Run Zolforak-Realm.')
check('Run, Zolforak.', 'Run, Zolforak.', "Run, Zul'Farrak.")
pref.wowWords='suggest'
offer('We are running shadow fang keep.', 'We are running Shadowfang Keep.')
offer('Make a monopotion.', 'Make a Mana Potion.')
offer('A feral drew it.','A Feral Druid.')
offer('A Truid.','A Druid.')
pref.wowWords='off'
literal('A feral drew it, Truid and night scape head band.')
pref.wowWords='auto'
P:Studio().dictionary.truid='TruidName'
P:Studio().dictionary.heard='drew'
check('Truid and feral heard it','TruidName and feral drew it')
P:Studio().dictionary.heard=nil;P:Studio().dictionary.truid=nil
P:SetText('');assert(P:ChooseRoute('WHISPER','Nova-Moon'));m=P.model
assert(P:DraftPhrase('Can the Fural Druid heal?') and P:GetText()=='Can the Feral Druid heal?')
assert(P:VoiceDestination()=='/w Nova-Moon' and #sent==0)
P:Act('suggest');P:Act('select');assert(P:GetText()=='' and #sent==0)
local words={}
pref.wowDirect=nil;P:WarcraftChatWords(words,{});assert(#words==0)
pref.wowDirect=true;P:WarcraftChatWords(words,{truid='Mine'})
local list=table.concat(words,',')
assert(#words<=60 and list:find('intervate=Innervate') and not list:find('truid=') and not list:find('drew it'))
pref.wowDirect=nil
check('Orgramma and Sungras, then Skullomance.','Orgrimmar and Sungrass, then Scholomance.')
offer('A portal to ore grimmer?','A portal to Orgrimmar?')
offer('Meet me an ore groomer.','Meet me in Orgrimmar.')
offer('Can we meet an Orgrimmar near the bank?','Can we meet in Orgrimmar near the bank?')
offer('Flying FROM  ore grammar now.','Flying FROM  Orgrimmar now.')
offer('Café in ore groomer.','Café in Orgrimmar.')
offer('Meet me and Urotar outside.','Meet me in Durotar outside.')
offer('I need sung-rass.','I need Sungrass.')
offer('A stack of sungres.','A stack of Sungrass.')
offer('Wait for you an ore grimmer by the mailbox.','Wait for you in Orgrimmar by the mailbox.')
offer('Can I buy sungress?','Can I buy Sungrass?')
check('Going to Scolomance','Going to Scholomance')
offer('My heartstone in ore groomer.','My Hearthstone in ore groomer.')
offer('Tank for Blackrock Devs?','Tank for Blackrock Depths?')
offer('Upper black rock spire','Upper Blackrock Spire')
offer('I have a crystal vile.','I have a Crystal Vial.')
offer('Wind fury totem','Windfury Totem')
offer('Blessing of mite','Blessing of Might')
for _,text in ipairs({
 'Call the vet or groomer.', 'I need an ore groomer.', 'This ore grammar example.',
 'Can I meet an Orgrimmar guard?', 'Do I speak to Orgrim or Thrall?', 'I met Orgrim Doomhammer.',
 'Send it to Sungras-Realm', 'in ore groomer-Realm', 'Orgramma123','éOrgramma', 'in, ore groomer',
 'Sungras@example.com', 'Go to ore groomers', 'See https://Sungras', 'Orgramma#1234'
}) do literal(text) end
local opt=P.db.voiceOptions
opt.wowWords='suggest';offer('Sungras and herbs','Sungrass and herbs')
opt.wowWords='off';literal('Sungras in ore groomer')
opt.wowWords='auto'
P:Studio().dictionary.sungras='Personal'
P:Studio().dictionary.pet='groomer'
check('Sungras in ore groomer','Personal in ore groomer')
P:Studio().dictionary.sungras=nil
P:Studio().dictionary.pet=nil
P:SetText('/w Orgramma');assert(P:DraftPhrase('Sungras in ore groomer'))
assert(m.text=='/w Orgramma Sungras in ore groomer' and not m.voiceUndo.nameFix)
P:SetText('Meet me in');assert(P:DraftPhrase('ore groomer'));assert(not m.voiceUndo.nameFix)
local count,aliases=P:WarcraftWordCount()
assert(count>2100 and aliases>2000)
local labels={}
for _,pack in ipairs(P:WarcraftHintPacks({})) do
 local n,total=P:HintBudget(pack.value)
 assert(n==total and not labels[pack.label] and P:ValidVoiceWords(pack.value),pack.label)
 labels[pack.label]=true
end
assert(labels['Quest and travel'] and labels['Auction supplies'] and labels['Paladin auras'])
for _,label in ipairs({'Classes','Druid','Shaman','Mage','Hunter','Warrior','Priest','Paladin','Rogue','Warlock','Races','Group finder'}) do assert(labels[label],label) end
print('WoW vocabulary',count,aliases)
""")
l=env['addon']()
l.execute("""
local function hint(expected) assert(P:SpeechHintProfile('SAY')==expected,expected) end
local function panel() return {IsVisible=function() return true end} end
local v=P.db.voiceOptions
v.vocabulary='MyRealm';v.autoHints=true
function GetRealZoneText() return 'Orgrimmar' end
hint('Quest')
P:Open();P:PrepareVoiceProbe()
local marker=P.pttBox:GetText()
assert(P.lastSpeechHints=='Quest' and not marker:find('Orgrimmar') and #sent==0)
P:PTTReleaseFocus();P:AbortDirectVoice()
P.searchField={number=true};hint('Number')
P.searchField={label='Auction House'};hint('Trade')
P.searchField={label='Settings'};hint('Manual');P.searchField=nil
function IsInInstance() return true,'raid' end
hint('Dungeon')
TradeSkillFrame=panel();hint('Trade')
v.autoHints=false;hint('Manual')
TradeSkillFrame=nil;v.autoHints=true;IsInInstance=nil
function GetRealZoneText() return 'Feralas' end
hint('General')
TaxiFrame=panel();hint('Quest');TaxiFrame=nil
WorldMapFrame=panel();hint('Quest');WorldMapFrame=nil
function GetRealZoneText() error('not readable') end
hint('General')
function GetRealZoneText() return 'Stormwind City' end
function issecretvalue(v) return v=='Stormwind City' end
hint('General')
assert(v.vocabulary=='MyRealm' and #sent==0)
""")
print('PASS context, controller, undo, word boundaries, personal vocabulary and profiles')
