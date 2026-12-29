-- A fresh Lua environment per test run. The UI engine itself is absent.
function noop() end
function yes() return true end
function no() return false end
function CreateFromMixins(...) local t={} for i=1,select('#',...) do for k,v in pairs(select(i,...)) do t[k]=v end end return t end
function CreateAndInitFromMixin(m,...) local obj=CreateFromMixins(m);obj:Init(...);return obj end
function GenerateClosure(f,...)
 local p={...}
 return function(...) local a={unpack(p)}; for i=1,select('#',...) do a[#a+1]=select(i,...) end;return f(unpack(a)) end
end
function table.wipe(t) for k in pairs(t) do t[k]=nil end end
function tIndexOf(t,v) for i,x in ipairs(t) do if x==v then return i end end end
function tContains(t,v) return tIndexOf(t,v)~=nil end
table.contains=tContains
function CreateVector2D(x,y)
 return {x=x,y=y,GetLength=function(v)return math.sqrt(v.x*v.x+v.y*v.y)end,
 Normalize=function(v)local len=v:GetLength();if len>0 then v.x=v.x/len;v.y=v.y/len end;return v end}
end
function Vector2D_CalculateAngleBetween(x,y,u,v) return math.atan2(x*v-y*u,x*u+y*v) end
function GetScaledCenter(f) return f:GetCenter() end
InGlue=no;GetAppropriateTopLevelParent=noop;GetCursorInfo=noop;SpellCanTargetItem=no
issecure=yes;securecallfunction=function(fn,...)return fn(...)end
C_RestrictedActions={IsAddOnRestrictionActive=no};Enum=Enum or {};Enum.AddOnRestrictionType={Combat=1}
local proxy={RegisterKey=noop,WrapFunction=function(_,f)return f end,SecureCallOptionalFunction=function(t,k,...) if t and t[k] then t[k](...);return true end end}
function import(name) if name=='.Utility' then return navUtility end;return proxy end
InputUtil={RegisterForInterfaceTransitions=noop,RegisterGamepadInit=noop,RegisterGamepadUninit=noop,IsGamepadUIEnabled=yes,RegisterForHighPrioInterfaceTransitions=noop}
CallbackRegistryMixin={GenerateCallbackEvents=noop,TriggerEvent=noop}
EventRegistry={RegisterCallback=noop,RegisterFrameEventAndCallback=noop,TriggerEvent=noop}
GamepadRadial={Hide=noop};GamepadPopupHandler={Init=noop,visiblePopups={},UpdateVisiblePopups=noop}
GamepadMode={PopupHandler=GamepadPopupHandler,IsTargetingModifierDown=no}
GamepadScrollBarHint={Hide=noop};Menu={IsMenuProxy=no}
C_GamePad={GetDeviceMappedState=function()return {stickCount=0,buttons={}} end,GetActiveDeviceID=function()return 1 end}
GAMEPAD_MOD_LEFT='SHIFT';GAMEPAD_MOD_RIGHT='CTRL';GAMEPAD_MOD_LEFT_AND_RIGHT='CTRL-SHIFT'
GAMEPAD_DPAD_TOP='PADDUP';GAMEPAD_DPAD_BOTTOM='PADDDOWN';GAMEPAD_DPAD_LEFT='PADDLEFT';GAMEPAD_DPAD_RIGHT='PADDRIGHT'
GAMEPAD_TRIGGER_LEFT='PADLTRIGGER';GAMEPAD_TRIGGER_RIGHT='PADRTRIGGER'
GAMEPAD_FACE_BOTTOM='PAD1';GAMEPAD_FACE_RIGHT='PAD2';GAMEPAD_FACE_LEFT='PAD3';GAMEPAD_FACE_TOP='PAD4'
GAMEPAD_STICK_LEFT='Movement';GAMEPAD_STICK_RIGHT='Camera'
GAMEPAD_BUTTON_ANY_DOWN_OR_UP={'AnyDown','AnyUp'};GAMEPAD_BUTTON_ANY_DOWN={'AnyDown'}
local virtual,active={},{}
local create=CreateFrame
GamepadSharedUtility={BindingStack={},CreateDownClickButton=function(n,owner)
 local b=create('Button',n,owner);virtual[n]=b;return b
end}
keyboardWrites=0
local function install(owner,_,key,target)
 if owner==UIParent then active[key]=target
 elseif owner==P.keyboardOwner then keyboardWrites=keyboardWrites+1 end
end
SetOverrideBinding=install;SetOverrideBindingClick=install
function press(k,down)
 local target=virtual[active[k]]
 assert(target and target.scripts.OnClick,'no active binding '..k)
 target.scripts.OnClick(target,'LeftButton',down)
end
function tapNative(k) press(k,true);if k:match('^PADD') then press(k,false) end end
function nativeHeld(t) return active[t] end

C_GamePad.SetAllowHoverEventsWithFreeLook=noop;GamepadRadial.IsShown=no

