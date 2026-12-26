local buttons,queue={},{}
local function obj(o)
    o=o or {}
    function o:IsValid() return not self.dead end
    o.GetFullName=o.GetFullName or function() return "/Engine/Transient.Game" end
    function o:IsVisible() return true end
    function o:GetAddress() return 11 end
    function o:IsA() return true end
    function o:GetRenderOpacity() return self.Opacity or 1 end
    function o:GetVisibility() return self.Visibility or 0 end
    function o:GetRenderTransformAngle() return self.RenderTransformAngle or 0 end
    function o:GetParent() return nil end
    function o:AddChildToCanvas(child)
        assert(not child.slot)
        child.slot=obj()
        return child.slot
    end
    function o:AddToViewport() self.added=true end
    function o:RemoveFromParent() self.removed=true end
    for _,id in ipairs({"SetRenderTransformAngle","SetVisibility","SetSize","SetAnchors","SetAlignment","SetPosition","SetZOrder","SetRenderOpacity","SetBrushFromTexture","SetClipping","SetRenderTranslation","SetRenderScale","SetPositionInViewport","SetAlignmentInViewport","SetRenderTransformPivot","SetDesiredSizeInViewport"}) do
        o[id]=function(self,v) self[id:sub(4)]=v if id=="SetBrushFromTexture" then self.Brush=v end end
    end
    return o
end
local function n(v) return {ToString=function()return v end} end
local function array(values)
    return {ForEach=function(_,fn) for i,item in ipairs(values) do fn(i,{get=function()return item end}) end end}
end
local entered=true
local tex=obj{Blueprint_GetSizeX=function()return 4096 end,Blueprint_GetSizeY=function()return 2048 end}
local maskCls=obj{GetFullName=function() return 'Class /Game/Mask/W_MapMask_Pangzhen.W_MapMask_Pangzhen_C' end}
local fogNames={}
function maskCls:ForEachProperty(fn)
    for _,id in ipairs(fogNames) do fn({GetFName=function() return n(id) end}) end
end
local mask=obj{GetClass=function() return maskCls end}
local open,covered={},{}
local function geo(x,y,w,h) return {x=x,y=y,w=w,h=h} end
local sheet=geo(50,60,3800,1900)
local fogTex=obj{GetFullName=function() return "Texture2D /Game/Test/T_MapFog.T_MapFog" end}
local function makePiece(i,prefix)
    local k=string.format("WorldMapFog_%s_%03d",prefix,i)
    table.insert(fogNames,k)
    local piece=obj{ColorAndOpacity={A=1},Brush=fogTex,GetRenderOpacity=function(self)return self.Opacity or 1 end,
        GetCachedGeometry=function() return geo(50,60,1900,950) end}
    piece.Slot={GetSize=function() return {X=1900,Y=950} end, GetPosition=function() return {X=950,Y=475} end,
        GetAlignment=function() return {X=.5,Y=.5} end,GetAnchors=function() return {Minimum={X=0,Y=0},Maximum={X=0,Y=0}} end}
    piece.RenderTransform={Scale={X=1,Y=1},Translation={X=0,Y=0}}
    mask[k]=piece
    if prefix=="PZ" and i==10 then table.insert(covered,piece)
    else piece.Visibility=1 table.insert(open,n(k)) end
end
for i=1,10 do makePiece(i,"PZ") end
for i=1,12 do makePiece(i,"HJ") end
for i=1,8 do makePiece(i,"XMSZ") end
local src=obj{WB_PlayerIcon=obj(),CurrentLayer=0,CurrentMapID=n("PangZhen"),CurrentDisplayMapID=n("PangZhen"),MapClickSurface=obj(),
    GroundImage=obj{Brush=tex,ColorAndOpacity={A=1}},MaskWidgetInstance=mask,MapOverlay=obj{Slot={GetSize=function() return {X=sheet.w,Y=sheet.h}end}, GetCachedGeometry=function() return sheet end},CurrentMapTexture=tex,
    MapUnLockMasks=array(open),BellUnLockMasks=array({}),IsFadingMask=false}

local host=obj{IsActivated=function()return entered end}
function src:GetOuter()return obj{GetOuter=function()return host end}end
local p={X=2500,Y=5000,Z=1}
local rot=0
local pc=obj{Pawn=obj{K2_GetActorLocation=function()return p end,K2_GetActorRotation=function()return{Yaw=rot}end}}
function pc.Pawn:GetTransform() return {yaw=rot} end
function src.WB_PlayerIcon:GetRenderTransformAngle() return (90+rot)%360 end
local layer=0
local ms=obj{GetCurrentMapID=function()return n("PangZhen")end,GetCurrentMapLayer=function()return layer end,
 ProjectWorldLocationToMap=function(_,v)return {X=v.X/10000,Y=v.Y/10000} end}
function ms:ProjectWorldTransformToMap(tr,id) return {Angle=(tr.yaw+180)%360-180} end
local mgr=obj{GetAllActivateBellIDs=function()return {{get=function() return n("A") end},{get=function() return n("B") end}} end,
 GetMapLayerFromBellID=function()return 0 end,GetMapIDFromBellID=function(_,a) return a:ToString()=="A" and n("PangZhen") or n("Other") end,
 GetBellLocationFromBellID=function()return {X=5100,Y=7000,Z=1} end}
local widget,items
local library=obj()
function library:Create(_,cls)

    items={}
    widget=obj{WidgetTree={RootWidget=obj()},Circle=obj()}
    return widget
end
function library:ImportFileAsTexture2D(_,path) return obj{file=path} end
function library:GetViewportSize() return {X=2560,Y=1440} end
function library:GetViewportScale() return 1 end
package.preload.UEHelpers=function()return {GetPlayerController=function() return pc end} end
Key={F5=5,F7=7,F8=8,F9=9,F10=10}
ModifierKey={CONTROL=1}
EObjectFlags={RF_ClassDefaultObject=1}
function FName(s)return s end
function RegisterKeyBind(k,m,fn) buttons[k]=fn end
function RegisterLoadMapPostHook(fn) post=fn end
function ExecuteInGameThread(fn)fn()end
function LoopInGameThreadWithDelay(ms,fn)runner=fn end
function StaticFindObject(path) return library end
host.WB_MapNew=src
local lookup="parent"
function FindAllOf(cls)
    if lookup=="parent" and cls=="W_Systembase_C" then return {host} end
    if lookup=="loose" and cls=="WB_MapNew_C" then return {src} end
    return {}
end
function FindFirstOf(cls)if cls=="BellManager" then return mgr end return ms end
function StaticConstructObject(cls,tree,key)
    local item=obj()
    items[#items+1]=item
    return item
end
function library:GetBrushResource(b) return b end
function library:GetBrushResourceAsTexture2D(b) return b end

dofile(arg[1])
local function tick(n)for i=1,(n or 1)*3 do assert(runner()==false) end end
entered=false tick(100) assert(not widget) print("PASS: direct region texture never shown before exploration sync")
entered=true buttons[8]() tick(12)
assert(widget and widget.added and widget.Visibility==1)
assert(items[12].Brush==fogTex and items[12].slot.ZOrder>items[13].slot.ZOrder)
assert(items[11].BrushFromTexture==tex)
assert(items[13].BrushFromTexture.file:match("bell.png"))
assert(items[14].BrushFromTexture.file:match("ring.png"))
assert(items[15].BrushFromTexture.file:match("arrow.png"))
entered=false tick()
assert(widget.Visibility==3)
local extent=1.8
local expectedW=3800*(270/310)/extent
assert(math.abs(items[10].RenderTranslation.X-expectedW/4)<0.001)
assert(items[1].slot.Size.X==270 and items[8].slot.Size.Y==270)
assert(items[13].slot.Size.X==26 and items[15].slot.Size.X==40)
assert(math.abs(items[14].slot.Size.X-330*270/310)<0.001)
assert(widget.PositionInViewport.X==2360 and widget.PositionInViewport.Y==269)
assert(math.abs(items[12].slot.Position.X+expectedW/4)<.001 and math.abs(items[12].slot.Size.X-expectedW/2)<.001)
local previous=310/3800
local current=270/items[10].slot.Size.X
assert(math.abs(current/previous-1.80)<0.0001)
print("PASS: 270px diameter, 1.8x extent, fixed icon sizes and margins")
assert(items[15].RenderTransformAngle==90)
for deg=0,359,5 do
    rot=deg
    runner()
    assert(math.abs((items[15].RenderTransformAngle-(90+deg)+180)%360-180)<.001)
end
print("PASS: heading at 72 angles including diagonals and north crossing")
local native=ms.ProjectWorldTransformToMap
-- Raw transform and icon rotations observed on the two live map opens.
for _,sample in ipairs({{161.802,123.919,213.919},{170.461,-145.492,-55.492}}) do
    rot=sample[1]
    function ms:ProjectWorldTransformToMap(tr,id)
        assert(tr.yaw==sample[1])
        return {Angle=sample[2]}
    end
    runner()
    assert(math.abs(items[15]:GetRenderTransformAngle()-sample[3])<.001)
    pc.ControlRotation={Yaw=rot+53}
    runner()
    assert(math.abs(items[15]:GetRenderTransformAngle()-sample[3])<.001)
end
print("PASS: live map samples, independent of control rotation")
ms.ProjectWorldTransformToMap=nil
rot=45 tick()
assert(math.abs(items[15].RenderTransformAngle-135)<.001)
ms.ProjectWorldTransformToMap=native
tick(7)
assert(math.abs(items[15].RenderTransformAngle-135)<.001)
rot=90 p.X=5000 tick()
assert(items[10].RenderTranslation.X==0)
assert(items[15].RenderTransformAngle==180)
buttons[9]() tick() assert(math.abs(items[10].slot.Size.X-expectedW*1.5)<.001)
buttons[10]() tick() assert(items[13].Visibility==1)
buttons[7]() tick() assert(widget.Visibility==1)
buttons[7]() tick() assert(widget.Visibility==3)
p.X=-1 tick() assert(widget.Visibility==1)
p.X=4000 tick() assert(widget.Visibility==3)
pc.bShowMouseCursor=true tick() assert(widget.Visibility==3)
pc.bShowMouseCursor=false tick() assert(widget.Visibility==3)
layer=1 tick() assert(widget.removed)
entered=true src.CurrentLayer=0 src.CurrentDisplayMapID=n("PangZhen") tick(32) assert(widget.removed)
src.CurrentLayer=1 src.CurrentDisplayMapID=n("Other") tick(32) assert(widget.removed)
print("PASS: mismatched layer or region stays hidden")
src.CurrentLayer=1 src.CurrentDisplayMapID=n("PangZhen")
src.IsFadingMask=true buttons[8]() tick(22) assert(widget.removed)
src.IsFadingMask=false tick(12) assert(not widget.removed)
entered=false tick() assert(widget.Visibility==3)
items[12].dead=true tick()
assert(widget.removed)
print("PASS: invalid mask removes terrain and markers")
local function denied()
    entered=true buttons[8]() tick(23)
    entered=false tick(35)
    assert(widget.removed,"unexpected terrain without confirmed fog")
end
src.MaskWidgetInstance=nil denied()
src.MaskWidgetInstance=mask
covered[1].Visibility=1 denied()
covered[1].Visibility=0 covered[1].Opacity=.5 denied()
covered[1].Opacity=1 covered[1].Brush=nil denied()
covered[1].Brush=fogTex
local last=table.remove(fogNames)
denied()
table.insert(fogNames,last)
sheet.w=0 denied() sheet.w=3800
src.MapUnLockMasks=nil denied()
src.MapUnLockMasks=array(open)
src.BigMapMode=true denied()
src.BigMapMode=false
src.GroundImage.Visibility=2 denied()
src.GroundImage.Visibility=0
-- A record alone does not clear a still visible mask.
table.insert(open,n("WorldMapFog_PZ_010"))
entered=true buttons[8]() tick(18)
assert(not widget.removed)
entered=false tick() assert(widget.Visibility==3)
assert(items[12].Brush==fogTex)
covered[1].Visibility=2
entered=true buttons[8]() tick(18) entered=false tick()
assert(widget.Visibility==3 and items[12].BrushFromTexture.file:match("ring.png"))
print("PASS: only the confirmed unlock changes the active fog set")
post() tick(80) assert(not buttons[5])
print("PASS: closed on incomplete, hidden, fading, unbound or missing masks, no toggle")
print("PASS: bind, fog, region filtering, bells, scale, clipping, zoom, movement, yaw, menus, layer change, hotkeys, travel")

