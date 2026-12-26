-- PBZCircleMap / A 0.6.0. Only the mod-owned widget tree is modified.
local Helpers = require("UEHelpers")
local function log(s) print("[PBZCircleMap] "..tostring(s).."\n") end
local function valid(o) return o ~= nil and o:IsValid() end
local function must(o,why) assert(valid(o),why) return o end
local function vec(x,y) return {X=x,Y=y} end
local function get(path) return must(StaticFindObject(path),path) end
local function lib(name) return get("/Script/UMG.Default__"..name) end
local function name(v) return (type(v)=="string" and v or v:ToString()):lower() end
-- Direct UFUNCTION returns are copied to plain arrays in this UE4SS build.
-- Reflected properties instead provide remote TArray element wrappers.
local function values(list,fn)
    if type(list)=="table" and type(list.ForEach)~="function" then
        for _,value in ipairs(list) do
            if (type(value)=="userdata" or type(value)=="table") and type(value.get)=="function" then
                value=value:get()
            end
            fn(value)
        end
    else
        list:ForEach(function(_,param) fn(param:get()) end)
    end
end
local lastState
local function state(msg)
    if msg~=lastState then log(msg) lastState=msg end
end
local function inRange(v) return type(v)=="number" and v>=0 and v<=1 end
local function project(ms,id,x,y,z)
    local pos=ms:ProjectWorldLocationToMap({X=x,Y=y,Z=z},id)
    if pos and inRange(pos.X) and inRange(pos.Y) and (pos.X~=0 or pos.Y~=0) then
        return pos.X,pos.Y
    end
end

local dir="ue4ss/Mods/PBZCircleMap/"
if debug and debug.getinfo then
    local src=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/")
    dir=src:match("^(.*[/])Scripts/[^/]+$") or dir
end
local function art(pc,file)
    local renderer=get("/Script/Engine.Default__KismetRenderingLibrary")
    local suffix="art/"..file..".png"
    for _,base in ipairs({dir,"ue4ss/Mods/PBZCircleMap/","Mods/PBZCircleMap/"}) do
        local texture=renderer:ImportFileAsTexture2D(pc,base..suffix)
        if valid(texture) then return texture end
    end
    error("missing texture "..dir..suffix)
end
local hostPath="/UltraVolumetrics/UltraVolumetrics/Core/PaintMode/Blueprint/W_PaintSize.W_PaintSize_C"
local function hostClass()
    local cls=StaticFindObject(hostPath)
    if not valid(cls) and LoadAsset then
        pcall(LoadAsset,hostPath)
        cls=StaticFindObject(hostPath)
    end
    if not valid(cls) and FindObject then cls=FindObject("WidgetBlueprintGeneratedClass","W_PaintSize_C") end
    return must(cls,"W_PaintSize_C unavailable")
end

-- Keep the aperture, border, icons and map magnification independent.
local diameter=270
local oldDiameter=310
local extent=1.80
local ringSize=330*diameter/oldDiameter
local zooms={1,1.5,0.7}
local zoom=1
local enabled,bellsOn=true,true
local frame,pc,ms,hud,active=0
local force,waitUntil,searchNext=false,0,0
local previousError
local function show(on)
    if hud and valid(hud.widget) and hud.visible~=on then
        hud.widget:SetVisibility(on and 3 or 1)
        hud.visible=on
        if on then log("shown "..hud.key.." layer "..hud.layer) end
    end
end
local function dispose()
    if hud and valid(hud.widget) then
        pcall(show,false)
        pcall(function() hud.widget:RemoveFromParent() end)
    end
    hud=nil
end
local function reset()
    dispose()
    pc,ms,active=nil,nil,nil
    waitUntil=frame+42
    searchNext=waitUntil
    force=true
end
local function attach(parent,child,x,y,w,h,z)
    local slot=must(parent:AddChildToCanvas(child),"CanvasPanelSlot")
    slot:SetAnchors({Minimum=vec(.5,.5),Maximum=vec(.5,.5)})
    slot:SetAlignment(vec(.5,.5))
    slot:SetSize(vec(w,h))
    slot:SetPosition(vec(x,y))
    slot:SetZOrder(z or 0)
    return slot
end
local function make(t,parent,kind,w,h,z)
    t.n=t.n+1
    local item=must(StaticConstructObject(get("/Script/UMG."..kind),t.widget.WidgetTree,
        FName("PBZCircle_"..t.n)),kind)
    item:SetVisibility(3)
    local slot=attach(parent,item,0,0,w,h,z)
    return item,slot
end
local function image(t,parent,texture,w,h,z)
    local item,slot=make(t,parent,"Image",w,h,z)
    item:SetBrushFromTexture(texture,false)
    return item,slot
end

-- Only a live local map can supply the shield. No bare-texture fallback.
local expected={daying=10,ddsd=6,duanhun=6,fjzl=17,lujiacun=16,mgh=15,pangzhen=30,xigu=21}
local function maskIDs(list,set)
    assert(list~=nil,"missing exploration record")
    values(list,function(value)
        local k=name(value)
        if k~="" and k~="none" then set[k]=true end
    end)
end
local function visible(w)
    local vis=w:GetVisibility()
    return (vis==0 or vis==3 or vis==4) and w:GetRenderOpacity()>.995
end
-- The game has already scaled these slots for the current map zoom.
-- Read them in the same coordinate system as its player icon. UE4SS
-- returns zeros for FGeometry, so use the actual canvas slots.
local function geometry(ref,part)
    local refSize=ref.Slot:GetSize()
    local dw,dh=refSize.X,refSize.Y
    local slot=part.Slot
    local pos,size=slot:GetPosition(),slot:GetSize()
    local align=slot:GetAlignment()
    local anchors=slot:GetAnchors()
    local ax,ay=anchors.Minimum.X,anchors.Minimum.Y
    assert(ax==anchors.Maximum.X and ay==anchors.Maximum.Y,"stretched fog slot")
    local w,h=size.X,size.Y
    assert(dw>64 and dh>64 and w>0 and h>0,"layout pending")
    local tr=part.RenderTransform
    assert(math.abs(tr.Scale.X-1)<.0001 and math.abs(tr.Scale.Y-1)<.0001 and
        math.abs(part:GetRenderTransformAngle())<.001,"unexpected fog transform")
    local x=pos.X+(.5-align.X)*w+tr.Translation.X
    local y=pos.Y+(.5-align.Y)*h+tr.Translation.Y
    local u,v=ax+x/dw,ay+y/dh
    assert(u>-.5 and v>-.5 and u<1.5 and v<1.5 and w/dw<2 and h/dh<2,"invalid fog coordinates")
    return {u=u,v=v,w=w/dw,h=h/dh,alignment=string.format("%.2f,%.2f",align.X,align.Y)}
end

local function resource(image)
    return must(lib("WidgetBlueprintLibrary"):GetBrushResource(image.Brush),"missing fog brush")
end
local function readFog(w,id,layer)
    local native=must(w.MaskWidgetInstance,"no local mask")
    local cls=native:GetClass()
    local region=cls:GetFullName():lower():match("w_mapmask_(%w+)_c$")
    assert(region and expected[region],"unknown fog layout")
    local unlocked,keys,parts={},{},{}
    maskIDs(w.MapUnLockMasks,unlocked)
    maskIDs(w.BellUnLockMasks,unlocked)
    cls:ForEachProperty(function(prop)
        local key=prop:GetFName():ToString()
        if key:match("^WorldMapFog_") or key:match("^Door_") then keys[#keys+1]=key end
    end)
    assert(#keys==expected[region],"incomplete fog layout")
    for _,key in ipairs(keys) do
        local a=must(native[key],"missing fog piece")
        local vis=a:GetVisibility()
        -- Require both the live unlock record and a hidden native piece.
        -- A visible or ambiguous region must never be cleared by this mod.
        if not unlocked[key:lower()] or (vis~=1 and vis~=2) then
            assert(visible(a) and a.ColorAndOpacity.A>.995,"missing active piece "..key)
            local piece=geometry(w.MapOverlay,a)
            piece.resource=resource(a)
            piece.key=key
            parts[#parts+1]=piece
        end
    end
    assert(#keys>#parts,"no confirmed exploration")
    local first=parts[1]
    log(string.format("fog %s unlocked=%d covered=%d total=%d",region,#keys-#parts,#parts,#keys))
    if first then log(string.format("fog sample %s center=%.5f,%.5f size=%.5f,%.5f alignment=%s",
        first.key,first.u,first.v,first.w,first.h,first.alignment)) end
    return parts
end

local function applyFog(t,source)
    local parts=assert(source.mask,"exploration not verified")
    t.mask={}
    for _,part in ipairs(parts) do
        local image,slot=make(t,t.plane,"Image",1,1,5)
        local res=must(part.resource,"fog brush expired")
        if res:IsA(get("/Script/Engine.Texture2D")) then
            image:SetBrushFromTexture(res,false)
        else
            assert(res:IsA(get("/Script/Engine.MaterialInterface")),"unsupported mask resource")
            image:SetBrushFromMaterial(res)
        end
        part.address=res:GetAddress()
        assert(resource(image):GetAddress()==part.address,"fog resource changed")
        part.image,part.slot=image,slot
        t.mask[#t.mask+1]=part
    end
    t.sealed=true
end
local function resizeFog(t)
    for _,p in ipairs(t.mask) do
        p.slot:SetSize(vec(p.w*t.w,p.h*t.h))
        p.slot:SetPosition(vec((p.u-.5)*t.w,(p.v-.5)*t.h))
    end
end
local function intact(t)
    if not t.sealed or not t.mask then return false end
    for _,p in ipairs(t.mask) do
        if not valid(p.image) or not valid(p.resource) or not visible(p.image) then return false end
        if frame%10==0 and resource(p.image):GetAddress()~=p.address then return false end
    end
    return true
end

local function texturePaths(manager,id)
    local row=manager:GetMapData(id)
    local paths={}
    values(row.MapTextures,function(soft)
        local path=type(soft)=="string" and soft or soft:GetObjectID():GetAssetPathName():ToString()
        paths[#paths+1]=path
    end)
    return paths
end
local function sharedArt(manager,id,layer,cache)
    local key=name(id)
    if not cache[key] then
        local ok,paths=pcall(texturePaths,manager,id)
        cache[key]=ok and paths or {}
    end
    local paths=cache[key]
    local path=#paths==1 and paths[1] or paths[layer+1]
    if path and path:sub(1,1)=="/" then return path:lower() end
end
local function markers(t,id)
    local manager=FindFirstOf("BellManager")
    if not valid(manager) then return end
    local coords,cache,all={},{},{}
    local currentArt=sharedArt(manager,id,t.layer,cache)
    local ids=manager:GetAllActivateBellIDs()
    values(ids,function(bell)
        all[#all+1]=type(bell)=="string" and FName(bell) or bell
    end)
    -- A zone can report layer 4 while its single painted sheet is indexed 0.
    -- For neighboring zones use their own projection on the same sheet.
    for _,bell in ipairs(all) do
        local bid=manager:GetMapIDFromBellID(bell)
        local bl=manager:GetMapLayerFromBellID(bell)
        if (name(bid)==t.key and bl==t.layer) or
            (currentArt and name(bid)~="none" and sharedArt(manager,bid,bl,cache)==currentArt) then
            local p=manager:GetBellLocationFromBellID(bell)
            local u,v=project(ms,bid,p.X,p.Y,p.Z)
            if u then coords[#coords+1]={u=u,v=v} end
        end
    end
    log("bells on sheet "..#coords.." of "..#all)
    if #coords==0 then return end
    local tex=art(pc,"bell")
    for i,p in ipairs(coords) do
        if i>80 then break end
        local widget,slot=image(t,t.plane,tex,26,26,3)
        t.marks[i]={u=p.u,v=p.v,item=widget,slot=slot}
    end
end

local function resizeMap(t)
    t.w=t.baseW*zooms[zoom]
    t.h=t.baseH*zooms[zoom]
    t.planeSlot:SetSize(vec(t.w,t.h))
    t.mapSlot:SetSize(vec(t.w,t.h))
    resizeFog(t)
    for _,m in ipairs(t.marks) do
        m.slot:SetPosition(vec((m.u-.5)*t.w,(m.v-.5)*t.h))
        m.item:SetVisibility(bellsOn and 3 or 1)
    end
    t.zoom=zoom
    t.bells=bellsOn
end
local function sizeHUD(t)
    local layout=lib("WidgetLayoutLibrary")
    local size=layout:GetViewportSize(pc)
    local dpi=layout:GetViewportScale(pc)
    if not (size.X>0 and size.Y>0 and dpi>0) then return end
    local k=math.min(size.X/2560,size.Y/1440)/dpi
    t.widget:SetRenderScale(vec(k,k))
    t.widget:SetPositionInViewport(vec(size.X/dpi-(65+diameter/2)*k,(134+diameter/2)*k),false)
end
local function build(source,key,layer,id)
    local tex=must(source.CurrentMapTexture,"Open region map first")
    local w,h=tex:Blueprint_GetSizeX(),tex:Blueprint_GetSizeY()
    log("texture "..tex:GetFullName().." "..w.."x"..h)
    local ok,sz=pcall(function() return source.MapOverlay.Slot:GetSize() end)
    if ok and sz and sz.X>32 and sz.Y>32 then w,h=sz.X,sz.Y end
    assert(w>0 and h>0 and w/h<6 and h/w<6,"invalid native map size")
    local scale=math.min(4600,math.max(2300,w))*(diameter/oldDiameter)/extent
    local t={n=0,pawn=pc.Pawn:GetAddress(),key=key,layer=layer,marks={},baseW=scale,baseH=scale*h/w,visible=false}
    t.w,t.h=t.baseW,t.baseH
    local cls=hostClass()
    local factory=lib("WidgetBlueprintLibrary")
    t.widget=must(factory:Create(pc,cls,pc),"cannot create minimap")
    dispose()
    hud=t
    local root=t.widget.WidgetTree.RootWidget
    t.widget.Circle:SetVisibility(1)
    t.widget:SetVisibility(1)
    t.widget:AddToViewport(35)
    t.widget:SetDesiredSizeInViewport(vec(330,330))
    t.widget:SetAlignmentInViewport(vec(.5,.5))
    t.widget:SetRenderTransformPivot(vec(.5,.5))
    sizeHUD(t)
    -- Eight intersecting squares form a 32-sided aperture. Undo the final
    -- rotation for the native art. Only one image translates during travel.
    local clip=root
    for i=1,8 do
        clip=make(t,clip,"CanvasPanel",diameter,diameter)
        clip:SetClipping(1)
        if i>1 then clip:SetRenderTransformAngle(11.25) end
    end
    local desk=make(t,clip,"CanvasPanel",diameter,diameter)
    desk:SetRenderTransformAngle(-78.75)
    t.plane,t.planeSlot=make(t,desk,"CanvasPanel",t.w,t.h)
    t.map,t.mapSlot=image(t,t.plane,tex,t.w,t.h,0)
    applyFog(t,source)
    local markOK,why=pcall(markers,t,id)
    if not markOK then log("bell data unavailable: "..tostring(why)) end
    t.frame=image(t,root,art(pc,"ring"),ringSize,ringSize,20)
    t.arrow=image(t,root,art(pc,"arrow"),40,40,25)
    resizeMap(t)
    log("bound "..key.." layer "..layer.." bells "..#t.marks.." source "..(source.origin or "menu"))
end

local function actual(w)
    if not valid(w) then return false end
    local full=w:GetFullName()
    return not (full:find("Default__",1,true) or full:find("WidgetTree",1,true) and
        not full:find("Transient",1,true) and not full:find("PersistentLevel",1,true) and
        full:find("/Game/",1,true))
end
local function openMap(m)
    if not actual(m) then return false end
    if not valid(m.MapOverlay) and not valid(m.MapClickSurface) then return false end
    local nextWidget=m
    for i=1,10 do
        if not valid(nextWidget) then break end
        local vis=nextWidget:GetVisibility()
        if vis==1 or vis==2 then return false end
        nextWidget=nextWidget:GetParent()
    end
    return true
end
local function findMap()
    for _,pair in ipairs({{"W_Systembase_C","WB_MapNew"},{"W_TeleportMap_C","WB_MapNew_53"}}) do
        for _,host in ipairs(FindAllOf(pair[1]) or {}) do
            if actual(host) and host:IsActivated() then
                local w=host[pair[2]]
                if openMap(w) then return w,host end
            end
        end
    end
end
local function hasRegion(w,display,key)
    if display==key then return true end
    if display=="" or display=="none" then return false end
    if not valid(w.MapIDAsset) then return false end
    local found=false
    w.MapIDAsset.Maps:ForEach(function(k,v)
        if name(k:get())~=display then return end
        local row=v:get()
        row:GetProperty():GetStruct():ForEachProperty(function(p)
            local field=p:GetFName():ToString()
            if field=="AllowedMapID" or field:match("^AllowedMapID_") then
                row[field]:ForEach(function(_,id) if name(id:get())==key then found=true end end)
            end
        end)
    end)
    return found
end
local function resolveMenu(w,key,layer,id)
    if w.IsFadingMask then return nil,"fog changing" end
    if w.BigMapMode then return nil,"world overview" end
    local display=name(w.CurrentDisplayMapID)
    if not hasRegion(w,display,key) then return nil,"view="..display.." player="..key end
    if w.CurrentLayer~=layer then return nil,"view layer="..w.CurrentLayer.." player layer="..layer end
    -- Only use the image currently painted by the local map. A table
    -- texture by itself carries no evidence of exploration.
    local tex
    for _,k in ipairs({"GroundImage","MidImage","UndergroundImage"}) do
        local item=w[k]
        if valid(item) and visible(item) and item.ColorAndOpacity.A>.995 then
            local ref=lib("WidgetBlueprintLibrary"):GetBrushResourceAsTexture2D(item.Brush)
            if valid(ref) then
                if tex and tex:GetAddress()~=ref:GetAddress() then return nil,"ambiguous floor" end
                tex=ref
            end
        end
    end
    if not valid(tex) then return nil,"waiting for current layer" end
    local dim=w.MapOverlay.Slot:GetSize()
    local aspect=tex:Blueprint_GetSizeX()/tex:Blueprint_GetSizeY()
    if dim.Y<=0 or math.abs(dim.X/dim.Y/aspect-1)>.015 then return nil,"map geometry mismatch" end
    return {CurrentMapTexture=tex,MapOverlay=w.MapOverlay,mask=readFog(w,id,layer),origin="map UI"}
end
local stable,seen,bindDone=0,nil,false
local owner,zone=nil,nil
local function finiteAngle(a)
    return type(a)=="number" and math.abs(a)<1e6
end
local function angularError(a,b)
    return math.abs((a-b+180)%360-180)
end
-- Project the character's world transform, never view or control rotation.
-- The projected heading starts at right. WB_PlayerIcon and arrow.png
-- start at up, so their clockwise UMG rotation is 90 degrees greater.
local function nativeHeading(pawn,id)
    local tr=pawn:GetTransform()
    local h=ms:ProjectWorldTransformToMap(tr,id)
    assert(h and finiteAngle(h.Angle),"missing native angle")
    return h.Angle+90
end
local function projectedHeading(pawn,id)
    local p=pawn:K2_GetActorLocation()
    local x,y,z=p.X,p.Y,p.Z
    local a=math.rad(pawn:K2_GetActorRotation().Yaw)
    local u,v=project(ms,id,x,y,z)
    if not u then return end
    for _,step in ipairs({300,-300}) do
        local fx,fy=project(ms,id,x+math.cos(a)*step,y+math.sin(a)*step,z)
        if fx and (fx~=u or fy~=v) then
            local sign=step>0 and 1 or -1
            return math.deg(math.atan(sign*(fx-u),sign*(v-fy)))
        end
    end
end
local function heading(t,pawn,id)
    if not t.retryNative or frame>=t.retryNative then
        local ok,angle=pcall(nativeHeading,pawn,id)
        if ok then
            t.retryNative=nil
            return angle,"actor"
        end
        if not t.retryNative then log("native angle unavailable: "..tostring(angle)) end
        t.retryNative=frame+6
    end
    if t.sampleYaw then return t.sampleAngle,"icon" end
    return projectedHeading(pawn,id),"actor UV"
end
local function rotate(t,pawn,id)
    if t.sampleYaw and angularError(t.sampleYaw,pawn:K2_GetActorRotation().Yaw)>=0.01 then
        t.sampleYaw=nil
    end
    local angle,source=heading(t,pawn,id)
    if not finiteAngle(angle) then return end
    if not t.angle then
        log(string.format("arrow %.3f source=%s",angle,source))
    end
    if not t.angle or angularError(t.angle,angle)>.001 then
        t.arrow:SetRenderTransformAngle(angle)
        t.angle=angle
    end
    return angle,source
end
local function compareHeading(t,pawn,id,map)
    local icon=map.WB_PlayerIcon
    if not valid(icon) then return end
    local actual=icon:GetRenderTransformAngle()
    if not finiteAngle(actual) then return end
    -- Read back our own widget before saving any reference from the menu.
    t.sampleYaw=nil
    t.retryNative=nil
    local candidate,source=rotate(t,pawn,id)
    local displayed=t.arrow:GetRenderTransformAngle()
    t.sampleYaw=pawn:K2_GetActorRotation().Yaw
    t.sampleAngle=actual
    if not finiteAngle(candidate) or not finiteAngle(displayed) then return end
    log(string.format("heading original=%.3f computed=%.3f error=%.3f widget=%.3f source=%s yaw=%.3f",
        actual,candidate,angularError(displayed,actual),displayed,source,t.sampleYaw))
end
local function observe(key,layer,id)
    local zoneKey=key.."/"..layer
    if zone~=zoneKey then
        zone=zoneKey
        active,owner=nil,nil
        stable,seen,bindDone=0,nil,false
        searchNext=frame
        log("region "..zone.." | waiting for local map fog")
    end
    local requested=force
    force=false
    local opened=valid(owner) and owner:IsActivated() and openMap(active)
    if requested or (not opened and frame>=searchNext) then
        searchNext=frame+13
        active,owner=findMap()
        opened=valid(active) and valid(owner)
    end
    if not opened then
        stable,seen,bindDone=0,nil,false
        return false
    end
    show(false)
    local token=tostring(active:GetAddress())..zoneKey.."/"..name(active.CurrentDisplayMapID).."/"..active.CurrentLayer
    if requested or token~=seen or active.IsFadingMask then
        stable,seen,bindDone=0,token,false
        dispose()
    end
    if active.IsFadingMask or active.BigMapMode then return true end
    stable=stable+1
    if not bindDone and stable>=10 and stable%8==2 then
        local ok,view,reason=pcall(resolveMenu,active,key,layer,id)
        if not ok or not view then
            state("fog pending: "..tostring(ok and reason or view))
            return true
        end
        local built,err=pcall(build,view,key,layer,id)
        if not built then
            dispose()
            state("fog blocked: "..tostring(err))
            return true
        end
        local compared,e=pcall(compareHeading,hud,pc.Pawn,id,active)
        if not compared then log("angle comparison skipped: "..tostring(e)) end
        bindDone=true
    end
    return true
end

local function update()
    if not enabled or frame<waitUntil then show(false) return end
    if not valid(pc) or not valid(ms) then
        dispose()
        if frame<searchNext then return end
        searchNext=frame+25
        pc=Helpers.GetPlayerController()
        if not valid(pc) then state("waiting for controller") return end
        ms=FindFirstOf("MapSubsystem")
        if not valid(ms) then state("waiting for map subsystem") return end
        searchNext=frame
    end
    local pawn=pc.Pawn
    if not valid(pawn) then dispose() state("waiting for pawn") return end
    local p=pawn:K2_GetActorLocation()
    local x,y,z=p.X,p.Y,p.Z
    local id=ms:GetCurrentMapID()
    local key=name(id)
    if key=="" or key=="none" then
        id=ms:GetMapIDByLocation({X=x,Y=y,Z=z})
        key=name(id)
    end
    local layer=ms:GetCurrentMapLayer()
    if hud and (pawn:GetAddress()~=hud.pawn or key~=hud.key or hud.layer~=layer or not valid(hud.widget) or not valid(hud.map)) then
        dispose()
        bindDone=false
        searchNext=frame
    end
    if key=="" or key=="none" then show(false) state("waiting for region") return end
    local u,v=project(ms,id,x,y,z)
    if not u then show(false) state("outside painted map "..key) return end
    if observe(key,layer,id) or not hud then return end
    if not intact(hud) then dispose() bindDone=false state("fog lost, open local map") return end
    if zoom~=hud.zoom or hud.bells~=bellsOn then resizeMap(hud) end
    if frame%30==0 then sizeHUD(hud) end
    if not hud.reported then
        log(string.format("layout %.0fx%.0f pos %.5f %.5f",hud.w,hud.h,u,v))
        hud.reported=true
    end
    hud.plane:SetRenderTranslation(vec((.5-u)*hud.w,(.5-v)*hud.h))
    rotate(hud,pawn,id)
    show(true)
end
local function tick()
    frame=frame+1
    local ok,why=pcall(update)
    if not ok then
        if tostring(why)~=previousError then log(why) previousError=tostring(why) end
        pcall(reset)
        stable,seen,bindDone=0,nil,false
        waitUntil=frame+90
        searchNext=waitUntil
    end
    return false
end
local function bind(key,fn)
    RegisterKeyBind(key,{ModifierKey.CONTROL},function() ExecuteInGameThread(fn) end)
end
bind(Key.F7,function() enabled=not enabled if not enabled then show(false) end end)
bind(Key.F8,function() log("refresh requested") enabled=true force=true searchNext=frame end)
bind(Key.F9,function() zoom=zoom%#zooms+1 end)
bind(Key.F10,function() bellsOn=not bellsOn end)
if RestartCurrentMod and Key.F6 then
    bind(Key.F6,function()
        enabled=false
        dispose()
        log("reloading PBZCircleMap")
        RestartCurrentMod()
    end)
end
if RegisterLoadMapPostHook then
    pcall(RegisterLoadMapPostHook,function()
        -- Drop handles without calling methods on the previous world's objects.
        pc,ms,active,hud=nil,nil,nil,nil
        owner,zone=nil,nil
        waitUntil=frame+60
        searchNext=waitUntil
        stable,seen,bindDone=0,nil,false
    end)
end
-- Fast direction updates without increasing the rate of UI searches.
local function fastTurn()
    if not enabled or not hud or not hud.visible then return end
    if not valid(ms) or not valid(pc) then show(false) return end
    local pawn=pc.Pawn
    if not valid(pawn) or not valid(hud.arrow) then show(false) return end
    local id=ms:GetCurrentMapID()
    if name(id)==hud.key and ms:GetCurrentMapLayer()==hud.layer and pawn:GetAddress()==hud.pawn then rotate(hud,pawn,id) else show(false) end
end
local phase=0
LoopInGameThreadWithDelay(16,function()
    phase=(phase+1)%3
    if phase==1 then return tick() end
    if not pcall(fastTurn) then pcall(show,false) end
    return false
end)
log("ready 0.6.0 | explored only | Ctrl+F6 to F10")
