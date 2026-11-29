-- Universal Hub 3.0 | Original shared foundation. No game-specific remotes.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Http=game:GetService("HttpService")
local Teleport=game:GetService("TeleportService")
local LP=assert(Players.LocalPlayer,"ต้องเรียกจากฝั่งผู้เล่น")
local env=(getgenv and getgenv()) or _G
if env.UniversalHub and env.UniversalHub.Destroy then env.UniversalHub.Destroy() end
if env.WarZTest and env.WarZTest.Destroy then env.WarZTest.Destroy() end
local VERSION="3.3.1"
local buildInfo=env.UniversalHubBuildInfo
if type(buildInfo)~="table" or buildInfo.Version~=VERSION then buildInfo=nil end
local registry=env.UniversalHubRegistry or {Places={},Universes={}}
local extension=(registry.Places or {})[game.PlaceId] or (registry.Universes or {})[game.GameId]
local config={speed=32,jump=85,flySpeed=45,espDistance=1000,espScale=1,espLayoutVersion=2,teamCheck=true,
    names=true,health=true,distance=true,espColor=1,buttonScale=1,
    waypoints={},slot=1,panelX=.5,panelY=.5,menuX=.04,menuY=.5,upX=.9,upY=.32,downX=.9,downY=.44,
    clickCPS=5,clickMode=1,clickReady=false,clickPointX=.5,clickPointY=.5,
    clickButtonX=.9,clickButtonY=.6,clickMarker=true,
    rejoinDelay=10,rejoinAttempts=3,rejoinFallback=true}
local defaults={}
for k,v in pairs(config) do defaults[k]=v end
defaults.waypoints={}
-- Movement values have no gameplay cap; preserve finite native representation.
local MAX_NATIVE_FLOAT=3.402823e38
local movementNumbers={speed=true,jump=true,flySpeed=true}
local bounds={speed={0,MAX_NATIVE_FLOAT},jump={0,MAX_NATIVE_FLOAT},flySpeed={0,MAX_NATIVE_FLOAT},espDistance={50,5000},espScale={.8,1.8},
    espColor={1,4},buttonScale={.8,1.5},slot={1,5},panelX={0,1},panelY={0,1},
    menuX={0,1},menuY={0,1},upX={0,1},upY={0,1},downX={0,1},downY={0,1},
    clickCPS={1,30},clickMode={1,2},clickPointX={0,1},clickPointY={0,1},
    clickButtonX={0,1},clickButtonY={0,1},rejoinDelay={5,120},rejoinAttempts={1,10}}
local state={}
local selectorActive=true
local activeMapName="ยังไม่ได้เลือก"
local selectorResize=function() end
local links,owned,cleanups,logs,features,refreshers={},{},{},{},{},{}
local dead=false
local fileName="universal-hub-"..tostring(game.PlaceId)..".json"
local memory=env.UniversalHubSaved or {}
env.UniversalHubSaved=memory
local read=env.readfile or readfile
local write=env.writefile or writefile
local folderCap=type(read)=="function" and type(write)=="function"
local status
local function notify(message)
    message=tostring(message)
    table.insert(logs,os.date("%H:%M:%S").."  "..message)
    if #logs>40 then table.remove(logs,1) end
    if status then status.Text=message end
end
local function guarded(fn,...)
    local ok,result=pcall(fn,...)
    if not ok then notify("ข้อผิดพลาด: "..tostring(result)) end
    return ok,result
end
local function track(c) table.insert(links,c) return c end
local function own(o) table.insert(owned,o) return o end
local function new(class,props,parent)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function loadSettings(silent)
    local raw=memory[tostring(game.PlaceId)]
    if folderCap then
        local ok,value=pcall(read,fileName)
        if ok then raw=value end
    end
    if not raw then if not silent then notify("ยังไม่มีค่าที่บันทึกสำหรับแมพนี้") end return end
    local ok,data=pcall(Http.JSONDecode,Http,raw)
    if not ok or type(data)~="table" or data.schema~=1 or type(data.settings)~="table" then
        notify("ไฟล์ตั้งค่าอ่านไม่ได้ ใช้ค่าปัจจุบันต่อ") return
    end
    for k,limit in pairs(bounds) do
        local value=data.settings[k]
        if finite(value) and (not movementNumbers[k] or value<=limit[2]) then
            value=math.clamp(value,limit[1],limit[2])
            if k=="slot" or k=="espColor" or k=="clickMode" or k=="rejoinAttempts" then value=math.floor(value) end
            config[k]=value
        end
    end
    for _,k in ipairs({"teamCheck","names","health","distance","clickReady","clickMarker","rejoinFallback"}) do
        if type(data.settings[k])=="boolean" then config[k]=data.settings[k] end
    end
    -- Convert saved large-layout scale once; saving writes espLayoutVersion=2.
    if data.settings.espLayoutVersion~=2 and finite(data.settings.espScale) then
        config.espScale=math.floor(math.clamp(data.settings.espScale/1.2,
            bounds.espScale[1],bounds.espScale[2])*100+.5)/100
    end
    config.waypoints={}
    if type(data.settings.waypoints)=="table" then
        for index=1,5 do
            local point=data.settings.waypoints[tostring(index)]
            if type(point)=="table" and #point==12 then
                local valid=true
                for _,n in ipairs(point) do if not finite(n) or math.abs(n)>10000000 then valid=false end end
                if valid then config.waypoints[tostring(index)]=point end
            end
        end
    end
    if not silent then notify("โหลดค่าปรับแล้ว • สวิตช์ที่เปิดอยู่คงสถานะเดิม") end
end
loadSettings(true)
local function saveSettings()
    local raw=Http:JSONEncode({schema=1,settings=config})
    memory[tostring(game.PlaceId)]=raw
    if folderCap then
        local ok,err=pcall(write,fileName,raw)
        if not ok then notify("บันทึกในหน่วยความจำแล้ว แต่เขียนไฟล์ไม่ได้: "..tostring(err)) return end
        notify("บันทึกค่าและจุดหมายแยกแมพแล้ว")
    else notify("บันทึกชั่วคราวแล้ว • ตัวรันไม่มีระบบไฟล์") end
end
local C={bg=Color3.fromRGB(13,18,29),card=Color3.fromRGB(24,33,49),
    accent=Color3.fromRGB(73,218,184),text=Color3.fromRGB(239,245,255),muted=Color3.fromRGB(169,185,206)}
local function round(o,n) new("UICorner",{CornerRadius=UDim.new(0,n or 12)},o) end
local function text(value,parent,size,pos,n)
    return new("TextLabel",{Text=value,Size=size,Position=pos,Font=Enum.Font.SourceSans,
        TextSize=n or 17,TextColor3=C.text,BackgroundTransparency=1,TextWrapped=true,
        RichText=false,TextXAlignment=Enum.TextXAlignment.Left},parent)
end
local function button(value,parent,size,pos)
    local o=new("TextButton",{Text=value,Size=size,Position=pos,Font=Enum.Font.SourceSansSemibold,
        TextSize=17,TextColor3=C.text,BackgroundColor3=Color3.fromRGB(39,52,73),
        BorderSizePixel=0,TextWrapped=true,RichText=false},parent)
    round(o) return o
end
-- Distinct vector pictograms: no repeated generic icon or external image dependency.
local shapes={
    reconnect={{{.15,.4,.3,.15,.65,.15,.85,.4},{.65,.4,.85,.4,.85,.15},{.85,.6,.7,.85,.35,.85,.15,.6},{.15,.85,.15,.6,.35,.6}}},
    clock={{{.5,.08,.8,.2,.92,.5,.8,.8,.5,.92,.2,.8,.08,.5,.2,.2,.5,.08},{.5,.22,.5,.5,.7,.62}}},
    retries={{{.15,.2,.3,.2},{.45,.2,.85,.2},{.15,.5,.3,.5},{.45,.5,.85,.5},{.15,.8,.3,.8},{.45,.8,.85,.8}}},
    shuffle={{{.1,.2,.3,.2,.7,.8,.9,.8},{.72,.64,.9,.8,.72,.94},{.1,.8,.3,.8,.7,.2,.9,.2},{.72,.06,.9,.2,.72,.36}}},
    clicking={{{.15,.12,.35,.82,.5,.58,.8,.48,.15,.12},{.62,.1,.62,.26},{.78,.18,.68,.3},{.9,.35,.74,.38}}},
    frequency={{{.1,.78,.25,.78,.25,.2,.4,.2,.4,.78,.55,.78,.55,.2,.7,.2,.7,.78,.9,.78}}},
    touchPoint={{{.1,.5,.9,.5},{.5,.1,.5,.9},{.25,.25,.75,.25,.75,.75,.25,.75,.25,.25}}},
    clickMode={{{.1,.25,.75,.25},{.55,.1,.75,.25,.55,.4},{.9,.75,.25,.75},{.45,.6,.25,.75,.45,.9}}},
    run={{{.4,.1,.52,.18},{.48,.28,.35,.52,.62,.55,.75,.82},{.35,.52,.18,.84},{.44,.3,.7,.38},{.37,.35,.15,.42}}},
    gauge={{{.12,.75,.18,.36,.5,.15,.82,.36,.88,.75},{.5,.68,.73,.36},{.25,.82,.75,.82}}},
    wing={{{.48,.8,.42,.4,.08,.16,.16,.55,.48,.8,.58,.4,.92,.16,.84,.55,.48,.8}}},
    wingSpeed={{{.08,.5,.42,.25,.42,.75,.08,.5},{.5,.28,.9,.28},{.6,.5,.95,.5},{.5,.72,.9,.72}}},
    jump={{{.18,.8,.18,.92,.82,.92,.82,.8},{.5,.75,.5,.12},{.25,.38,.5,.12,.75,.38}}},
    height={{{.2,.85,.2,.15},{.12,.25,.2,.15,.28,.25},{.12,.75,.2,.85,.28,.75},{.45,.85,.85,.85},{.55,.6,.85,.6},{.65,.35,.85,.35}}},
    doubleJump={{{.12,.55,.3,.35,.48,.55},{.52,.55,.7,.35,.88,.55},{.3,.75,.3,.35},{.7,.75,.7,.35}}},
    wall={{{.2,.08,.2,.92},{.8,.08,.8,.92},{.08,.5,.92,.5},{.7,.3,.92,.5,.7,.7}}},
    hover={{{.12,.75,.88,.75},{.3,.48,.5,.25,.7,.48},{.5,.25,.5,.6},{.25,.9,.75,.9}}},
    platform={{{.08,.65,.5,.85,.92,.65,.5,.45,.08,.65},{.5,.45,.5,.08},{.35,.23,.5,.08,.65,.23}}},
    cursor={{{.18,.1,.35,.85,.5,.6,.78,.5,.18,.1},{.5,.6,.75,.87}}},
    pin={{{.5,.93,.18,.47,.2,.22,.5,.08,.8,.22,.82,.47,.5,.93},{.4,.35,.5,.25,.6,.35,.5,.45,.4,.35}}},
    savePin={{{.18,.08,.82,.08,.82,.92,.18,.92,.18,.08},{.32,.08,.32,.35,.67,.35,.67,.08},{.32,.92,.32,.6,.67,.6,.67,.92}}},
    destination={{{.08,.5,.8,.5},{.55,.25,.8,.5,.55,.75},{.9,.12,.9,.88}}},
    trash={{{.25,.3,.3,.9,.7,.9,.75,.3},{.15,.25,.85,.25},{.35,.25,.35,.1,.65,.1,.65,.25},{.43,.4,.43,.75},{.57,.4,.57,.75}}},
    eye={{{.05,.5,.25,.2,.75,.2,.95,.5,.75,.8,.25,.8,.05,.5},{.4,.4,.6,.4,.6,.6,.4,.6,.4,.4}}},
    range={{{.1,.2,.1,.8,.9,.8,.9,.2},{.3,.8,.3,.6},{.5,.8,.5,.4},{.7,.8,.7,.6}}},
    team={{{.1,.3,.3,.1,.5,.3,.3,.5,.1,.3},{.5,.3,.7,.1,.9,.3,.7,.5,.5,.3},{.1,.85,.1,.65,.3,.55,.5,.65,.5,.85},{.55,.85,.55,.65,.75,.55,.9,.65,.9,.85}}},
    name={{{.1,.2,.9,.2,.9,.8,.1,.8,.1,.2},{.2,.35,.4,.35,.4,.65,.2,.65,.2,.35},{.55,.4,.8,.4},{.55,.6,.8,.6}}},
    heart={{{.5,.85,.1,.45,.1,.23,.3,.12,.5,.3,.7,.12,.9,.23,.9,.45,.5,.85}}},
    distance={{{.08,.25,.92,.25,.92,.75,.08,.75,.08,.25},{.25,.25,.25,.5},{.42,.25,.42,.65},{.6,.25,.6,.5},{.77,.25,.77,.65}}},
    palette={{{.15,.2,.5,.08,.85,.2,.92,.5,.75,.7,.55,.65,.5,.9,.22,.8,.08,.5,.15,.2},{.3,.3,.32,.32},{.55,.25,.57,.27},{.75,.4,.77,.42}}},
    rejoin={{{.8,.3,.5,.1,.2,.3,.1,.6,.3,.85,.65,.85,.85,.6},{.6,.3,.85,.3,.85,.08}}},
    server={{{.1,.15,.9,.15,.9,.4,.1,.4,.1,.15},{.1,.6,.9,.6,.9,.85,.1,.85,.1,.6},{.25,.27,.3,.27},{.25,.72,.3,.72}}},
    disk={{{.12,.12,.75,.12,.9,.28,.9,.9,.12,.9,.12,.12},{.3,.12,.3,.4,.7,.4,.7,.12},{.3,.9,.3,.6,.7,.6,.7,.9}}},
    load={{{.15,.15,.85,.15,.85,.85,.15,.85,.15,.15},{.5,.25,.5,.65},{.3,.45,.5,.65,.7,.45}}},
    reset={{{.2,.35,.4,.15,.7,.15,.9,.45,.8,.75,.5,.9,.2,.7},{.2,.1,.2,.35,.45,.35}}},
    size={{{.1,.4,.1,.1,.4,.1},{.6,.1,.9,.1,.9,.4},{.9,.6,.9,.9,.6,.9},{.4,.9,.1,.9,.1,.6}}},
    layout={{{.1,.1,.9,.1,.9,.9,.1,.9,.1,.1},{.1,.35,.9,.35},{.4,.35,.4,.9}}},
    log={{{.2,.1,.8,.1,.8,.9,.2,.9,.2,.1},{.35,.3,.65,.3},{.35,.5,.65,.5},{.35,.7,.55,.7}}},
    info={{{.1,.1,.9,.1,.9,.9,.1,.9,.1,.1},{.5,.42,.5,.78},{.49,.25,.51,.25}}},
    power={{{.5,.05,.5,.5},{.28,.2,.12,.4,.12,.7,.35,.9,.65,.9,.88,.7,.88,.4,.72,.2}}},
}
local function icon(key,parent,pos,size)
    local data=assert(shapes[key],"ไม่มีไอคอน: "..key)
    local box=new("Frame",{BackgroundTransparency=1,Size=UDim2.fromOffset(size,size),Position=pos},parent)
    for _,path in ipairs(data[1]) do
        for i=1,#path-2,2 do
            local x1,y1,x2,y2=path[i]*size,path[i+1]*size,path[i+2]*size,path[i+3]*size
            local dx,dy=x2-x1,y2-y1
            local segment=new("Frame",{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,
                BackgroundColor3=C.accent,Size=UDim2.fromOffset(math.max(2,math.sqrt(dx*dx+dy*dy)),2),
                Position=UDim2.fromOffset((x1+x2)/2,(y1+y2)/2),Rotation=math.deg(math.atan2(dy,dx))},box)
            round(segment,2)
        end
    end
end
local gui=own(new("ScreenGui",{Name="UniversalHub",ResetOnSpawn=false,DisplayOrder=50,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,IgnoreGuiInset=false},LP:WaitForChild("PlayerGui")))
local panel=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(config.panelX,config.panelY),
    Size=UDim2.fromOffset(660,580),BackgroundColor3=C.bg,BorderSizePixel=0,ClipsDescendants=true},gui)
round(panel,20)
new("UIStroke",{Color=Color3.fromRGB(53,74,98)},panel)
local logo=new("Frame",{Position=UDim2.fromOffset(16,16),Size=UDim2.fromOffset(42,42),BackgroundColor3=C.accent,BorderSizePixel=0},panel)
round(logo,13)
local logoText=text("U",logo,UDim2.fromScale(1,1),UDim2.new(),26)
logoText.TextColor3=C.bg logoText.TextXAlignment=Enum.TextXAlignment.Center
local title=text("ศูนย์ควบคุม",panel,UDim2.new(1,-210,0,32),UDim2.fromOffset(70,8),22)
title.Active=true title.Font=Enum.Font.SourceSansBold
local sub=text("ฐานร่วมทุกแมพ • รุ่น "..VERSION,panel,UDim2.new(1,-210,0,28),UDim2.fromOffset(70,38),14)
sub.TextColor3=C.muted
local minimize=button("ย่อ",panel,UDim2.fromOffset(48,44),UDim2.new(1,-114,0,16))
local close=button("ปิด",panel,UDim2.fromOffset(48,44),UDim2.new(1,-60,0,16))
local nav=new("ScrollingFrame",{Position=UDim2.fromOffset(14,80),Size=UDim2.new(1,-28,0,56),
    BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=2,AutomaticCanvasSize=Enum.AutomaticSize.X,
    CanvasSize=UDim2.new(),ScrollingDirection=Enum.ScrollingDirection.X},panel)
new("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6)},nav)
local pages,tabButtons={},{}
local function selectTab(key)
    for name,page in pairs(pages) do
        page.Visible=name==key
        tabButtons[name].BackgroundColor3=name==key and C.accent or C.card
        tabButtons[name].TextColor3=name==key and C.bg or C.muted
    end
end
local function addPage(key,name)
    assert(not pages[key],"หมวดซ้ำ")
    local tab=button(name,nav,UDim2.fromOffset(114,48),UDim2.new())
    local page=new("ScrollingFrame",{Position=UDim2.fromOffset(14,146),Size=UDim2.new(1,-28,1,-214),
        BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,ScrollBarImageColor3=C.accent,
        AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),Visible=false},panel)
    new("UIListLayout",{Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder},page)
    new("UIPadding",{PaddingRight=UDim.new(0,8),PaddingBottom=UDim.new(0,8)},page)
    pages[key]=page tabButtons[key]=tab
    track(tab.Activated:Connect(function() selectTab(key) end))
end
for _,item in ipairs({{"move","เคลื่อนที่"},{"position","ตำแหน่ง"},{"visual","ผู้เล่น"},{"click","ออโต้คลิก"},{"server","เซิร์ฟเวอร์"},{"settings","ตั้งค่า"}}) do addPage(item[1],item[2]) end
selectTab("move")
status=text("พร้อมใช้งาน • สวิตช์ทั้งหมดเริ่มต้นเป็นปิด",panel,UDim2.new(1,-32,0,52),UDim2.new(0,16,1,-60),14)
status.TextColor3=C.muted
local orders={}
local function card(page,name,description,key,height)
    assert(pages[page],"ไม่มีหมวด")
    orders[page]=(orders[page] or 0)+1
    local f=new("Frame",{Size=UDim2.new(1,0,0,height or 108),BackgroundColor3=C.card,
        BorderSizePixel=0,LayoutOrder=orders[page]},pages[page])
    round(f,14) icon(key,f,UDim2.fromOffset(12,14),22)
    local heading=text(name,f,UDim2.new(1,-150,0,44),UDim2.fromOffset(44,4),18)
    heading.Font=Enum.Font.SourceSansSemibold
    local desc=text(description,f,UDim2.new(1,-150,0,54),UDim2.fromOffset(44,48),14)
    desc.TextColor3=C.muted
    return f,heading,desc
end
local function paint(b,on)
    b.Text=on and "เปิด" or "ปิด"
    b.BackgroundColor3=on and C.accent or Color3.fromRGB(39,52,73)
    b.TextColor3=on and C.bg or C.text
end
local function set(name,value)
    local f=assert(features[name],"ไม่มีฟีเจอร์")
    if value and selectorActive then notify("เลือกแมพหรือเปิด Universal ก่อน") return false end
    if name=="tapTeleport" and value and state.autoclick then
        notify("ปิดออโต้คลิกก่อนใช้แตะย้ายตำแหน่ง")
        return false
    end
    if state[name]==value then return true end
    local before=state[name]
    state[name]=value
    local ok,err=pcall(f.callback,value)
    if not ok then
        state[name]=before
        pcall(f.callback,before)
        notify("เปิดใช้งานไม่ได้: "..tostring(err))
    end
    paint(f.button,state[name])
    return ok
end
local function toggle(page,id,name,description,key,callback)
    assert(not features[id],"ฟีเจอร์ซ้ำ")
    local f=card(page,name,description,key)
    local b=button("ปิด",f,UDim2.fromOffset(88,48),UDim2.new(1,-100,.5,-24))
    state[id]=false features[id]={button=b,callback=callback or function() end}
    paint(b,false)
    track(b.Activated:Connect(function() set(id,not state[id]) end))
end
local function action(page,name,description,key,caption,callback)
    local f=card(page,name,description,key)
    local b=button(caption,f,UDim2.fromOffset(88,48),UDim2.new(1,-100,.5,-24))
    track(b.Activated:Connect(function() guarded(callback) end))
    return b
end
local function number(page,key,name,description,iconKey,step,suffix)
    local f,h,d=card(page,name,description,iconKey,140)
    h.Size=UDim2.new(1,-56,0,36) d.Size=UDim2.new(1,-56,0,38) d.Position=UDim2.fromOffset(44,38)
    local minus=button("−",f,UDim2.fromOffset(44,44),UDim2.fromOffset(44,86))
    local input=new("TextBox",{Position=UDim2.fromOffset(94,86),Size=UDim2.fromOffset(86,44),
        BackgroundColor3=Color3.fromRGB(35,47,65),TextColor3=C.text,BorderSizePixel=0,
        Font=Enum.Font.SourceSans,TextSize=18,ClearTextOnFocus=false,RichText=false},f)
    round(input)
    local plus=button("+",f,UDim2.fromOffset(44,44),UDim2.fromOffset(186,86))
    local function refresh() input.Text=string.format("%g",config[key])..(suffix or "") end
    local function assign(value)
        if movementNumbers[key] and finite(value) and value>bounds[key][2] then
            notify("ค่าเกินช่วงตัวเลขที่ระบบรองรับ") refresh() return
        end
        if finite(value) then
            value=math.clamp(value,bounds[key][1],bounds[key][2])
            if key=="slot" or key=="espColor" or key=="clickMode" or key=="rejoinAttempts" then value=math.floor(value) end
            config[key]=math.floor(value*100+.5)/100
        else notify("กรุณาใส่ตัวเลขที่ถูกต้อง") end
        refresh()
    end
    track(minus.Activated:Connect(function() assign(config[key]-step) end))
    track(plus.Activated:Connect(function() assign(config[key]+step) end))
    track(input.FocusLost:Connect(function()
        local raw=input.Text:gsub("%%",""):gsub("x","")
        assign(tonumber(raw))
    end))
    table.insert(refreshers,refresh) refresh()
end
local function option(page,key,name,description,iconKey)
    local b=action(page,name,description,iconKey,"",function() end)
    local function refresh() paint(b,config[key]) end
    track(b.Activated:Connect(function() config[key]=not config[key] refresh() end))
    table.insert(refreshers,refresh) refresh()
end
local function refresh() for _,fn in ipairs(refreshers) do fn() end end
local floatButtons={}
local dragMode=false
local function clampPanel()
    local size=gui.AbsoluteSize
    if size.X<=0 or size.Y<=0 then return end
    panel.Size=UDim2.fromOffset(math.max(1,math.min(selectorActive and 840 or 660,size.X-24)),math.max(1,math.min(selectorActive and 700 or 580,size.Y-24)))
    local half=panel.AbsoluteSize/2
    local x=math.clamp(config.panelX*size.X,half.X,math.max(half.X,size.X-half.X))
    local y=math.clamp(config.panelY*size.Y,half.Y,math.max(half.Y,size.Y-half.Y))
    panel.Position=UDim2.fromOffset(x,y)
    title.Text=selectorActive and "เลือกแมพ" or (size.X<420 and "เมนูหลัก" or "ศูนย์ควบคุม")
    sub.Visible=size.X>=420
    selectorResize()
end
local function positionFloats()
    local size=gui.AbsoluteSize
    if size.X<=0 or size.Y<=0 then return end
    for _,item in ipairs(floatButtons) do
        local n=math.floor(56*config.buttonScale)
        item.button.Size=UDim2.fromOffset(n,n)
        item.button.Position=UDim2.fromOffset(math.clamp(config[item.key.."X"]*size.X,0,math.max(0,size.X-n)),
            math.clamp(config[item.key.."Y"]*size.Y,0,math.max(0,size.Y-n)))
    end
end
local function draggable(o,onMove,enabled,base)
    local active,start,original
    track(o.InputBegan:Connect(function(i)
        if not enabled() then return end
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            active=i start=i.Position original=(base or o).Position
        end
    end))
    track(Input.InputChanged:Connect(function(i)
        if not active then return end
        if i==active or (active.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement) then
            local delta=i.Position-start
            onMove(original,delta)
        end
    end))
    track(Input.InputEnded:Connect(function(i) if i==active then active=nil end end))
end
draggable(title,function(original,delta)
    -- Use the actual panel position at the start of each drag, including subsequent drags.
    local size=gui.AbsoluteSize
    if size.X<=0 or size.Y<=0 then return end
    config.panelX=math.clamp((original.X.Scale*size.X+original.X.Offset+delta.X)/size.X,0,1)
    config.panelY=math.clamp((original.Y.Scale*size.Y+original.Y.Offset+delta.Y)/size.Y,0,1)
    clampPanel()
end,function() return true end,panel)
local vertical=0
local function floating(key,caption)
    local b=button(caption,gui,UDim2.fromOffset(56,56),UDim2.new())
    table.insert(floatButtons,{key=key,button=b})
    draggable(b,function(original,delta)
        local size=gui.AbsoluteSize
        if size.X<=0 or size.Y<=0 then return end
        config[key.."X"]=math.clamp((original.X.Offset+delta.X)/size.X,0,1)
        config[key.."Y"]=math.clamp((original.Y.Offset+delta.Y)/size.Y,0,1)
        positionFloats()
    end,function() return dragMode end)
    return b
end
local menu=floating("menu","เมนู")
local up=floating("up","ขึ้น")
local down=floating("down","ลง")
up.Visible=false down.Visible=false menu.Visible=false
track(minimize.Activated:Connect(function() panel.Visible=false menu.Visible=true end))
track(menu.Activated:Connect(function() if not dragMode then panel.Visible=true menu.Visible=false end end))
local held={}
local function hold(b,value)
    track(b.InputBegan:Connect(function(i)
        if dragMode then return end
        if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
            held[i]=value vertical=value
        end
    end))
end
hold(up,1) hold(down,-1)
track(Input.InputEnded:Connect(function(i) if held[i] then held[i]=nil vertical=0 end end))
track(Input.WindowFocusReleased:Connect(function() held={} vertical=0 end))
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() clampPanel() positionFloats() end))
clampPanel() positionFloats()
-- Auto-clicker: no game-specific remotes, and never catches up with a click burst.
local clickButton=floating("clickButton","เริ่ม\nคลิก")
clickButton.Visible=not selectorActive
positionFloats()
local virtualInput
pcall(function() virtualInput=game:GetService("VirtualInputManager") end)
local gameGui
pcall(function() gameGui=game:GetService("GuiService") end)
local clickHeld={}
local selectingPoint=false
local waitForRelease
local focused=true
local lastClick=os.clock()
local pendingRelease
local clickCount=0
local pointGui=own(new("ScreenGui",{Name="UniversalClickPoint",ResetOnSpawn=false,
    IgnoreGuiInset=true,DisplayOrder=2001,Enabled=false},LP.PlayerGui))
local pointBar=new("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,12),
    Size=UDim2.fromOffset(292,112),BackgroundColor3=C.bg,BorderSizePixel=0},pointGui)
round(pointBar,14)
local pointHint=text("ลากเป้าไปที่จุดคลิก แล้วกดเสร็จ",pointBar,
    UDim2.new(1,-20,0,42),UDim2.fromOffset(10,4),18)
pointHint.TextXAlignment=Enum.TextXAlignment.Center
local confirmPoint=button("เสร็จ",pointBar,UDim2.fromOffset(124,48),UDim2.fromOffset(14,54))
local cancelPoint=button("ยกเลิก",pointBar,UDim2.fromOffset(124,48),UDim2.fromOffset(154,54))
local markerGui=own(new("ScreenGui",{Name="UniversalClickMarker",ResetOnSpawn=false,
    IgnoreGuiInset=true,DisplayOrder=2000,Enabled=false},LP.PlayerGui))
local marker=new("Frame",{Name="UniversalClickTarget",AnchorPoint=Vector2.new(.5,.5),
    Size=UDim2.fromOffset(46,46),BackgroundColor3=Color3.fromRGB(12,18,28),
    BackgroundTransparency=.2,Active=false,BorderSizePixel=0},markerGui)
round(marker,46)
local targetStroke=new("UIStroke",{Color=C.accent,Thickness=3},marker)
for _,shape in ipairs({
    {UDim2.new(1,14,0,2),UDim2.new(0,-7,.5,-1)},
    {UDim2.new(0,2,1,14),UDim2.new(.5,-1,0,-7)},
}) do
    new("Frame",{Size=shape[1],Position=shape[2],BackgroundColor3=C.accent,
        BorderSizePixel=0,Active=false},marker)
end
local markerDot=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(6,6),
    Position=UDim2.fromScale(.5,.5),BackgroundColor3=Color3.fromRGB(255,107,119),
    BorderSizePixel=0,Active=false},marker)
round(markerDot,6)
local targetLabel=text("เป้าคลิก",marker,UDim2.fromOffset(160,30),UDim2.new(.5,-80,1,10),17)
targetLabel.TextXAlignment=Enum.TextXAlignment.Center
targetLabel.TextStrokeTransparency=.1
local targetHandle=new("TextButton",{Name="UniversalClickTargetHandle",Text="",
    AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
    Size=UDim2.fromOffset(88,88),BackgroundTransparency=1,BorderSizePixel=0,Visible=false},marker)
local targetDrag
local pointBeforeEdit
local beginPointSelection
local function positionTarget()
    local camera=workspace.CurrentCamera
    if not camera then return end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then return end
    marker.Position=UDim2.fromOffset(config.clickPointX*size.X,config.clickPointY*size.Y)
end
positionTarget()
local function releaseClick()
    if pendingRelease and virtualInput then
        local p=pendingRelease
        local ok=pcall(function() virtualInput:SendMouseButtonEvent(p.X,p.Y,0,false,game,0) end)
        if ok then pendingRelease=nil end
    end
end
local function refreshClickButton()
    clickButton.Text=config.clickMode==2 and "กดค้าง\nคลิก" or (state.autoclick and "หยุด\nคลิก" or "เริ่ม\nคลิก")
    clickButton.BackgroundColor3=state.autoclick and C.accent or Color3.fromRGB(39,52,73)
    clickButton.TextColor3=state.autoclick and C.bg or C.text
end
toggle("click","autoclick","ออโต้คลิก","ตั้งจุดก่อนเปิด แล้ว ย่อเมนู เพื่อเริ่มคลิก","clicking",function(on)
    if on then
        assert(config.clickReady,"ลากเป้าแล้วกดเสร็จก่อนเปิดใช้งาน")
        assert(virtualInput,"ตัวรันนี้ไม่มีระบบจำลองคลิกที่รองรับ")
        releaseClick()
        assert(not pendingRelease,"ตัวรันยังปล่อยปุ่มคลิกเดิมไม่ได้")
        if features.tapTeleport and state.tapTeleport then set("tapTeleport",false) end
        lastClick=os.clock()
        notify("ออโต้คลิกพร้อม • ย่อเมนูเพื่อทำงาน")
    else
        clickHeld={} releaseClick()
        markerGui.Enabled=config.clickMarker and pages.click.Visible
    end
    refreshClickButton()
end)
number("click","clickCPS","ความถี่การคลิก","จำนวนครั้งต่อวินาที 1–30 ขึ้นอยู่กับเฟรมเรต","frequency",1)
local modeButton
modeButton=action("click","โหมดการคลิก","ต่อเนื่อง หรือ กดปุ่มลอยค้างเพื่อคลิก","clickMode","ต่อเนื่อง",function()
    config.clickMode=config.clickMode==1 and 2 or 1
    clickHeld={} lastClick=os.clock() refreshClickButton()
    modeButton.Text=config.clickMode==1 and "ต่อเนื่อง" or "กดค้าง"
end)
table.insert(refreshers,function()
    modeButton.Text=config.clickMode==1 and "ต่อเนื่อง" or "กดค้าง"
    if state.autoclick and not config.clickReady then set("autoclick",false) end
    clickHeld={} lastClick=os.clock() refreshClickButton()
end)
local function endPointSelection(commit)
    if not selectingPoint then return end
    if commit then
        config.clickReady=true
        notify(string.format("ใช้เป้าคลิกที่ %.1f%% / %.1f%% • ย่อเมนูแล้วเปิดคลิก",
            config.clickPointX*100,config.clickPointY*100))
    elseif pointBeforeEdit then
        config.clickPointX=pointBeforeEdit.x config.clickPointY=pointBeforeEdit.y
        config.clickReady=pointBeforeEdit.ready
        notify("ยกเลิกการย้ายเป้าแล้ว")
    end
    selectingPoint=false targetDrag=nil pointBeforeEdit=nil waitForRelease=nil
    pointGui.Enabled=false panel.Visible=true menu.Visible=false
    positionTarget()
    lastClick=os.clock()
end
beginPointSelection=function()
    if selectingPoint then return end
    pointBeforeEdit={x=config.clickPointX,y=config.clickPointY,ready=config.clickReady}
    selectingPoint=true clickHeld={} waitForRelease=nil
    panel.Visible=false menu.Visible=false pointGui.Enabled=true markerGui.Enabled=true
    targetHandle.Visible=true positionTarget()
    notify("ลากเป้าให้ตรงตำแหน่ง แล้วกดเสร็จ • ยังไม่ส่งคลิกขณะจัดวาง")
end
action("click","เลือกจุดคลิก","มีเป้าให้ลาก กดเสร็จเพื่อยืนยันตำแหน่ง","touchPoint","ลากเป้า",beginPointSelection)
track(confirmPoint.Activated:Connect(function() endPointSelection(true) end))
track(cancelPoint.Activated:Connect(function() endPointSelection(false) end))
track(targetHandle.InputBegan:Connect(function(i)
    if i.UserInputType~=Enum.UserInputType.Touch and i.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    if state.autoclick and not selectingPoint then return end
    beginPointSelection()
    local camera=workspace.CurrentCamera
    if not camera then return end
    targetDrag={input=i,start=i.Position,x=config.clickPointX*camera.ViewportSize.X,
        y=config.clickPointY*camera.ViewportSize.Y}
    waitForRelease=i
end))
track(Input.InputChanged:Connect(function(i)
    local drag=targetDrag
    if not selectingPoint or not drag then return end
    if i~=drag.input and not (drag.input.UserInputType==Enum.UserInputType.MouseButton1 and
        i.UserInputType==Enum.UserInputType.MouseMovement) then return end
    local camera=workspace.CurrentCamera
    if not camera then return end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then return end
    local delta=i.Position-drag.start
    config.clickPointX=math.clamp((drag.x+delta.X)/size.X,0,1)
    config.clickPointY=math.clamp((drag.y+delta.Y)/size.Y,0,1)
    positionTarget()
end))
local _,liveHeading,liveClickStatus=card("click","สถานะออโต้คลิก","ยังไม่เปิด","info",116)
liveHeading.Size=UDim2.new(1,-56,0,42)
liveClickStatus.Size=UDim2.new(1,-56,0,62)
liveClickStatus.Name="UniversalClickStatus"
local clickInputError=false
option("click","clickMarker","แสดงจุดคลิก","แสดงเป้าในหมวดคลิกและระหว่างเปิดออโต้คลิก","touchPoint")
action("click","จำนวนการคลิกที่ส่ง","นับการส่งอินพุตสำเร็จ ไม่ใช่ผลตอบรับของเกม","info","ดู",function()
    notify("ส่งอินพุตคลิกแล้ว "..clickCount.." ครั้ง • ไม่ยืนยันว่าเกมรับทุกครั้ง")
end)
track(clickButton.Activated:Connect(function()
    if not dragMode and config.clickMode==1 then set("autoclick",not state.autoclick) end
end))
track(clickButton.InputBegan:Connect(function(i)
    if dragMode or config.clickMode~=2 then return end
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        if not state.autoclick and not set("autoclick",true) then return end
        clickHeld[i]=true
    end
end))
track(Input.InputEnded:Connect(function(i)
    clickHeld[i]=nil
    if targetDrag and targetDrag.input==i then targetDrag=nil end
    if waitForRelease==i then waitForRelease=nil lastClick=os.clock() end
end))
track(Input.WindowFocusReleased:Connect(function() focused=false clickHeld={} targetDrag=nil waitForRelease=nil releaseClick() end))
track(Input.WindowFocused:Connect(function() focused=true lastClick=os.clock() end))
local lastClickViewport
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    local size=gui.AbsoluteSize
    if lastClickViewport and lastClickViewport.X>0 and lastClickViewport.Y>0 and
        (size.X~=lastClickViewport.X or size.Y~=lastClickViewport.Y) then
        targetDrag=nil waitForRelease=nil
        if state.autoclick then set("autoclick",false) end
        if config.clickReady then config.clickReady=false notify("หน้าจอเปลี่ยนขนาด • กรุณาเลือกจุดคลิกใหม่") end
    end
    lastClickViewport=size
end))
lastClickViewport=gui.AbsoluteSize
table.insert(cleanups,function() selectingPoint=false targetDrag=nil clickHeld={} releaseClick() end)
track(Run.Heartbeat:Connect(function()
    if dead then return end
    local camera=workspace.CurrentCamera
    local char=LP.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    local paused=not focused or selectingPoint or waitForRelease or panel.Visible or dragMode
        or not hum or hum.Health<=0 or Input:GetFocusedTextBox()~=nil or (gameGui and gameGui.MenuIsOpen)
    local running=state.autoclick and config.clickReady and not paused and
        (config.clickMode==1 or next(clickHeld)~=nil)
    -- Keep the target visible while the click tab is open, even when paused.
    markerGui.Enabled=camera~=nil and (selectingPoint or
        (config.clickMarker and (state.autoclick or (panel.Visible and pages.click.Visible))))
    targetHandle.Visible=selectingPoint or (not state.autoclick and panel.Visible and pages.click.Visible)
    marker.Size=UDim2.fromOffset(selectingPoint and 58 or 46,selectingPoint and 58 or 46)
    targetLabel.Text=selectingPoint and "ลากเป้า" or "เป้าคลิก"
    positionTarget()
    local reason="กำลังส่งคลิก"
    if selectingPoint then reason="พัก: กำลังลากเป้า"
    elseif not state.autoclick then reason=clickInputError and "หยุด: ตัวรันปฏิเสธอินพุต" or "ปิดอยู่"
    elseif not config.clickReady then reason="พัก: กรุณายืนยันตำแหน่งเป้า"
    elseif panel.Visible then reason="พัก: เมนูเปิด ให้กดย่อ"
    elseif waitForRelease then reason="พัก: รอปล่อยนิ้ว"
    elseif not focused then reason="พัก: ออกจากหน้าต่าง"
    elseif dragMode then reason="พัก: กำลังจัดปุ่มลอย"
    elseif not hum or hum.Health<=0 then reason="พัก: ตัวละครยังไม่พร้อม"
    elseif Input:GetFocusedTextBox()~=nil then reason="พัก: กำลังพิมพ์"
    elseif gameGui and gameGui.MenuIsOpen then reason="พัก: เมนู Roblox เปิด"
    elseif config.clickMode==2 and next(clickHeld)==nil then reason="รอกดปุ่มลอยค้าง" end
    liveClickStatus.Text=reason.." • ส่งแล้ว "..clickCount.." ครั้ง"
    if state.autoclick and panel.Visible and pages.click.Visible then
        status.Text="ออโต้คลิก: "..reason.." • ส่งแล้ว "..clickCount.." ครั้ง"
    end
    if not running or not camera then lastClick=os.clock() return end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then return end
    local x=math.clamp(math.floor(size.X*config.clickPointX+.5),0,math.max(0,size.X-1))
    local y=math.clamp(math.floor(size.Y*config.clickPointY+.5),0,math.max(0,size.Y-1))
    marker.Position=UDim2.fromOffset(x,y)
    for _,object in ipairs(LP.PlayerGui:GetGuiObjectsAtPosition(x,y)) do
        if object:IsDescendantOf(gui) then
            lastClick=os.clock()
            liveClickStatus.Text="พัก: เป้าทับปุ่มของ Hub • ส่งแล้ว "..clickCount.." ครั้ง"
            return
        end
    end
    local now=os.clock()
    if now-lastClick<1/config.clickCPS then return end
    lastClick=now
    pendingRelease={X=x,Y=y}
    local downOK,downError=pcall(function() virtualInput:SendMouseButtonEvent(x,y,0,true,game,0) end)
    local upOK,upError=pcall(function() virtualInput:SendMouseButtonEvent(x,y,0,false,game,0) end)
    if upOK then pendingRelease=nil end
    if not downOK or not upOK then
        clickInputError=true
        set("autoclick",false)
        notify("ออโต้คลิกหยุด • ตัวรันปฏิเสธอินพุต: "..tostring(downError or upError))
        return
    end
    clickInputError=false
    clickCount=clickCount+1
    liveClickStatus.Text="กำลังส่งคลิก • ส่งแล้ว "..clickCount.." ครั้ง"
end))
local originals=setmetatable({},{__mode="k"})
local collisions=setmetatable({},{__mode="k"})
local function character()
    local char=LP.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health>0 then return char,hum,root end
end
local function remember(hum)
    if not originals[hum] then originals[hum]={speed=hum.WalkSpeed,power=hum.JumpPower,height=hum.JumpHeight,rotate=hum.AutoRotate} end
    return originals[hum]
end
local flightObjects={}
local flightRoot
local flightHum,flightRotate
local hoverPosition
local platformY
local function clearFlight()
    for _,o in ipairs(flightObjects) do o:Destroy() end
    flightObjects={} flightRoot=nil
    if flightHum and flightHum.Parent then pcall(function() flightHum.AutoRotate=flightRotate end) end
    flightHum=nil flightRotate=nil
end
local floor
local function clearFloor() if floor then floor:Destroy() floor=nil end platformY=nil end
local function restoreCollision()
    for part,value in pairs(collisions) do
        if part.Parent then pcall(function() part.CanCollide=value end) end
        collisions[part]=nil
    end
end
local function mutuallyExclusive(id,enabled)
    if not enabled then clearFlight() clearFloor() return end
    for _,other in ipairs({"fly","hover","airwalk"}) do if other~=id and state[other] then set(other,false) end end
    local _,hum,root=character()
    if root then remember(hum) hoverPosition=root.Position end
end
toggle("move","speed","วิ่งเร็ว","ปรับความเร็วด้านล่าง เกมอาจจำกัดค่านี้","run",function(on)
    if not on then for hum,v in pairs(originals) do if hum.Parent then hum.WalkSpeed=v.speed end end end
end)
number("move","speed","ความเร็ววิ่ง","กรอกค่าเกิน 150 ได้ • ไม่รับค่าอนันต์","gauge",4)
toggle("move","fly","บิน","เดินด้วยจอยหรือ WASD ใช้ปุ่มขึ้นและลง","wing",function(on)
    mutuallyExclusive("fly",on) up.Visible=on down.Visible=on vertical=0
end)
number("move","flySpeed","ความเร็วบิน","กรอกค่าเกิน 150 ได้ • ไม่รับค่าอนันต์","wingSpeed",5)
toggle("move","jump","กระโดดสูง","รองรับเกมที่ใช้ JumpPower หรือ JumpHeight","jump",function(on)
    if not on then for hum,v in pairs(originals) do if hum.Parent then hum.JumpPower=v.power hum.JumpHeight=v.height end end end
end)
number("move","jump","พลังการกระโดด","กรอกค่าเกิน 200 ได้ • แปลงเป็นความสูงตามแรงโน้มถ่วง","height",5)
toggle("move","infiniteJump","กระโดดกลางอากาศ","กดกระโดดซ้ำได้ขณะลอยอยู่","doubleJump")
toggle("move","noclip","เดินทะลุสิ่งกีดขวาง","ปิดการชนของตัวละครฝั่งเครื่องนี้","wall",function(on) if not on then restoreCollision() end end)
toggle("move","hover","ลอยตัวอยู่กับที่","ยึดตำแหน่งกลางอากาศ เปิดแล้วจะหยุดบิน","hover",function(on) mutuallyExclusive("hover",on) end)
toggle("move","airwalk","เดินกลางอากาศ","สร้างพื้นรองรับใต้เท้า กระโดดเพื่อยกพื้นขึ้น","platform",function(on) mutuallyExclusive("airwalk",on) end)
local function resetFeatures()
    for id in pairs(features) do if state[id] then set(id,false) end end
    clearFlight() clearFloor() restoreCollision()
    vertical=0 notify("ปิดทุกฟีเจอร์และคืนค่าการเคลื่อนที่แล้ว")
end
action("move","คืนค่าการเคลื่อนที่","ปิดระบบเคลื่อนที่และคืนค่าเดิม","reset","คืนค่า",function()
    for _,id in ipairs({"speed","fly","jump","infiniteJump","noclip","hover","airwalk","tapTeleport"}) do if features[id] then set(id,false) end end
    notify("คืนค่าการเคลื่อนที่แล้ว")
end)
track(Input.JumpRequest:Connect(function()
    if state.infiniteJump then local _,hum=character() if hum then guarded(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end end
end))
local function restoreCharacter()
    clearFlight() clearFloor() restoreCollision()
    for hum,v in pairs(originals) do
        if hum.Parent then pcall(function() hum.WalkSpeed=v.speed hum.JumpPower=v.power hum.JumpHeight=v.height hum.AutoRotate=v.rotate end) end
    end
end
track(LP.CharacterRemoving:Connect(restoreCharacter))
local function teleportTo(cf)
    local char,_,root=character()
    assert(root,"ตัวละครยังไม่พร้อม")
    root.AssemblyLinearVelocity=Vector3.new()
    char:PivotTo(cf)
    if state.hover then hoverPosition=root.Position end
    if state.airwalk then clearFloor() end
    notify("ย้ายตำแหน่งฝั่งเครื่องแล้ว • เกมอาจปรับตำแหน่งกลับ")
end
toggle("position","tapTeleport","แตะเพื่อย้ายตำแหน่ง","มือถือแตะฉากสองครั้ง • คอมกด Ctrl แล้วคลิก","cursor")
local lastTap,lastPoint=0,nil
local function worldTap(i,processed)
    if processed or selectingPoint or not state.tapTeleport or Input:GetFocusedTextBox() then return end
    local touch=i.UserInputType==Enum.UserInputType.Touch
    if not touch and i.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    local point=Vector2.new(i.Position.X,i.Position.Y)
    for _,object in ipairs(LP.PlayerGui:GetGuiObjectsAtPosition(point.X,point.Y)) do
        if object:IsDescendantOf(gui) or object:IsA("GuiButton") or object:IsA("TextBox") then return end
    end
    if touch then
        local now=os.clock()
        local double=lastPoint and now-lastTap<.35 and (point-lastPoint).Magnitude<32
        lastTap=now lastPoint=point
        if not double then return end
        lastTap=0 lastPoint=nil
    elseif not (Input:IsKeyDown(Enum.KeyCode.LeftControl) or Input:IsKeyDown(Enum.KeyCode.RightControl)) then return end
    guarded(function()
        local camera=assert(workspace.CurrentCamera,"ยังไม่พบกล้อง")
        local ray=camera:ScreenPointToRay(point.X,point.Y)
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances=LP.Character and {LP.Character} or {}
        local hit=workspace:Raycast(ray.Origin,ray.Direction*5000,params)
        assert(hit,"ไม่พบพื้นหรือจุดหมาย")
        teleportTo(CFrame.new(hit.Position+Vector3.new(0,4,0)))
    end)
end
track(Input.InputBegan:Connect(worldTap))
number("position","slot","ช่องจุดหมาย","เลือกช่อง 1 ถึง 5 แยกตามแมพ","pin",1)
action("position","บันทึกจุดหมาย","เก็บตำแหน่งปัจจุบันในช่องที่เลือก","savePin","บันทึก",function()
    local _,_,root=character() assert(root,"ตัวละครยังไม่พร้อม")
    config.waypoints[tostring(config.slot)]={root.CFrame:GetComponents()}
    saveSettings()
end)
action("position","กลับจุดหมาย","กลับไปช่องจุดหมายที่บันทึกไว้","destination","ไป",function()
    local point=config.waypoints[tostring(config.slot)] assert(point,"ช่องนี้ยังไม่มีจุดหมาย")
    teleportTo(CFrame.new(table.unpack(point)))
end)
action("position","ลบจุดหมาย","ลบเฉพาะช่องที่เลือก","trash","ลบ",function()
    config.waypoints[tostring(config.slot)]=nil saveSettings()
end)
local markers={}
local palette={C.accent,Color3.fromRGB(255,185,75),Color3.fromRGB(126,166,255),Color3.fromRGB(245,128,181)}
local function removeMarker(player)
    local m=markers[player]
    if m then m.highlight:Destroy() m.tag:Destroy() markers[player]=nil end
end
local function clearMarkers() for player in pairs(markers) do removeMarker(player) end end
toggle("visual","esp","แสดงตำแหน่งผู้เล่น","ไฮไลต์ตัวละครที่เครื่องโหลดมาแล้ว","eye",function(on) if not on then clearMarkers() end end)
number("visual","espDistance","ระยะแสดงผู้เล่น","หน่วยสตัด จำกัดระยะเพื่อลดความรก","range",100)
number("visual","espScale","ขนาดป้ายผู้เล่น","ขยายชื่อ ข้อมูล และแถบเลือดพร้อมกัน","size",.1,"x")
option("visual","teamCheck","ตรวจทีม","ซ่อนผู้เล่นทีมเดียวกันเมื่อเกมมีระบบทีม","team")
option("visual","names","แสดงชื่อ","เปิดหรือปิดชื่อเหนือผู้เล่น","name")
option("visual","health","แสดงพลังชีวิต","แสดงเลือดปัจจุบันของผู้เล่น","heart")
option("visual","distance","แสดงระยะทาง","ระยะจากกล้องถึงตัวละคร","distance")
local colorButton
colorButton=action("visual","สีไฮไลต์","เลือกสีมิ้นต์ ส้ม ฟ้า หรือชมพู","palette","เปลี่ยน",function()
    config.espColor=config.espColor%#palette+1
    notify("เปลี่ยนสีไฮไลต์แล้ว")
end)
local function updateESP()
    if not state.esp then return end
    local camera=workspace.CurrentCamera
    if not camera then return end
    local seen={}
    for _,p in ipairs(Players:GetPlayers()) do
        local char=p.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local sameTeam=not LP.Neutral and not p.Neutral and LP.Team==p.Team
        if p~=LP and hum and root and hum.Health>0 and not (config.teamCheck and sameTeam) then
            local distance=(camera.CFrame.Position-root.Position).Magnitude
            if distance<=config.espDistance then
                seen[p]=true
                if markers[p] and markers[p].character~=char then removeMarker(p) end
                if not markers[p] then
                    local h=new("Highlight",{Adornee=char,FillTransparency=.8,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop},gui)
                    local tag=new("BillboardGui",{Adornee=root,Size=UDim2.fromOffset(190,86),
                        StudsOffset=Vector3.new(0,4.5,0),AlwaysOnTop=true,LightInfluence=0},gui)
                    local plate=new("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(9,14,23),
                        BackgroundTransparency=.12,BorderSizePixel=0},tag)
                    round(plate,8)
                    local border=new("UIStroke",{Color=C.accent,Transparency=.25,Thickness=1},plate)
                    local name=text("",plate,UDim2.new(1,-20,0,26),UDim2.fromOffset(10,3),18)
                    name.Name="ESPPlayerName"
                    name.Font=Enum.Font.SourceSansBold name.TextXAlignment=Enum.TextXAlignment.Center
                    name.TextWrapped=false name.TextTruncate=Enum.TextTruncate.AtEnd
                    local stats=text("",plate,UDim2.new(1,-20,0,38),UDim2.fromOffset(10,30),15)
                    stats.Name="ESPPlayerStats"
                    stats.TextXAlignment=Enum.TextXAlignment.Center stats.TextWrapped=false
                    local bar=new("Frame",{Size=UDim2.new(1,-24,0,5),Position=UDim2.fromOffset(12,70),
                        BackgroundColor3=Color3.fromRGB(51,61,77),BorderSizePixel=0},plate)
                    round(bar,4)
                    local fill=new("Frame",{Name="ESPHealthFill",Size=UDim2.fromScale(1,1),
                        BackgroundColor3=C.accent,BorderSizePixel=0},bar)
                    round(fill,4)
                    markers[p]={character=char,highlight=h,tag=tag,name=name,stats=stats,bar=bar,fill=fill,border=border}
                end
                local m=markers[p]
                m.highlight.FillColor=palette[config.espColor] m.highlight.OutlineColor=palette[config.espColor]
                local scale=config.espScale
                local nameHeight=config.names and 26 or 0
                local showStats=config.health or config.distance
                local statsHeight=showStats and ((config.health and config.distance) and 38 or 22) or 0
                local height=10+nameHeight+statsHeight+(config.health and 12 or 0)
                local width=math.min(190*scale,math.max(1,camera.ViewportSize.X-20))
                m.tag.Size=UDim2.fromOffset(width,height*scale)
                m.tag.Enabled=config.names or showStats
                m.name.Visible=config.names m.name.Text=p.DisplayName
                m.name.TextSize=math.floor(18*scale)
                m.name.Size=UDim2.new(1,-20,0,26*scale)
                m.name.Position=UDim2.fromOffset(10,3*scale)
                m.stats.Visible=showStats m.stats.TextSize=math.floor(15*scale)
                m.stats.Position=UDim2.fromOffset(10,(4+nameHeight)*scale)
                m.stats.Size=UDim2.new(1,-20,0,statsHeight*scale)
                local values={}
                local maximum=math.max(hum.MaxHealth or 100,1)
                if config.health then table.insert(values,"เลือด "..math.floor(hum.Health).."/"..math.floor(maximum)) end
                if config.distance then table.insert(values,"ระยะ "..math.floor(distance).." สตัด") end
                m.stats.Text=table.concat(values,"\n")
                m.bar.Visible=config.health
                m.bar.Position=UDim2.fromOffset(12,(6+nameHeight+statsHeight)*scale)
                m.bar.Size=UDim2.new(1,-24,0,5*scale)
                local ratio=math.clamp(hum.Health/maximum,0,1)
                m.fill.Size=UDim2.fromScale(ratio,1)
                m.fill.BackgroundColor3=ratio<=.3 and Color3.fromRGB(255,100,116)
                    or (ratio<=.65 and Color3.fromRGB(255,192,89) or Color3.fromRGB(73,218,155))
                m.border.Color=palette[config.espColor]
            end
        end
    end
    for p in pairs(markers) do if not seen[p] then removeMarker(p) end end
end
track(Players.PlayerRemoving:Connect(removeMarker))
-- Best-effort reconnect while this client and runtime are still alive.
-- No hooks to prevent Kick and no authentication/ban bypass.
local reconnectWatchers={}
local reconnectPending
local reconnectInFlight=false
local reconnectLastMessage=""
local reconnectPollAt=0
local reconnectCanPoll=false
local function clearReconnect()
    for _,connection in ipairs(reconnectWatchers) do connection:Disconnect() end
    reconnectWatchers={} reconnectPending=nil reconnectLastMessage="" reconnectCanPoll=false
end
local function observeDisconnect(message)
    if dead or not state.autorejoin or type(message)~="string" then return end
    if not message:find("%S") then reconnectLastMessage="" return end
    if message==reconnectLastMessage then return end
    reconnectLastMessage=message
    if reconnectPending then return end
    if features.autoclick and state.autoclick then set("autoclick",false) end
    reconnectPending={attempts=0,nextAt=os.clock()+config.rejoinDelay}
    notify("พบข้อความหลุด/ถูกเตะ • จะลองกลับเข้าใน "..config.rejoinDelay.." วินาที")
end
local function subscribeReconnect(name,callback)
    local ok,connection=pcall(function() return gameGui[name]:Connect(callback) end)
    if ok and connection then table.insert(reconnectWatchers,connection) return true end
    return false
end
toggle("server","autorejoin","กลับเข้าอัตโนมัติ","เมื่อพบข้อความหลุด/ถูกเตะ และตัวรันยังทำงานอยู่","reconnect",function(on)
    clearReconnect()
    if not on then notify("ปิดกลับเข้าอัตโนมัติและยกเลิกคำขอที่ยังไม่ส่งแล้ว") return end
    assert(not reconnectInFlight,"คำขอเดิมยังไม่จบ กรุณารอสักครู่")
    assert(gameGui,"ตัวรันนี้อ่านสถานะการเชื่อมต่อไม่ได้")
    subscribeReconnect("UiMessageChanged",function(kind,message)
        local ok,name=pcall(function() return kind.Name end)
        name=ok and name or tostring(kind)
        if type(name)=="string" and name:lower():find("error",1,true) then
            observeDisconnect(message)
        end
    end)
    subscribeReconnect("ErrorMessageChanged",observeDisconnect)
    local ok,message=pcall(function() return gameGui:GetErrorMessage() end)
    reconnectCanPoll=ok and type(message)=="string"
    assert(#reconnectWatchers>0 or reconnectCanPoll,
        "ตัวรันไม่อนุญาตให้อ่านข้อความหลุด ไม่สามารถเปิดระบบนี้ได้")
    reconnectPollAt=os.clock()
    notify("เฝ้าตรวจข้อความหลุดแล้ว • แอปปิดหรือตัวรันหยุดจะกลับเองไม่ได้")
    if reconnectCanPoll then observeDisconnect(message) end
end)
number("server","rejoinDelay","เวลารอก่อนกลับเข้า","วินาที เว้นช่วงเพิ่มเมื่อเชื่อมต่อไม่สำเร็จ","clock",5)
number("server","rejoinAttempts","จำนวนครั้งที่ลองกลับเข้า","ครบแล้วปิดระบบ ต้องเปิดใหม่เอง","retries",1)
option("server","rejoinFallback","ใช้เซิร์ฟเวอร์ใหม่เมื่อจำเป็น","ครั้งแรกลองเซิร์ฟเวอร์เดิม ครั้งถัดไปให้ Roblox เลือกใหม่","shuffle")
table.insert(cleanups,clearReconnect)
track(Run.Heartbeat:Connect(function()
    if dead or not state.autorejoin then return end
    local now=os.clock()
    if reconnectCanPoll and now-reconnectPollAt>=1 then
        reconnectPollAt=now
        local ok,message=pcall(function() return gameGui:GetErrorMessage() end)
        if ok then observeDisconnect(message)
        elseif #reconnectWatchers==0 then
            set("autorejoin",false)
            notify("หยุดกลับเข้าอัตโนมัติ: ไม่สามารถอ่านสถานะการเชื่อมต่อได้")
            return
        end
    end
    local pending=reconnectPending
    if not pending or reconnectInFlight or now<pending.nextAt then return end
    if pending.attempts>=config.rejoinAttempts then
        set("autorejoin",false)
        notify("หยุดกลับเข้าอัตโนมัติหลังลองครบ "..config.rejoinAttempts.." ครั้ง")
        return
    end
    pending.attempts=pending.attempts+1
    pending.nextAt=now+math.min(120,config.rejoinDelay*2^(pending.attempts-1))
    reconnectInFlight=true
    local attempt=pending.attempts
    local useNew=config.rejoinFallback and attempt>1
    task.spawn(function()
        if dead or not state.autorejoin or reconnectPending~=pending then reconnectInFlight=false return end
        notify("กำลังขอกลับเข้า ครั้ง "..attempt.."/"..config.rejoinAttempts..
            (useNew and " • ให้ Roblox เลือกเซิร์ฟเวอร์" or " • เซิร์ฟเวอร์เดิม"))
        local ok,err=pcall(function()
            if useNew or game.JobId=="" then Teleport:Teleport(game.PlaceId,LP)
            else Teleport:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP) end
        end)
        reconnectInFlight=false
        if dead or reconnectPending~=pending then return end
        if ok then notify("ส่งคำขอกลับเข้าแล้ว • ยังไม่ยืนยันว่าเชื่อมต่อสำเร็จ")
        else notify("กลับเข้าไม่สำเร็จ: "..tostring(err).." • รอก่อนลองครั้งถัดไป") end
    end)
end))
action("server","เข้าเซิร์ฟเวอร์เดิมใหม่","เริ่มเชื่อมต่อใหม่ อาจเสียความคืบหน้าที่ยังไม่บันทึก","rejoin","เข้าใหม่",function()
    Teleport:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP)
    notify("ส่งคำขอเข้าเซิร์ฟเวอร์เดิมใหม่แล้ว")
end)
local hopping=false
action("server","เปลี่ยนเซิร์ฟเวอร์","ค้นหาเซิร์ฟเวอร์สาธารณะที่ยังมีที่ว่าง","server","ค้นหา",function()
    assert(not hopping,"กำลังค้นหาเซิร์ฟเวอร์")
    hopping=true notify("กำลังค้นหาเซิร์ฟเวอร์สาธารณะ...")
    task.spawn(function()
        local ok,err=pcall(function()
            local cursor=""
            for _=1,5 do
                if dead then return end
                local url="https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100"
                if cursor~="" then url=url.."&cursor="..Http:UrlEncode(cursor) end
                local data=Http:JSONDecode(game:HttpGet(url))
                assert(type(data)=="table" and type(data.data)=="table","ข้อมูลเซิร์ฟเวอร์ไม่ถูกต้อง")
                for _,server in ipairs(data.data) do
                    if type(server.id)=="string" and server.id~="" and server.id~=game.JobId and type(server.playing)=="number" and type(server.maxPlayers)=="number" and server.playing<server.maxPlayers then
                        if dead then return end
                        Teleport:TeleportToPlaceInstance(game.PlaceId,server.id,LP)
                        notify("ส่งคำขอย้ายเซิร์ฟเวอร์แล้ว") return
                    end
                end
                cursor=data.nextPageCursor
                if type(cursor)~="string" or cursor=="" then break end
            end
            notify("ยังไม่พบเซิร์ฟเวอร์ว่างใน 5 หน้าที่ค้นหา")
        end)
        hopping=false
        if not ok and not dead then notify("เปลี่ยนเซิร์ฟเวอร์ไม่ได้: "..tostring(err)) end
    end)
end)
track(Teleport.TeleportInitFailed:Connect(function(player,_,message)
    if player==LP then notify("เชื่อมต่อเซิร์ฟเวอร์ไม่สำเร็จ: "..tostring(message)) end
end))
action("settings","บันทึกการตั้งค่า","บันทึกค่าปรับ จุดหมาย และตำแหน่งปุ่มแยกแมพ","disk","บันทึก",saveSettings)
action("settings","โหลดการตั้งค่า","โหลดค่าปรับ สวิตช์ไม่เปิดเองเมื่อเริ่มสคริปต์","load","โหลด",function() loadSettings(false) refresh() clampPanel() positionFloats() end)
number("settings","buttonScale","ขนาดปุ่มลอย","ปรับขนาดปุ่มเมนู ขึ้นลง และออโต้คลิก","size",.1,"x")
local arrangeButton
arrangeButton=action("settings","จัดตำแหน่งปุ่มลอย","กดจัดวางแล้วลากปุ่ม กดเสร็จเมื่อจัดเรียบร้อย","layout","จัดวาง",function()
    dragMode=not dragMode
    menu.Visible=dragMode or not panel.Visible
    up.Visible=dragMode or state.fly down.Visible=dragMode or state.fly
    arrangeButton.Text=dragMode and "เสร็จ" or "จัดวาง"
    notify(dragMode and "ลากปุ่มเมนู ขึ้น ลง และออโต้คลิก • กดเสร็จเมื่อจัดเรียบร้อย" or "จัดตำแหน่งเสร็จแล้ว • กดบันทึกเพื่อเก็บค่า")
end)
action("settings","คืนค่าทุกฟีเจอร์","ปิดสวิตช์ทั้งหมดและคืนค่าที่แก้","reset","คืนค่า",resetFeatures)
action("settings","ค่าเริ่มต้น","ปิดระบบและคืนค่าปรับ รวมจุดหมายในหน่วยความจำ","trash","คืนค่า",function()
    resetFeatures()
    for k,v in pairs(defaults) do config[k]=v end
    config.waypoints={} refresh() clampPanel() positionFloats()
    notify("คืนค่าเริ่มต้นแล้ว • กดบันทึกหากต้องการเขียนทับไฟล์เดิม")
end)
local overlay=new("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=C.bg,BorderSizePixel=0,Visible=false,ZIndex=10},panel)
round(overlay,20)
local logClose=button("กลับ",overlay,UDim2.fromOffset(64,44),UDim2.new(1,-80,0,14))
logClose.ZIndex=11
text("ประวัติสถานะ",overlay,UDim2.new(1,-110,0,44),UDim2.fromOffset(16,14),21).ZIndex=11
local logScroll=new("ScrollingFrame",{Position=UDim2.fromOffset(16,74),Size=UDim2.new(1,-32,1,-90),
    BackgroundTransparency=1,BorderSizePixel=0,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ZIndex=11},overlay)
local logText=text("",logScroll,UDim2.new(1,-14,0,0),UDim2.new(),16)
logText.AutomaticSize=Enum.AutomaticSize.Y logText.TextYAlignment=Enum.TextYAlignment.Top logText.ZIndex=12
track(logClose.Activated:Connect(function() overlay.Visible=false end))
action("settings","ประวัติสถานะและข้อผิดพลาด","แสดงข้อความล่าสุดไม่เกิน 40 รายการ","log","ดู",function()
    logText.Text=table.concat(logs,"\n\n") overlay.Visible=true
end)
action("settings","ข้อมูลสคริปต์และแมพ","ดูรุ่น หมายเลขแมพ และความสามารถตัวรัน","info","ดู",function()
    logText.Text="ยูนิเวอร์แซล ฮับ รุ่น "..VERSION.."\nแมพ: "..game.PlaceId.."\nจักรวาล: "..game.GameId..
        "\nโมดูล: "..activeMapName..
        "\nรหัสไฟล์: "..(buildInfo and buildInfo.Commit or "เรียกไฟล์หลักโดยตรง")..
        "\nเวลาโหลด: "..(buildInfo and buildInfo.LoadedAt or "ไม่ได้ตรวจผ่าน Loader ล่าสุด")..
        "\nบันทึกไฟล์: "..(folderCap and "พร้อมใช้" or "หน่วยความจำชั่วคราว")..
        "\nอัปเดต: ปลดเพดานพลังการกระโดดและความเร็วบิน"
    overlay.Visible=true
end)
local api={}
function api.Destroy()
    if dead then return end
    resetFeatures() restoreCharacter() clearMarkers()
    dead=true
    for _,c in ipairs(links) do c:Disconnect() end
    for i=#cleanups,1,-1 do pcall(cleanups[i]) end
    for _,o in ipairs(owned) do o:Destroy() end
    if env.UniversalHub==api then env.UniversalHub=nil end
end
api.AddPage=addPage api.AddToggle=toggle api.AddAction=action api.Notify=notify api.Track=track
api.SetFeature=set api.Reset=resetFeatures
api.PlaceId=game.PlaceId api.GameId=game.GameId api.Version=VERSION
function api.OnCleanup(fn) table.insert(cleanups,fn) end
action("settings","ปิดและล้างสคริปต์","คืนค่าเดิม ล้างปุ่มและการเชื่อมต่อทั้งหมด","power","ปิด",api.Destroy)
track(close.Activated:Connect(api.Destroy))
local lastESP,lastFloat=0,0
local movementErrorAt=-100
local function movement()
    local char,hum,root=character()
    if not char then clearFlight() clearFloor() return end
    if state.speed or state.jump or state.fly or state.hover then remember(hum) end
    if state.speed then hum.WalkSpeed=config.speed end
    if state.jump then
        if hum.UseJumpPower then hum.JumpPower=config.jump
        else hum.JumpHeight=math.min(MAX_NATIVE_FLOAT,config.jump^2/(2*math.max(workspace.Gravity,1))) end
    end
    if state.fly or state.hover then
        if flightRoot~=root then
            clearFlight() remember(hum) flightRoot=root hoverPosition=root.Position
            flightHum=hum flightRotate=hum.AutoRotate
            local a=new("Attachment",{},root)
            local velocity=new("LinearVelocity",{Attachment0=a,MaxForce=math.huge,
                RelativeTo=Enum.ActuatorRelativeTo.World,VectorVelocity=Vector3.new()},root)
            local orient=new("AlignOrientation",{Attachment0=a,Mode=Enum.OrientationAlignmentMode.OneAttachment,
                MaxTorque=math.huge,Responsiveness=25},root)
            flightObjects={a,velocity,orient}
        end
        hum.AutoRotate=false
        local camera=workspace.CurrentCamera
        local velocity=Vector3.new()
        if state.fly and camera then
            local look=camera.CFrame.LookVector
            local right=camera.CFrame.RightVector
            local flat=Vector3.new(look.X,0,look.Z)
            if flat.Magnitude>.01 then flat=flat.Unit end
            local direction=hum.MoveDirection
            velocity=(look*direction:Dot(flat)+right*direction:Dot(right))
            if velocity.Magnitude>1 then velocity=velocity.Unit end
            local keys=0
            if not Input:GetFocusedTextBox() then
                if Input:IsKeyDown(Enum.KeyCode.Space) then keys=keys+1 end
                if Input:IsKeyDown(Enum.KeyCode.LeftControl) then keys=keys-1 end
            end
            velocity=(velocity+Vector3.new(0,vertical+keys,0))
            if velocity.Magnitude>1 then velocity=velocity.Unit end
            velocity=velocity*config.flySpeed
        elseif state.hover then
            local delta=hoverPosition-root.Position
            velocity=delta.Magnitude>.05 and delta*8 or Vector3.new()
            if velocity.Magnitude>80 then velocity=velocity.Unit*80 end
        end
        flightObjects[2].VectorVelocity=velocity
        if camera then flightObjects[3].CFrame=camera.CFrame end
    end
    if state.airwalk then
        local below=root.Position.Y-hum.HipHeight-root.Size.Y/2-.3
        platformY=platformY and math.max(platformY,below) or below
        if not floor then floor=new("Part",{Name="UniversalAirFloor",Anchored=true,CanCollide=true,
            Size=Vector3.new(9,.4,9),Transparency=.55,Color=C.accent},workspace) end
        floor.CFrame=CFrame.new(root.Position.X,platformY,root.Position.Z)
    end
end
track(Run.Heartbeat:Connect(function()
    local now=os.clock()
    local ok,err=pcall(movement)
    if not ok and now-movementErrorAt>5 then movementErrorAt=now notify("ระบบเคลื่อนที่: "..tostring(err)) end
    if now-lastESP>.15 then
        lastESP=now
        local espOK,espError=pcall(updateESP)
        if not espOK then set("esp",false) notify("แสดงผู้เล่นหยุดทำงาน: "..tostring(espError)) end
    end
    if now-lastFloat>.2 then lastFloat=now positionFloats() end
end))
track(Run.Stepped:Connect(function()
    if not state.noclip then return end
    local char=LP.Character
    if char then
        for _,part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if collisions[part]==nil then collisions[part]=part.CanCollide end
                part.CanCollide=false
            end
        end
    end
end))
env.UniversalHub=api
local function buildMapSelector()
    local cardLinks={}
    local cards={}
    local moduleScope
    local root=new("Frame",{Name="MapSelector",Position=UDim2.fromOffset(0,80),
        Size=UDim2.new(1,0,1,-148),BackgroundColor3=C.bg,BorderSizePixel=0,ZIndex=20},panel)
    local scroll=new("ScrollingFrame",{Name="MapSelectorScroll",Position=UDim2.fromOffset(14,0),
        Size=UDim2.new(1,-28,1,0),BackgroundTransparency=1,BorderSizePixel=0,
        ScrollBarThickness=4,ScrollBarImageColor3=C.accent,AutomaticCanvasSize=Enum.AutomaticSize.Y,
        CanvasSize=UDim2.new()},root)
    new("UIListLayout",{Padding=UDim.new(0,12),SortOrder=Enum.SortOrder.LayoutOrder},scroll)
    new("UIPadding",{PaddingRight=UDim.new(0,8),PaddingBottom=UDim.new(0,8)},scroll)
    local prefFile="universal-hub-games.json"
    local preferences={favorites={},recent={}}
    local function loadPreferences()
        local raw=memory.selector
        if folderCap then local ok,value=pcall(read,prefFile) if ok then raw=value end end
        if not raw then return end
        local ok,value=pcall(Http.JSONDecode,Http,raw)
        if not ok or type(value)~="table" or value.schema~=1 then return end
        if type(value.favorites)=="table" then
            local count=0
            for id,on in pairs(value.favorites) do
                if type(id)=="string" and #id<100 and on==true then
                    preferences.favorites[id]=true count=count+1
                    if count>=200 then break end
                end
            end
        end
        if type(value.recent)=="table" then
            local seen={}
            for _,id in ipairs(value.recent) do
                if type(id)=="string" and #id<100 and not seen[id] then
                    table.insert(preferences.recent,id) seen[id]=true
                    if #preferences.recent>=20 then break end
                end
            end
        end
    end
    local function savePreferences()
        local ok,raw=pcall(Http.JSONEncode,Http,{schema=1,favorites=preferences.favorites,recent=preferences.recent})
        if not ok then notify("บันทึกรายการแมพไม่ได้") return end
        memory.selector=raw
        if folderCap then
            local written=pcall(write,prefFile,raw)
            if not written then notify("เก็บรายการแมพชั่วคราวแล้ว • เขียนไฟล์ไม่ได้") end
        end
    end
    loadPreferences()
    local function recent(id)
        for i=#preferences.recent,1,-1 do if preferences.recent[i]==id then table.remove(preferences.recent,i) end end
        table.insert(preferences.recent,1,id)
        if #preferences.recent>20 then table.remove(preferences.recent) end
        savePreferences()
    end
    local function moduleReady(item)
        return type(item)=="table" and type(item.Start)=="function" and
            item.Status~="development" and item.Status~="planned" and item.Status~="disabled"
    end
    local function validPlace(id) return finite(id) and id>0 and id==math.floor(id) end
    local currentId=(registry.Places or {})[game.PlaceId] and "place:"..game.PlaceId or
        ((registry.Universes or {})[game.GameId] and "universe:"..game.GameId or "place:"..game.PlaceId)
    local current={id=currentId,name=extension and tostring(extension.Name or "แมพปัจจุบัน") or "แมพ #"..game.PlaceId,
        entry=extension,placeId=game.PlaceId,current=true,ready=moduleReady(extension)}
    local records={current}
    local universal={id="universal",name="Universal",base=true,ready=true,
        description="ระบบพื้นฐานร่วม ใช้กับแมพที่กำลังเล่น"}
    table.insert(records,universal)
    for id,item in pairs(registry.Places or {}) do
        if validPlace(id) and id~=game.PlaceId and type(item)=="table" and #records<200 then
            table.insert(records,{id="place:"..id,name=tostring(item.Name or "แมพ #"..id),
                placeId=id,entry=item,ready=moduleReady(item)})
        end
    end
    for id,item in pairs(registry.Universes or {}) do
        if validPlace(id) and id~=game.GameId and type(item)=="table" and #records<200 then
            table.insert(records,{id="universe:"..id,name=tostring(item.Name or "จักรวาล #"..id),
                placeId=validPlace(item.PlaceId) and item.PlaceId or nil,entry=item,ready=moduleReady(item)})
        end
    end
    local banner=new("Frame",{Size=UDim2.new(1,0,0,88),BackgroundColor3=C.card,BorderSizePixel=0,LayoutOrder=1},scroll)
    round(banner,14)
    local currentName=text("กำลังเล่น: "..current.name,banner,UDim2.new(1,-172,0,42),UDim2.fromOffset(12,4),18)
    currentName.Font=Enum.Font.SourceSansSemibold
    local currentState=text(current.ready and "มีโมดูลพร้อมใช้งาน" or "ใช้ระบบพื้นฐานได้",banner,
        UDim2.new(1,-172,0,32),UDim2.fromOffset(12,46),14)
    currentState.TextColor3=C.muted
    local currentLaunch=button(current.ready and "เปิดแมพนี้" or "เปิด Universal",banner,
        UDim2.fromOffset(142,48),UDim2.new(1,-154,.5,-24))
    currentLaunch.Name="LaunchCurrentMap"
    currentLaunch.BackgroundColor3=C.accent currentLaunch.TextColor3=C.bg
    local search=new("TextBox",{Name="MapSearch",Size=UDim2.new(1,0,0,48),Text="",PlaceholderText="ค้นหาชื่อแมพ...",
        PlaceholderColor3=C.muted,ClearTextOnFocus=false,BackgroundColor3=C.card,TextColor3=C.text,
        Font=Enum.Font.SourceSans,TextSize=18,BorderSizePixel=0,RichText=false,LayoutOrder=2},scroll)
    round(search,12)
    local filterRow=new("Frame",{Size=UDim2.new(1,0,0,46),BackgroundTransparency=1,LayoutOrder=3},scroll)
    new("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6)},filterRow)
    local filter="all"
    local filterButtons={}
    local grid=new("Frame",{Name="MapGrid",Size=UDim2.new(1,0,0,0),BackgroundTransparency=1,LayoutOrder=4},scroll)
    local gridLayout=new("UIGridLayout",{CellPadding=UDim2.fromOffset(12,12),SortOrder=Enum.SortOrder.LayoutOrder},grid)
    local empty=text("ไม่พบแมพในรายการนี้",scroll,UDim2.new(1,0,0,48),UDim2.new(),17)
    empty.Name="MapEmptyState" empty.LayoutOrder=5 empty.Visible=false empty.TextXAlignment=Enum.TextXAlignment.Center
    local universalLaunch=button("ใช้ระบบพื้นฐาน Universal",scroll,UDim2.new(1,0,0,48),UDim2.new())
    universalLaunch.LayoutOrder=6 universalLaunch.Name="LaunchUniversal"
    local info=text("ทะเบียนยังไม่มีแมพเฉพาะเพิ่มเติม • เพิ่มแมพจริงได้ภายหลัง",scroll,
        UDim2.new(1,0,0,48),UDim2.new(),14)
    info.LayoutOrder=7 info.TextColor3=C.muted
    if #records>2 or current.ready then info.Text="เลือกแมพปัจจุบัน หรือดูรายละเอียดแมพอื่นก่อนเข้าเกม" end
    local detail=new("Frame",{Name="MapDetails",Size=UDim2.fromScale(1,1),BackgroundColor3=C.bg,
        BorderSizePixel=0,Visible=false,ZIndex=30},root)
    local detailScroll=new("ScrollingFrame",{Position=UDim2.fromOffset(14,0),Size=UDim2.new(1,-28,1,0),
        BackgroundTransparency=1,BorderSizePixel=0,AutomaticCanvasSize=Enum.AutomaticSize.Y,
        CanvasSize=UDim2.new(),ScrollBarThickness=4},detail)
    new("UIListLayout",{Padding=UDim.new(0,12),SortOrder=Enum.SortOrder.LayoutOrder},detailScroll)
    local detailBack=button("กลับรายการแมพ",detailScroll,UDim2.new(1,0,0,46),UDim2.new())
    detailBack.LayoutOrder=1
    local detailTitle=text("",detailScroll,UDim2.new(1,0,0,60),UDim2.new(),24)
    detailTitle.Font=Enum.Font.SourceSansBold detailTitle.LayoutOrder=2
    local detailBody=text("",detailScroll,UDim2.new(1,0,0,142),UDim2.new(),17)
    detailBody.TextYAlignment=Enum.TextYAlignment.Top detailBody.LayoutOrder=3
    local detailJoin=button("เข้าเกมนี้",detailScroll,UDim2.new(1,0,0,48),UDim2.new())
    detailJoin.Name="JoinSelectedMap" detailJoin.LayoutOrder=4
    local selectedRecord
    local visibleCount=0
    local function clearCards()
        for _,connection in ipairs(cardLinks) do connection:Disconnect() end
        cardLinks={}
        for _,item in ipairs(cards) do item:Destroy() end
        cards={}
    end
    local function relayout()
        local columns=panel.AbsoluteSize.X>=600 and 2 or 1
        gridLayout.FillDirectionMaxCells=columns
        gridLayout.CellSize=UDim2.new(1/columns,-12*(columns-1)/columns,0,248)
        grid.Size=UDim2.new(1,0,0,visibleCount>0 and math.ceil(visibleCount/columns)*260-12 or 0)
    end
    local function stopModule()
        local scope=moduleScope
        if not scope then return end
        moduleScope=nil scope.alive=false
        for _,id in ipairs(scope.features) do
            if features[id] then if state[id] then set(id,false) end features[id]=nil state[id]=nil end
        end
        for _,connection in ipairs(scope.connections) do connection:Disconnect() end
        for i=#links,1,-1 do
            if scope.connectionSet[links[i]] then table.remove(links,i) end
        end
        for i=#scope.cleanups,1,-1 do guarded(scope.cleanups[i]) end
        for _,frame in ipairs(scope.frames) do frame:Destroy() end
        for _,key in ipairs(scope.pages) do
            if pages[key] then pages[key]:Destroy() tabButtons[key]:Destroy() end
            pages[key]=nil tabButtons[key]=nil orders[key]=nil
        end
    end
    local function startModule(item)
        if not item then return true end
        local scope={alive=true,features={},connections={},connectionSet={},cleanups={},frames={},pages={}}
        moduleScope=scope
        local proxy=setmetatable({},{__index=api})
        local function rememberConnection(connection)
            if not scope.connectionSet[connection] then
                scope.connectionSet[connection]=true table.insert(scope.connections,connection)
            end
        end
        local function captureLinks(fn)
            assert(scope.alive,"โมดูลถูกปิดแล้ว")
            local start=#links
            local ok,result=pcall(fn)
            for i=start+1,#links do rememberConnection(links[i]) end
            if not ok then error(result) end
            return result
        end
        proxy.AddPage=function(key,name)
            assert(type(key)=="string" and key~="" and type(name)=="string","ข้อมูลหมวดแมพไม่ถูกต้อง")
            captureLinks(function() addPage(key,name) end)
            table.insert(scope.pages,key)
        end
        proxy.AddToggle=function(page,id,name,description,key,callback)
            assert(pages[page] and type(id)=="string" and type(name)=="string" and type(description)=="string" and shapes[key],
                "ข้อมูลฟีเจอร์แมพไม่ถูกต้อง")
            captureLinks(function() toggle(page,id,name,description,key,callback) end)
            table.insert(scope.features,id) table.insert(scope.frames,features[id].button.Parent)
        end
        proxy.AddAction=function(...)
            local args={...}
            assert(pages[args[1]] and type(args[2])=="string" and type(args[3])=="string" and shapes[args[4]]
                and type(args[5])=="string" and type(args[6])=="function","ข้อมูลปุ่มแมพไม่ถูกต้อง")
            local b=captureLinks(function() return action(table.unpack(args)) end)
            table.insert(scope.frames,b.Parent)
            return b
        end
        proxy.Track=function(connection)
            if not scope.alive then connection:Disconnect() error("โมดูลถูกปิดแล้ว") end
            rememberConnection(connection) return track(connection)
        end
        proxy.OnCleanup=function(callback) assert(scope.alive,"โมดูลถูกปิดแล้ว") table.insert(scope.cleanups,callback) end
        local ok,err=pcall(item.Start,proxy)
        if not ok or not scope.alive or dead then
            stopModule()
            if not ok then notify("เปิดโมดูลแมพไม่สำเร็จ: "..tostring(err)) end
            return false
        end
        return true
    end
    local function openCore(record)
        resetFeatures() stopModule()
        local item=(record and record.ready and not record.base) and record.entry or nil
        if item and not startModule(item) then return false end
        activeMapName=item and record.name or "ฐานทั่วไป"
        selectorActive=false root.Visible=false detail.Visible=false nav.Visible=true
        clickButton.Visible=true
        title.Text="ศูนย์ควบคุม" sub.Text=activeMapName.." • รุ่น "..VERSION
        selectTab("move") clampPanel() positionFloats()
        recent(record and record.id or "universal")
        notify("เปิด "..activeMapName.." แล้ว • ทุกฟีเจอร์เริ่มปิด")
        return true
    end
    local render
    local function showSelector()
        if dead then return end
        resetFeatures() stopModule()
        selectorActive=true root.Visible=true detail.Visible=false nav.Visible=false
        activeMapName="ยังไม่ได้เลือก"
        for _,page in pairs(pages) do page.Visible=false end
        clickButton.Visible=false up.Visible=false down.Visible=false
        dragMode=false markerGui.Enabled=false pointGui.Enabled=false selectingPoint=false targetDrag=nil
        title.Text="เลือกแมพ" sub.Text="สคริปต์เดียว • รุ่น "..VERSION
        render() clampPanel()
        notify("เลือกแมพปัจจุบัน หรือเปิดระบบพื้นฐาน Universal")
    end
    local function showDetail(record)
        selectedRecord=record detail.Visible=true
        detailTitle.Text=record.name
        local statusText=record.base and "ระบบพื้นฐานพร้อมใช้" or
            (record.ready and "โมดูลพร้อมใช้" or "โมดูลเฉพาะยังไม่พร้อม")
        detailBody.Text=statusText.."\nรุ่นโมดูล: "..tostring(record.entry and record.entry.Version or "ยังไม่ระบุ")..
            "\n"..tostring(record.entry and record.entry.Description or record.description or "ใช้ระบบพื้นฐานร่วมกับโมดูลเฉพาะแมพ")..
            "\n\nการเลือกการ์ดไม่ย้ายเกม ต้องกดเข้าเกมนี้เพื่อยืนยัน"
        detailJoin.Text=(record.current or record.base) and "เปิดระบบ" or
            (record.placeId and "เข้าเกมนี้" or "ยังไม่มี PlaceId สำหรับเข้าเกม")
    end
    local function activateRecord(record)
        if record.current or record.base then
            openCore(record)
        else showDetail(record) end
    end
    render=function()
        clearCards()
        local query=search.Text:lower()
        local recentIndex={}
        for index,id in ipairs(preferences.recent) do recentIndex[id]=index end
        local matches={}
        for _,record in ipairs(records) do
            local allowed=filter=="all" or (filter=="favorites" and preferences.favorites[record.id]) or
                (filter=="recent" and recentIndex[record.id])
            if allowed and (query=="" or record.name:lower():find(query,1,true)) then table.insert(matches,record) end
        end
        table.sort(matches,function(a,b)
            if filter=="recent" then return recentIndex[a.id]<recentIndex[b.id] end
            if a.current~=b.current then return a.current==true end
            if a.name==b.name then return a.id<b.id end
            return a.name:lower()<b.name:lower()
        end)
        visibleCount=#matches empty.Visible=visibleCount==0
        for index,record in ipairs(matches) do
            local f=new("Frame",{Name="MapCard_"..record.id,BackgroundColor3=C.card,BorderSizePixel=0,LayoutOrder=index},grid)
            round(f,14) table.insert(cards,f)
            local imageFrame=new("Frame",{Position=UDim2.fromOffset(10,10),Size=UDim2.new(1,-20,0,92),
                BackgroundColor3=Color3.fromRGB(38,61,77),BorderSizePixel=0,ClipsDescendants=true},f)
            round(imageFrame,10)
            local fallback=text(record.base and "U" or "เกม",imageFrame,UDim2.fromScale(1,1),UDim2.new(),30)
            fallback.TextColor3=C.accent fallback.TextXAlignment=Enum.TextXAlignment.Center
            if record.placeId then
                new("ImageLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
                    Image=tostring(record.entry and record.entry.Thumbnail or
                    ("rbxthumb://type=GameIcon&id="..record.placeId.."&w=150&h=150")),ScaleType=Enum.ScaleType.Crop},imageFrame)
            end
            local heading=text(record.name,f,UDim2.new(1,-20,0,42),UDim2.fromOffset(10,106),18)
            heading.Font=Enum.Font.SourceSansSemibold heading.TextTruncate=Enum.TextTruncate.AtEnd
            local stateText=record.base and "ระบบพื้นฐาน • พร้อมใช้" or
                (record.current and (record.ready and "แมพปัจจุบัน • พร้อมใช้" or "แมพปัจจุบัน • ฐานทั่วไป") or
                (record.ready and "พร้อมใช้" or "กำลังพัฒนา"))
            local badge=text(stateText,f,UDim2.new(1,-20,0,28),UDim2.fromOffset(10,150),14)
            badge.TextColor3=C.accent
            local open=button((record.current or record.base) and "เปิดระบบ" or "รายละเอียด",f,
                UDim2.new(1,-76,0,46),UDim2.fromOffset(10,188))
            open.Name="OpenMap_"..record.id
            table.insert(cardLinks,open.Activated:Connect(function() guarded(activateRecord,record) end))
            local favorite=button(preferences.favorites[record.id] and "★" or "☆",f,
                UDim2.fromOffset(46,46),UDim2.new(1,-56,0,188))
            favorite.Name="FavoriteMap_"..record.id favorite.TextSize=25
            favorite.TextColor3=preferences.favorites[record.id] and C.accent or C.muted
            table.insert(cardLinks,favorite.Activated:Connect(function()
                preferences.favorites[record.id]=not preferences.favorites[record.id] or nil
                savePreferences() render()
            end))
        end
        for key,b in pairs(filterButtons) do
            b.BackgroundColor3=key==filter and C.accent or C.card b.TextColor3=key==filter and C.bg or C.muted
        end
        relayout()
    end
    for _,item in ipairs({{"all","ทั้งหมด"},{"favorites","รายการโปรด"},{"recent","ใช้ล่าสุด"}}) do
        local key=item[1]
        local b=button(item[2],filterRow,UDim2.new(1/3,-4,1,0),UDim2.new())
        b.Name="MapFilter_"..key filterButtons[key]=b
        track(b.Activated:Connect(function() filter=key render() end))
    end
    track(search:GetPropertyChangedSignal("Text"):Connect(render))
    track(currentLaunch.Activated:Connect(function() guarded(openCore,current) end))
    track(universalLaunch.Activated:Connect(function() guarded(openCore,universal) end))
    track(detailBack.Activated:Connect(function() detail.Visible=false end))
    track(detailJoin.Activated:Connect(function()
        local record=selectedRecord
        if not record then return end
        if record.current or record.base then guarded(activateRecord,record)
        elseif record.placeId then
            guarded(function() Teleport:Teleport(record.placeId,LP) notify("ส่งคำขอเข้า "..record.name.." แล้ว") end)
        else notify("ทะเบียนแมพนี้ยังไม่มี PlaceId สำหรับเข้าเกม") end
    end))
    selectorResize=relayout
    track(panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
    api.OpenUniversal=function() return openCore(universal) end
    api.OpenCurrentMap=function() return openCore(current) end
    api.ShowSelector=showSelector
    action("settings","กลับหน้าเลือกแมพ","ปิดฟีเจอร์และล้างโมดูลก่อนกลับรายการแมพ","layout","เลือกแมพ",showSelector)
    api.OnCleanup(function() stopModule() clearCards() selectorResize=function() end end)
    showSelector()
    -- Query only display metadata. Failure leaves the PlaceId label and Universal usable.
    task.spawn(function()
        local ok,product=pcall(function()
            return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId,Enum.InfoType.Asset)
        end)
        if dead or not ok or type(product)~="table" or type(product.Name)~="string" then return end
        if not extension then current.name=product.Name end
        currentName.Text="กำลังเล่น: "..current.name
        if selectorActive then render() end
    end)
end
buildMapSelector()
return api







