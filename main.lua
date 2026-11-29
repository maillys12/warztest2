-- WarZ Test | client panel v1
-- Generic client features; recoil requires an adapter. Healing supports a screen-button fallback.
-- Optional: getgenv().WarZAdapters = { SetNoRecoil = function(enabled) ... end,
--   Heal = function() ... end } before loading.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "Run WarZ Test on the client")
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
local colors = {bg=Color3.fromRGB(15,19,30), card=Color3.fromRGB(26,33,48),
    accent=Color3.fromRGB(66,211,183), text=Color3.fromRGB(238,243,255), muted=Color3.fromRGB(151,166,189)}
local function round(object, radius)
    make("UICorner",{CornerRadius=UDim.new(0,radius or 12)},object)
end
local gui = make("ScreenGui",{Name="WarZTest",ResetOnSpawn=false,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,IgnoreGuiInset=false},LocalPlayer:WaitForChild("PlayerGui"))
local panel = make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
    Size=UDim2.fromOffset(420,470),BackgroundColor3=colors.bg,BorderSizePixel=0},gui)
round(panel,18)
make("UIStroke",{Color=Color3.fromRGB(53,68,91),Thickness=1},panel)
make("UISizeConstraint",{MaxSize=Vector2.new(460,520),MinSize=Vector2.new(240,200)},panel)
local title = make("TextLabel",{Active=true,Text="WARZ / CONTROL",Font=Enum.Font.GothamBold,TextSize=19,
    TextColor3=colors.text,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,
    Position=UDim2.fromOffset(20,12),Size=UDim2.new(1,-116,0,32)},panel)
local function button(text,parent,size,pos)
    local b=make("TextButton",{Text=text,Font=Enum.Font.GothamBold,TextSize=13,
        TextColor3=colors.text,BackgroundColor3=colors.card,BorderSizePixel=0,
        Size=size,Position=pos,AutoButtonColor=true},parent)
    round(b,10)
    return b
end
local close=button("×",panel,UDim2.fromOffset(34,34),UDim2.new(1,-46,0,12))
local minimize=button("−",panel,UDim2.fromOffset(34,34),UDim2.new(1,-86,0,12))
local status=make("TextLabel",{Text="CLIENT PANEL • Touch ready",Font=Enum.Font.Gotham,TextSize=11,
    TextColor3=colors.muted,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,
    BackgroundTransparency=1,Position=UDim2.fromOffset(20,48),Size=UDim2.new(1,-40,0,34)},panel)
local list=make("ScrollingFrame",{Position=UDim2.fromOffset(14,92),Size=UDim2.new(1,-28,1,-106),
    BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,
    ScrollBarImageColor3=colors.accent,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),
    ScrollingDirection=Enum.ScrollingDirection.Y},panel)
make("UIListLayout",{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder},list)
local function row(label,description)
    local frame=make("Frame",{Size=UDim2.new(1,-6,0,65),BackgroundColor3=colors.card,BorderSizePixel=0},list)
    round(frame,12)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamBold,TextSize=14,TextColor3=colors.text,
        TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,
        Position=UDim2.fromOffset(12,8),Size=UDim2.new(1,-98,0,22)},frame)
    make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=10,TextColor3=colors.muted,
        TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,BackgroundTransparency=1,
        Position=UDim2.fromOffset(12,30),Size=UDim2.new(1,-104,0,29)},frame)
    return button("OFF",frame,UDim2.fromOffset(70,40),UDim2.new(1,-80,0,12))
end
local function paint(b,on)
    b.Text=on and "ON" or "OFF"
    b.BackgroundColor3=on and colors.accent or Color3.fromRGB(46,55,73)
    b.TextColor3=on and colors.bg or colors.text
end
local function toggle(key,label,description,guard)
    local b=row(label,description)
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
    if type(adapters.SetNoRecoil)~="function" then return false,"No Recoil: weapon adapter not connected" end
    local ok,err=pcall(adapters.SetNoRecoil,value)
    return ok,ok and "" or ("Recoil adapter: "..tostring(err))
end)
local function pressHeal()
    if type(adapters.Heal)=="function" then return adapters.Heal() end
    if not virtualInput then error("Input simulation unavailable in this runtime") end
    local camera=workspace.CurrentCamera
    if not camera then error("Camera unavailable") end
    local size=camera.ViewportSize
    if size.X<=0 or size.Y<=0 then error("Viewport unavailable") end
    local x=math.floor(size.X*healPoint.X+.5)
    local y=math.floor(size.Y*healPoint.Y+.5)
    -- Do not send an input through our own visible interface.
    for _,object in ipairs(LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(x,y)) do
        if object:IsDescendantOf(gui) then
            status.Text="Heal paused: move or minimize this panel"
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
    status.Text="Heal input sent • waiting "..healCooldown.."s (not confirmed)"
end
local healButton=toggle("heal","Auto Heal","Health threshold below • screen button fallback",function(enabled)
    if not enabled then return true end
    if type(adapters.Heal)~="function" and not virtualInput then
        return false,"Auto Heal: this runtime cannot simulate input"
    end
    lastHeal=-math.huge
    status.Text="Auto Heal ready • calibrate if the button moved"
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
cooldownButton.Text=tostring(healCooldown).."s"
track(cooldownButton.Activated:Connect(function()
    healCooldown=healCooldown>=16 and 4 or healCooldown+4
    cooldownButton.Text=tostring(healCooldown).."s"
end))
local pointButton=row("Heal button position","Tap SET, then tap the game's heal button")
pointButton.Text="SET"
local pointGui=make("ScreenGui",{Name="WarZHealCalibration",ResetOnSpawn=false,
    IgnoreGuiInset=true,DisplayOrder=10000,Enabled=false},LocalPlayer.PlayerGui)
local capture=button("Tap the center of the game's HEAL button\n(no medicine is used during calibration)",
    pointGui,UDim2.fromScale(1,1),UDim2.fromScale(0,0))
capture.BackgroundTransparency=.8
capture.TextSize=16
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
    pointButton.Text="SET"
    status.Text=string.format("Heal point: %.1f%% / %.1f%%",healPoint.X*100,healPoint.Y*100)
    -- Let the physical tap end before resuming automatic input.
    task.delay(.5,function() if not destroyed then calibrating=false end end)
end))
local reopen=button("WZ",gui,UDim2.fromOffset(54,48),UDim2.new(0,12,.5,-24))
reopen.Visible=false
track(minimize.Activated:Connect(function() panel.Visible=false reopen.Visible=true end))
track(reopen.Activated:Connect(function() panel.Visible=true reopen.Visible=false end))
local aimButton=button("HOLD\nAIM",gui,UDim2.fromOffset(72,64),UDim2.new(1,-90,.5,-32))
aimButton.TextSize=14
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
            math.clamp(panelStart.X.Scale*size.X+panelStart.X.Offset+delta.X,half.X,size.X-half.X),
            math.clamp(panelStart.Y.Scale*size.Y+panelStart.Y.Offset+delta.Y,half.Y,size.Y-half.Y))
    end
end))
track(Input.InputEnded:Connect(function(i) if i==dragInput then dragInput=nil end end))
local function resize()
    local size=gui.AbsoluteSize
    panel.Size=UDim2.fromOffset(math.max(240,math.min(420,size.X-24)),math.max(200,math.min(470,size.Y-24)))
    panel.Position=UDim2.fromScale(.5,.5)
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
            markers[player].label.Text=string.format("%s • %d HP\n%d studs",player.DisplayName,hum.Health,distance)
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
            status.Text="Healing adapter error: "..tostring(err)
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
        if not ok then warn("Restore recoil failed: "..tostring(err)) end
    end
    pointGui:Destroy()
    gui:Destroy()
    if env.WarZTest==api then env.WarZTest=nil end
end
track(close.Activated:Connect(api.Destroy))
env.WarZTest=api
return api
