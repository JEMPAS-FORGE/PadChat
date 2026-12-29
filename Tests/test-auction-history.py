"""Retain AH context across visits and repeated blocks without raw input or changing recovery."""
from pathlib import Path
src=Path(__file__).with_name('test-auction-handoff.py')
body=src.read_text(encoding='utf8').split('assert(#sent==sentBefore)')[0]
body+="""
local hist=P.db.blockedHistory
assert(hist[1].source==P.db.lastBlockedSource and hist[1].context=='auction exit' and not hist[1].paused)
for i=1,32 do
 o.scripts.OnEvent(o,'ADDON_ACTION_FORBIDDEN','PadChat','Second() private input')
end
assert(#hist==24 and hist[24].paused and hist[24].action=='Second()')
assert(P.db.lastBlockedAction=='SetPreferredGamepadInteractTarget()')
P:InitDB()
assert(#P.db.blockedHistory==24)
for i=1,65 do event('AUCTION_HOUSE_SHOW');event('AUCTION_HOUSE_CLOSED') end
event('AUCTION_HOUSE_SHOW')
P:TraceAuctionField('search-editor');P:TraceAuctionField('voice-probe')
P:TraceAuctionField('private input');P:TraceAuctionField('fill')
event('AUCTION_HOUSE_CLOSED')
local t=P.db.auctionTrace
assert(#t==96 and t[96].event=='close' and t[95].event=='fill' and t[94].event=='voice-probe' and t[93].event=='search-editor')
assert(#sent==sentBefore)
\"\"\"
"""
exec(compile(body+src.read_text(encoding='utf8').split('assert(#sent==sentBefore)')[1].split('\n',2)[2],str(src),'exec'),{'__file__':str(src)})
