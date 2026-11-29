-- WarZ Test | Thai UI v2
-- Generic client features; recoil requires an adapter. Healing supports a screen-button fallback.
-- Optional: getgenv().WarZAdapters = { SetNoRecoil = function(enabled) ... end,
--   Heal = function() ... end } before loading.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "ต้องเรียกสคริปต์จากฝั่งผู้เล่น")
local env = (getgenv and getgenv()) or _G
if env.WarZTest and env.WarZTest.Destroy then env.WarZTest.Destroy() end
local adapters = env.WarZAdapters or {}
local state = {aim=false, esp=false, recoil=false, heal=false, radius=140, threshold=50}
local connections, markers = {}, {}
local destroyed, aiming, healBusy = false, false, false
local lastHeal, lastScan = 0, 0
local cachedTarget
local healPoint=Vector2.new(970/1280,708/889)
local healCooldown=8
local calibrating=false
local virtualInput
pcall(function() virtualInput=game:GetService("VirtualInputManager") end)
local function track(c) table.insert(connections,c) return c end
local function make(class, props, parent)
    local object = Instance.new(class)
    for key,value in pairs(props) do object[key] = value end
    object.Parent = parent
    return object
end
local colors={bg=Color3.fromRGB(13,18,29),card=Color3.fromRGB(24,33,49),
    accent=Color3.fromRGB(73,218,184),text=Color3.fromRGB(239,245,255),muted=Color3.fromRGB(169,185,206)}
local function round(object,radius)
    make("UICorner",{CornerRadius=UDim.new(0,radius or 12)},object)
end
-- SourceSans uses Roblox's font fallback for Thai. Keep wrapping and vertical padding;
-- never split UTF-8 text with string.sub or shrink labels with TextScaled.
local function label(text,parent,size,pos,fontSize)
    return make("TextLabel",{Text=text,Font=Enum.Font.SourceSans,TextSize=fontSize or 17,
        TextColor3=colors.text,BackgroundTransparency=1,TextWrapped=true,RichText=false,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
        Size=size,Position=pos},parent)
end
local function button(text,parent,size,pos)
    local b=make("TextButton",{Text=text,Font=Enum.Font.SourceSansSemibold,TextSize=17,
        TextColor3=colors.text,BackgroundColor3=Color3.fromRGB(38,50,70),BorderSizePixel=0,
        TextWrapped=true,RichText=false,Size=size,Position=pos,AutoButtonColor=true},parent)
    round(b,12)
    return b
end
local function line(parent,size,pos,color)
    return make("Frame",{Size=size,Position=pos,BackgroundColor3=color,BorderSizePixel=0},parent)
end
local function icon(kind,parent,pos,size,color)
    local box=make("Frame",{Size=UDim2.fromOffset(size,size),Position=pos,BackgroundTransparency=1},parent)
    if kind=="heal" then
        round(line(box,UDim2.fromScale(.24,.8),UDim2.fromScale(.38,.1),color),2)
        round(line(box,UDim2.fromScale(.8,.24),UDim2.fromScale(.1,.38),color),2)
    elseif kind=="eye" then
        local ring=make("Frame",{Size=UDim2.fromScale(.9,.62),Position=UDim2.fromScale(.05,.19),
            BackgroundTransparency=1},box)
        round(ring,size)
        make("UIStroke",{Color=color,Thickness=2},ring)
        round(line(box,UDim2.fromScale(.26,.26),UDim2.fromScale(.37,.37),color),size)
    else
        local ring=make("Frame",{Size=UDim2.fromScale(.66,.66),Position=UDim2.fromScale(.17,.17),
            BackgroundTransparency=1},box)
        round(ring,size)
        make("UIStroke",{Color=color,Thickness=2},ring)
        line(box,UDim2.fromScale(.12,1),UDim2.fromScale(.44,0),color)
        line(box,UDim2.fromScale(1,.12),UDim2.fromScale(0,.44),color)
    end
    return box
end
local gui=make("ScreenGui",{Name="WarZTest",ResetOnSpawn=false,DisplayOrder=50,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,IgnoreGuiInset=false},LocalPlayer:WaitForChild("PlayerGui"))
local panel=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
    Size=UDim2.fromOffset(620,560),BackgroundColor3=colors.bg,BorderSizePixel=0,ClipsDescendants=true},gui)
round(panel,20)
make("UIStroke",{Color=Color3.fromRGB(58,77,101),Thickness=1},panel)
local brand=make("Frame",{Position=UDim2.fromOffset(16,18),Size=UDim2.fromOffset(42,42),
    BackgroundColor3=colors.accent,BorderSizePixel=0},panel)
round(brand,13)
local brandText=label("WZ",brand,UDim2.fromScale(1,1),UDim2.new(),19)
brandText.TextColor3=colors.bg
brandText.TextXAlignment=Enum.TextXAlignment.Center
brandText.Font=Enum.Font.SourceSansBold
local title=label("ศูนย์ควบคุม",panel,UDim2.new(1,-210,0,32),UDim2.fromOffset(70,10),22)
title.Font=Enum.Font.SourceSansBold
title.Active=true
local subtitle=label("ปรับแต่งการเล่นได้ในที่เดียว",panel,UDim2.new(1,-210,0,30),UDim2.fromOffset(70,39),14)
subtitle.TextColor3=colors.muted
local minimize=button("ย่อ",panel,UDim2.fromOffset(48,44),UDim2.new(1,-114,0,18))
local close=button("ปิด",panel,UDim2.fromOffset(48,44),UDim2.new(1,-60,0,18))
local navigation=make("Frame",{Position=UDim2.fromOffset(14,84),Size=UDim2.new(1,-28,0,48),
    BackgroundTransparency=1},panel)
make("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6),
    SortOrder=Enum.SortOrder.LayoutOrder},navigation)
local pages,tabButtons={},{}
local tabs={{key="aim",name="เล็งเป้า"},{key="visual",name="การแสดงผล"},{key="heal",name="การรักษา"}}
local function selectTab(key)
    for name,page in pairs(pages) do
        page.Visible=name==key
        tabButtons[name].BackgroundColor3=name==key and colors.accent or Color3.fromRGB(27,37,54)
        tabButtons[name].TextColor3=name==key and colors.bg or colors.muted
    end
end
for index,tab in ipairs(tabs) do
    local b=button(tab.name,navigation,UDim2.new(1/3,-4,1,0),UDim2.new())
    b.LayoutOrder=index
    tabButtons[tab.key]=b
    local page=make("ScrollingFrame",{Position=UDim2.fromOffset(14,146),
        Size=UDim2.new(1,-28,1,-218),BackgroundTransparency=1,BorderSizePixel=0,
        ScrollBarThickness=4,ScrollBarImageColor3=colors.accent,
        AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),
        ScrollingDirection=Enum.ScrollingDirection.Y,Visible=false},panel)
    make("UIListLayout",{Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder},page)
    make("UIPadding",{PaddingBottom=UDim.new(0,8),PaddingRight=UDim.new(0,8)},page)
    pages[tab.key]=page
    local key=tab.key
    track(b.Activated:Connect(function() selectTab(key) end))
end
selectTab("aim")
line(panel,UDim2.new(1,-32,0,1),UDim2.new(0,16,1,-64),Color3.fromRGB(44,59,80))
local status=label("พร้อมใช้งาน • ทุกฟีเจอร์เริ่มต้นเป็นปิด",panel,
    UDim2.new(1,-32,0,52),UDim2.new(0,16,1,-58),14)
status.TextColor3=colors.muted
local rows={
    ["Aim Assist"]={"aim","ช่วยเล็งเป้า","เปิดแล้วกดปุ่มช่วยเล็งค้างไว้ ตรวจทีมและสิ่งกีดขวาง","aim"},
    ["ESP"]={"visual","แสดงตำแหน่งผู้เล่น","แสดงชื่อ เลือด และระยะทางของผู้เล่นฝ่ายตรงข้าม","eye"},
    ["No Recoil"]={"aim","ลดแรงถีบปืน","ต้องเชื่อมระบบปืนของแมพก่อนใช้งาน","aim"},
    ["Auto Heal"]={"heal","ใช้ยาอัตโนมัติ","ใช้ยาเมื่อเลือดต่ำกว่าเกณฑ์ที่ตั้งไว้","heal"},
    ["Aim radius"]={"aim","ระยะช่วยเล็ง","ระยะจากกลางหน้าจอ หน่วยพิกเซล","aim"},
    ["Heal below"]={"heal","เกณฑ์เลือด","เริ่มใช้ยาเมื่อเลือดต่ำกว่าเปอร์เซ็นต์นี้","heal"},
    ["Heal interval"]={"heal","ช่วงห่างการใช้ยา","เว้นช่วงให้ยาทำงาน หน่วยวินาที","heal"},
    ["Heal button position"]={"heal","ตำแหน่งปุ่มใช้ยา","กดตั้งจุด แล้วแตะกลางปุ่มใช้ยาของเกม","heal"},
}
local rowCounts={}
local function row(key)
    local spec=assert(rows[key],"Unknown UI row: "..key)
    rowCounts[spec[1]]=(rowCounts[spec[1]] or 0)+1
    local frame=make("Frame",{Size=UDim2.new(1,0,0,108),BackgroundColor3=colors.card,
        BorderSizePixel=0,LayoutOrder=rowCounts[spec[1]]},pages[spec[1]])
    round(frame,14)
    icon(spec[4],frame,UDim2.fromOffset(12,15),19,colors.accent)
    local heading=label(spec[2],frame,UDim2.new(1,-142,0,34),UDim2.fromOffset(40,5),18)
    heading.Font=Enum.Font.SourceSansSemibold
    local description=label(spec[3],frame,UDim2.new(1,-142,0,62),UDim2.fromOffset(40,39),14)
    description.TextColor3=colors.muted
    return button("ปิด",frame,UDim2.fromOffset(88,48),UDim2.new(1,-100,.5,-24))
end
local function paint(b,on)
    b.Text=on and "เปิด" or "ปิด"
    b.BackgroundColor3=on and colors.accent or Color3.fromRGB(42,55,76)
    b.TextColor3=on and colors.bg or colors.text
end
local function toggle(key,name,description,guard)
    local b=row(name)
    paint(b,false)
    track(b.Activated:Connect(function()
        local value=not state[key]
        if guard then
            local ok,err=guard(value)
            if not ok then status.Text=tostring(err) return end
        end
        state[key]=value
        paint(b,value)
    end))
    return b
end
toggle("aim","Aim Assist","Hold RMB or AIM • visible targets • team check")
toggle("esp","ESP","Enemy highlight • name • health • distance")
local recoilButton=toggle("recoil","No Recoil","Requires your weapon system adapter",function(value)
    if type(adapters.SetNoRecoil)~="function" then return false,"ยังไม่ได้เชื่อมระบบปืนของแมพนี้" end
    local ok,err=pcall(adapters.SetNoRecoil,value)
    return ok,ok and "" or ("ระบบปืนผิดพลาด: "..tostring(err))
end)
local function pressHeal()
    if type(adapters.Heal)=="function" then return adapters.Heal() end
    if not virtualInput then error("ตัวรันไม่รองรับการจำลองกดปุ่ม") end
    local camera=workspace.CurrentCamera
    if not camera then error("ยังไม่พบกล้องของเกม") end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then error("ยังอ่านขนาดหน้าจอไม่ได้") end
    local x=math.floor(size.X*healPoint.X+.5)
    local y=math.floor(size.Y*healPoint.Y+.5)
    -- Do not send an input through our own visible interface.
    for _,object in ipairs(LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(x,y)) do
        if object:IsDescendantOf(gui) then
            status.Text="พักการใช้ยา: กรุณาย้ายหรือย่อแผงที่บังปุ่มยา"
            return
        end
    end
    -- Mouse-button simulation is a best-effort fallback, not a real iOS touch.
    -- No yielding between press/release, so closing the panel cannot leave it held.
    local downOK,downError=pcall(function()
        virtualInput:SendMouseButtonEvent(x,y,0,true,game,0)
    end)
    local upOK,upError=pcall(function()
        virtualInput:SendMouseButtonEvent(x,y,0,false,game,0)
    end)
    if not downOK or not upOK then error(tostring(downError or upError)) end
    status.Text="ส่งคำสั่งกดใช้ยาแล้ว • รอ "..healCooldown.." วินาที (ยังไม่ยืนยันผล)"
end
local healButton=toggle("heal","Auto Heal","Health threshold below • screen button fallback",function(enabled)
    if not enabled then return true end
    if type(adapters.Heal)~="function" and not virtualInput then
        return false,"ตัวรันนี้ไม่รองรับการกดใช้ยาอัตโนมัติ"
    end
    lastHeal=-math.huge
    status.Text="พร้อมใช้ยาอัตโนมัติ • ตั้งจุดใหม่หากปุ่มย้าย"
    return true
end)
local radiusButton=row("Aim radius","Pixels from screen center • tap to adjust")
radiusButton.Text=tostring(state.radius)
track(radiusButton.Activated:Connect(function()
    state.radius=state.radius>=260 and 80 or state.radius+30
    radiusButton.Text=tostring(state.radius)
end))
local healthButton=row("Heal below","Health percentage • tap to adjust")
healthButton.Text=tostring(state.threshold).."%"
track(healthButton.Activated:Connect(function()
    state.threshold=state.threshold>=80 and 20 or state.threshold+10
    healthButton.Text=tostring(state.threshold).."%"
end))
local cooldownButton=row("Heal interval","Seconds between attempts • tap to adjust")
cooldownButton.Text=tostring(healCooldown).." วิ"
track(cooldownButton.Activated:Connect(function()
    healCooldown=healCooldown>=16 and 4 or healCooldown+4
    cooldownButton.Text=tostring(healCooldown).." วิ"
end))
local pointButton=row("Heal button position","Tap SET, then tap the game's heal button")
pointButton.Text="ตั้งจุด"
local pointGui=make("ScreenGui",{Name="WarZHealCalibration",ResetOnSpawn=false,
    IgnoreGuiInset=true,DisplayOrder=10000,Enabled=false},LocalPlayer.PlayerGui)
local capture=button("แตะกลางปุ่มใช้ยาของเกม\nการแตะครั้งนี้ใช้บันทึกตำแหน่งเท่านั้น",
    pointGui,UDim2.fromScale(1,1),UDim2.fromScale(0,0))
capture.BackgroundTransparency=.8
capture.TextSize=20
capture.TextColor3=colors.text
track(pointButton.Activated:Connect(function()
    calibrating=true
    panel.Visible=false
    pointGui.Enabled=true
end))
track(capture.InputBegan:Connect(function(input)
    if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    local camera=workspace.CurrentCamera
    if not camera then return end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then return end
    healPoint=Vector2.new(math.clamp(input.Position.X/size.X,0,1),math.clamp(input.Position.Y/size.Y,0,1))
    pointGui.Enabled=false
    panel.Visible=true
    pointButton.Text="ตั้งจุด"
    status.Text=string.format("ตำแหน่งปุ่มยา: %.1f%% / %.1f%%",healPoint.X*100,healPoint.Y*100)
    -- Let the physical tap end before resuming automatic input.
    task.delay(.5,function() if not destroyed then calibrating=false end end)
end))
local reopen=button("เมนู",gui,UDim2.fromOffset(64,52),UDim2.new(0,12,.5,-26))
reopen.Visible=false
track(minimize.Activated:Connect(function() panel.Visible=false reopen.Visible=true end))
track(reopen.Activated:Connect(function() panel.Visible=true reopen.Visible=false end))
local aimButton=button("กดค้าง\nช่วยเล็ง",gui,UDim2.fromOffset(88,76),UDim2.new(1,-104,.5,-38))
aimButton.TextSize=18
local touch
track(aimButton.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        touch=i aiming=true
    end
end))
track(Input.InputBegan:Connect(function(i,processed)
    if not processed and i.UserInputType==Enum.UserInputType.MouseButton2 then aiming=true end
end))
track(Input.InputEnded:Connect(function(i)
    if i==touch or i.UserInputType==Enum.UserInputType.MouseButton2
        or i.UserInputType==Enum.UserInputType.MouseButton1 then aiming=false touch=nil end
end))
track(Input.WindowFocusReleased:Connect(function() aiming=false touch=nil end))
-- Drag from the header; tap/scroll inside the panel normally.
local dragInput, dragStart, panelStart
track(title.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        dragInput=i dragStart=i.Position panelStart=panel.Position
    end
end))
track(Input.InputChanged:Connect(function(i)
    if dragInput and (i==dragInput or
        (dragInput.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        local delta=i.Position-dragStart
        local size=gui.AbsoluteSize
        local half=panel.AbsoluteSize/2
        panel.Position=UDim2.fromOffset(
            math.clamp(panelStart.X.Scale*size.X+panelStart.X.Offset+delta.X,half.X,math.max(half.X,size.X-half.X)),
            math.clamp(panelStart.Y.Scale*size.Y+panelStart.Y.Offset+delta.Y,half.Y,math.max(half.Y,size.Y-half.Y)))
    end
end))
track(Input.InputEnded:Connect(function(i) if i==dragInput then dragInput=nil end end))
local function resize()
    local size=gui.AbsoluteSize
    if size.X<=0 or size.Y<=0 then return end
    panel.Size=UDim2.fromOffset(math.min(620,math.max(1,size.X-24)),math.min(560,math.max(1,size.Y-24)))
    panel.Position=UDim2.fromScale(.5,.5)
    title.Text=size.X<420 and "เมนูหลัก" or "ศูนย์ควบคุม"
    subtitle.Visible=size.X>=420
end
resize()
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
local function enemy(player)
    return player~=LocalPlayer and (LocalPlayer.Neutral or player.Neutral or player.Team~=LocalPlayer.Team)
end
local function clear(player)
    local marker=markers[player]
    if marker then marker.highlight:Destroy() marker.tag:Destroy() markers[player]=nil end
end
local function updateESP()
    for player in pairs(markers) do
        if not state.esp or not enemy(player) or not player.Character or player.Parent~=Players then clear(player) end
    end
    if not state.esp then return end
    local camera=workspace.CurrentCamera
    for _,player in ipairs(Players:GetPlayers()) do
        local char=player.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if enemy(player) and hum and hum.Health>0 and root then
            if markers[player] and markers[player].character~=char then clear(player) end
            if not markers[player] then
                local highlight=make("Highlight",{Adornee=char,FillColor=colors.accent,
                    FillTransparency=.75,OutlineColor=colors.accent,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop},gui)
                local tag=make("BillboardGui",{Adornee=root,Size=UDim2.fromOffset(180,36),
                    StudsOffset=Vector3.new(0,3,0),AlwaysOnTop=true},gui)
                local label=make("TextLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
                    Font=Enum.Font.GothamBold,TextSize=11,TextColor3=colors.text,TextStrokeTransparency=.25},tag)
                markers[player]={highlight=highlight,tag=tag,label=label,character=char}
            end
            local distance=camera and (camera.CFrame.Position-root.Position).Magnitude or 0
            markers[player].label.Text=string.format("%s • เลือด %d\nระยะ %d สตัด",player.DisplayName,hum.Health,distance)
        else clear(player) end
    end
end
track(Players.PlayerRemoving:Connect(clear))
local function target(camera)
    local best,score=nil,state.radius
    local center=camera.ViewportSize/2
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances=LocalPlayer.Character and {LocalPlayer.Character} or {}
    for _,p in ipairs(Players:GetPlayers()) do
        local char=p.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local head=char and char:FindFirstChild("Head")
        if enemy(p) and head and hum and hum.Health>0 then
            local point,visible=camera:WorldToViewportPoint(head.Position)
            local distance=(Vector2.new(point.X,point.Y)-center).Magnitude
            if visible and point.Z>0 and distance<score then
                local hit=workspace:Raycast(camera.CFrame.Position,head.Position-camera.CFrame.Position,params)
                if not hit or hit.Instance:IsDescendantOf(char) then best=head score=distance end
            end
        end
    end
    return best
end
local renderName="WarZTestAim"
Run:BindToRenderStep(renderName,Enum.RenderPriority.Camera.Value+1,function(dt)
    if not state.aim or not aiming then cachedTarget=nil return end
    local camera=workspace.CurrentCamera
    local char=LocalPlayer.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not camera or not hum or hum.Health<=0 then return end
    -- Recheck line of sight every frame to avoid following targets through walls.
    cachedTarget=target(camera)
    if cachedTarget then
        local position=camera.CFrame.Position
        local goal=CFrame.lookAt(position,cachedTarget.Position)
        camera.CFrame=camera.CFrame:Lerp(goal,1-math.exp(-12*dt))
    end
end)
track(Run.Heartbeat:Connect(function()
    local now=os.clock()
    if now-lastScan>=.15 then lastScan=now updateESP() end
    if calibrating or not state.heal or healBusy or now-lastHeal<healCooldown then return end
    local char=LocalPlayer.Character
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health<=0 or hum.MaxHealth<=0 or hum.Health/hum.MaxHealth*100>=state.threshold then return end
    lastHeal=now
    healBusy=true
    task.spawn(function()
        if destroyed or not state.heal or calibrating then healBusy=false return end
        local ok,err=pcall(pressHeal)
        healBusy=false
        if destroyed then return end
        if not ok then
            state.heal=false
            paint(healButton,false)
            status.Text="ใช้ยาอัตโนมัติหยุดทำงาน: "..tostring(err)
        end
    end)
end))
local api={}
function api.Destroy()
    if destroyed then return end
    destroyed=true
    Run:UnbindFromRenderStep(renderName)
    for _,c in ipairs(connections) do c:Disconnect() end
    for player in pairs(markers) do clear(player) end
    if state.recoil and type(adapters.SetNoRecoil)=="function" then
        local ok,err=pcall(adapters.SetNoRecoil,false)
        if not ok then warn("คืนค่าแรงถีบไม่สำเร็จ: "..tostring(err)) end
    end
    pointGui:Destroy()
    gui:Destroy()
    if env.WarZTest==api then env.WarZTest=nil end
end
track(close.Activated:Connect(api.Destroy))
env.WarZTest=api
return api
