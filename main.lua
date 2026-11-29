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
local VERSION="3.1.0"
local registry=env.UniversalHubRegistry or {Places={},Universes={}}
local extension=(registry.Places or {})[game.PlaceId] or (registry.Universes or {})[game.GameId]
local config={speed=32,jump=85,flySpeed=45,espDistance=1000,teamCheck=true,
    names=true,health=true,distance=true,espColor=1,buttonScale=1,
    waypoints={},slot=1,panelX=.5,panelY=.5,menuX=.04,menuY=.5,upX=.9,upY=.32,downX=.9,downY=.44}
local defaults={}
for k,v in pairs(config) do defaults[k]=v end
defaults.waypoints={}
local bounds={speed={8,150},jump={10,200},flySpeed={5,150},espDistance={50,5000},
    espColor={1,4},buttonScale={.8,1.5},slot={1,5},panelX={0,1},panelY={0,1},
    menuX={0,1},menuY={0,1},upX={0,1},upY={0,1},downX={0,1},downY={0,1}}
local state={}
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
        if finite(value) then
            value=math.clamp(value,limit[1],limit[2])
            if k=="slot" or k=="espColor" then value=math.floor(value) end
            config[k]=value
        end
    end
    for _,k in ipairs({"teamCheck","names","health","distance"}) do
        if type(data.settings[k])=="boolean" then config[k]=data.settings[k] end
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
    ghost={{{.18,.9,.18,.35,.28,.14,.5,.08,.72,.14,.82,.35,.82,.9,.65,.78,.5,.9,.35,.78,.18,.9},{.35,.35,.35,.46},{.65,.35,.65,.46}}},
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
for _,item in ipairs({{"move","เคลื่อนที่"},{"position","ตำแหน่ง"},{"visual","ผู้เล่น"},{"server","เซิร์ฟเวอร์"},{"settings","ตั้งค่า"}}) do addPage(item[1],item[2]) end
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
    if value and state.invisible and
        (name=="speed" or name=="fly" or name=="jump" or name=="infiniteJump" or name=="noclip" or name=="hover" or name=="airwalk" or name=="tapTeleport") then
        notify("ปิดล่องหนก่อนใช้ระบบเคลื่อนที่อื่น")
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
        if finite(value) then
            value=math.clamp(value,bounds[key][1],bounds[key][2])
            if key=="slot" or key=="espColor" then value=math.floor(value) end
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
    panel.Size=UDim2.fromOffset(math.max(1,math.min(660,size.X-24)),math.max(1,math.min(580,size.Y-24)))
    local half=panel.AbsoluteSize/2
    local x=math.clamp(config.panelX*size.X,half.X,math.max(half.X,size.X-half.X))
    local y=math.clamp(config.panelY*size.Y,half.Y,math.max(half.Y,size.Y-half.Y))
    panel.Position=UDim2.fromOffset(x,y)
    title.Text=size.X<420 and "เมนูหลัก" or "ศูนย์ควบคุม"
    sub.Visible=size.X>=420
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
number("move","speed","ความเร็ววิ่ง","ใส่ตัวเลขหรือกด − / +","gauge",4)
toggle("move","fly","บิน","เดินด้วยจอยหรือ WASD ใช้ปุ่มขึ้นและลง","wing",function(on)
    mutuallyExclusive("fly",on) up.Visible=on down.Visible=on vertical=0
end)
number("move","flySpeed","ความเร็วบิน","ปรับความเร็วขณะบิน","wingSpeed",5)
toggle("move","jump","กระโดดสูง","รองรับเกมที่ใช้ JumpPower หรือ JumpHeight","jump",function(on)
    if not on then for hum,v in pairs(originals) do if hum.Parent then hum.JumpPower=v.power hum.JumpHeight=v.height end end end
end)
number("move","jump","พลังการกระโดด","ใช้ค่าพลังและแปลงเป็นความสูงตามแรงโน้มถ่วง","height",5)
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
-- Experimental clone-based invisibility. The real avatar is parked away;
-- this is not replicated transparency and does not promise server interaction.
local invisibleData
local switchingCharacter=false
local function stopInvisible(returnToReal)
    local data=invisibleData
    if not data then return end
    invisibleData=nil
    for _,c in ipairs(data.connections) do c:Disconnect() end
    switchingCharacter=true
    local errors={}
    local function attempt(fn)
        local ok,err=pcall(fn)
        if not ok then table.insert(errors,tostring(err)) end
    end
    local returning=returnToReal and LP.Character==data.clone and data.real.Parent~=nil
    if returning then
        attempt(function()
            local destination=data.startPivot
            if data.clone.Parent and data.cloneHum.Health>0 then destination=data.clone:GetPivot() end
            data.real:PivotTo(destination)
        end)
        attempt(function() LP.Character=data.real end)
    elseif data.real.Parent then
        -- The game supplied another character: restore the parked avatar without
        -- replacing the new server-provided character.
        attempt(function() data.real:PivotTo(data.startPivot) end)
    end
    attempt(function()
        if data.realRoot.Parent then
            data.realRoot.Anchored=data.anchored
            data.realRoot.AssemblyLinearVelocity=Vector3.new()
            data.realRoot.AssemblyAngularVelocity=Vector3.new()
        end
        data.real.Archivable=data.archivable
    end)
    attempt(function()
        local camera=workspace.CurrentCamera
        if camera then
            if returning then camera.CameraSubject=data.realHum camera.CameraType=data.cameraType
            elseif LP.Character and LP.Character~=data.clone then
                camera.CameraSubject=LP.Character:FindFirstChildOfClass("Humanoid")
            elseif data.cameraSubject and data.cameraSubject.Parent then
                camera.CameraSubject=data.cameraSubject
            end
        end
    end)
    attempt(function() data.clone:Destroy() end)
    switchingCharacter=false
    if #errors>0 then notify("คืนร่างไม่ครบ: "..table.concat(errors," | ")) end
end
local function abortInvisible(reason)
    stopInvisible(false)
    state.invisible=false
    if features.invisible then paint(features.invisible.button,false) end
    notify(reason)
end
local function beginInvisible()
    local real,hum,root=character()
    assert(real and real.Parent,"ตัวละครยังไม่พร้อม")
    local camera=assert(workspace.CurrentCamera,"ยังไม่พบกล้อง")
    for _,id in ipairs({"speed","fly","jump","infiniteJump","noclip","hover","airwalk","tapTeleport"}) do
        if state[id] then assert(set(id,false),"พักระบบเคลื่อนที่ไม่สำเร็จ") end
    end
    local originalArchivable=real.Archivable
    real.Archivable=true
    local cloneOK,clone=pcall(real.Clone,real)
    real.Archivable=originalArchivable
    assert(cloneOK and clone,"สร้างร่างจำลองไม่ได้")
    local cloneHum=clone:FindFirstChildOfClass("Humanoid")
    local cloneRoot=clone:FindFirstChild("HumanoidRootPart")
    if not cloneHum or not cloneRoot then clone:Destroy() error("ร่างจำลองไม่มี Humanoid หรือรากตัวละคร") end
    local data={real=real,realHum=hum,realRoot=root,clone=clone,cloneHum=cloneHum,
        anchored=root.Anchored,archivable=originalArchivable,startPivot=real:GetPivot(),
        cameraType=camera.CameraType,cameraSubject=camera.CameraSubject,connections={}}
    invisibleData=data
    local ok,err=pcall(function()
        clone.Name="UniversalGhostClone"
        -- Do not duplicate inventory or run arbitrary game scripts in the clone.
        for _,item in ipairs(clone:GetDescendants()) do
            if item:IsA("Tool") or item:IsA("Script") or item:IsA("ModuleScript") then item:Destroy()
            elseif item:IsA("LocalScript") then
                if item.Name=="Animate" then item.Disabled=false else item:Destroy() end
            elseif item:IsA("BasePart") then
                item.Anchored=false
                if item.Name~="HumanoidRootPart" then item.LocalTransparencyModifier=.45 end
            end
        end
        clone.Parent=workspace
        clone:PivotTo(data.startPivot)
        hum:UnequipTools()
        local parking=Vector3.new(root.Position.X,root.Position.Y+5000,root.Position.Z)
        data.parking=CFrame.new(parking)
        root.Anchored=true
        root.CFrame=data.parking
        switchingCharacter=true
        LP.Character=clone
        camera.CameraSubject=cloneHum
        switchingCharacter=false
        table.insert(data.connections,Run.Heartbeat:Connect(function()
            if invisibleData~=data then return end
            local tickOK,tickError=pcall(function()
                if not data.real.Parent or not data.realRoot.Parent or not clone.Parent or
                    hum.Health<=0 or cloneHum.Health<=0 then
                    set("invisible",false)
                    notify("ล่องหนหยุดทำงาน: ร่างตายหรือถูกนำออก")
                    return
                end
                if LP.Character~=clone then abortInvisible("ล่องหนหยุดทำงาน: เกมเปลี่ยนตัวละคร") return end
                root.CFrame=data.parking
            end)
            if not tickOK then
                set("invisible",false)
                notify("ล่องหนหยุดทำงาน: "..tostring(tickError))
            end
        end))
    end)
    if not ok then
        switchingCharacter=false
        -- Before a successful character swap, still restore the parked original.
        if LP.Character==real then pcall(function() real:PivotTo(data.startPivot) end) end
        stopInvisible(true)
        error(err)
    end
    notify("เปิดร่างจำลองแล้ว • ยังไม่ยืนยันว่าผู้เล่นอื่นมองไม่เห็น")
end
toggle("visual","invisible","ล่องหนแบบร่างจำลอง","ทดลอง: ย้ายตัวจริงออกจากฉาก อาจโต้ตอบกับเกมไม่ได้","ghost",function(on)
    if on then beginInvisible() else stopInvisible(true) end
end)
track(LP.CharacterRemoving:Connect(function(removing)
    if invisibleData and not switchingCharacter and removing==invisibleData.clone then
        abortInvisible("ล่องหนหยุดทำงาน: เกมนำร่างจำลองออก")
    end
end))
track(LP.CharacterAdded:Connect(function(added)
    if invisibleData and not switchingCharacter and added~=invisibleData.clone then
        abortInvisible("คืนโหมดปกติแล้ว: เกมสร้างตัวละครใหม่")
    end
end))
table.insert(cleanups,function() stopInvisible(true) end)
local function teleportTo(cf)
    assert(not state.invisible,"ปิดล่องหนก่อนย้ายตำแหน่งหรือบันทึกจุดหมาย")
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
    if processed or not state.tapTeleport or Input:GetFocusedTextBox() then return end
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
    assert(not state.invisible,"ปิดล่องหนก่อนบันทึกจุดหมาย")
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
                    local tag=new("BillboardGui",{Adornee=root,Size=UDim2.fromOffset(210,64),StudsOffset=Vector3.new(0,3,0),AlwaysOnTop=true},gui)
                    local label=text("",tag,UDim2.fromScale(1,1),UDim2.new(),15)
                    label.TextXAlignment=Enum.TextXAlignment.Center label.TextStrokeTransparency=.25
                    markers[p]={character=char,highlight=h,tag=tag,label=label}
                end
                local m=markers[p]
                m.highlight.FillColor=palette[config.espColor] m.highlight.OutlineColor=palette[config.espColor]
                local lines={}
                if config.names then table.insert(lines,p.DisplayName) end
                if config.health then table.insert(lines,"เลือด "..math.floor(hum.Health)) end
                if config.distance then table.insert(lines,"ระยะ "..math.floor(distance).." สตัด") end
                m.label.Text=table.concat(lines," • ")
            end
        end
    end
    for p in pairs(markers) do if not seen[p] then removeMarker(p) end end
end
track(Players.PlayerRemoving:Connect(removeMarker))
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
number("settings","buttonScale","ขนาดปุ่มลอย","ปรับขนาดปุ่มเมนูและขึ้นลง","size",.1,"x")
action("settings","จัดตำแหน่งปุ่มลอย","กดจัดวางแล้วลากปุ่ม กดเสร็จเมื่อจัดเรียบร้อย","layout","จัดวาง",function()
    dragMode=not dragMode
    menu.Visible=dragMode or not panel.Visible
    up.Visible=dragMode or state.fly down.Visible=dragMode or state.fly
    notify(dragMode and "ลากปุ่มเมนู ขึ้น ลง • กดจัดวางอีกครั้งเมื่อเสร็จ" or "จัดตำแหน่งเสร็จแล้ว • กดบันทึกเพื่อเก็บค่า")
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
        "\nโมดูล: "..(extension and tostring(extension.Name or "เฉพาะแมพ") or "ฐานทั่วไป")..
        "\nบันทึกไฟล์: "..(folderCap and "พร้อมใช้" or "หน่วยความจำชั่วคราว")..
        "\nอัปเดต: เพิ่มล่องหนแบบร่างจำลองสำหรับทดลอง"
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
    if state.invisible then return end
    local char,hum,root=character()
    if not char then clearFlight() clearFloor() return end
    if state.speed or state.jump or state.fly or state.hover then remember(hum) end
    if state.speed then hum.WalkSpeed=config.speed end
    if state.jump then
        if hum.UseJumpPower then hum.JumpPower=config.jump
        else hum.JumpHeight=config.jump^2/(2*math.max(workspace.Gravity,1)) end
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
if extension and type(extension.Start)=="function" then
    local ok,err=pcall(extension.Start,api)
    if not ok then notify("โมดูลแมพผิดพลาด: "..tostring(err)) end
end
return api
