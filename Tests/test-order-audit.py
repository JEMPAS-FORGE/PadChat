"""Test callbacks around the last review, with a simulated order API only."""
from pathlib import Path
src=Path(__file__).with_name('test-market-order.py')
g={'__file__':str(src)}
exec(compile(src.read_text().split('\ncases={')[0],str(src),'exec'),g)
pre=g['g']['g']['env']['prefix']+g['setup']
cases={
 'other quote':'api.StartCommoditiesPurchase(3,1)',
 'changed bags':'stock[2]=3',
 'expired':'left=0',
 'gold changed':'money=0',
 'foreign focus':"focus=native('private')",
 'trade':"event('TRADE_SHOW')",
 'popup':'StaticPopup1={IsVisible=visible}',
 'user closed':'visit("CLOSED")',
 'lost controller':"event('GAME_PAD_DISCONNECTED')",
 'unknown gold':'money=nil',
 'new price':"event('COMMODITY_PRICE_UPDATED',15,45)",
 'stale success':"event('COMMODITY_PURCHASE_SUCCEEDED')",
 'unreadable gold':'money=999999;issecretvalue=function(v)return v==999999 end',
}
failed=[]
for name,callback in cases.items():
 script=pre+"""
choose()
local attemptsToConfirm=0
function api.ConfirmCommoditiesPurchase() attemptsToConfirm=attemptsToConfirm+1 end
local orig=P.DrawTools
local ran=false
function P:DrawTools(...)
 orig(self,...)
 if not ran and self.order and self.order.state=='pending' then
  ran=true
  """+callback+"""
 end
end
hit('PAD1')
assert(ran and attemptsToConfirm==0 and not (P.ordered and P.ordered[2]) and #sent==initial and #deliveries==0)
"""+'""")'
 try:exec(compile(script,str(src),'exec'),{'__file__':str(src)})
 except Exception as e:failed.append((name,str(e).splitlines()[0]))
for name,msg in failed:print("FAIL",name,msg)
print("RESULT",len(cases)-len(failed),len(cases))
assert not failed

