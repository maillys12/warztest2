-- Test doubles only. These tests do not emulate Roblox physics or font rendering.
local function signal()
    local s={listeners={}}
    function s:Connect(fn)
        local c={active=true,fn=fn}
        function c:Disconnect() self.active=false end
        table.insert(self.listeners,c) return c
    end
    function s:Fire(...) for _,c in ipairs(self.listeners) do if c.active then c.fn(...) end end end
    return s
end
local vmt={}
vmt.__index=function(v,k)
    if k=="Magnitude" then return math.sqrt(v.X^2+v.Y^2+(v.Z or 0)^2) end
    if k=="Unit" then local m=v.Magnitude if m==0 then return Vector3.new() end return v/m end
    if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+(a.Z or 0)*(b.Z or 0) end end
end
Vector3={new=function(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},vmt) end}
Vector2={new=function(x,y) return Vector3.new(x,y,0) end}
vmt.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vmt.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vmt.__mul=function(a,b) if type(a)=="number" then a,b=b,a end return Vector3.new(a.X*b,a.Y*b,a.Z*b) end
vmt.__div=function(a,b) return Vector3.new(a.X/b,a.Y/b,a.Z/b) end
CFrame={}
function CFrame.new(x,y,z,...)
    if type(x)=="table" then x,y,z=x.X,x.Y,x.Z end
    local cf={Position=Vector3.new(x,y,z),LookVector=Vector3.new(0,0,-1),RightVector=Vector3.new(1,0,0)}
    function cf:GetComponents() return self.Position.X,self.Position.Y,self.Position.Z,1,0,0,0,1,0,0,0,1 end
    return cf
end
UDim={new=function(s,o) return {Scale=s,Offset=o} end}
UDim2={}
function UDim2.new(xs,xo,ys,yo) return {X=UDim.new(xs or 0,xo or 0),Y=UDim.new(ys or 0,yo or 0)} end
function UDim2.fromScale(x,y) return UDim2.new(x,0,y,0) end
function UDim2.fromOffset(x,y) return UDim2.new(0,x,0,y) end
Color3={fromRGB=function(r,g,b) return {r,g,b} end}
Enum=setmetatable({},{__index=function(t,k)
    local e=setmetatable({},{__index=function(c,n)
        local v={Name=n,Value=1} rawset(c,n,v) return v
    end}) rawset(t,k,e) return e
end})
math.clamp=function(v,a,b) assert(a<=b) return math.max(a,math.min(b,v)) end
math.atan2=math.atan
viewport=Vector2.new(1280,889)
objects={}
local methods={}
function methods:IsDescendantOf(p) local a=self.Parent while a do if a==p then return true end a=a.Parent end return false end
function methods:GetDescendants()
    local out={} for _,o in ipairs(objects) do if not o._destroyed and o:IsDescendantOf(self) then table.insert(out,o) end end return out
end
function methods:Destroy()
    for _,o in ipairs(self:GetDescendants()) do o._destroyed=true end
    self._destroyed=true self.Parent=nil
end
function methods:IsA(k)
    return self.ClassName==k or (k=="BasePart" and self.ClassName=="Part") or
        (k=="GuiButton" and self.ClassName=="TextButton")
end
function methods:GetPropertyChangedSignal(k)
    self._signals[k]=self._signals[k] or signal() return self._signals[k]
end
function methods:WaitForChild(k) return assert(self[k],k) end
function methods:FindFirstChild(k) return self[k] end
function methods:FindFirstChildOfClass(k) return self[k] end
function methods:GetGuiObjectsAtPosition() return hitGUI or {} end
function methods:PivotTo(cf) self.HumanoidRootPart.CFrame=cf end
function methods:ChangeState(value) self.LastState=value end
Instance={}
function Instance.new(class)
    local o={_props={ClassName=class,Visible=true},_signals={}}
    setmetatable(o,{
        __index=function(t,k)
            if methods[k] then return methods[k] end
            if k=="AbsoluteSize" then
                if class=="ScreenGui" then return viewport end
                local p=t.Parent and t.Parent.AbsoluteSize or viewport
                local s=t.Size or UDim2.new()
                return Vector2.new(p.X*s.X.Scale+s.X.Offset,p.Y*s.Y.Scale+s.Y.Offset)
            end
            if k=="Activated" or k=="InputBegan" or k=="InputEnded" or k=="FocusLost" then
                t._signals[k]=t._signals[k] or signal() return t._signals[k]
            end
            return t._props[k]
        end,
        __newindex=function(t,k,v)
            if k:sub(1,1)=="_" then rawset(t,k,v) else t._props[k]=v end
            if k=="CFrame" then t._props.Position=v.Position end
        end
    }) table.insert(objects,o) return o
end
LP={Neutral=true,Team="blue",PlayerGui=Instance.new("PlayerGui"),CharacterRemoving=signal()}
function LP:WaitForChild(k) return self[k] end
function spawnCharacter()
    local char=Instance.new("Model")
    local hum=Instance.new("Humanoid")
    hum.Parent=char hum.Health=100 hum.MaxHealth=100 hum.WalkSpeed=16 hum.JumpPower=50
    hum.JumpHeight=7.2 hum.AutoRotate=true hum.UseJumpPower=true hum.HipHeight=2 hum.MoveDirection=Vector3.new()
    local root=Instance.new("Part")
    root.Parent=char root.Size=Vector3.new(2,2,1) root.CanCollide=true root.CFrame=CFrame.new(0,10,0)
    char.Humanoid=hum char.HumanoidRootPart=root LP.Character=char
    return char,hum,root
end
char,hum,root=spawnCharacter()
enemy={Neutral=true,DisplayName="ทดสอบผู้เล่น",Team="red"}
enemy.Character=Instance.new("Model")
enemy.Character.Humanoid=Instance.new("Humanoid")
enemy.Character.Humanoid.Health=80
enemy.Character.HumanoidRootPart=Instance.new("Part")
enemy.Character.HumanoidRootPart.Position=Vector3.new(0,10,20)
players={LocalPlayer=LP,PlayerRemoving=signal()}
function players:GetPlayers() return {LP,enemy} end
run={Heartbeat=signal(),Stepped=signal()}
input={InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),WindowFocusReleased=signal(),WindowFocused=signal(),JumpRequest=signal(),keys={}}
function input:GetFocusedTextBox() return focusedTextBox end
function input:IsKeyDown(key) return self.keys[key] or false end
local function clone(t) if type(t)~="table" then return t end local out={} for k,v in pairs(t) do out[k]=clone(v) end return out end
jsonValues={}
http={}
function http:JSONEncode(data) local k="json:"..tostring(#jsonValues+1) table.insert(jsonValues,clone(data)) return k end
function http:JSONDecode(raw)
    if raw=="servers" then return {data={{id="other",playing=1,maxPlayers=10}}} end
    local index=tonumber(tostring(raw):match("^json:(%d+)$"))
    assert(index and jsonValues[index],"invalid JSON")
    return clone(jsonValues[index])
end
function http:UrlEncode(s) return s end
teleport={TeleportInitFailed=signal(),calls={}}
function teleport:TeleportToPlaceInstance(place,job,player)
    table.insert(self.calls,{place=place,job=job,player=player})
    if self.forceFailure then error("mock teleport failure") end
end
function teleport:Teleport(place,player)
    table.insert(self.calls,{place=place,job="matchmaking",player=player})
    if self.forceFailure then error("mock teleport failure") end
end
virtualInput={events={}}
function virtualInput:SendMouseButtonEvent(x,y,button,down)
    if inputBlocked then error("mock executor blocked input") end
    table.insert(self.events,{x=x,y=y,down=down})
end
gameGui={MenuIsOpen=false,UiMessageChanged=signal(),ErrorMessageChanged=signal()}
function gameGui:GetErrorMessage()
    if reconnectReadBlocked then error("mock permission denied") end
    return currentGuiError or ""
end
local services={Players=players,RunService=run,UserInputService=input,HttpService=http,
    TeleportService=teleport,VirtualInputManager=virtualInput,GuiService=gameGui}
game={PlaceId=123,GameId=456,JobId="current"}
function game:GetService(k) return assert(services[k],k) end
function game:HttpGet() return "servers" end
workspace={Gravity=196.2,CurrentCamera=setmetatable({CFrame=CFrame.new()},{
    __index=function(_,key) if key=="ViewportSize" then return viewport end end})}
function workspace.CurrentCamera:ScreenPointToRay() return {Origin=Vector3.new(),Direction=Vector3.new(0,-1,0)} end
function workspace:Raycast() return {Position=Vector3.new(100,4,20)} end
RaycastParams={new=function() return {} end}
task={spawn=function(fn) fn() end,delay=function(_,fn) fn() end}
warn=function() end
clock=100 os.clock=function() return clock end
function tick() clock=clock+.2 run.Heartbeat:Fire() run.Stepped:Fire() end
files={}
environment={readfile=function(path) assert(files[path],"missing file") return files[path] end,
    writefile=function(path,raw) files[path]=raw end}
getgenv=function() return environment end
function byText(value)
    for _,o in ipairs(objects) do if not o._destroyed and o.Text==value then return o end end
    error("Missing text: "..value)
end
function rowButton(name)
    local heading
    for _,o in ipairs(objects) do
        if not o._destroyed and o.ClassName=="TextLabel" and o.Text==name then heading=o break end
    end
    local parent=(heading or byText(name)).Parent
    for _,o in ipairs(objects) do if not o._destroyed and o.Parent==parent and o:IsA("TextButton") then return o end end
    error("No button: "..name)
end
function byName(value)
    for _,o in ipairs(objects) do if not o._destroyed and o.Name==value then return o end end
    error("Missing instance: "..value)
end
function numeric(name)
    local parent=byText(name).Parent
    for _,o in ipairs(objects) do if o.Parent==parent and o:IsA("TextBox") then return o end end
    error("No input")
end
function activeConnections()
    local n=0
    local function add(s) for _,c in ipairs(s.listeners or {}) do if c.active then n=n+1 end end end
    for _,o in ipairs(objects) do for _,s in pairs(o._signals) do add(s) end end
    for _,group in ipairs({input,run,players,teleport,LP,gameGui}) do
        for _,s in pairs(group) do if type(s)=="table" then add(s) end end
    end
    return n
end
function runUniversalTests(api)
    assert(api.PlaceId==123 and api.GameId==456)
    assert(byName("MapSelector").Visible)
    assert(not api.SetFeature("speed",true),"feature enabled before map selection")
    local gui=environment.UniversalHub
    local screen
    for _,o in ipairs(objects) do if o.Name=="UniversalHub" then screen=o end end
    local panel=byText("ย่อ").Parent
    for _,size in ipairs({{320,568},{390,844},{768,1024},{1280,889},{640,360}}) do
        viewport=Vector2.new(size[1],size[2])
        screen:GetPropertyChangedSignal("AbsoluteSize"):Fire()
        assert(panel.AbsoluteSize.X<=size[1] and panel.AbsoluteSize.Y<=size[2])
        local grid=byName("MapGrid")
        for _,o in ipairs(objects) do
            if not o._destroyed and o.Parent==grid and o.ClassName=="UIGridLayout" then
                assert(o.FillDirectionMaxCells==(size[1]>=624 and 2 or 1),"map grid column breakpoint")
            end
        end
    end
    byName("FavoriteMap_place:123").Activated:Fire()
    byName("MapFilter_favorites").Activated:Fire()
    assert(byName("MapCard_place:123"))
    byName("FavoriteMap_place:123").Activated:Fire()
    assert(byName("MapEmptyState").Visible)
    byName("MapFilter_all").Activated:Fire()
    local search=byName("MapSearch")
    search.Text="no matching map" search:GetPropertyChangedSignal("Text"):Fire()
    assert(byName("MapEmptyState").Visible)
    search.Text="universal" search:GetPropertyChangedSignal("Text"):Fire()
    assert(byName("MapCard_universal") and not byName("MapEmptyState").Visible)
    search.Text="" search:GetPropertyChangedSignal("Text"):Fire()
    byName("LaunchUniversal").Activated:Fire()
    assert(not byName("MapSelector").Visible)
    api.SetFeature("speed",true) tick()
    api.ShowSelector()
    assert(hum.WalkSpeed==16 and byName("MapSelector").Visible)
    byName("MapFilter_recent").Activated:Fire()
    assert(byName("MapCard_universal"))
    byName("OpenMap_universal").Activated:Fire()
    byText("ตำแหน่ง").Activated:Fire()
    assert(byText("ช่องจุดหมาย").Parent.Parent.Visible)
    assert(not byText("วิ่งเร็ว").Parent.Parent.Visible)
    assert(api.SetFeature("speed",true)) tick() assert(hum.WalkSpeed==32)
    api.SetFeature("speed",false) assert(hum.WalkSpeed==16)
    api.SetFeature("jump",true) tick() assert(hum.JumpPower==85)
    hum.UseJumpPower=false tick() assert(hum.JumpHeight>7.2)
    api.SetFeature("jump",false) assert(hum.JumpHeight==7.2 and hum.JumpPower==50)
    numeric("พลังการกระโดด").Text="5000" numeric("พลังการกระโดด").FocusLost:Fire()
    hum.UseJumpPower=true
    api.SetFeature("jump",true) tick() assert(hum.JumpPower==5000)
    hum.UseJumpPower=false tick() assert(hum.JumpHeight>60000)
    for _,invalid in ipairs({"1e100","1e309","nan","inf"}) do
        numeric("พลังการกระโดด").Text=invalid numeric("พลังการกระโดด").FocusLost:Fire()
        assert(numeric("พลังการกระโดด").Text=="5000")
    end
    numeric("พลังการกระโดด").Text="1e30" numeric("พลังการกระโดด").FocusLost:Fire()
    tick() assert(hum.JumpHeight<=3.402823e38 and hum.JumpHeight<math.huge)
    api.SetFeature("jump",false) assert(hum.JumpPower==50 and hum.JumpHeight==7.2)
    numeric("พลังการกระโดด").Text="85" numeric("พลังการกระโดด").FocusLost:Fire()
    api.SetFeature("infiniteJump",true) input.JumpRequest:Fire()
    assert(hum.LastState==Enum.HumanoidStateType.Jumping)
    api.SetFeature("noclip",true) tick() assert(not root.CanCollide)
    api.SetFeature("noclip",false) assert(root.CanCollide)
    api.SetFeature("fly",true) hum.MoveDirection=Vector3.new(0,0,-1) tick()
    local velocity
    for _,o in ipairs(objects) do if o.ClassName=="LinearVelocity" and not o._destroyed then velocity=o end end
    assert(velocity and velocity.VectorVelocity.Magnitude>0 and not hum.AutoRotate)
    numeric("ความเร็วบิน").Text="5000" numeric("ความเร็วบิน").FocusLost:Fire()
    tick() assert(math.abs(velocity.VectorVelocity.Magnitude-5000)<.01)
    for _,invalid in ipairs({"1e100","1e309","nan","inf"}) do
        numeric("ความเร็วบิน").Text=invalid numeric("ความเร็วบิน").FocusLost:Fire()
        assert(numeric("ความเร็วบิน").Text=="5000")
    end
    numeric("ความเร็วบิน").Text="0" numeric("ความเร็วบิน").FocusLost:Fire()
    tick() assert(velocity.VectorVelocity.Magnitude==0)
    numeric("ความเร็วบิน").Text="45" numeric("ความเร็วบิน").FocusLost:Fire()
    local touchUp={UserInputType=Enum.UserInputType.Touch,Position=Vector3.new()}
    byText("ขึ้น").InputBegan:Fire(touchUp) tick() assert(velocity.VectorVelocity.Y>0)
    input.InputEnded:Fire(touchUp) tick() assert(velocity.VectorVelocity.Y==0)
    api.SetFeature("hover",true) tick() assert(rowButton("บิน").Text=="ปิด")
    assert(rowButton("ลอยตัวอยู่กับที่").Text=="เปิด")
    api.SetFeature("airwalk",true) tick()
    assert(rowButton("ลอยตัวอยู่กับที่").Text=="ปิด")
    local floor
    for _,o in ipairs(objects) do if o.Name=="UniversalAirFloor" then floor=o end end
    assert(floor and not floor._destroyed and hum.AutoRotate)
    api.SetFeature("airwalk",false) assert(floor._destroyed)
    numeric("ช่องจุดหมาย").Text="2.9" numeric("ช่องจุดหมาย").FocusLost:Fire()
    assert(numeric("ช่องจุดหมาย").Text=="2")
    rowButton("บันทึกจุดหมาย").Activated:Fire()
    root.CFrame=CFrame.new(55,70,80)
    rowButton("กลับจุดหมาย").Activated:Fire()
    assert(root.Position.X==0 and root.Position.Y==10)
    rowButton("ลบจุดหมาย").Activated:Fire()
    numeric("ความเร็ววิ่ง").Text="9999" numeric("ความเร็ววิ่ง").FocusLost:Fire()
    assert(numeric("ความเร็ววิ่ง").Text=="9999")
    numeric("ความเร็ววิ่ง").Text="bad" numeric("ความเร็ววิ่ง").FocusLost:Fire()
    assert(numeric("ความเร็ววิ่ง").Text=="9999")
    numeric("ความเร็ววิ่ง").Text="50000" numeric("ความเร็ววิ่ง").FocusLost:Fire()
    assert(numeric("ความเร็ววิ่ง").Text=="50000")
    api.SetFeature("speed",true) tick() assert(hum.WalkSpeed==50000)
    api.SetFeature("speed",false) assert(hum.WalkSpeed==16)
    for _,invalid in ipairs({"1e100","1e309","nan","inf"}) do
        numeric("ความเร็ววิ่ง").Text=invalid numeric("ความเร็ววิ่ง").FocusLost:Fire()
        assert(numeric("ความเร็ววิ่ง").Text=="50000")
    end
    numeric("ความเร็ววิ่ง").Text="9999" numeric("ความเร็ววิ่ง").FocusLost:Fire()
    rowButton("บันทึกการตั้งค่า").Activated:Fire()
    numeric("ความเร็ววิ่ง").Text="20" numeric("ความเร็ววิ่ง").FocusLost:Fire()
    rowButton("โหลดการตั้งค่า").Activated:Fire()
    assert(numeric("ความเร็ววิ่ง").Text=="9999")
    assert(rowButton("วิ่งเร็ว").Text=="ปิด")
    api.AddToggle("move","test.failure","ทดสอบข้อผิดพลาด","ทดสอบเฉพาะตัวจำลอง","info",function(on) if on then error("intentional failure") end end)
    assert(not api.SetFeature("test.failure",true))
    assert(rowButton("ทดสอบข้อผิดพลาด").Text=="ปิด")
    files["universal-hub-123.json"]="bad"
    rowButton("โหลดการตั้งค่า").Activated:Fire()
    assert(numeric("ความเร็ววิ่ง").Text=="9999")
    api.SetFeature("esp",true) tick()
    local markers=0 for _,o in ipairs(objects) do if o.ClassName=="Highlight" and not o._destroyed then markers=markers+1 end end
    assert(markers==1)
    local name,stats,fill
    for _,o in ipairs(objects) do
        if not o._destroyed then
            if o.Name=="ESPPlayerName" then name=o end
            if o.Name=="ESPPlayerStats" then stats=o end
            if o.Name=="ESPHealthFill" then fill=o end
        end
    end
    assert(name and name.Text==enemy.DisplayName and name.TextSize==18)
    local tag=stats.Parent.Parent
    assert(tag.Size.X.Offset==190 and tag.Size.Y.Offset==86,"default player tag is not compact")
    assert(stats and stats.Text:find("เลือด 80/100",1,true) and stats.Text:find("\n",1,true))
    assert(fill and math.abs(fill.Size.X.Scale-.8)<.001)
    numeric("ขนาดป้ายผู้เล่น").Text="1.5x" numeric("ขนาดป้ายผู้เล่น").FocusLost:Fire()
    enemy.Character.Humanoid.Health=20 tick()
    assert(name.TextSize==27 and math.abs(fill.Size.X.Scale-.2)<.001)
    files["universal-hub-123.json"]=http:JSONEncode({schema=1,settings={espScale=1.2}})
    rowButton("โหลดการตั้งค่า").Activated:Fire() tick()
    assert(numeric("ขนาดป้ายผู้เล่น").Text=="1x" and tag.Size.X.Offset==190,
        "legacy ESP scale did not migrate: "..numeric("ขนาดป้ายผู้เล่น").Text.." width "..tag.Size.X.Offset)
    rowButton("บันทึกการตั้งค่า").Activated:Fire()
    rowButton("โหลดการตั้งค่า").Activated:Fire() tick()
    assert(numeric("ขนาดป้ายผู้เล่น").Text=="1x","ESP scale migrated more than once")
    rowButton("แสดงชื่อ").Activated:Fire() tick() assert(not name.Visible)
    rowButton("แสดงพลังชีวิต").Activated:Fire() tick() assert(not fill.Parent.Visible)
    rowButton("แสดงระยะทาง").Activated:Fire() tick() assert(not stats.Parent.Parent.Enabled)
    rowButton("แสดงชื่อ").Activated:Fire()
    rowButton("แสดงพลังชีวิต").Activated:Fire()
    rowButton("แสดงระยะทาง").Activated:Fire()
    api.SetFeature("esp",false)
    for _,o in ipairs(objects) do if o.ClassName=="Highlight" then assert(o._destroyed) end end
    api.SetFeature("tapTeleport",true)
    local touch={UserInputType=Enum.UserInputType.Touch,Position=Vector3.new(100,100,0)}
    input.InputBegan:Fire(touch,false) clock=clock+.1 input.InputBegan:Fire(touch,false)
    assert(root.Position.X==100 and root.Position.Y==8)
    rowButton("เข้าเซิร์ฟเวอร์เดิมใหม่").Activated:Fire()
    rowButton("เปลี่ยนเซิร์ฟเวอร์").Activated:Fire()
    assert(teleport.calls[1].job=="current" and teleport.calls[2].job=="other")
    api.SetFeature("speed",true) tick()
    LP.CharacterRemoving:Fire()
    assert(hum.WalkSpeed==16)
    char,hum,root=spawnCharacter() tick() assert(hum.WalkSpeed==9999)
    byText("ย่อ").Activated:Fire() assert(not panel.Visible and byText("เมนู").Visible)
    byText("เมนู").Activated:Fire() assert(panel.Visible and not byText("เมนู").Visible)
    assert(not api.SetFeature("autoclick",true),"clicking enabled without target")
    byText("ออโต้คลิก").Activated:Fire()
    tick()
    local targetHandle,target,markerScreen,liveStatus
    for _,o in ipairs(objects) do
        if not o._destroyed then
            if o.Name=="UniversalClickTargetHandle" then targetHandle=o end
            if o.Name=="UniversalClickTarget" then target=o end
            if o.Name=="UniversalClickMarker" then markerScreen=o end
            if o.Name=="UniversalClickStatus" then liveStatus=o end
        end
    end
    assert(targetHandle and markerScreen.Enabled,"target invisible before starting")
    local function pick(x,y)
        rowButton("เลือกจุดคลิก").Activated:Fire()
        local tap={UserInputType=Enum.UserInputType.Touch,
            Position=Vector3.new(target.Position.X.Offset,target.Position.Y.Offset,0)}
        targetHandle.InputBegan:Fire(tap)
        tap.Position=Vector3.new(x,y,0)
        input.InputChanged:Fire(tap)
        input.InputEnded:Fire(tap)
        byText("เสร็จ").Activated:Fire()
    end
    local function clickTick() clock=clock+1 tick() end
    local direct={UserInputType=Enum.UserInputType.Touch,Position=Vector3.new(320,180,0)}
    targetHandle.InputBegan:Fire(direct)
    direct.Position=Vector3.new(300,170,0)
    input.InputChanged:Fire(direct) input.InputEnded:Fire(direct)
    byText("เสร็จ").Activated:Fire()
    assert(target.Position.X.Offset==300 and target.Position.Y.Offset==170,"direct target drag failed")
    local mouseDrag={UserInputType=Enum.UserInputType.MouseButton1,Position=Vector3.new(300,170,0)}
    targetHandle.InputBegan:Fire(mouseDrag)
    input.InputChanged:Fire({UserInputType=Enum.UserInputType.MouseMovement,Position=Vector3.new(360,190,0)})
    input.InputEnded:Fire(mouseDrag) byText("เสร็จ").Activated:Fire()
    assert(target.Position.X.Offset==360 and target.Position.Y.Offset==190,"mouse target drag failed")
    pick(-1000,9999)
    assert(target.Position.X.Offset==0 and target.Position.Y.Offset==viewport.Y,"target drag escaped screen")
    pick(320,180)
    rowButton("เลือกจุดคลิก").Activated:Fire()
    local dragTouch={UserInputType=Enum.UserInputType.Touch,Position=Vector3.new(320,180,0)}
    targetHandle.InputBegan:Fire(dragTouch)
    input.InputChanged:Fire({UserInputType=Enum.UserInputType.Touch,Position=Vector3.new(10,10,0)})
    assert(target.Position.X.Offset==320,"unrelated touch moved the target")
    dragTouch.Position=Vector3.new(100,100,0) input.InputChanged:Fire(dragTouch)
    input.InputEnded:Fire(dragTouch)
    byText("ยกเลิก").Activated:Fire()
    assert(target.Position.X.Offset==320 and target.Position.Y.Offset==180,"cancel did not restore target")
    assert(api.SetFeature("autoclick",true))
    assert(rowButton("แตะเพื่อย้ายตำแหน่ง").Text=="ปิด")
    assert(not api.SetFeature("tapTeleport",true))
    clickTick() assert(#virtualInput.events==0,"clicked through open panel")
    assert(markerScreen.Enabled and liveStatus.Text:find("เมนูเปิด",1,true),"pause reason or target hidden")
    byText("ย่อ").Activated:Fire()
    clickTick()
    assert(#virtualInput.events==2)
    assert(not targetHandle.Visible,"interactive target intercepted a simulated click")
    assert(virtualInput.events[1].down and not virtualInput.events[2].down)
    assert(virtualInput.events[1].x==320 and virtualInput.events[1].y==180)
    run.Heartbeat:Fire() assert(#virtualInput.events==2,"click burst")
    focusedTextBox={} clickTick() assert(#virtualInput.events==2)
    focusedTextBox=nil
    gameGui.MenuIsOpen=true clickTick() assert(#virtualInput.events==2)
    gameGui.MenuIsOpen=false
    input.WindowFocusReleased:Fire() clickTick() assert(#virtualInput.events==2)
    input.WindowFocused:Fire() clickTick() assert(#virtualInput.events==4)
    hitGUI={byText("หยุด\nคลิก")} clickTick() assert(#virtualInput.events==4)
    hitGUI=nil
    byText("เมนู").Activated:Fire()
    numeric("ความถี่การคลิก").Text="1000" numeric("ความถี่การคลิก").FocusLost:Fire()
    assert(numeric("ความถี่การคลิก").Text=="30")
    rowButton("โหมดการคลิก").Activated:Fire()
    assert(rowButton("โหมดการคลิก").Text=="กดค้าง")
    rowButton("บันทึกการตั้งค่า").Activated:Fire()
    pick(100,100)
    rowButton("โหลดการตั้งค่า").Activated:Fire()
    byText("ย่อ").Activated:Fire()
    clickTick() assert(#virtualInput.events==4,"hold mode clicked without holding")
    local holding={UserInputType=Enum.UserInputType.Touch,Position=Vector3.new()}
    byText("กดค้าง\nคลิก").InputBegan:Fire(holding)
    clickTick() assert(#virtualInput.events==6)
    assert(virtualInput.events[5].x==320 and virtualInput.events[5].y==180,"saved point not restored")
    input.InputEnded:Fire(holding)
    clickTick() assert(#virtualInput.events==6,"clicking continued after release")
    inputBlocked=true
    byText("กดค้าง\nคลิก").InputBegan:Fire(holding)
    clickTick() assert(rowButton("ออโต้คลิก").Text=="ปิด","input block: "..rowButton("ออโต้คลิก").Text.." events "..#virtualInput.events)
    inputBlocked=false
    assert(api.SetFeature("autoclick",true))
    viewport=Vector2.new(600,400)
    screen:GetPropertyChangedSignal("AbsoluteSize"):Fire()
    assert(rowButton("ออโต้คลิก").Text=="ปิด","resize did not disable clicker")
    assert(not api.SetFeature("autoclick",true),"old point reused after resize")
    pick(300,200)
    assert(api.SetFeature("autoclick",true))
    numeric("เวลารอก่อนกลับเข้า").Text="5" numeric("เวลารอก่อนกลับเข้า").FocusLost:Fire()
    numeric("จำนวนครั้งที่ลองกลับเข้า").Text="2.9" numeric("จำนวนครั้งที่ลองกลับเข้า").FocusLost:Fire()
    assert(numeric("จำนวนครั้งที่ลองกลับเข้า").Text=="2")
    local beforeRejoin=#teleport.calls
    assert(api.SetFeature("autorejoin",true))
    gameGui.UiMessageChanged:Fire(Enum.UiMessageType.Warning,"ordinary warning")
    clock=clock+6 tick() assert(#teleport.calls==beforeRejoin)
    gameGui.ErrorMessageChanged:Fire("You were kicked from this experience")
    gameGui.ErrorMessageChanged:Fire("You were kicked from this experience")
    tick() assert(#teleport.calls==beforeRejoin,"no delay before retry")
    assert(rowButton("ออโต้คลิก").Text=="ปิด","clicking not paused on disconnect")
    clock=clock+6 tick()
    assert(#teleport.calls==beforeRejoin+1 and teleport.calls[#teleport.calls].job=="current")
    gameGui.UiMessageChanged:Fire(Enum.UiMessageType.Error,"Disconnected")
    teleport.TeleportInitFailed:Fire(LP,Enum.TeleportResult.Failure,"server closed")
    clock=clock+6 tick()
    assert(#teleport.calls==beforeRejoin+2 and teleport.calls[#teleport.calls].job=="matchmaking")
    clock=clock+11 tick()
    assert(rowButton("กลับเข้าอัตโนมัติ").Text=="ปิด","retry limit not enforced")
    assert(api.SetFeature("autorejoin",true))
    gameGui.ErrorMessageChanged:Fire("Connection lost")
    api.SetFeature("autorejoin",false)
    clock=clock+100 tick() assert(#teleport.calls==beforeRejoin+2,"cancel failed")
    local modern,legacy=gameGui.UiMessageChanged,gameGui.ErrorMessageChanged
    gameGui.UiMessageChanged=nil gameGui.ErrorMessageChanged=nil reconnectReadBlocked=true
    assert(not api.SetFeature("autorejoin",true),"enabled without observation capability")
    reconnectReadBlocked=false
    assert(api.SetFeature("autorejoin",true),"polling-only fallback failed")
    currentGuiError="Connection lost"
    clock=clock+2 tick()
    clock=clock+6 tick()
    assert(#teleport.calls==beforeRejoin+3)
    api.SetFeature("autorejoin",false)
    currentGuiError="" gameGui.UiMessageChanged=modern gameGui.ErrorMessageChanged=legacy
    teleport.forceFailure=true
    assert(api.SetFeature("autorejoin",true))
    gameGui.UiMessageChanged:Fire(Enum.UiMessageType.Error,"Kicked")
    clock=clock+6 tick() clock=clock+6 tick() clock=clock+11 tick()
    assert(#teleport.calls==beforeRejoin+5 and rowButton("กลับเข้าอัตโนมัติ").Text=="ปิด")
    teleport.forceFailure=false
    assert(api.SetFeature("autorejoin",true))
    gameGui.ErrorMessageChanged:Fire("Kicked before unload")
    local finalCalls=#teleport.calls
    api.Destroy() api.Destroy()
    clock=clock+100 tick() assert(#teleport.calls==finalCalls,"rejoin continued after unload")
    assert(hum.WalkSpeed==16 and root.CanCollide and environment.UniversalHub==nil)
    assert(activeConnections()==0,"leaked event listeners")
    print("PASS: movement toggles, jump modes, flight/hover exclusivity, air platform, noclip restore")
    print("PASS: waypoint roundtrip, touch teleport, settings bounds/load/bad JSON, ESP cleanup")
    print("PASS: rejoin/hop requests, respawn, tabs/layout at five viewports, minimize/unload")
    print("PASS: visible draggable click target, touch filtering, confirm/cancel, pause status, rate cap, saved point, hold mode, input errors and cleanup")
    print("PASS: auto-rejoin delay/dedupe, warning filter, same/new server, bounded failures, polling, permissions, cancellation and unload")
    print("PASS: map selector first, activation gate, search, favorite/empty/recent lists and return reset")
end

