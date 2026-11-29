-- Universal Hub 3.6.0 | Shared foundation and four bundled 2026 map adapters.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Http=game:GetService("HttpService")
local Teleport=game:GetService("TeleportService")
local LP=assert(Players.LocalPlayer,"ต้องเรียกจากฝั่งผู้เล่น")
local env=(getgenv and getgenv()) or _G
if env.UniversalHub and env.UniversalHub.Destroy then env.UniversalHub.Destroy() end
if env.WarZTest and env.WarZTest.Destroy then env.WarZTest.Destroy() end
local VERSION="3.6.0"
local buildInfo=env.UniversalHubBuildInfo
if type(buildInfo)~="table" or buildInfo.Version~=VERSION then buildInfo=nil end
-- Built-in adapters: upstream source references and changes in THIRD_PARTY.md.
local builtInMaps={}
local mapUIFactory=assert(loadstring([====[-- Native controls shared by all map adapters. Uses the hub's scoped lifecycle.
return function(hub, prefix, translations)
    local UI={tabs={},_controls={},_seaHooks={},_currentSea="Sea1"}
    local serial=0
    local function tr(s) return (translations or {})[s] or s or "" end
    local function description(s,fallback)
        if (translations or {})[s] then return tr(s) end
        if type(s)=="string" and s:find("[\128-\255]") then return s end
        return fallback
    end
    local function pictogram(title,fallback)
        local q=tostring(title):lower()
        for _,r in ipairs({{"fish","fish"},{"ตกปลา","fish"},{"ทุ่น","fish"},{"chest","chest"},{"หีบ","chest"},
            {"fruit","leaf"},{"ผลไม้","leaf"},{"seed","leaf"},{"ไอเทม","chest"},{"sword","blade"},
            {"attack","blade"},{"โจมตี","blade"},{"boss","blade"},{"skill","blade"},{"raid","blade"},
            {"esp","eye"},{"แสดง","eye"},{"range","range"},{"ระยะ","range"},{"health","heart"},
            {"hp","heart"},{"save","disk"},{"บันทึก","disk"},{"load","load"},{"clear","trash"},
            {"color","palette"},{"สี","palette"},{"teleport","destination"},{"go to","destination"},
            {"เดินทาง","destination"},{"point","pin"},{"จุด","pin"},{"speed","gauge"},{"เวลา","clock"},
            {"inventory","chest"},{"กระเป๋า","chest"},{"team","team"},{"player","team"}}) do
            if q:find(r[1],1,true) then return r[2] end
        end
        return fallback
    end
    local function id() serial=serial+1 return prefix.."_"..serial end
    local function key(page) return type(page)=="table" and page.key or page end
    local function bind(signal,fn) return hub.Track(signal:Connect(function(...) hub.Guard(fn,...) end)) end
    local function row(page,title,description,kind,height)
        return hub.AddCard(key(page),tr(title),description or "",pictogram(title,kind or "info"),height)
    end
    local function register(page,title,control)
        UI._controls[key(page)..":"..title]={get=control.Get,set=control.Set}
        return control
    end
    local function box(parent,placeholder)
        return hub.New("TextBox",{Size=UDim2.new(1,-32,0,44),Position=UDim2.fromOffset(16,70),
            BackgroundColor3=Color3.fromRGB(32,40,54),TextColor3=Color3.fromRGB(235,240,248),
            PlaceholderColor3=Color3.fromRGB(155,167,187),BorderSizePixel=0,Font=Enum.Font.SourceSans,
            TextSize=18,RichText=false,ClearTextOnFocus=false,Text="",PlaceholderText=placeholder or ""},parent)
    end
    function UI.build(Core) UI._core=Core end
    function UI.addTab(name,desc,sea)
        local k=prefix.."_page_"..tostring(#UI._seaHooks).."_"..name
        hub.AddPage(k,tr(name))
        UI.tabs[name]={page={key=k},sea=sea,key=k}
        UI.refreshTabs()
    end
    function UI.page(name) return UI.tabs[name] and UI.tabs[name].page end
    function UI.refreshTabs()
        for _,t in pairs(UI.tabs) do
            local visible=not t.sea or string.find(t.sea,UI._currentSea,1,true)~=nil
            hub.SetPageVisible(t.key,visible)
        end
    end
    function UI.setSea(sea)
        if not sea or sea==UI._currentSea then return end
        UI._currentSea=sea UI.refreshTabs()
        for _,fn in ipairs(UI._seaHooks) do hub.Guard(fn,sea) end
    end
    function UI.onSea(fn) table.insert(UI._seaHooks,fn) hub.Guard(fn,UI._currentSea) end
    function UI.select(name) if UI.tabs[name] then hub.SelectPage(UI.tabs[name].key) end end
    function UI.section(page,title)
        local f,h,d=row(page,title,"","layout",52)
        h.Size=UDim2.new(1,-56,1,0) d.Visible=false
        return f
    end
    function UI.button(page,title,desc,cb)
        return hub.AddAction(key(page),tr(title),description(desc,"แตะเพื่อใช้งาน"),pictogram(title,"cursor"),"ใช้งาน",cb)
    end
    function UI.toggle(page,title,desc,default,cb)
        local ident=id()
        hub.AddToggle(key(page),ident,tr(title),description(desc,"เปิดหรือปิดระบบนี้"),pictogram(title,"power"),cb)
        local f,b=hub.FeatureControl(ident)
        local ctl={frame=f,Get=function() return hub.FeatureValue(ident) end,
            Set=function(v) return hub.SetFeature(ident,v==true) end}
        -- Configuration-only defaults are applied; automated game actions start off.
        if default then hub.InitializeFeature(ident,true) end
        return register(page,title,ctl)
    end
    function UI.slider(page,title,desc,min,max,default,cb)
        local f,h,d=row(page,title,"ใส่ตัวเลข หรือแตะ − / +","gauge",130)
        h.Size=UDim2.new(1,-56,0,36) d.Size=UDim2.new(1,-56,0,28) d.Position=UDim2.fromOffset(44,38)
        local input=box(f,"") input.Position=UDim2.fromOffset(94,76) input.Size=UDim2.new(1,-166,0,44)
        local minus=hub.Button("−",f,UDim2.fromOffset(44,44),UDim2.fromOffset(44,76))
        local plus=hub.Button("+",f,UDim2.fromOffset(44,44),UDim2.new(1,-60,0,76))
        local value=default or min
        local ctl={frame=f,Get=function() return value end}
        function ctl.Set(v)
            local n=tonumber(v)
            if not n or n~=n or math.abs(n)==math.huge then input.Text=tostring(value) return false end
            value=math.clamp(n,min,max) input.Text=string.format("%g",value)
            if cb then cb(value) end
            return true
        end
        bind(input.FocusLost,function() ctl.Set(input.Text) end)
        bind(minus.Activated,function() ctl.Set(value-1) end)
        bind(plus.Activated,function() ctl.Set(value+1) end)
        ctl.Set(value)
        return register(page,title,ctl)
    end
    function UI.dropdown(page,title,desc,options,cb)
        local f,h,d=row(page,title,"แตะรายการเพื่อเลือก • พิมพ์เพื่อค้นหา","layout",130)
        h.Size=UDim2.new(1,-56,0,36) d.Size=UDim2.new(1,-56,0,28) d.Position=UDim2.fromOffset(44,38)
        local choose=hub.Button("",f,UDim2.new(1,-32,0,44),UDim2.fromOffset(16,76))
        local search=box(f,"ค้นหาในรายการ…") search.Position=UDim2.fromOffset(16,130) search.Visible=false
        local list=hub.New("ScrollingFrame",{Position=UDim2.fromOffset(16,180),Size=UDim2.new(1,-32,0,176),
            BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollBarThickness=4,Visible=false},f)
        hub.New("UIListLayout",{Padding=UDim.new(0,4)},list)
        local current=options[1] local open=false local choices={}
        local ctl={frame=f,Get=function() return current end}
        function ctl.Set(v)
            for _,opt in ipairs(options) do if opt==v then
                current=v choose.Text=tr(tostring(v)).."  ▾" if cb then cb(v) end return true
            end end
            return false
        end
        local function setOpen(v)
            open=v search.Visible=v list.Visible=v f.Size=UDim2.new(1,0,0,v and 370 or 130)
        end
        for _,v in ipairs(options) do
            local opt=v
            local b=hub.Button(tr(tostring(opt)),list,UDim2.new(1,-8,0,44),UDim2.new())
            table.insert(choices,{button=b,label=tostring(opt):lower(),display=tr(tostring(opt)):lower()})
            bind(b.Activated,function() ctl.Set(opt) setOpen(false) end)
        end
        bind(choose.Activated,function() setOpen(not open) end)
        bind(search:GetPropertyChangedSignal("Text"),function()
            local q=search.Text:lower()
            for _,c in ipairs(choices) do c.button.Visible=c.label:find(q,1,true)~=nil or c.display:find(q,1,true)~=nil end
        end)
        choose.Text=tr(tostring(current or "ไม่มีรายการ")).."  ▾"
        return register(page,title,ctl)
    end
    function UI.stat(page,label)
        local f,h,d=row(page,label,"","info",76)
        h.Size=UDim2.new(1,-56,0,32) d.Position=UDim2.fromOffset(44,34) d.Size=UDim2.new(1,-56,0,30)
        return d
    end
    function UI.textbox(page,placeholder,cb)
        local f,h,d=row(page,tr(placeholder),"","name",128) d.Visible=false h.Size=UDim2.new(1,-56,0,44)
        local input=box(f,tr(placeholder))
        if cb then bind(input.FocusLost,function(enter) cb(input.Text,enter) end) end
        return input
    end
    function UI.output(page)
        local f,h,d=row(page,"รายละเอียด","","info",250) h.Visible=false
        d.Position=UDim2.fromOffset(16,12) d.Size=UDim2.new(1,-32,1,-24) d.TextSize=15
        d.TextYAlignment=Enum.TextYAlignment.Top d.TextWrapped=true
        return d
    end
    function UI.notify(message) hub.Notify(tr(tostring(message))) end
    function UI.stop() end
    return UI
end
]====],"@hub/map-ui.lua"))()
local function makeUI(...) return mapUIFactory(...) end
builtInMaps.blox=function(hub)
local __hubShared=env.UniversalHubIntegrationState or {}
env.UniversalHubIntegrationState=__hubShared
local moduleEnv={}
local function getgenv() return moduleEnv end
local sources={["core"]=[====[-- Core: config, in-memory logs, and lifecycle (connections/threads/modules) cleaned up on unload.
local Core = {}
Core.config = {}
Core.logs = {}
Core._conns = {}
Core._threads = {}
Core._cleanups = {}
Core.modules = {}

local LOG_CAP = 2000
local spawn = (task and task.spawn) or function(f, ...) return coroutine.wrap(f)(...) end
local cancel = task and task.cancel

Core.config = {
    prefix = "[BF]",
    verbose = true,
    logToFile = false,
}
function Core.configure(overrides)
    for k, v in pairs(overrides or {}) do Core.config[k] = v end
    return Core.config
end

function Core.log(level, ...)
    local n = select("#", ...)
    local parts = table.create and table.create(n) or {}
    for i = 1, n do parts[i] = tostring((select(i, ...))) end
    local msg = table.concat(parts, " ")
    local now = (os.clock and os.clock()) or 0
    Core.logs[#Core.logs + 1] = { t = now, level = level, msg = msg }
    if #Core.logs > LOG_CAP then table.remove(Core.logs, 1) end
    if Core.config.verbose then print(("%s %s: %s"):format(Core.config.prefix, level, msg)) end
    if Core.config.logToFile and writefile and appendfile then
        pcall(appendfile, "bf_script.log", ("%.2f %s %s\n"):format(now, level, msg))
    end
    return msg
end
function Core.info(...) return Core.log("INFO", ...) end
function Core.warn(...) return Core.log("WARN", ...) end
function Core.dumpLogs()
    local out = {}
    for i, e in ipairs(Core.logs) do out[i] = ("%.2f %s %s"):format(e.t, e.level, e.msg) end
    return table.concat(out, "\n")
end

function Core.track(conn)
    Core._conns[#Core._conns + 1] = conn
    return conn
end
function Core.spawn(fn, ...)
    local th = spawn(fn, ...)
    Core._threads[#Core._threads + 1] = th
    return th
end
function Core.onCleanup(fn)
    Core._cleanups[#Core._cleanups + 1] = fn
end
function Core.register(name, mod)
    Core.modules[name] = mod
    return mod
end

local HttpService = game:GetService("HttpService")
local CONFIG_FILE = "BF_config.json"
function Core.gatherConfig()
    local t = {}
    local ui = Core.modules.ui
    if ui and ui._controls then
        for key, c in pairs(ui._controls) do
            local ok, v = pcall(c.get)
            if ok and v ~= nil then t[key] = v end
        end
    end
    return t
end
function Core.applyConfig(data)
    local ui = Core.modules.ui
    if not (ui and ui._controls) then return end
    for key, v in pairs(data or {}) do
        local c = ui._controls[key]
        if c then pcall(c.set, v) end
    end
end
function Core.saveConfig(file)
    if not writefile then return false, "no writefile" end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false, "encode failed" end
    local wok = pcall(writefile, file or CONFIG_FILE, s)
    return wok
end
function Core.loadConfig(file)
    file = file or CONFIG_FILE
    if not (isfile and readfile) then return false, "no readfile" end
    local ok = pcall(isfile, file)
    if not (ok and isfile(file)) then return false, "no file" end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(file)) end)
    if rok and type(data) == "table" then Core.applyConfig(data); return true end
    return false, "decode failed"
end

local LAST_FILE = "BF_lastcfg.txt"
local function cfgFile(name) return "BF_cfg_" .. name .. ".json" end
function Core.listConfigs()
    local names = {}
    if not listfiles then return names end
    local ok, files = pcall(listfiles, "")
    if not ok or not files then ok, files = pcall(listfiles, ".") end
    if files then
        for _, f in ipairs(files) do
            local n = tostring(f):match("BF_cfg_(.+)%.json$")
            if n then names[#names + 1] = n end
        end
    end
    return names
end
function Core.saveNamedConfig(name)
    if not writefile or not name or name == "" then return false end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false end
    local wok = pcall(writefile, cfgFile(name), s)
    if wok then pcall(writefile, LAST_FILE, name) end
    return wok
end
function Core.loadNamedConfig(name)
    if not name or name == "" or not (isfile and readfile) then return false end
    local f = cfgFile(name)
    if not (pcall(isfile, f) and isfile(f)) then return false end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(f)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        if writefile then pcall(writefile, LAST_FILE, name) end
        return true
    end
    return false
end
function Core.loadLastConfig()
    if not (isfile and readfile) then return false end
    if not (pcall(isfile, LAST_FILE) and isfile(LAST_FILE)) then return false end
    local ok, name = pcall(readfile, LAST_FILE)
    if ok and name and name ~= "" then return Core.loadNamedConfig(name) end
    return false
end

function Core.unload()
    for _, m in pairs(Core.modules) do
        if type(m) == "table" and type(m.stop) == "function" then pcall(m.stop) end
    end
    for _, fn in ipairs(Core._cleanups) do pcall(fn) end
    for _, c in ipairs(Core._conns) do pcall(function() c:Disconnect() end) end
    for _, th in ipairs(Core._threads) do if cancel then pcall(cancel, th) end end
    Core._conns, Core._threads, Core._cleanups, Core.modules = {}, {}, {}, {}
    Core.info("unloaded")
end

function Core.selfTest()
    Core.configure({ verbose = false })
    assert(Core.config.verbose == false, "configure override")
    Core.info("hello", 42)
    assert(Core.logs[#Core.logs].msg == "hello 42", "log join")
    local closed = 0
    Core.track({ Disconnect = function() closed = closed + 1 end })
    Core.onCleanup(function() closed = closed + 1 end)
    local ran = false
    Core.register("t", { stop = function() ran = true end })
    Core.unload()
    assert(ran, "module.stop called")
    assert(closed == 2, "conn + cleanup fired")
    assert(next(Core.modules) == nil and #Core._conns == 0, "state cleared")
    Core.configure({ verbose = true })
    print("core.selfTest OK")
    return true
end

return Core
]====],["teleport"]=[====[-- Teleport: CFrame-tween fly, island/boss lists per sea, waypoints, auto sea travel.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local M = {}
M.config = { speed = 200 }   -- studs/s; 200 suits the huge Sea 3 map. Drop to ~100 if anti-cheat kicks/loopbacks.
M._tween = nil
M.waypoints = {}

M.islands = {
    { name = "Middle Town",        pos = Vector3.new(-1193.9, 12, -549.8) },
    { name = "Pirate Starter",     pos = Vector3.new(1038, 15, 1550) },
    { name = "Marine Starter",     pos = Vector3.new(-2674.5, 32.1, 2187.0) },
    { name = "Jungle",             pos = Vector3.new(-1866.3, 29.9, 21.6) },
    { name = "Buggy Island",       pos = Vector3.new(-981.0, 30.4, 3966.8) },
    { name = "Desert Island",      pos = Vector3.new(999.9, 7.6, 4490.3) },
    { name = "Snow Island",        pos = Vector3.new(1519.5, 78.0, -1510.9) },
    { name = "Marineford",         pos = Vector3.new(-4763.7, 13.4, 4288.8) },
    { name = "Sky Islands",        pos = Vector3.new(-4973.7, 280.7, -1119.4) },
    { name = "Mob Island (Saber)", pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Impel Down",         pos = Vector3.new(5278.6, 7.1, 391.6) },
    { name = "Colosseum",          pos = Vector3.new(-1973.1, 9.0, -2744.9) },
    { name = "Volcano",            pos = Vector3.new(-5623.8, 17.0, 8314.1) },
    { name = "Fishman Island",     pos = Vector3.new(3894.3, 4.0, -1915.2) },
    { name = "Upper Sky Islands",  pos = Vector3.new(-6040.2, 5468.0, 1734.2) },
    { name = "Water 7",            pos = Vector3.new(5430.4, 78.0, 3953.6) },
}
M.islands2 = {
    { name = "Kingdom of Rose",  pos = Vector3.new(-195.1, 155.3, 279.9) },
    { name = "Café",             pos = Vector3.new(-380.4, 72.8, 303.2) },
    { name = "Mansion",          pos = Vector3.new(-393.3, 367.3, 687.5) },
    { name = "Colosseum",        pos = Vector3.new(-1836.4, 72.8, 1360.2) },
    { name = "Swan's Room",      pos = Vector3.new(2293.7, 12.5, 663.1) },
    { name = "Factory",          pos = Vector3.new(431.0, 238.4, -433.2) },
    { name = "Green Zone",       pos = Vector3.new(-2340.8, 155.3, -3396.3) },
    { name = "Dark Arena",       pos = Vector3.new(3807.1, 11.8, -3452.2) },
    { name = "Graveyard Island", pos = Vector3.new(-5577.9, 87.6, -782.2) },
    { name = "Snow Mountain",    pos = Vector3.new(856.2, 50.3, -5278.3) },
    { name = "Hot and Cold",     pos = Vector3.new(-5734.3, 49.4, -5146.4) },
    { name = "Cursed Ship",      pos = Vector3.new(900.9, 144.0, 33072.6) },
    { name = "Ice Castle",       pos = Vector3.new(6062.3, 155.3, -6880.9) },
    { name = "Forgotten Island", pos = Vector3.new(-3194.2, 155.3, -10795.3) },
}
M.bosses2 = {
    { name = "Diamond", pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", pos = Vector3.new(-26952.3, 21.5, 329.4) },
}
M.islands3 = {
    { name = "Port Town",              pos = Vector3.new(-610.4, 57.8, 6436.3) },
    { name = "Dragon Dojo",            pos = Vector3.new(5704.4, 1168.1, 937.0) },
    { name = "Castle on the Sea",      pos = Vector3.new(-5436.6, 815.6, -2701.7) },
    { name = "Floating Turtle",        pos = Vector3.new(-12164.6, -548.9, -8454.9) },
    { name = "Friendly Arena",         pos = Vector3.new(5012.8, 72.8, -1570.6) },
    { name = "Great Tree",             pos = Vector3.new(3036.3, 815.6, -7149.9) },
    { name = "Haunted Castle",         pos = Vector3.new(-9530.6, -132.9, 5763.1) },
    { name = "Beautiful Pirate Domain",pos = Vector3.new(5366.6, 71.2, -225.9) },
    { name = "Mansion",                pos = Vector3.new(-12547.7, 290.1, -7487.1) },
    { name = "North Pole",             pos = Vector3.new(-1141.1, 57.8, -14480.7) },
    { name = "Sea of Treats",          pos = Vector3.new(-1505.3, 57.8, -10724.1) },
    { name = "Secret Temple",          pos = Vector3.new(5226.2, 63.5, 858.8) },
    { name = "Tiki Outpost",           pos = Vector3.new(-16641.5, 213.3, 435.4) },
    { name = "Heavenly Dimension",     pos = Vector3.new(-22709.6, 5259.0, 3886.6) },
    { name = "Hell Dimension",         pos = Vector3.new(-22737.6, 5120.0, 2234.6) },
}
M.bosses3 = {
    { name = "Kilo Admiral", pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
}
M.bosses = {
    { name = "Chef", pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", pos = Vector3.new(1212.4, 20.4, -1429.6) },
}

function M.hrp() local ch = LP and LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end
function M.cancel() if M._tween then pcall(function() M._tween:Cancel() end); M._tween = nil end end

function M.go(pos)
    local hrp = M.hrp()
    if not hrp then return end
    local dist = (hrp.Position - pos).Magnitude
    local t = math.clamp(dist / math.max(M.config.speed, 1), 0.05, 90)
    M.cancel()
    local tw = TweenService:Create(hrp, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
    M._tween = tw
    tw.Completed:Connect(function() if M._tween == tw then M._tween = nil end end)
    tw:Play()
    if M._core then M._core.info("fly ->", pos) end
    return tw
end

M.secondSea = { captain = Vector3.new(-1130.2, 9.2, 1714.9), level = 700 }

local function commF()
    local r = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end
local function playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 0
end

function M.setAutoSecondSea(on)
    M._seaOn = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        local function finish(msg)
            if msg and M._ui then M._ui.notify(msg) end
            M._seaOn = false
            if M._seaToggle and M._seaToggle.Get() then M._seaToggle.Set(false) end
        end
        local lv = playerLevel()
        if lv < M.secondSea.level then
            finish(("Auto Second Sea: requires level %d (you are %d)"):format(M.secondSea.level, lv))
            return
        end
        M.go(M.secondSea.captain + Vector3.new(0, 4, 0))
        for _ = 1, 80 do
            if not M._seaOn then return end
            local h = M.hrp()
            if h and (h.Position - M.secondSea.captain).Magnitude < 25 then break end
            task.wait(0.25)
        end
        local c = commF()
        if c then
            local ok, res = pcall(function() return c:InvokeServer("TravelDressrosa") end)
            if M._core then M._core.info("Auto Second Sea", "TravelDressrosa", "ok=" .. tostring(ok), tostring(res)) end
            finish("Traveling to the Second Sea...")
        else
            finish("Auto Second Sea: remote missing")
        end
    end)
end

M.thirdSea = { level = 1500 }
function M.setAutoThirdSea(on)
    M._sea3On = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        local function finish(msg)
            if msg and M._ui then M._ui.notify(msg) end
            M._sea3On = false
            if M._sea3Toggle and M._sea3Toggle.Get() then M._sea3Toggle.Set(false) end
        end
        local lv = playerLevel()
        if lv < M.thirdSea.level then
            finish(("Auto Third Sea: requires level %d (you are %d)"):format(M.thirdSea.level, lv))
            return
        end
        local c = commF()
        if c then
            local ok, res = pcall(function() return c:InvokeServer("TravelZou") end)
            if M._core then M._core.info("Auto Third Sea", "TravelZou", "ok=" .. tostring(ok), tostring(res)) end
            finish("Traveling to the Third Sea...")
        else
            finish("Auto Third Sea: remote missing")
        end
    end)
end

function M.stop() M.cancel(); M._seaOn, M._sea3On = false, false end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    -- During a tween: zero velocity + noclip. Never Anchor the char — BF then rejects every hit.
    Core.track(RunService.Heartbeat:Connect(function()
        if M._tween then
            local ch = LP.Character
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
            if ch then
                for _, part in ipairs(ch:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
                end
            end
        end
    end))

    local page = UI.page("Teleport")

    UI.button(page, "Notify current position", "Show and log your coordinates", function()
        local hrp = M.hrp()
        if not hrp then UI.notify("No character"); return end
        local p = hrp.Position
        UI.notify(("X %.1f   Y %.1f   Z %.1f"):format(p.X, p.Y, p.Z))
        Core.info("pos", ("%.1f, %.1f, %.1f"):format(p.X, p.Y, p.Z))
    end)

    UI.button(page, "Set Spawn Here", "Set your respawn point to this location", function()
        local c = commF()
        if not c then UI.notify("Remote missing"); return end
        local ok, res = pcall(function() return c:InvokeServer("SetSpawnPoint") end)
        local done = ok and res ~= 0 and res ~= nil
        UI.notify(done and "Spawn point set here" or "Set spawn failed (too far from a spawn?)")
        Core.info("SetSpawnPoint", "ok=" .. tostring(ok), tostring(res))
    end)

    local groups = {}
    local function goList(sea, section, label, hint, list)
        local g = groups[sea]; if not g then g = {}; groups[sea] = g end
        g[#g + 1] = UI.section(page, section)
        local names = {}
        for _, e in ipairs(list) do names[#names + 1] = e.name end
        local dd = UI.dropdown(page, label, hint, names, function(_) end)
        g[#g + 1] = dd.frame
        local btn = UI.button(page, "Go to " .. label:lower(), "Fly there", function()
            for _, e in ipairs(list) do if e.name == dd.Get() then M.go(e.pos + Vector3.new(0, 5, 0)); break end end
        end)
        g[#g + 1] = btn.Parent
    end

    goList("Sea1", "ISLANDS", "Island", "Fly to an island", M.islands)
    goList("Sea1", "BOSSES", "Boss", "Fly to a boss", M.bosses)
    goList("Sea2", "ISLANDS", "Island 2", "Fly to an island", M.islands2)
    goList("Sea2", "BOSSES", "Boss 2", "Fly to a boss", M.bosses2)
    goList("Sea3", "ISLANDS", "Island 3", "Fly to an island", M.islands3)
    goList("Sea3", "BOSSES", "Boss 3", "Fly to a boss", M.bosses3)

    UI.onSea(function(sea)
        for s, g in pairs(groups) do
            for _, fr in ipairs(g) do fr.Visible = (s == sea) end
        end
    end)

    UI.section(page, "WAYPOINTS")
    local function addBtn(w) UI.button(page, "Go: " .. w.name, "Saved waypoint", function() M.go(w.pos) end) end
    for _, w in ipairs(M.waypoints) do addBtn(w) end
    local nameBox = UI.textbox(page, "New waypoint name...")
    UI.button(page, "Save current position", "Store your position as a waypoint", function()
        local hrp = M.hrp()
        if not hrp then UI.notify("No character"); return end
        local name = (nameBox.Text ~= "" and nameBox.Text) or ("WP " .. (#M.waypoints + 1))
        local w = { name = name, pos = hrp.Position }
        M.waypoints[#M.waypoints + 1] = w
        addBtn(w); nameBox.Text = ""
        UI.notify("Saved: " .. name)
    end)

    local seaPage = UI.page("Sea")
    if seaPage then
        UI.section(seaPage, "SECOND SEA")
        M._seaToggle = UI.toggle(seaPage, "Auto Second Sea",
            "Fly to the Experienced Captain and sail to Sea 2 (requires Lv 700)", false,
            function(s) M.setAutoSecondSea(s) end)
        UI.button(seaPage, "Go to Experienced Captain", "Fly to the Sea 2 ferry NPC", function()
            M.go(M.secondSea.captain + Vector3.new(0, 4, 0))
        end)
        UI.section(seaPage, "THIRD SEA")
        M._sea3Toggle = UI.toggle(seaPage, "Auto Third Sea",
            "Sail from Sea 2 to Sea 3 via Mr. Captain (requires Lv 1500)", false,
            function(s) M.setAutoThirdSea(s) end)
    end

    Core.register("teleport", M)
    return M
end

return M
]====],["combat"]=[====[-- Combat: auto-attack, kill aura, aimbot, bounty hunt.
-- Hits = RegisterAttack + RegisterHit, both need a server-validated hitId (see installCapture).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    range = 120, delay = 0.15,
    targetPlayers = true, playerRange = 60,
    fast = false,
    auraRange = 60, losCheck = true,
    aimSmooth = 0.15,
    clickInterval = 0.25,
    keys = { Z = true, X = true, C = false, V = false, F = false },
    followDist = 6, attack1v1 = false,
    spectate = false, aim = false,
}
M.lastHitId = nil
M._combo, M._hooked = 0, false
M._mobAuto, M._playerAuto, M._aura, M._autoClick, M._follow = false, false, false, false, false
M._wasSpectate = false

M.bounty = {
    noFriends = true, noCup = true,
    safePct = 20,
    invisKen = false,
    chatKill = false, chatMsg = "gg",
    maxTime = 20,
    team = "Both",
    method = "Nearest",
}
M._bountyOn, M._noStunOn = false, false
M._bountySkip = {}

local function net()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    if not n then return end
    return n:FindFirstChild("RE/RegisterAttack"), n:FindFirstChild("RE/RegisterHit")
end
local function effDelay() return M.config.fast and 0.08 or M.config.delay end

function M.hrp() local ch = LP and LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

local function isFishingRod(t)
    if not t then return false end
    local tip = t.ToolTip
    return (tip and (tostring(tip):find("Fishing") or tostring(tip):find("Rod"))) or t.Name:find("Rod") ~= nil
end
-- A fishing rod hijacks the RegisterAttack hook, so hits never land: unequip it before attacking.
local function ensureNotRod()
    local ch = LP.Character
    local eq = ch and ch:FindFirstChildOfClass("Tool")
    if eq and isFishingRod(eq) then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:UnequipTools() end) end
    end
end

local function losClear(fromPos, part, ignore)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = { LP.Character, ignore }
    return workspace:Raycast(fromPos, part.Position - fromPos, p) == nil
end

-- Steal a valid hitId from the game's own RegisterHit call. A forged id is rejected on fresh
-- accounts, so we hook __namecall and read the real one the client sends.
function M.installCapture()
    if M._hooked then return end
    if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then
        if M._core then M._core.warn("no hook API: hitId capture unavailable") end
        return
    end
    local _, RegisterHit = net()
    M._capturing = true
    local existing = __hubShared.BloxHitCapture
    if existing then
        existing.sink = M
        M._hooked = true
        M._core.onCleanup(function() if existing.sink==M then existing.sink=nil end end)
        return
    end
    local capture = {sink=M}
    __hubShared.BloxHitCapture=capture
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local sink=capture.sink
        if sink and sink._capturing and not checkcaller() and getnamecallmethod() == "FireServer" and self == RegisterHit then
            local a = table.pack(...)
            if a[4] ~= nil then sink.lastHitId = a[4]
            elseif a.n == 1 and type(a[1]) == "string" then sink.lastHitId = a[1] end
        end
        return old(self, ...)
    end))
    M._hooked = true
    M._core.onCleanup(function() if capture.sink==M then capture.sink=nil end end)
end

local function isRaidChip(t) return t.Name:find("Microchip") ~= nil end
local function reequipWeapon()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local tool = ch:FindFirstChildOfClass("Tool")
    if tool and (isFishingRod(tool) or isRaidChip(tool)) then tool = nil end
    if not tool then
        local bp = LP:FindFirstChild("Backpack")
        if bp then for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not isFishingRod(t) and not isRaidChip(t) then tool = t; break end
        end end
    end
    if tool then
        pcall(function() hum:UnequipTools() end)
        task.wait(0.15)
        pcall(function() hum:EquipTool(tool) end)
    end
end
function M.setupHitId()
    M.installCapture()
    task.spawn(function()
        ensureNotRod()
        reequipWeapon()
        task.wait(0.5)
        if M.lastHitId then
            if M._core then M._core.info("hitId captured", tostring(M.lastHitId)) end
            return
        end
        local _, RegisterHit = net()
        if RegisterHit then
            local id = tostring(LP.UserId):sub(2, 4) .. tostring(coroutine.running()):sub(11, 15)
            pcall(function() RegisterHit:FireServer(id) end)
            M.lastHitId = id
            if M._core then M._core.warn("hitId fallback generated", tostring(id)) end
        end
    end)
end

function M.nearest(range)
    local hrp, folder = M.hrp(), workspace:FindFirstChild("Enemies")
    if not hrp or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        local hum = e:FindFirstChildOfClass("Humanoid")
        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if hum and hum.Health > 0 and part then
            local d = (part.Position - hrp.Position).Magnitude
            if d <= range and (not bestD or d < bestD) then best, bestD = e, d end
        end
    end
    return best
end

function M.nearestAny(range)
    local h = M.hrp(); if not h then return end
    local best, bestD
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Humanoid") and d.Health > 0 then
            local model = d.Parent
            if model and model ~= LP.Character and not Players:GetPlayerFromCharacter(model) then
                local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                if part then
                    local dd = (part.Position - h.Position).Magnitude
                    if dd <= (range or 1e9) and (not bestD or dd < bestD) then best, bestD = model, dd end
                end
            end
        end
    end
    return best
end

function M.nearestPlayer(range)
    local h = M.hrp()
    if not h then return end
    local best, bestD
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if ph and hum and hum.Health > 0 then
            local d = (ph.Position - h.Position).Magnitude
            if (not range or d <= range) and (not bestD or d < bestD) then best, bestD = ch, d end
        end
    end
    return best
end

function M.attackOnce(enemy)
    ensureNotRod()
    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit and enemy) then return end
    local part = enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart
        or enemy:FindFirstChildWhichIsA("BasePart")
    if not part then return end
    M._combo = (M._combo % 4) + 1
    RegisterAttack:FireServer(0.4, M._combo)
    RegisterHit:FireServer(part, {}, nil, M.lastHitId)   -- 4th arg = captured hitId; without it the hit is ignored
end

function M.attackMany(list)
    ensureNotRod()
    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit) or #list == 0 then return end
    M._combo = (M._combo % 4) + 1
    RegisterAttack:FireServer(0.4, M._combo)
    for _, e in ipairs(list) do
        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if part then RegisterHit:FireServer(part, {}, nil, M.lastHitId) end
    end
end

function M.playersInRange(range)
    local h, list = M.hrp(), {}
    if not h then return list end
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LP and p.Character
        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if ph and hum and hum.Health > 0 and (ph.Position - h.Position).Magnitude <= range then
            list[#list + 1] = ch
        end
    end
    return list
end
function M.attackPlayersInRange(range)
    for _, ch in ipairs(M.playersInRange(range)) do M.attackOnce(ch) end
end

function M.setMobAuto(on)
    M._mobAuto = on and true or false
    if M._mobAuto and M._core then
        M._core.spawn(function()
            while M._mobAuto do
                M.attackOnce(M.nearest(M.config.range))
                task.wait(effDelay())
            end
        end)
    end
end

function M.setPlayerAuto(on)
    M._playerAuto = on and true or false
    if M._playerAuto and M._core then
        M._core.spawn(function()
            while M._playerAuto do
                M.attackPlayersInRange(M.config.playerRange)
                task.wait(effDelay())
            end
        end)
    end
end

function M.setAura(on)
    M._aura = on and true or false
    if M._aura and M._core then
        M._core.spawn(function()
            while M._aura do
                local h, folder = M.hrp(), workspace:FindFirstChild("Enemies")
                if h and folder then
                    local list = {}
                    for _, e in ipairs(folder:GetChildren()) do
                        local hum = e:FindFirstChildOfClass("Humanoid")
                        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                        if hum and hum.Health > 0 and part and (part.Position - h.Position).Magnitude <= M.config.auraRange then
                            if not M.config.losCheck or losClear(h.Position, part, e) then list[#list + 1] = e end
                        end
                    end
                    M.attackMany(list)
                end
                if M.config.targetPlayers then M.attackPlayersInRange(M.config.auraRange) end
                task.wait(effDelay())
            end
        end)
    end
end

function M.pressKey(name)
    local kc = Enum.KeyCode[name]
    if not kc then return end
    pcall(function()
        VIM:SendKeyEvent(true, kc, false, game)
        task.wait(0.03)
        VIM:SendKeyEvent(false, kc, false, game)
    end)
end
function M.setAutoClick(on)
    M._autoClick = on and true or false
    if M._autoClick and M._core then
        M._core.spawn(function()
            while M._autoClick do
                for k, enabled in pairs(M.config.keys) do
                    if not M._autoClick then break end
                    if enabled then M.pressKey(k) end
                end
                task.wait(M.config.clickInterval)
            end
        end)
    end
end

function M.setFollow(on)
    M._follow = on and true or false
    if M._follow and M._core then
        M._core.spawn(function()
            while M._follow do
                local tp = M._core.modules.teleport
                local ch = M.nearestPlayer()
                local ph = ch and ch:FindFirstChild("HumanoidRootPart")
                if tp and ph then tp.go(ph.Position + ph.CFrame.LookVector * -M.config.followDist) end
                if M.config.attack1v1 and ch then M.attackOnce(ch) end
                task.wait(0.3)
            end
        end)
    end
end

local function myHealthPct()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if hum and hum.MaxHealth > 0 then return hum.Health / hum.MaxHealth * 100 end
    return 100
end
local function holdingCup(ch)
    for _, t in ipairs(ch:GetChildren()) do if t:IsA("Tool") and t.Name == "Cup" then return true end end
    return false
end
local function bountyValid(p)
    if p == LP then return false end
    local ch = p.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local ph = ch and ch:FindFirstChild("HumanoidRootPart")
    if not (hum and ph and hum.Health > 0) then return false end
    if M.bounty.noFriends then
        local ok, f = pcall(function() return LP:IsFriendsWith(p.UserId) end)
        if ok and f then return false end
    end
    if M.bounty.noCup and holdingCup(ch) then return false end
    if M.bounty.team ~= "Both" and p.Team and p.Team.Name:lower():find(M.bounty.team:lower()) == nil then return false end
    local sk = M._bountySkip[p.UserId]
    if sk and sk > os.clock() then return false end
    return true
end
local function pickBounty()
    local h = M.hrp(); if not h then return end
    local best, bestScore
    for _, p in ipairs(Players:GetPlayers()) do
        if bountyValid(p) then
            local ch = p.Character
            local ph, hum = ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid")
            local score = (M.bounty.method == "Lowest HP") and hum.Health or (ph.Position - h.Position).Magnitude
            if not bestScore or score < bestScore then best, bestScore = p, score end
        end
    end
    return best
end
function M.chat(msg)
    pcall(function()
        local TCS = game:GetService("TextChatService")
        if TCS.ChatVersion == Enum.ChatVersion.TextChatService then
            TCS.TextChannels.RBXGeneral:SendAsync(msg)
        else
            RS.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(msg, "All")
        end
    end)
end
function M.setNoStun(on)
    M._noStunOn = on and true or false
    if M._noStunOn and M._core then
        M._core.spawn(function()
            while M._noStunOn do
                local ch = LP.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                if ch and hum then
                    if hum.PlatformStand then hum.PlatformStand = false end
                    for _, a in ipairs({ "Stun", "Stunned" }) do
                        if ch:GetAttribute(a) then ch:SetAttribute(a, false) end
                    end
                end
                task.wait(0.1)
            end
        end)
    end
end
function M.setBounty(on)
    M._bountyOn = on and true or false
    if not (M._bountyOn and M._core) then return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._bountyOn do
            if myHealthPct() < M.bounty.safePct then
                local h = M.hrp()
                if tp and h then tp.go(h.Position + Vector3.new(0, 220, 0)) end
                if M._ui then M._ui.notify("Safe zone: low HP, retreating") end
                task.wait(1.2)
            else
                local target = pickBounty()
                if not target then task.wait(0.5) else
                    local start = os.clock()
                    while M._bountyOn and (os.clock() - start) < M.bounty.maxTime do
                        if myHealthPct() < M.bounty.safePct then break end
                        local ch = target.Character
                        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                        local ph = ch and ch:FindFirstChild("HumanoidRootPart")
                        if not (ch and hum and ph and hum.Health > 0) then
                            if M.bounty.chatKill then M.chat(M.bounty.chatMsg) end
                            break
                        end
                        local off = M.config.followDist
                        local dest = ph.Position + ph.CFrame.LookVector * -off + Vector3.new(0, M.bounty.invisKen and 4 or 0, 0)
                        if tp then tp.go(dest) end
                        M.attackOnce(ch)
                        task.wait(effDelay())
                    end
                    if os.clock() - start >= M.bounty.maxTime then M._bountySkip[target.UserId] = os.clock() + 8 end
                end
            end
        end
    end)
end

function M.stop()
    M._mobAuto, M._playerAuto, M._aura, M._autoClick, M._follow, M._capturing = false, false, false, false, false, false
    M._bountyOn, M._noStunOn = false, false
    M.config.aim, M.config.spectate = false, false
    local cam = workspace.CurrentCamera
    local myHum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
    if cam and myHum then cam.CameraSubject = myHum end
end

function M.init(Core, UI)
    M._core = Core
    -- Capture is installed only when a combat feature requests it.

    Core.track(RunService.RenderStepped:Connect(function()
        local cam = workspace.CurrentCamera
        if not cam then return end
        if M.config.aim then
            local ch = M.nearestPlayer()
            local ph = ch and ch:FindFirstChild("HumanoidRootPart")
            if ph then
                cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, ph.Position), M.config.aimSmooth)
            end
        end
        if M.config.spectate then
            local ch = M.nearestPlayer()
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then cam.CameraSubject = hum; M._wasSpectate = true end
        elseif M._wasSpectate then
            local myHum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
            if myHum then cam.CameraSubject = myHum end
            M._wasSpectate = false
        end
    end))

    local page = UI.page("PVP")
    UI.toggle(page, "Auto attack players", "Attack the nearby players", false, function(s) M.setPlayerAuto(s) end)
    UI.slider(page, "Player range", "Player detection radius", 10, 200, M.config.playerRange, function(v) M.config.playerRange = v end)
    UI.toggle(page, "Fast attack", "Minimum delay between hits", M.config.fast, function(s) M.config.fast = s end)
    UI.toggle(page, "Attack players while farming", "Hit nearby players during auto-farm too", M.config.targetPlayers, function(s) M.config.targetPlayers = s end)

    UI.section(page, "KILL AURA")
    UI.toggle(page, "Kill aura", "Hit everything in range (mobs + players)", false, function(s) M.setAura(s) end)
    UI.slider(page, "Aura range", "Radius", 10, 200, M.config.auraRange, function(v) M.config.auraRange = v end)
    UI.toggle(page, "Line of sight", "Only hit visible targets", M.config.losCheck, function(s) M.config.losCheck = s end)

    UI.section(page, "AIMBOT")
    UI.toggle(page, "Aimbot", "Lock camera on the nearest player", false, function(s) M.config.aim = s end)
    UI.slider(page, "Smoothness", "Lower = smoother", 3, 100, math.floor(M.config.aimSmooth * 100), function(v) M.config.aimSmooth = v / 100 end)

    UI.section(page, "AUTO SKILLS")
    UI.toggle(page, "Auto skills", "Auto-press the skill keys", false, function(s) M.setAutoClick(s) end)
    for _, k in ipairs({ "Z", "X", "C", "V", "F" }) do
        UI.toggle(page, "Key " .. k, "Include " .. k .. " in the rotation", M.config.keys[k], function(s) M.config.keys[k] = s end)
    end
    UI.slider(page, "Skill interval (ms)", "Delay between key series", 100, 1000, math.floor(M.config.clickInterval * 1000), function(v) M.config.clickInterval = v / 1000 end)

    UI.section(page, "PLAYERS")
    UI.toggle(page, "Follow nearest", "Teleport onto the nearest player", false, function(s) M.setFollow(s) end)
    UI.toggle(page, "1v1 (attack target)", "Attack the followed player", false, function(s) M.config.attack1v1 = s end)
    UI.toggle(page, "Spectate nearest", "Camera on the nearest player", false, function(s) M.config.spectate = s end)
    UI.button(page, "Show captured hit id", "hitId from your last real M1", function()
        UI.notify(M.lastHitId and ("hitId: " .. tostring(M.lastHitId)) or "No hitId yet — do one real M1")
    end)

    UI.section(page, "AUTO BOUNTY V4")
    UI.toggle(page, "Auto Bounty", "Hunt players (fly to target, attack, guards)", false, function(s) M.setBounty(s) end)
    UI.dropdown(page, "Target team", "Which team to hunt", { "Both", "Pirates", "Marines" }, function(s) M.bounty.team = s end)
    UI.dropdown(page, "Farm method", "How to pick the target", { "Nearest", "Lowest HP" }, function(s) M.bounty.method = s end)
    UI.toggle(page, "Don't attack friends", "Skip your Roblox friends", M.bounty.noFriends, function(s) M.bounty.noFriends = s end)
    UI.toggle(page, "Don't attack Cup holders", "Skip players holding a Cup (truce)", M.bounty.noCup, function(s) M.bounty.noCup = s end)
    UI.toggle(page, "No stun", "Counter stun (PlatformStand / stun attributes)", false, function(s) M.setNoStun(s) end)
    UI.toggle(page, "Invisible from Ken", "Best-effort: strike from behind/above", M.bounty.invisKen, function(s) M.bounty.invisKen = s end)
    UI.toggle(page, "Chat after kill", "Send a message when a target dies", M.bounty.chatKill, function(s) M.bounty.chatKill = s end)
    UI.textbox(page, "Kill message (default: gg)", function(t) M.bounty.chatMsg = (t ~= "" and t) or "gg" end)
    UI.slider(page, "Safe zone HP %", "Retreat below this health", 0, 100, M.bounty.safePct, function(v) M.bounty.safePct = v end)
    UI.slider(page, "Max time on target (s)", "Switch after this many seconds", 5, 60, M.bounty.maxTime, function(v) M.bounty.maxTime = v end)

    Core.register("combat", M)
    return M
end

return M
]====],["farm"]=[====[-- Farm: level auto-farm. Flies to the quest mob's spawn (not just the nearest enemy) and
-- attacks through Combat. Mob/quest lists are per-sea (currentList picks by the detected sea).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    questInterval = 5, attackInterval = 0.2, heightOffset = 12,
    hoverRange = 250,
    bring = false,
    equip = false, equipType = "Melee",
    stat = "Melee", statAmount = 1,
}
M._mobName = nil
M._anchor, M._collecting = nil, false
M._fruitSkip = setmetatable({}, { __mode = "k" })
M._fruitTries = setmetatable({}, { __mode = "k" })
M._decollided = setmetatable({}, { __mode = "k" })
M.stats = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }

M.sea1 = {
    { id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit",              label = "Bandit (Lv 1)" },
    { id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey",              label = "Monkey (Lv 10)" },
    { id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla",             label = "Gorilla (Lv 15)" },
    { id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate",              label = "Pirate (Lv 30)" },
    { id = "BuggyQuest1",   tier = 2, level = 40,  mob = "Brute",               label = "Brute (Lv 40)" },
    { id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit",       label = "Desert Bandit (Lv 60)" },
    { id = "DesertQuest",   tier = 2, level = 75,  mob = "Desert Officer",      label = "Desert Officer (Lv 75)" },
    { id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit",         label = "Snow Bandit (Lv 90)" },
    { id = "SnowQuest",     tier = 2, level = 100, mob = "Snowman",             label = "Snowman (Lv 100)" },
    { id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer", label = "Chief Petty Officer (Lv 120)" },
    { id = "MarineQuest2",  tier = 2, level = 130, mob = "Vice Admiral",        label = "Vice Admiral (Lv 130)" },
    { id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit",          label = "Sky Bandit (Lv 150)" },
    { id = "SkyQuest",      tier = 2, level = 175, mob = "Dark Master",         label = "Dark Master (Lv 175)" },
    { id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner",            label = "Prisoner (Lv 190)" },
    { id = "PrisonerQuest", tier = 2, level = 210, mob = "Dangerous Prisoner",  label = "Dangerous Prisoner (Lv 210)" },
    { id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior",        label = "Toga Warrior (Lv 250)" },
    { id = "ColosseumQuest",tier = 2, level = 275, mob = "Gladiator",           label = "Gladiator (Lv 275)" },
    { id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier",    label = "Military Soldier (Lv 300)" },
    { id = "MagmaQuest",    tier = 2, level = 325, mob = "Military Spy",        label = "Military Spy (Lv 325)" },
    { id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior",     label = "Fishman Warrior (Lv 375)" },
    { id = "FishmanQuest",  tier = 2, level = 400, mob = "Fishman Commando",    label = "Fishman Commando (Lv 400)" },
    { id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard",         label = "God's Guard (Lv 450)" },
    { id = "SkyExp1Quest",  tier = 2, level = 475, mob = "Shanda",             label = "Shanda (Lv 475)" },
    { id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad",        label = "Royal Squad (Lv 525)" },
    { id = "SkyExp2Quest",  tier = 2, level = 550, mob = "Royal Soldier",      label = "Royal Soldier (Lv 550)" },
    { id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate",      label = "Galley Pirate (Lv 625)" },
    { id = "FountainQuest", tier = 2, level = 650, mob = "Galley Captain",     label = "Galley Captain (Lv 650)" },
}
M.sea2 = {
    { id = "Area1Quest",       tier = 1, level = 700,  mob = "Raider",             label = "Raider (Lv 700)" },
    { id = "Area1Quest",       tier = 2, level = 725,  mob = "Mercenary",          label = "Mercenary (Lv 725)" },
    { id = "Area2Quest",       tier = 1, level = 775,  mob = "Swan Pirate",        label = "Swan Pirate (Lv 775)" },
    { id = "Area2Quest",       tier = 2, level = 800,  mob = "Factory Staff",      label = "Factory Staff (Lv 800)" },
    { id = "MarineQuest3",     tier = 1, level = 875,  mob = "Marine Lieutenant",  label = "Marine Lieutenant (Lv 875)" },
    { id = "MarineQuest3",     tier = 2, level = 900,  mob = "Marine Captain",     label = "Marine Captain (Lv 900)" },
    { id = "ZombieQuest",      tier = 1, level = 950,  mob = "Zombie",             label = "Zombie (Lv 950)" },
    { id = "ZombieQuest",      tier = 2, level = 975,  mob = "Vampire",            label = "Vampire (Lv 975)" },
    { id = "SnowMountainQuest",tier = 1, level = 1000, mob = "Snow Trooper",       label = "Snow Trooper (Lv 1000)" },
    { id = "SnowMountainQuest",tier = 2, level = 1050, mob = "Winter Warrior",     label = "Winter Warrior (Lv 1050)" },
    { id = "IceSideQuest",     tier = 1, level = 1100, mob = "Lab Subordinate",    label = "Lab Subordinate (Lv 1100)" },
    { id = "IceSideQuest",     tier = 2, level = 1125, mob = "Horned Warrior",     label = "Horned Warrior (Lv 1125)" },
    { id = "FireSideQuest",    tier = 1, level = 1175, mob = "Magma Ninja",        label = "Magma Ninja (Lv 1175)" },
    { id = "FireSideQuest",    tier = 2, level = 1200, mob = "Lava Pirate",        label = "Lava Pirate (Lv 1200)" },
    { id = "ShipQuest1",       tier = 1, level = 1250, mob = "Ship Deckhand",      label = "Ship Deckhand (Lv 1250)" },
    { id = "ShipQuest1",       tier = 2, level = 1275, mob = "Ship Engineer",      label = "Ship Engineer (Lv 1275)" },
    { id = "ShipQuest2",       tier = 1, level = 1300, mob = "Ship Steward",       label = "Ship Steward (Lv 1300)" },
    { id = "ShipQuest2",       tier = 2, level = 1325, mob = "Ship Officer",       label = "Ship Officer (Lv 1325)" },
    { id = "FrostQuest",       tier = 1, level = 1350, mob = "Arctic Warrior",     label = "Arctic Warrior (Lv 1350)" },
    { id = "FrostQuest",       tier = 2, level = 1375, mob = "Snow Lurker",        label = "Snow Lurker (Lv 1375)" },
    { id = "ForgottenQuest",   tier = 1, level = 1425, mob = "Sea Soldier",        label = "Sea Soldier (Lv 1425)" },
    { id = "ForgottenQuest",   tier = 2, level = 1450, mob = "Water Fighter",      label = "Water Fighter (Lv 1450)" },
    { id = "BartiloQuest",     tier = 1, level = 775,  mob = "Swan Pirate",        kills = 50, label = "Bartilo Quest (50 Swan Pirates)" },
}
M.sea3 = {
    { id = "PiratePortQuest",    tier = 1, level = 1500, mob = "Pirate Millionaire",    label = "Pirate Millionaire (Lv 1500)" },
    { id = "PiratePortQuest",    tier = 2, level = 1525, mob = "Pistol Billionaire",    label = "Pistol Billionaire (Lv 1525)" },
    { id = "DragonCrewQuest",    tier = 1, level = 1575, mob = "Dragon Crew Warrior",   label = "Dragon Crew Warrior (Lv 1575)" },
    { id = "VenomCrewQuest",     tier = 4, level = 1700, mob = "Marine Commodore",      label = "Marine Commodore (Lv 1700)" },
    { id = "VenomCrewQuest",     tier = 5, level = 1725, mob = "Marine Rear Admiral",   label = "Marine Rear Admiral (Lv 1725)" },
    { id = "VenomCrewQuest",     tier = 7, level = 1775, mob = "Fishman Raider",        label = "Fishman Raider (Lv 1775)" },
    { id = "VenomCrewQuest",     tier = 8, level = 1800, mob = "Fishman Captain",       label = "Fishman Captain (Lv 1800)" },
    { id = "VenomCrewQuest",     tier = 9, level = 1825, mob = "Forest Pirate",         label = "Forest Pirate (Lv 1825)" },
    { id = "VenomCrewQuest",     tier = 10, level = 1850, mob = "Mythological Pirate",  label = "Mythological Pirate (Lv 1850)" },
    { id = "VenomCrewQuest",     tier = 12, level = 1900, mob = "Jungle Pirate",        label = "Jungle Pirate (Lv 1900)" },
    { id = "VenomCrewQuest",     tier = 13, level = 1925, mob = "Musketeer Pirate",     label = "Musketeer Pirate (Lv 1925)" },
    { id = "HauntedQuest1",      tier = 1, level = 1975, mob = "Reborn Skeleton",       label = "Reborn Skeleton (Lv 1975)" },
    { id = "HauntedQuest1",      tier = 2, level = 2000, mob = "Living Zombie",         label = "Living Zombie (Lv 2000)" },
    { id = "HauntedQuest2",      tier = 2, level = 2050, mob = "Posessed Mummy",        label = "Posessed Mummy (Lv 2050)" },
    { id = "NutsIslandQuest",    tier = 1, level = 2075, mob = "Peanut Scout",          label = "Peanut Scout (Lv 2075)" },
    { id = "NutsIslandQuest",    tier = 2, level = 2100, mob = "Peanut President",      label = "Peanut President (Lv 2100)" },
    { id = "IceCreamIslandQuest",tier = 1, level = 2125, mob = "Ice Cream Chef",        label = "Ice Cream Chef (Lv 2125)" },
    { id = "IceCreamIslandQuest",tier = 2, level = 2150, mob = "Ice Cream Commander",   label = "Ice Cream Commander (Lv 2150)" },
    { id = "CakeQuest2",         tier = 1, level = 2250, mob = "Baking Staff",          label = "Baking Staff (Lv 2250)" },
    { id = "CakeQuest2",         tier = 2, level = 2275, mob = "Head Baker",            label = "Head Baker (Lv 2275)" },
    { id = "ChocQuest1",         tier = 1, level = 2300, mob = "Cocoa Warrior",         label = "Cocoa Warrior (Lv 2300)" },
    { id = "ChocQuest1",         tier = 2, level = 2325, mob = "Chocolate Bar Battler", label = "Chocolate Bar Battler (Lv 2325)" },
    { id = "ChocQuest2",         tier = 1, level = 2350, mob = "Sweet Thief",           label = "Sweet Thief (Lv 2350)" },
    { id = "ChocQuest2",         tier = 2, level = 2375, mob = "Candy Rebel",           label = "Candy Rebel (Lv 2375)" },
    { id = "CandyQuest1",        tier = 1, level = 2400, mob = "Candy Pirate",          label = "Candy Pirate (Lv 2400)" },
    { id = "CandyQuest1",        tier = 2, level = 2425, mob = "Snow Demon",            label = "Snow Demon (Lv 2425)" },
    { id = "TikiQuest1",         tier = 1, level = 2450, mob = "Isle Outlaw",           label = "Isle Outlaw (Lv 2450)" },
    { id = "TikiQuest1",         tier = 2, level = 2475, mob = "Island Boy",            label = "Island Boy (Lv 2475)" },
    { id = "TikiQuest2",         tier = 1, level = 2500, mob = "Sun-kissed Warrior",    label = "Sun-kissed Warrior (Lv 2500)" },
    { id = "TikiQuest2",         tier = 2, level = 2525, mob = "Isle Champion",         label = "Isle Champion (Lv 2525)" },
    { id = "TikiQuest3",         tier = 1, level = 2550, mob = "Serpent Hunter",        label = "Serpent Hunter (Lv 2550)" },
    { id = "TikiQuest3",         tier = 2, level = 2575, mob = "Skull Slayer",          label = "Skull Slayer (Lv 2575)" },
    { id = "SubmergedQuest1",    tier = 1, level = 2600, mob = "Reef Bandit",           label = "Reef Bandit (Lv 2600)" },
    { id = "SubmergedQuest1",    tier = 2, level = 2625, mob = "Coral Pirate",          label = "Coral Pirate (Lv 2625)" },
    { id = "SubmergedQuest2",    tier = 1, level = 2650, mob = "Sea Chanter",           label = "Sea Chanter (Lv 2650)" },
    { id = "SubmergedQuest2",    tier = 2, level = 2675, mob = "Ocean Prophet",         label = "Ocean Prophet (Lv 2675)" },
    { id = "SubmergedQuest3",    tier = 2, level = 2700, mob = "Grand Devotee",         label = "Grand Devotee (Lv 2700)" },
}
M.spawns = {
    ["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
    ["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
    ["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
    ["Brute"] = Vector3.new(-1085.9, 28.1, 4342.7),
    ["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
    ["Desert Officer"] = Vector3.new(1523.8, 15.3, 4095.4),
    ["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
    ["Snowman"] = Vector3.new(1121.5, 98.2, -1669.0),
    ["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Sky Bandit"] = Vector3.new(-4973.7, 280.7, -1119.4),
    ["Dark Master"] = Vector3.new(-5283.2, 505.1, -221.0),
    ["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
    ["Dangerous Prisoner"] = Vector3.new(5058.3, 9.1, 900.9),
    ["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
    ["Gladiator"] = Vector3.new(-1161.9, 11.6, -3097.2),
    ["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
    ["Military Spy"] = Vector3.new(-5952.5, 76.9, 8742.4),
    ["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
    ["Fishman Commando"] = Vector3.new(61808.1, 24.6, 1328.6),
    ["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
    ["Shanda"] = Vector3.new(-6040.2, 5468.0, 1734.2),
    ["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
    ["Royal Soldier"] = Vector3.new(-7138.5, 5541.1, 1050.8),
    ["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
    ["Galley Captain"] = Vector3.new(5409.5, 77.7, 4687.0),
    ["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
    ["Mercenary"] = Vector3.new(-1135.9, 72.9, 1248.3),
    ["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
    ["Factory Staff"] = Vector3.new(386.1, 72.8, 91.8),
    ["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
    ["Marine Captain"] = Vector3.new(-2103.9, 73.0, -3259.3),
    ["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
    ["Vampire"] = Vector3.new(-6132.4, 9.0, -1466.2),
    ["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
    ["Winter Warrior"] = Vector3.new(1226.3, 428.8, -5216.0),
    ["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
    ["Horned Warrior"] = Vector3.new(-6540.0, 29.2, -5718.0),
    ["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
    ["Lava Pirate"] = Vector3.new(-5111.3, 32.2, -5115.9),
    ["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
    ["Ship Engineer"] = Vector3.new(834.8, 43.7, 32720.9),
    ["Ship Steward"] = Vector3.new(801.4, 125.8, 33505.2),
    ["Ship Officer"] = Vector3.new(694.5, 179.9, 33112.6),
    ["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
    ["Snow Lurker"] = Vector3.new(5524.2, 27.6, -6583.8),
    ["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
    ["Water Fighter"] = Vector3.new(-3331.7, 239.1, -10553.4),
    ["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
    ["Pistol Billionaire"] = Vector3.new(-54.8, 83.8, 5947.8),
    ["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
    ["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
    ["Marine Rear Admiral"] = Vector3.new(3920.1, 146.2, -7175.2),
    ["Fishman Raider"] = Vector3.new(-10223.1, 332.6, -8482.5),
    ["Fishman Captain"] = Vector3.new(-10736.7, 331.8, -8807.6),
    ["Forest Pirate"] = Vector3.new(-13105.5, 332.2, -7705.8),
    ["Mythological Pirate"] = Vector3.new(-13221.0, 519.1, -6689.0),
    ["Jungle Pirate"] = Vector3.new(-12321.3, 331.4, -10669.3),
    ["Musketeer Pirate"] = Vector3.new(-13556.1, 391.4, -9735.9),
    ["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
    ["Living Zombie"] = Vector3.new(-10170.9, 141.2, 6159.6),
    ["Posessed Mummy"] = Vector3.new(-9399.6, 12.2, 6118.8),
    ["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
    ["Peanut President"] = Vector3.new(-1993.4, 37.2, -10682.9),
    ["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
    ["Ice Cream Commander"] = Vector3.new(-366.8, 64.7, -11094.4),
    ["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
    ["Head Baker"] = Vector3.new(-2389.2, 51.0, -13018.3),
    ["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
    ["Chocolate Bar Battler"] = Vector3.new(598.8, 25.6, -12395.1),
    ["Sweet Thief"] = Vector3.new(-77.6, 25.6, -12765.6),
    ["Candy Rebel"] = Vector3.new(166.8, 25.6, -13035.3),
    ["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
    ["Snow Demon"] = Vector3.new(-936.2, 14.0, -14552.5),
    ["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
    ["Island Boy"] = Vector3.new(-16736.2, 22.2, -131.7),
    ["Sun-kissed Warrior"] = Vector3.new(-16413.5, 56.7, 1054.4),
    ["Isle Champion"] = Vector3.new(-16735.7, 23.3, 1110.6),
    ["Serpent Hunter"] = Vector3.new(-16536.0, 106.9, 1347.1),
    ["Skull Slayer"] = Vector3.new(-16829.4, 193.2, 1753.4),
    ["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
    ["Coral Pirate"] = Vector3.new(10703.7, -2087.3, 9255.4),
    ["Sea Chanter"] = Vector3.new(10680.1, -2056.7, 9933.9),
    ["Ocean Prophet"] = Vector3.new(11129.8, -2007.8, 10051.5),
    ["Grand Devotee"] = Vector3.new(9559.2, -1994.4, 9798.7),
}
M.kills = {
    Bandit = 5, Monkey = 6, Gorilla = 8, Pirate = 8, Brute = 8,
    ["Desert Bandit"] = 8, ["Desert Officer"] = 6, ["Snow Bandit"] = 7, Snowman = 8,
    ["Chief Petty Officer"] = 8, ["Vice Admiral"] = 1, ["Sky Bandit"] = 7, ["Dark Master"] = 8,
    Prisoner = 8, ["Dangerous Prisoner"] = 8, ["Toga Warrior"] = 7, Gladiator = 8,
    ["Military Soldier"] = 7, ["Military Spy"] = 8, ["Fishman Warrior"] = 8, ["Fishman Commando"] = 7,
    Shanda = 9, ["Royal Squad"] = 8, ["Royal Soldier"] = 8, ["Galley Pirate"] = 8, ["Galley Captain"] = 9,
    Raider = 8, Mercenary = 8, ["Swan Pirate"] = 8, ["Factory Staff"] = 8,
    ["Marine Lieutenant"] = 8, ["Marine Captain"] = 9, Zombie = 8, Vampire = 8,
    ["Snow Trooper"] = 8, ["Winter Warrior"] = 9, ["Lab Subordinate"] = 8, ["Horned Warrior"] = 9,
    ["Magma Ninja"] = 8, ["Lava Pirate"] = 8, ["Ship Deckhand"] = 8, ["Ship Engineer"] = 8,
    ["Ship Steward"] = 8, ["Ship Officer"] = 8, ["Arctic Warrior"] = 8, ["Snow Lurker"] = 8,
    ["Sea Soldier"] = 8, ["Water Fighter"] = 8,
    ["Pirate Millionaire"] = 8, ["Pistol Billionaire"] = 8, ["Dragon Crew Warrior"] = 8,
    ["Marine Commodore"] = 8, ["Marine Rear Admiral"] = 8, ["Fishman Raider"] = 8, ["Fishman Captain"] = 8,
    ["Forest Pirate"] = 8, ["Mythological Pirate"] = 8, ["Jungle Pirate"] = 8, ["Musketeer Pirate"] = 8,
    ["Reborn Skeleton"] = 8, ["Living Zombie"] = 8, ["Posessed Mummy"] = 8, ["Peanut Scout"] = 8,
    ["Peanut President"] = 8, ["Ice Cream Chef"] = 8, ["Ice Cream Commander"] = 8, ["Baking Staff"] = 8,
    ["Head Baker"] = 8, ["Cocoa Warrior"] = 8, ["Chocolate Bar Battler"] = 8, ["Sweet Thief"] = 8,
    ["Candy Rebel"] = 8, ["Candy Pirate"] = 8, ["Snow Demon"] = 8, ["Isle Outlaw"] = 8, ["Island Boy"] = 8,
    ["Sun-kissed Warrior"] = 8, ["Isle Champion"] = 8, ["Serpent Hunter"] = 8, ["Skull Slayer"] = 8,
    ["Reef Bandit"] = 8, ["Coral Pirate"] = 8, ["Sea Chanter"] = 8, ["Ocean Prophet"] = 8, ["Grand Devotee"] = 8,
}

M.bosses = {
    { name = "Chef", level = 55, pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", level = 110, pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", level = 120, pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", level = 200, pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", level = 230, pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", level = 350, pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", level = 425, pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", level = 500, pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", level = 675, pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", level = 700, pos = Vector3.new(1212.4, 20.4, -1429.6) },
}
M.bosses2 = {
    { name = "Diamond", level = 750, pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", level = 850, pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", level = 1150, pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", level = 1400, pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", level = 1500, pos = Vector3.new(-26952.3, 21.5, 329.4) },
}
M.bosses3 = {
    { name = "Kilo Admiral", level = 1750, pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", level = 1875, pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", level = 2000, pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", level = 2175, pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", level = 2200, pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
}
M.sea3materials = {
    { mat = "Fish Tail",       mob = "Fishman Raider" },
    { mat = "Mystic Droplet",  mob = "Ocean Prophet" },
    { mat = "Ectoplasm",       mob = "Reborn Skeleton" },
    { mat = "Dragon Scale",    mob = "Dragon Crew Warrior" },
    { mat = "Gunpowder",       mob = "Pirate Millionaire" },
}
M.sea2materials = {
    { mat = "Scrap Metal",    mob = "Factory Staff" },
    { mat = "Vampire Fang",   mob = "Vampire" },
    { mat = "Magma Ore",      mob = "Magma Ninja" },
    { mat = "Conjured Cocoa", mob = "Ship Deckhand" },
    { mat = "Mystic Droplet", mob = "Water Fighter" },
}
M.selectedBoss = nil
M.selected = nil
M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._warn = false, false, false, false, 0
M._curKey, M._target = nil, nil
M._killCount, M._killReq, M._prevAlive = 0, 8, nil

local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

function M.playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 1
end

function M.currentList()
    local info = M._core and M._core.modules.info
    local sea = info and info.sea
    if sea == "Sea3" then return M.sea3 end
    if sea == "Sea2" then return M.sea2 end
    return M.sea1
end

function M.bestForLevel()
    local list = M.currentList()
    local lv, best = M.playerLevel(), list[1]
    for _, q in ipairs(list) do if q.level <= lv then best = q else break end end
    return best
end

function M.aliveMobs(name)
    local folder, list = workspace:FindFirstChild("Enemies"), {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if e.Name:lower() == name:lower() then
                local hum = e:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then list[#list + 1] = e end
            end
        end
    end
    return list
end

function M.nearestMob(name)
    local h, folder = hrp(), workspace:FindFirstChild("Enemies")
    if not h or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if e.Name:lower() == name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local d = (part.Position - h.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

function M.warnEnemies(want)
    if os.clock() - M._warn < 4 then return end
    M._warn = os.clock()
    local folder, seen, list = workspace:FindFirstChild("Enemies"), {}, {}
    if folder then for _, e in ipairs(folder:GetChildren()) do if not seen[e.Name] then seen[e.Name] = true; list[#list + 1] = e.Name end end end
    if M._core then M._core.warn("no '" .. want .. "' nearby; enemies:", table.concat(list, ", ")) end
end

local function isKind(t, kind)
    if kind == "Fruit" then
        local o = t:GetAttribute("OriginalName")
        return (o and tostring(o):find("-") ~= nil) or t.ToolTip == "Blox Fruit"
    end
    return t.ToolTip == kind
end
function M.equipWeapon(kind)
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (ch and hum) then return end
    local eq = ch:FindFirstChildOfClass("Tool")
    if eq and isKind(eq, kind) then return end
    for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and isKind(t, kind) then hum:EquipTool(t); return end
            end
        end
    end
end

function M.startQuest()
    local c = commF()
    if not c then return end
    local q = M.selected or M.bestForLevel()
    pcall(function() return c:InvokeServer("StartQuest", q.id, q.tier) end)
    if M._core then M._core.info("StartQuest", q.id, q.tier, q.label) end
end

function M.addPoint(stat, amount)
    local c = commF()
    if not c then return end
    stat, amount = stat or M.config.stat, amount or M.config.statAmount
    pcall(function() return c:InvokeServer("AddPoint", stat, amount) end)
    if M._core then M._core.info("AddPoint", stat, amount) end
end

local function loop(flag, fn, interval)
    if not M._core then return end
    M._core.spawn(function() while M[flag] do fn(); task.wait(interval) end end)
end

function M.setStatAuto(on) M._statAuto = on; if on then loop("_statAuto", function() M.addPoint() end, 1) end end

function M._farmStep(combat, teleport)
    local q = M.selected or M.bestForLevel()
    M._mobName = q.mob
    local key = q.id .. "#" .. q.tier

    local fr = M._core.modules.fruits
    local ffruit, fpart = nil, nil
    if fr and fr._collect then ffruit, fpart = fr.nearestGroundFruit(M._fruitSkip) end
    if ffruit and fpart and teleport then
        M._collecting = true
        teleport.go(fpart.Position)
        M._fruitTries[ffruit] = (M._fruitTries[ffruit] or 0) + 1
        if M._fruitTries[ffruit] > 5 then M._fruitSkip[ffruit] = true end
        task.wait(0.5)
        return
    end
    M._collecting = false

    local list = M.aliveMobs(q.mob)
    local curr = {}
    for _, e in ipairs(list) do curr[e] = true end
    if M._prevAlive then
        for e in pairs(M._prevAlive) do if not curr[e] then M._killCount = M._killCount + 1 end end
    end
    M._prevAlive = curr
    if key ~= M._curKey then
        M._curKey, M._target, M._anchor = key, nil, nil
        M._killCount, M._killReq, M._prevAlive = 0, (q.kills or M.kills[q.mob] or 8), nil
        M.startQuest()
    elseif M._killCount >= M._killReq then
        M._killCount = 0
        M.startQuest()
    end

    local target = M.nearestMob(q.mob)
    if target and teleport and combat then
        if target ~= M._target then M._target = target end
        local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
        local h = hrp()
        if M.config.bring then
            if not M._anchor and part and h then
                if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                    teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0))
                else
                    M._anchor = part.Position
                    if teleport then teleport.cancel() end
                end
            end
        elseif part and h and (part.Position - h.Position).Magnitude > M.config.hoverRange then
            teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0))
        end
        if M.config.equip then M.equipWeapon(M.config.equipType) end
        if M.config.bring then
            for _, e in ipairs(list) do combat.attackOnce(e) end
        else
            combat.attackOnce(target)
        end
        if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
        task.wait(M.config.attackInterval)
    elseif M.config.bring and M._anchor then
        task.wait(1)
    else
        local sp, h = M.spawns[q.mob], hrp()
        if sp and teleport and h then
            local dist = (h.Position - sp).Magnitude
            if dist > 150 then
                teleport.go(sp + Vector3.new(0, M.config.heightOffset, 0))
                -- wait the actual fly time (distance / speed) + buffer, so we attack only once arrived
                task.wait(math.clamp(dist / ((teleport.config and teleport.config.speed) or 100), 0.3, 90) + 0.4)
            else
                task.wait(1.2)
            end
        else
            M.warnEnemies(q.mob)
            task.wait(M.config.attackInterval)
        end
    end
end

-- _farmGen versions the loop: a restart bumps the gen so any stale loop exits on its next check.
function M._runFarmLoop()
    local gen = M._farmGen
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then combat.setupHitId() end   -- re-equip weapon -> register a valid hitId
        while M._farmOn and M._farmGen == gen do
            M._lastTick = os.clock()
            local ok, err = pcall(M._farmStep, combat, teleport)
            if not ok and M._core then M._core.warn("farm step:", tostring(err)); task.wait(0.3) end
        end
    end)
end

function M.startWatchdog()
    if M._watchdogOn then return end
    M._watchdogOn = true
    M._core.spawn(function()
        while M._farmOn do
            if M._lastTick and (os.clock() - M._lastTick) > 4 then
                if M._core then M._core.warn("farm watchdog: restarting loop") end
                M._farmGen = (M._farmGen or 0) + 1
                M._lastTick = os.clock()
                M._runFarmLoop()
            end
            task.wait(2)
        end
        M._watchdogOn = false
    end)
end

function M.setFarm(on)
    M._farmOn = on
    if on then M._bossOn, M._nearestOn = false, false end
    if not M._core then return end
    M._curKey, M._target, M._collecting, M._anchor = nil, nil, false, nil
    M._killCount, M._killReq, M._prevAlive = 0, 8, nil
    M._fruitSkip = setmetatable({}, { __mode = "k" })
    M._fruitTries = setmetatable({}, { __mode = "k" })
    M._decollided = setmetatable({}, { __mode = "k" })
    if on and not M.selected and M._ui then M._ui.notify("Auto quest: " .. M.bestForLevel().label) end
    if on then
        M._farmGen = (M._farmGen or 0) + 1
        M._lastTick = os.clock()
        M._runFarmLoop()
        M.startWatchdog()
    end
    M._core.info("level farm", on and "ON" or "OFF")
end

function M.setNearestFarm(on)
    M._nearestOn = on
    if on then M._farmOn, M._bossOn = false, false end
    if not (on and M._core) then return end
    M._mobName, M._anchor, M._target = nil, nil, nil
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then combat.setupHitId() end
        while M._nearestOn do
            local target = combat and combat.nearest(1e9)
            if target and teleport and combat then
                M._target = target
                local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                local h = hrp()
                if part and h and (part.Position - h.Position).Magnitude > M.config.hoverRange then
                    teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0))
                end
                if M.config.equip then M.equipWeapon(M.config.equipType) end
                combat.attackOnce(target)
                if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
            else
                M._target = nil
            end
            task.wait(M.config.attackInterval)
        end
    end)
    M._core.info("nearest farm", on and "ON" or "OFF")
end

function M.setBossFarm(on)
    M._bossOn = on
    if on then M._farmOn, M._nearestOn = false, false end
    if not (on and M._core) then return end
    M._target = nil
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then combat.setupHitId() end
        while M._bossOn do
            local b = M.selectedBoss
            if not b then task.wait(1) else
                local target = M.nearestMob(b.name)
                if target then
                    M._target = target
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and teleport and (part.Position - h.Position).Magnitude > M.config.hoverRange then
                        teleport.go(part.Position + Vector3.new(0, M.config.heightOffset, 0))
                    end
                    if M.config.equip then M.equipWeapon(M.config.equipType) end
                    if combat then
                        combat.attackOnce(target)
                        if combat.config.targetPlayers then combat.attackPlayersInRange(combat.config.playerRange) end
                    end
                    task.wait(M.config.attackInterval)
                else
                    M._target = nil
                    if teleport and b.pos then teleport.go(b.pos + Vector3.new(0, M.config.heightOffset, 0)) end
                    task.wait(2)
                end
            end
        end
    end)
    M._core.info("boss farm", on and ("ON " .. (M.selectedBoss and M.selectedBoss.name or "")) or "OFF")
end

local function entryByMob(list, mob)
    for _, q in ipairs(list) do if q.mob == mob then return q end end
end

function M.setMaterialFarm(on)
    if on then
        local list = M.currentList()
        local src = M._matMob or (list[1] and list[1].mob)
        local q = src and entryByMob(list, src)
        if not q then if M._ui then M._ui.notify("Pick a material first") end return end
        M.selected, M._curKey = q, nil
        if M._ui then M._ui.notify("Material farm: " .. src) end
    end
    M.setFarm(on)
end

function M.setAutoNextIsland(on)
    if on then M.selected, M._curKey = nil, nil end
    M.setFarm(on)
end

function M.stop()
    M._statAuto, M._farmOn, M._bossOn, M._nearestOn = false, false, false, false
    local h = hrp()
    if h and h.Anchored then h.Anchored = false end
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    Core.track(RunService.RenderStepped:Connect(function()
        if not (M._farmOn or M._bossOn or M._nearestOn) then return end
        local h = hrp()
        if not h then return end
        if h.Anchored then h.Anchored = false end
        h.AssemblyLinearVelocity = Vector3.zero
        if M._collecting then return end

        if M.config.bring and M._anchor then
            h.CFrame = CFrame.new(M._anchor + Vector3.new(0, M.config.heightOffset, 0))
            h.AssemblyLinearVelocity = Vector3.zero
            if M._mobName then
                local folder = workspace:FindFirstChild("Enemies")
                if folder then
                    for _, e in ipairs(folder:GetChildren()) do
                        if e.Name:lower() == M._mobName:lower() then
                            local hum = e:FindFirstChildOfClass("Humanoid")
                            local ep = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                            if hum and hum.Health > 0 and ep then
                                if not M._decollided[e] then
                                    for _, bp in ipairs(e:GetDescendants()) do
                                        if bp:IsA("BasePart") then bp.CanCollide = false end
                                    end
                                    M._decollided[e] = true
                                end
                                ep.CFrame = CFrame.new(M._anchor)
                                ep.AssemblyLinearVelocity = Vector3.zero
                            end
                        end
                    end
                end
            end
        else
            local t = M._target
            local part = t and (t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart)
            if part and (part.Position - h.Position).Magnitude < M.config.hoverRange then
                h.CFrame = CFrame.new(part.Position + Vector3.new(0, M.config.heightOffset, 0))
                h.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end))

    local combat = Core.modules.combat

    local function buildFarm(page, mobs, bosses, saber, materials)
        UI.toggle(page, "Auto level farm", "Quest + move to quest mob + attack", false, function(s) M.setFarm(s) end)
        UI.toggle(page, "Farm Nearest", "Farm the nearest mob (any type, no quest)", false, function(s) M.setNearestFarm(s) end)
        if materials then
            UI.toggle(page, "Auto Next Island", "Auto-progress: farm the mob matching your level", false, function(s) M.setAutoNextIsland(s) end)
        end
        local labels = { "Auto (by level)" }
        for _, q in ipairs(mobs) do labels[#labels + 1] = q.label end
        UI.dropdown(page, "Quest", "Target mob (Auto = by your level)", labels, function(sel)
            if sel == "Auto (by level)" then M.selected = nil
            else for _, q in ipairs(mobs) do if q.label == sel then M.selected = q; break end end end
            M._curKey = nil
        end)
        UI.slider(page, "Height offset", "Studs above the mob", 0, 40, M.config.heightOffset, function(v) M.config.heightOffset = v end)
        UI.toggle(page, "Bring mob", "Stack mobs on one spot under you", false, function(s) M.config.bring = s end)

        UI.toggle(page, "Auto attack (mobs)", "Attack the nearest mob (standalone)", false, function(s)
            if combat then combat.setMobAuto(s) end
        end)
        UI.slider(page, "Attack range", "Mob detection radius", 1, 300, combat and combat.config.range or 120, function(v)
            if combat then combat.config.range = v end
        end)

        UI.dropdown(page, "Auto equip", "Weapon to equip while farming", { "Melee", "Sword", "Gun", "Fruit" }, function(s) M.config.equipType = s end)
        UI.toggle(page, "Auto equip on", "Equip the chosen weapon to farm with", false, function(s) M.config.equip = s end)

        UI.section(page, "BOSS")
        local bl = {}
        for _, b in ipairs(bosses) do bl[#bl + 1] = ("%s (Lv %d)"):format(b.name, b.level) end
        UI.dropdown(page, "Boss", "Boss to farm (long respawn)", bl, function(sel)
            for _, b in ipairs(bosses) do if ("%s (Lv %d)"):format(b.name, b.level) == sel then M.selectedBoss = b; break end end
        end)
        UI.toggle(page, "Farm Boss", "Go to the boss and kill it on respawn", false, function(s) M.setBossFarm(s) end)
        if saber then
            UI.toggle(page, "Auto Saber", "Farm the Saber Expert to unlock the Saber", false, function(s)
                if s then for _, b in ipairs(bosses) do if b.name == "Saber Expert" then M.selectedBoss = b; break end end end
                M.setBossFarm(s)
            end)
        end

        if materials then
            UI.section(page, "MATERIALS")
            local mlabels = {}
            for _, m in ipairs(materials) do mlabels[#mlabels + 1] = m.mat .. "  (" .. m.mob .. ")" end
            UI.dropdown(page, "Material", "Material to farm (its source mob)", mlabels, function(sel)
                for _, m in ipairs(materials) do if (m.mat .. "  (" .. m.mob .. ")") == sel then M._matMob = m.mob; break end end
            end)
            UI.toggle(page, "Material Farm", "Farm the source mob of the selected material", false, function(s) M.setMaterialFarm(s) end)
        end

        UI.section(page, "STATS")
        UI.dropdown(page, "Stat", "Stat to level up", M.stats, function(s) M.config.stat = s end)
        UI.slider(page, "Amount", "Points per add", 1, 100, M.config.statAmount, function(v) M.config.statAmount = v end)
        UI.toggle(page, "Auto add points", "Spend points continuously", false, function(s) M.setStatAuto(s) end)
    end

    buildFarm(UI.page("Farm"), M.sea1, M.bosses, true, nil)
    buildFarm(UI.page("Farm 2"), M.sea2, M.bosses2, false, M.sea2materials)
    buildFarm(UI.page("Farm 3"), M.sea3, M.bosses3, false, M.sea3materials)

    Core.register("farm", M)
    return M
end

return M
]====],["player"]=[====[-- Player: ESP, mobility (NoClip / Walk on Water / Speed / Jump), Haki keep-on, Anti-AFK.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M._esp = {}
M._espOn = false
M.config = {
    noclip = false, walkWater = false, speedOn = false, walkSpeed = 50, jumpOn = false, jumpPower = 120,
    ken = false, buso = false,
    antiAfk = false,
}
M._platform, M._hakiRunning = nil, false

local function hrp(ch) return ch and ch:FindFirstChild("HumanoidRootPart") end
local function myHrp() return LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") end
local function myHum() return LP.Character and LP.Character:FindFirstChildOfClass("Humanoid") end

local function makeEsp(ch)
    local hl = Instance.new("Highlight")
    hl.FillColor = Color3.fromRGB(255, 80, 80)
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = 0.6
    hl.Adornee = ch; hl.Parent = ch
    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.fromOffset(120, 28); bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = ch:FindFirstChild("HumanoidRootPart") or ch; bb.Parent = ch
    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1; lbl.Size = UDim2.fromScale(1, 1)
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 11; lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.TextStrokeTransparency = 0.5; lbl.Parent = bb
    return { hl = hl, bb = bb, lbl = lbl, char = ch }
end

function M.others()
    local t = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then t[#t + 1] = p end
    end
    return t
end

function M.setESP(on)
    M._espOn = on
    if not on then
        for _, e in pairs(M._esp) do pcall(function() e.hl:Destroy(); e.bb:Destroy() end) end
        M._esp = {}
    end
end

local function remotes() return RS:FindFirstChild("Remotes") end
function M.hakiLoop()
    if M._hakiRunning or not M._core then return end
    M._hakiRunning = true
    M._core.spawn(function()
        while M.config.ken or M.config.buso do
            local ch = LP.Character
            local r = remotes()
            if ch and r then
                local kenOn = LP:GetAttribute("KenActive") or ch:GetAttribute("KenActive")
                local busoOn = ch:GetAttribute("BusoEnabled") or LP:GetAttribute("BusoEnabled")
                if M.config.ken and not kenOn then
                    local ce = r:FindFirstChild("CommE")
                    if ce then pcall(function() ce:FireServer("Ken", true) end) end
                end
                if M.config.buso and not busoOn then
                    local cf = r:FindFirstChild("CommF_")
                    if cf then pcall(function() cf:InvokeServer("Buso") end) end
                end
            end
            task.wait(0.5)
        end
        M._hakiRunning = false
    end)
end
function M.setKen(on)
    M.config.ken = on
    if on then M.hakiLoop()
    else
        local r = remotes(); local ce = r and r:FindFirstChild("CommE")
        if ce and LP:GetAttribute("KenActive") then pcall(function() ce:FireServer("Ken", false) end) end
    end
end
function M.setBuso(on)
    M.config.buso = on
    if on then M.hakiLoop()
    else
        local ch = LP.Character; local r = remotes(); local cf = r and r:FindFirstChild("CommF_")
        if ch and cf and ch:GetAttribute("BusoEnabled") then pcall(function() cf:InvokeServer("Buso") end) end
    end
end

function M.setAntiAfk(on) M.config.antiAfk = on and true or false end

function M.stop()
    M.setESP(false)
    M.config.ken, M.config.buso = false, false
    if M._platform then M._platform:Destroy(); M._platform = nil end
    local h = myHum()
    if h then h.WalkSpeed = 16 end
end

function M.init(Core, UI)
    M._core = Core

    local VirtualUser = game:GetService("VirtualUser")
    Core.track(LP.Idled:Connect(function()
        if not M.config.antiAfk then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))

    local page = UI.page("Player")


    UI.section(page, "ความเร็ว กระโดด ทะลุกำแพง และ ESP: ใช้แท็บฐานกลาง")

    UI.toggle(page, "Walk on Water", "Invisible platform over water", false, function(s) M.config.walkWater = s end)


    UI.section(page, "HAKI")
    UI.toggle(page, "Auto Ken", "Keep Observation Haki on (must be unlocked)", false, function(s) M.setKen(s) end)
    UI.toggle(page, "Auto Buso", "Keep Armament Haki on (must be unlocked)", false, function(s) M.setBuso(s) end)

    UI.section(page, "UTILITY")
    UI.toggle(page, "Anti-AFK", "Prevent the 20-min idle kick (on by default)", false, function(s) M.setAntiAfk(s) end)

    Core.track(RunService.Heartbeat:Connect(function()
        if not M._espOn then return end
        local mh = myHrp()
        for _, p in ipairs(M.others()) do
            local ch = p.Character
            if ch then
                local e = M._esp[p]
                if e and e.char ~= ch then pcall(function() e.hl:Destroy(); e.bb:Destroy() end); e, M._esp[p] = nil, nil end
                if not e then e = makeEsp(ch); M._esp[p] = e end
                local h = hrp(ch)
                local d = (h and mh) and math.floor((h.Position - mh.Position).Magnitude) or 0
                e.lbl.Text = p.Name .. "\n" .. d .. "m"
            end
        end
    end))

    Core.track(RunService.Stepped:Connect(function()
        if not M.config.noclip then return end
        local ch = LP.Character
        if ch then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
        end
    end))

    -- RenderStepped runs after the game's own controller, so our values win the frame.
    Core.track(RunService.RenderStepped:Connect(function()
        local h = myHum()
        if h then
            if M.config.speedOn then h.WalkSpeed = M.config.walkSpeed end
            if M.config.jumpOn then h.UseJumpPower = true; h.JumpPower = M.config.jumpPower end
        end
    end))

    Core.track(RunService.Heartbeat:Connect(function()
        local hp = myHrp()
        local h = myHum()
        -- Pause the platform while farming: Sea 3 submerged islands are underwater, and the
        -- platform would shove the character back up to the surface, away from the mobs.
        local farm = M._core and M._core.modules.farm
        local farming = farm and (farm._farmOn or farm._bossOn or farm._nearestOn)
        if M.config.walkWater and not farming and hp and h then
            local swimming = (h:GetState() == Enum.HumanoidStateType.Swimming)
            if swimming and not M._platform then
                M._platform = Instance.new("Part")
                M._platform.Size = Vector3.new(30, 1, 30); M._platform.Anchored = true
                M._platform.CanCollide = true; M._platform.Transparency = 1; M._platform.Parent = workspace
                M._waterY = hp.Position.Y - 1
            end
            if M._platform then
                M._platform.Position = Vector3.new(hp.Position.X, M._waterY, hp.Position.Z)
                if hp.Position.Y < M._waterY + 1 then
                    hp.CFrame = CFrame.new(hp.Position.X, M._waterY + 3, hp.Position.Z)
                end
            end
        elseif M._platform then
            M._platform:Destroy(); M._platform = nil
        end
    end))

    Core.register("player", M)
    return M
end

return M
]====],["fruits"]=[====[-- Fruits: devil-fruit finder/teleport + gacha rolls.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M.config = { chestCooldown = 3.5, randomCooldown = 90, storePoll = 3, storeHandPoll = 2 }
function M._setStatus(_) end
M.FRUITS = {
    "Barrier", "Blade", "Blizzard", "Bomb", "Buddha", "Chop", "Control", "Creation", "Dark",
    "Diamond", "Door", "Dough", "Dragon", "Eagle", "Falcon", "Flame", "Gas", "Ghost", "Gravity",
    "Ice", "Kilo", "Kitsune", "Leopard", "Light", "Lightning", "Love", "Magma", "Mammoth",
    "Mochi", "Pain", "Paw", "Phoenix", "Portal", "Quake", "Revive", "Rocket", "Rubber", "Rumble",
    "Sand", "Shadow", "Smoke", "Sound", "Spider", "Spike", "Spin", "Spirit", "Spring", "String",
    "T-Rex", "Venom", "Yeti",
}
M.selectedFruit = nil
M._fruitEsp, M._collect, M._snipe, M._store, M._random = false, false, false, false, false
M._chestOn, M._chestEspOn, M._chestEsp, M._collected, M._fruitEspMap = false, false, {}, {}, {}

local fireprompt = fireproximityprompt or function() end

local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end
local function teleport() return M._core and M._core.modules.teleport end
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end

function M.getStock()
    local c = commF()
    if not c then return {} end
    local ok, map = pcall(function() return c:InvokeServer("GetFruits", false) end)
    return (ok and type(map) == "table") and map or {}
end

function M.fruitNames()
    local names = table.clone(M.FRUITS)
    table.sort(names)
    return names
end

function M.buy(name)
    local c = commF()
    if not (c and name) then return end
    local ok, res = pcall(function() return c:InvokeServer("PurchaseRawFruit", name, false) end)
    if M._core then M._core.info("PurchaseRawFruit", name, "ok=" .. tostring(ok), "res=" .. tostring(res)) end
    return res
end

function M.setSnipe(on)
    M._snipe = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._snipe do
            if M.selectedFruit then
                for _, v in pairs(M.getStock()) do
                    if type(v) == "table" and v.OnSale and v.ColorName == M.selectedFruit then
                        M.buy(v.ColorName)
                        if M._ui then M._ui.notify("Sniped: " .. v.ColorName) end
                    end
                end
            end
            task.wait(M.config.storePoll)
        end
    end)
end

function M.storeHeld()
    local c = commF()
    if not c then return end
    local pools = {}
    if LP.Character then pools[#pools + 1] = LP.Character end
    local bp = LP:FindFirstChild("Backpack")
    if bp then pools[#pools + 1] = bp end
    for _, pool in ipairs(pools) do
        for _, t in ipairs(pool:GetChildren()) do
            if t:IsA("Tool") then
                local orig = t:GetAttribute("OriginalName")
                if orig and tostring(orig):find("-") then
                    pcall(function() c:InvokeServer("StoreFruit", orig, t) end)
                    if M._core then M._core.info("StoreFruit", orig) end
                end
            end
        end
    end
end

function M.setStore(on)
    M._store = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._store do M.storeHeld(); task.wait(M.config.storeHandPoll) end
    end)
end

local function dealerName()
    local info = M._core and M._core.modules.info
    return (info and info.sea == "Sea2") and "AdvancedFruitDealer" or "FruitDealer"
end

function M.openDealer()
    local ok, err = pcall(function()
        require(RS.Controllers.UI.FruitShop):Open(dealerName())
    end)
    if not ok and M._core then M._core.warn("openDealer failed:", tostring(err)) end
    if not ok and M._ui then M._ui.notify("Dealer menu unavailable") end
end

function M.awakenAll()
    local c = commF()
    if not c then return end
    local bought = 0
    for _ = 1, 30 do
        local ok, v = pcall(function() return c:InvokeServer("Awakener", "Awaken") end)
        if ok and v == 1 then bought = bought + 1 else break end
        task.wait(0.25)
    end
    if M._ui then M._ui.notify(bought > 0 and ("Awakened " .. bought .. " ability(ies)") or "Nothing to awaken (need fragments / equipped fruit)") end
    if M._core then M._core.info("Awaken all", "count=" .. bought) end
end

function M.openAwakening()
    local c = commF()
    if c then pcall(function() c:InvokeServer("AwakeningChanger", "Check") end) end
    local ok = pcall(function() require(RS.Controllers.UI.Awakening):Open() end)
    if M._ui then M._ui.notify(ok and "Awakening menu opened" or "Awaken needs a raid (see logs)") end
    if M._core then M._core.info("Awakening", "open ok=" .. tostring(ok)) end
end

local function gachaRF()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/GachaNetworkRF")
end

function M.rollGacha()
    local rf = gachaRF()
    if not rf then if M._core then M._core.warn("GachaNetworkRF not found") end return end
    local p = table.pack(pcall(function() return rf:InvokeServer({ Context = "Purchase", BoxName = "ZiolesGacha" }) end))
    if M._core then
        local parts = {}
        for i = 2, p.n do parts[#parts + 1] = tostring(p[i]) end
        M._core.info("Gacha result:", table.concat(parts, " | "))
    end
    return p
end

function M.setRandom(on)
    M._random = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._random do
            local ok, p = pcall(M.rollGacha)
            if M._ui then M._ui.notify("Fruit gacha roll") end
            local cd = M.config.randomCooldown
            if ok and p then
                for i = 2, p.n do
                    if type(p[i]) == "number" and p[i] > 3 then cd = math.clamp(math.floor(p[i]), 30, 300); break end
                end
            end
            while M._random and cd > 0 do
                M._setStatus(("Gacha: next roll in %ds"):format(cd))
                task.wait(1); cd = cd - 1
            end
        end
        M._setStatus("Gacha: off")
    end)
end

local function fruitPart(f)
    return f:FindFirstChild("Handle") or f:FindFirstChildWhichIsA("BasePart")
end
function M.groundFruits()
    local t = {}
    for _, c in ipairs(workspace:GetChildren()) do
        if c:IsA("Tool") and (c:GetAttribute("OriginalName") or c.Name:find("-")) and fruitPart(c) then
            t[#t + 1] = c
        end
    end
    return t
end

function M.setFruitESP(on)
    M._fruitEsp = on
    if not on then
        for _, e in pairs(M._fruitEspMap) do pcall(function() e.hl:Destroy(); e.bb:Destroy() end) end
        M._fruitEspMap = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        while M._fruitEsp do
            local live, h = {}, hrp()
            for _, f in ipairs(M.groundFruits()) do
                local part = fruitPart(f)
                if part then
                    live[f] = true
                    local e = M._fruitEspMap[f]
                    if not e then
                        local hl = Instance.new("Highlight")
                        hl.FillColor = Color3.fromRGB(120, 220, 255)
                        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                        hl.Adornee = part; hl.Parent = part
                        local bb = Instance.new("BillboardGui")
                        bb.Size = UDim2.fromOffset(150, 20); bb.StudsOffset = Vector3.new(0, 2.5, 0)
                        bb.AlwaysOnTop = true; bb.Adornee = part; bb.Parent = part
                        local lbl = Instance.new("TextLabel")
                        lbl.BackgroundTransparency = 1; lbl.Size = UDim2.fromScale(1, 1)
                        lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 13
                        lbl.TextColor3 = Color3.fromRGB(120, 220, 255); lbl.TextStrokeTransparency = 0.4
                        lbl.Parent = bb
                        e = { hl = hl, bb = bb, lbl = lbl, part = part }
                        M._fruitEspMap[f] = e
                    end
                    local d = h and math.floor((part.Position - h.Position).Magnitude) or 0
                    e.lbl.Text = ("%s  %dm"):format(f.Name, d)
                end
            end
            for f, e in pairs(M._fruitEspMap) do
                if not live[f] then pcall(function() e.hl:Destroy(); e.bb:Destroy() end); M._fruitEspMap[f] = nil end
            end
            task.wait(0.5)
        end
    end)
end

function M.nearestGroundFruit(skip)
    local h = hrp()
    local best, bestPart, bestD
    for _, f in ipairs(M.groundFruits()) do
        local p = fruitPart(f)
        if p and not (skip and skip[f]) then
            local d = h and (p.Position - h.Position).Magnitude or 0
            if not bestD or d < bestD then best, bestPart, bestD = f, p, d end
        end
    end
    return best, bestPart
end

function M.collectNearestOnce()
    local tp = teleport()
    local f, part = M.nearestGroundFruit()
    if tp and part then
        tp.go(part.Position)
        if M._core then M._core.info("fruit collect", f.Name) end
        return true
    end
    return false
end

function M.setCollect(on)
    M._collect = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._collect do
            local farm = M._core.modules.farm
            if farm and farm._farmOn then
                task.wait(0.5)
            elseif M.collectNearestOnce() then
                task.wait(0.5)
            else
                task.wait(0.8)
            end
        end
    end)
end

function M.chests()
    local t = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and (d.Name:match("^Chest%d*$") or d.Name == "SilverChest") then
            local ok, piv = pcall(function() return d:GetPivot().Position end)
            if ok then t[#t + 1] = { model = d, pos = piv } end
        end
    end
    return t
end

function M.setChestFarm(on)
    M._chestOn, M._collected = on, {}
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._chestOn do
            local tp, h = teleport(), hrp()
            if not (tp and h) then task.wait(1) else
                local pending = {}
                for _, ch in ipairs(M.chests()) do if not M._collected[ch.model] then pending[#pending + 1] = ch end end
                if #pending == 0 then
                    if M._ui then M._ui.notify("No chest to collect") end
                    M._collected = {}; task.wait(3)
                else
                    table.sort(pending, function(a, b) return (a.pos - h.Position).Magnitude < (b.pos - h.Position).Magnitude end)
                    local ch = pending[1]
                    local dist = (ch.pos - h.Position).Magnitude
                    tp.go(ch.pos + Vector3.new(0, 3, 0))
                    task.wait(math.clamp(dist / 100, 0.2, 8) + 0.3)
                    M._collected[ch.model] = true
                    if M._core then M._core.info("chest ->", ch.model.Name) end
                    task.wait(M.config.chestCooldown)
                end
            end
        end
    end)
end

function M.setChestESP(on)
    M._chestEspOn = on
    if not on then
        for _, hl in pairs(M._chestEsp) do pcall(function() hl:Destroy() end) end
        M._chestEsp = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        local first = true
        while M._chestEspOn do
            local list = M.chests()
            if first and M._ui then M._ui.notify(#list .. " chest(s) found"); first = false end
            for _, ch in ipairs(list) do
                if not M._chestEsp[ch.model] then
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(255, 210, 60)
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.Adornee = ch.model; hl.Parent = ch.model
                    M._chestEsp[ch.model] = hl
                end
            end
            task.wait(2)
        end
    end)
end

function M.stop()
    M._fruitEsp, M._collect, M._snipe, M._store, M._random, M._chestOn = false, false, false, false, false, false
    M.setFruitESP(false); M.setChestESP(false)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local fp = UI.page("Fruit")
    UI.toggle(fp, "Fruit ESP", "Highlight fruits on the ground", false, function(s) M.setFruitESP(s) end)
    UI.toggle(fp, "Grab Fruit", "Pick up the nearest ground fruit", false, function(s) M.setCollect(s) end)
    UI.toggle(fp, "Fruit Store", "Auto-store fruits in your bar", false, function(s) M.setStore(s) end)

    UI.section(fp, "DEALER")
    local names = M.fruitNames()
    if #names == 0 then names = { "(open dealer / retry)" } end
    UI.dropdown(fp, "Fruit", "Fruit to snipe in the store", names, function(sel) M.selectedFruit = sel end)
    UI.toggle(fp, "Fruit snipe", "Buy the selected fruit when on sale", false, function(s) M.setSnipe(s) end)
    UI.toggle(fp, "Auto Random Fruit", "Roll the fruit gacha (Zioles) on cooldown", false, function(s) M.setRandom(s) end)
    UI.button(fp, "Fruit stock", "Open the in-game dealer menu (sea-aware)", function() M.openDealer() end)
    UI.button(fp, "Awaken all abilities", "Buy every awakening for your held fruit (uses fragments)", function() M.awakenAll() end)
    UI.button(fp, "Awaken menu", "Open the awakening menu (full awaken needs a raid)", function() M.openAwakening() end)
    local gStat = UI.section(fp, "Gacha: off")
    local gLbl = gStat and gStat:FindFirstChildWhichIsA("TextLabel")
    function M._setStatus(t) if gLbl then gLbl.Text = t end end

    local mp = UI.page("Farm")
    UI.section(mp, "CHESTS")
    UI.toggle(mp, "Chest ESP", "Highlight chests on the map", false, function(s) M.setChestESP(s) end)
    UI.toggle(mp, "Auto collect chests", "Teleport chest to chest (nearest first)", false, function(s) M.setChestFarm(s) end)

    Core.register("fruits", M)
    return M
end

return M
]====],["shop"]=[====[-- Shop: per-sea dealers, auto-buy legendary swords (Rengoku/Oroshi/Shizu).
local RS = game:GetService("ReplicatedStorage")

local M = {}
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end

function M.buy(action, arg)
    local c = commF()
    if not c then return end
    local ok, res = pcall(function()
        if arg ~= nil then return c:InvokeServer(action, arg) else return c:InvokeServer(action) end
    end)
    if M._core then M._core.info("Shop", action, tostring(arg), "ok=" .. tostring(ok), "res=" .. tostring(res)) end
    if M._ui then
        M._ui.notify(ok and ("Buy " .. tostring(arg or action) .. " (res " .. tostring(res) .. ")") or "Shop error")
    end
end

M.swords = {
    "Katana", "Cutlass", "Iron Mace", "Dual Katana", "Bisento", "Pipe",
    "Dual-Headed Blade", "Soul Cane", "Dark Dagger", "Twin Hooks", "Longsword",
}
M.guns = { "Slingshot", "Refined Slingshot", "Flintlock", "Musket", "Cannon" }
M.styles = {
    { "Black Leg", "BuyBlackLeg" }, { "Electro", "BuyElectro" },
    { "Fishman Karate", "BuyFishmanKarate" }, { "Superhuman", "BuySuperhuman" },
}
M.haki = { "Buso", "Ken", "Geppo", "Soru" }
M.items = { "Black Cape", "Swordsman Hat", "Tomoe Ring" }

M.sea2 = {
    swords = { "Triple Katana" },
    guns = { "Dual Flintlock", "Refined Slingshot" },
    styles = {
        { "Death Step", "BuyDeathStep" }, { "Sharkman Karate", "BuySharkmanKarate" },
        { "Electric Claw", "BuyElectricClaw" }, { "Superhuman", "BuySuperhuman" },
    },
    haki = {},
    items = { "Swan Glasses", "Ghoul Mask", "Musketeer Hat", "Zebra Cap", "Warrior Helmet", "Marine Cap", "Black Spikey Coat" },
}

M.legendary = { "Shark Saw", "Saddi", "Pole (1st Form)" }
M._legendaryWant = "Any"

M.sea3 = {
    swords = {},
    guns = {},
    styles = {
        { "Dragon Talon", "BuyDragonTalon" }, { "Godhuman", "BuyGodhuman" }, { "Sanguine Art", "BuySanguineArt" },
    },
    haki = {},
    items = { "Ghoul Mask", "Pale Scarf", "Dark Coat", "Holy Crown", "Warrior Helmet" },
}

function M.legendaryOnSale()
    local c = commF()
    if not c then return nil end
    local ok, name = pcall(function() return c:InvokeServer("LegendarySwordDealer", "1") end)
    return ok and name or nil
end
function M.buyLegendary()
    local c = commF()
    if not c then return end
    return select(2, pcall(function() return c:InvokeServer("LegendarySwordDealer", "2") end))
end

function M.setAutoLegendary(on)
    M._legendaryOn = on
    if not (on and M._core) then return end
    M._core.spawn(function()
        while M._legendaryOn do
            local name = M.legendaryOnSale()
            if name and (M._legendaryWant == "Any" or name == M._legendaryWant) then
                local res = M.buyLegendary()
                if M._core then M._core.info("LegendarySword", name, "res=" .. tostring(res)) end
                if res == 1 then
                    if M._ui then M._ui.notify("Bought legendary: " .. name) end
                elseif res == 2 then
                    if M._ui then M._ui.notify("Already own: " .. name) end
                    M._legendaryOn = false
                    if M._legendaryToggle then M._legendaryToggle.Set(false) end
                end
            end
            task.wait(4)
        end
    end)
end

M.iceCastle = Vector3.new(6062.3, 155.3, -6880.9)
M._rengokuOn = false

local function rengokuDetection()
    local chest = workspace:FindFirstChild("RengokuChest", true)
    if not chest then
        local ice = workspace:FindFirstChild("IceCastle", true) or workspace:FindFirstChild("Ice Castle", true)
        chest = ice and ice:FindFirstChild("RengokuChest", true)
    end
    if not chest then return nil end
    local det = chest:FindFirstChild("Detection", true)
    local part = det or (chest:IsA("BasePart") and chest) or chest:FindFirstChildWhichIsA("BasePart")
    return part
end

function M.setRengoku(on)
    M._rengokuOn = on and true or false
    if not (M._rengokuOn and M._core) then return end
    local c = commF()
    if not c then if M._ui then M._ui.notify("Remote missing") end return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._rengokuOn do
            local part = rengokuDetection()
            if part then
                if tp then tp.go(part.Position + Vector3.new(0, 2, 0)) end
                task.wait(0.8)
                local ok, res = pcall(function() return c:InvokeServer("OpenRengoku") end)
                if M._core then M._core.info("OpenRengoku", "ok=" .. tostring(ok), tostring(res)) end
                if ok and res then
                    if M._ui then M._ui.notify("Rengoku chest opened") end
                    M._rengokuOn = false
                    if M._rengokuToggle then M._rengokuToggle.Set(false) end
                    return
                end
            else
                if tp then tp.go(M.iceCastle + Vector3.new(0, 40, 0)) end
                if M._ui then M._ui.notify("Locating Rengoku chest...") end
            end
            task.wait(1.5)
        end
    end)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local function buildShop(page, d)
        if #d.swords > 0 then
            UI.section(page, "SWORDS")
            for _, s in ipairs(d.swords) do UI.button(page, s, "Buy this sword", function() M.buy("BuyItem", s) end) end
        end
        if #d.guns > 0 then
            UI.section(page, "GUNS")
            for _, g in ipairs(d.guns) do UI.button(page, g, "Buy this gun", function() M.buy("BuyItem", g) end) end
        end
        if #d.styles > 0 then
            UI.section(page, "FIGHTING STYLES")
            for _, st in ipairs(d.styles) do UI.button(page, st[1], "Buy this style", function() M.buy(st[2], true) end) end
        end
        if #d.haki > 0 then
            UI.section(page, "HAKI & MOVEMENT")
            for _, h in ipairs(d.haki) do UI.button(page, h, "Buy " .. h, function() M.buy("BuyHaki", h) end) end
        end
        if #d.items > 0 then
            UI.section(page, "ACCESSORIES")
            for _, it in ipairs(d.items) do UI.button(page, it, "Buy this item", function() M.buy("BuyItem", it) end) end
        end
    end

    local function buildLegendary(page)
        UI.section(page, "LEGENDARY SWORD (random dealer)")
        local want = { "Any" }
        for _, s in ipairs(M.legendary) do want[#want + 1] = s end
        UI.dropdown(page, "Legendary target", "Which sword to buy (Any = whatever is on sale)", want, function(sel) M._legendaryWant = sel end)
        UI.button(page, "Buy now (if present)", "Buy the sword on sale right now", function()
            local name = M.legendaryOnSale()
            if not name then UI.notify("Legendary dealer not available"); return end
            if M._legendaryWant ~= "Any" and name ~= M._legendaryWant then UI.notify("On sale: " .. name .. " (not your target)"); return end
            local res = M.buyLegendary()
            UI.notify(res == 1 and ("Bought: " .. name) or res == 0 and "Not enough money" or res == 2 and "Already owned" or "Gone")
        end)
        M._legendaryToggle = UI.toggle(page, "Auto Buy Legendary Sword", "Poll the random dealer and buy when it appears", false, function(s) M.setAutoLegendary(s) end)
    end

    buildShop(UI.page("Shop"), { swords = M.swords, guns = M.guns, styles = M.styles, haki = M.haki, items = M.items })

    local shop2 = UI.page("Shop 2")
    if shop2 then
        buildShop(shop2, M.sea2)
        buildLegendary(shop2)
        UI.section(shop2, "SPECIAL SWORDS")
        M._rengokuToggle = UI.toggle(shop2, "Auto Rengoku", "Go to the Ice Castle chest and open it (auto-off when done)", false, function(s) M.setRengoku(s) end)
    end

    local shop3 = UI.page("Shop 3")
    if shop3 then
        buildShop(shop3, M.sea3)
        buildLegendary(shop3)
    end

    Core.register("shop", M)
    return M
end

return M
]====],["events"]=[====[-- Events: raid automation + sea events (Sea 2 / Sea 3).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TPS = game:GetService("TeleportService")
local LP = Players.LocalPlayer

local M = {}
M.config = { element = "Flame" }
M._raidOn, M._inRaid, M._clearing = false, false, false
M.raidLoc = {
    Sea2 = { tube = Vector3.new(-6546.1, 310.5, -4767.7), button = Vector3.new(-6530.7, 304.8, -4798.4) },
    Sea3 = { tube = Vector3.new(-5010.1, 315.0, -2816.5), button = Vector3.new(-5010.1, 315.0, -2816.5) },
}
function M.currentRaidLoc()
    local info = M._core and M._core.modules.info
    return M.raidLoc[(info and info.sea) or "Sea2"] or M.raidLoc.Sea2
end
M.elements = {
    "Flame", "Ice", "Quake", "Dark", "Light", "Sand", "Magma", "Rumble", "Buddha", "Paw",
    "Gravity", "Dough", "Shadow", "Venom", "Control", "Spirit", "Bomb", "Spike", "Blizzard", "Phoenix",
}

function M._status(_) end
local fireprompt = fireproximityprompt or function() end
local fireclick = fireclickdetector or function() end
local firetouch = firetouchinterest or function() end
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function spiritTree() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("SpiritTree") end
local function raidsEvent() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("Raids") end
local function hintRF()
    local mods = RS:FindFirstChild("Modules"); local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/RequestNextRaidHint")
end
local function hrp() local ch = LP.Character; return ch and ch:FindFirstChild("HumanoidRootPart") end

function M.raidHint()
    local rf = hintRF(); if not rf then return end
    local ok, res = pcall(function() return rf:InvokeServer() end)
    return ok and type(res) == "table" and res or nil
end
local function isChip(t)
    return t:IsA("Tool") and (t.Name:find("Microchip") or tostring(t:GetAttribute("OriginalName") or ""):find("Microchip"))
end
local function chipTool()
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then for _, t in ipairs(pool:GetChildren()) do if isChip(t) then return t end end end
    end
end
local function chipEquipped()
    local ch = LP.Character
    if ch then for _, t in ipairs(ch:GetChildren()) do if isChip(t) then return true end end end
    return false
end
local function equipChip()
    if chipEquipped() then return true end
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local chip = chipTool()
    if not (hum and chip) then return false end
    for _ = 1, 4 do
        pcall(function() hum:EquipTool(chip) end)
        if not chipEquipped() then pcall(function() chip.Parent = ch end) end
        task.wait(0.15)
        if chipEquipped() then return true end
    end
    return chipEquipped()
end
local function firePromptsNear(pos, radius)
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local part = d.Parent
            local pp = part and part:IsA("BasePart") and part.Position
            if pp and (pp - pos).Magnitude <= (radius or 30) then pcall(fireprompt, d); n = n + 1 end
        end
    end
    return n
end
local function triggerAround(pos, radius)
    radius = radius or 30
    local h = hrp()
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        local ok = false
        if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("TouchTransmitter") then
            local part = d:FindFirstAncestorWhichIsA("BasePart") or (d.Parent and d.Parent:IsA("BasePart") and d.Parent)
            if part and (part.Position - pos).Magnitude <= radius then ok = true
                if d:IsA("ProximityPrompt") then pcall(fireprompt, d)
                elseif d:IsA("ClickDetector") then pcall(fireclick, d)
                elseif d:IsA("TouchTransmitter") and h then
                    pcall(firetouch, part, h, 0); task.wait(0.05); pcall(firetouch, part, h, 1)
                end
                n = n + 1
            end
        end
    end
    return n
end
function M.raidCheck()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Check") end)
    if M._core then M._core.info("RaidsNpc Check", "ok=" .. tostring(ok), tostring(v)) end
    return ok and v
end
function M.buyChip()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Select", M.config.element) end)
    if M._core then M._core.info("RaidsNpc Select", M.config.element, "ok=" .. tostring(ok), tostring(v)) end
    return v
end

local function setClearing(on)
    if M._clearing == on then return end
    M._clearing = on
    local combat = M._core and M._core.modules.combat
    local farm = M._core and M._core.modules.farm
    if combat then combat.setAura(on) end
    if farm then farm.setNearestFarm(on) end
end

function M.setAutoRaid(on)
    M._raidOn = on and true or false
    if not M._raidOn then
        M._raidClearInit = false
        local combat = M._core and M._core.modules.combat
        if combat then combat.setAura(false) end
        setClearing(false); return
    end
    if not M._core then return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._raidOn do
            if M._inRaid then
                setClearing(false)
                local combat = M._core.modules.combat
                if not M._raidClearInit then
                    M._raidClearInit = true
                    if combat and combat.setupHitId then combat.setupHitId() end
                    if combat then combat.setAura(true) end
                end
                local target = combat and combat.nearestAny(1e9)
                if target and combat then
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and (part.Position - h.Position).Magnitude > 60 and tp then
                        tp.go(part.Position + Vector3.new(0, 12, 0))
                    end
                    combat.attackOnce(target)
                    M._status("Raid: clearing")
                else
                    M._status("Raid: waiting for next wave")
                end
                task.wait(0.35)
            else
                setClearing(false)
                if not chipTool() then M.buyChip(); task.wait(0.8) end
                local eq = equipChip()
                if not eq then
                    M._status("Raid: no Microchip — buy/hold one")
                    if M._core then M._core.warn("auto raid: chip not equipped (found=" .. tostring(chipTool() ~= nil) .. ")") end
                    task.wait(1.5)
                else
                    local loc = M.currentRaidLoc()
                    if tp then tp.go(loc.tube + Vector3.new(0, 3, 0)) end
                    task.wait(1.6)
                    equipChip()
                    local n = triggerAround(loc.button, 60)
                    M._status(("Raid: pressing button... chip=%s fired=%d"):format(tostring(chipEquipped()), n))
                    if M._core then M._core.info("auto raid", "tube button", "chip=" .. tostring(chipEquipped()), "n=" .. n) end
                    task.wait(2.5)
                end
            end
        end
    end)
    if M._core then M._core.info("auto raid", "ON " .. M.config.element) end
end

function M.teleportEvent()
    local st = spiritTree()
    if not st then if M._ui then M._ui.notify("Event remote missing") end return end
    local ok = pcall(function() return st:InvokeServer("TeleportToEvent") end)
    if M._ui then M._ui.notify(ok and "Teleporting to event..." or "No active event") end
end
function M.eliteHunter()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter") end)
    if M._core then M._core.info("EliteHunter", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and "Elite Hunter claimed" or "Elite Hunter error") end
end
function M.eliteProgress()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter", "Progress") end)
    if M._ui then M._ui.notify(ok and ("Elite progress: " .. tostring(v)) or "Elite Hunter error") end
end
function M.leviathanGate()
    local c = commF(); if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("OpenLeviathanGate") end)
    if M._core then M._core.info("OpenLeviathanGate", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and v and "Leviathan gate opened" or "Leviathan unavailable") end
end
function M.serverHop()
    if M._ui then M._ui.notify("Server hopping...") end
    pcall(function() TPS:Teleport(game.PlaceId, LP) end)
end
function M.pullLevers()
    local h = hrp(); if not h then return end
    local n = firePromptsNear(h.Position, 60)
    if M._ui then M._ui.notify(n .. " prompt(s) fired nearby") end
end

function M.stop()
    M._raidOn, M._raidClearInit = false, false
    local combat = M._core and M._core.modules.combat
    if combat then combat.setAura(false) end
    setClearing(false)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local ev = raidsEvent()
    if ev then
        Core.track(ev.OnClientEvent:Connect(function(kind)
            if kind == "StartTimer" then M._inRaid = true; M._raidClearInit = false; Core.info("raid started")
            elseif kind == "Finished" then
                M._inRaid, M._raidClearInit = false, false
                local combat = M._core and M._core.modules.combat
                if combat then combat.setAura(false) end
                setClearing(false); Core.info("raid finished")
            end
        end))
    end

    local page = UI.page("Raids/Events")
    if not page then return M end

    UI.section(page, "AUTO RAID")
    UI.dropdown(page, "Raid element", "Microchip element (your fruit to awaken)", M.elements, function(s) M.config.element = s end)
    UI.toggle(page, "Auto Raid", "Buy chip, start the raid, then clear all waves", false, function(s) M.setAutoRaid(s) end)
    UI.button(page, "Check raid status", "Query the raid NPC", function() local v = M.raidCheck(); if M._ui then M._ui.notify("Raid check: " .. tostring(v)) end end)
    local statFrame = UI.section(page, "Raid: idle")
    M._statusLbl = statFrame and statFrame:FindFirstChildWhichIsA("TextLabel")
    function M._status(t) if M._statusLbl then M._statusLbl.Text = t end end

    UI.section(page, "SEA EVENTS")
    UI.button(page, "Teleport to event", "Go to the active sea event", function() M.teleportEvent() end)
    UI.button(page, "Pull nearby levers / prompts", "Fire ProximityPrompts within 60 studs", function() M.pullLevers() end)
    UI.button(page, "Server hop", "Rejoin the game (find another server)", function() M.serverHop() end)

    UI.section(page, "ELITE HUNTER")
    UI.button(page, "Claim Elite Hunter", "Trigger the elite hunter reward/quest", function() M.eliteHunter() end)
    UI.button(page, "Elite progress", "Show elite hunter progress", function() M.eliteProgress() end)

    UI.section(page, "LEVIATHAN")
    UI.button(page, "Open Leviathan gate", "Open the leviathan gate (if active)", function() M.leviathanGate() end)

    Core.register("events", M)
    return M
end

return M
]====],["extras"]=[====[-- Extras: Sea 3 misc (Race V4, Cake Prince, Rip Indra).
local RS = game:GetService("ReplicatedStorage")

local M = {}
local function commF() local r = RS:FindFirstChild("Remotes"); return r and r:FindFirstChild("CommF_") end
local function call(action, ...)
    local c = commF(); if not c then return end
    local args = table.pack(...)
    local ok, res = pcall(function() return c:InvokeServer(action, table.unpack(args, 1, args.n)) end)
    if M._core then M._core.info("Extras", action, "ok=" .. tostring(ok), tostring(res)) end
    return ok, res
end

local function farmBoss(name)
    local farm = M._core and M._core.modules.farm
    if not farm then return false end
    for _, list in ipairs({ farm.bosses3 or {}, farm.bosses2 or {}, farm.bosses or {} }) do
        for _, b in ipairs(list) do
            if b.name == name then farm.selectedBoss = b; farm.setBossFarm(true); return true end
        end
    end
    return false
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Extras")
    if not page then return M end

    UI.section(page, "RACE V4")
    UI.button(page, "Check V4 progress", "Show your Race V4 progress", function()
        local ok, v = call("RaceV4Progress", "Check")
        UI.notify(ok and ("V4 progress: " .. tostring(v)) or "Race remote error")
    end)
    UI.button(page, "V4 trial teleport", "Teleport to your Race V4 trial", function() call("RaceV4Progress", "Teleport") end)
    UI.button(page, "Upgrade / Awaken race", "Buy the next race upgrade (V2/V3)", function()
        call("UpgradeRace", "Buy", 2); UI.notify("Race upgrade requested")
    end)
    UI.button(page, "Reroll race", "Reroll your race (needs a reroll item)", function()
        call("RerollRace"); UI.notify("Race reroll requested")
    end)

    UI.section(page, "SPECIAL BOSSES")
    UI.button(page, "Spawn Cake Prince", "Summon the Cake Prince boss", function()
        local ok = call("CakePrinceSpawner", true)
        UI.notify(ok and "Cake Prince summoned" or "Cake Prince error")
    end)
    UI.toggle(page, "Auto Cake Prince", "Summon Cake Prince then farm it", false, function(s)
        if s then call("CakePrinceSpawner", true); task.wait(0.5); if not farmBoss("Cake Prince") then UI.notify("Cake Prince not in boss list") end
        else local farm = Core.modules.farm; if farm then farm.setBossFarm(false) end end
    end)
    UI.button(page, "Talk to Indra", "Trigger rip_indra (raid boss)", function()
        call("IndraTalk"); UI.notify("Indra triggered")
    end)
    UI.toggle(page, "Auto Rip Indra", "Talk to Indra then farm rip_indra", false, function(s)
        if s then call("IndraTalk"); task.wait(0.5); if not farmBoss("rip_indra") then UI.notify("rip_indra not in boss list") end
        else local farm = Core.modules.farm; if farm then farm.setBossFarm(false) end end
    end)

    Core.register("extras", M)
    return M
end

return M
]====],["info"]=[====[-- Info: status tab (executor, sea, player, logs).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M.VERSION = "1.0.0"
M._start = os.clock()
M.sea = game.PlaceId==4442272183 and "Sea2" or (game.PlaceId==7449423635 and "Sea3" or "Sea1")

local function dataVal(name)
    local ok, v = pcall(function() return LP.Data[name].Value end)
    return ok and v or nil
end

local function equipped(tip)
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and t.ToolTip == tip then return t.Name end
            end
        end
    end
    return "-"
end

local function comma(n)
    if type(n) ~= "number" then return tostring(n) end
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local function uptime()
    local s = math.floor(os.clock() - M._start)
    return ("%02d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60)
end

local function executorName()
    local ok, name, ver = pcall(function() return identifyexecutor() end)
    if ok and name then return (ver and ver ~= "") and (tostring(name) .. " " .. tostring(ver)) or tostring(name) end
    local ok2, n2 = pcall(function() return getexecutorname() end)
    if ok2 and n2 then return tostring(n2) end
    return "Unknown"
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    local page = UI.page("Info")
    local v = {}

    UI.section(page, "SCRIPT")
    v.sea = UI.stat(page, "Sea")
    v.version = UI.stat(page, "Version")
    v.executor = UI.stat(page, "Executor")
    v.uptime = UI.stat(page, "Uptime")

    UI.section(page, "PLAYER")
    v.level = UI.stat(page, "Level")
    v.beli = UI.stat(page, "Beli")
    v.frag = UI.stat(page, "Fragments")
    v.race = UI.stat(page, "Race")

    UI.section(page, "LOADOUT")
    v.fruit = UI.stat(page, "Fruit")
    v.sword = UI.stat(page, "Sword")
    v.gun = UI.stat(page, "Gun")
    v.melee = UI.stat(page, "Melee")

    v.version.Text = M.VERSION
    v.executor.Text = executorName()

    Core.spawn(function()
        while true do
            local ok, sea = pcall(function() return require(RS.Util.Realm).getCurrentSeaAsync() end)
            if ok and sea then M.sea = sea; UI.setSea(sea) end
            v.sea.Text = M.sea
            v.uptime.Text = uptime()
            v.level.Text = tostring(dataVal("Level") or "?")
            v.beli.Text = comma(dataVal("Beli") or 0)
            v.frag.Text = comma(dataVal("Fragments") or 0)
            v.race.Text = tostring(dataVal("Race") or "?")
            v.fruit.Text = tostring(dataVal("DevilFruit") or "None")
            v.sword.Text = equipped("Sword")
            v.gun.Text = equipped("Gun")
            v.melee.Text = equipped("Melee")
            task.wait(2)
        end
    end)

    Core.register("info", M)
    return M
end

return M
]====],["main"]=[====[-- Entry point: wires Core + modules, builds the UI, restores the last saved config.
local genv = (getgenv and getgenv()) or _G

if genv.BF then genv.BF.unload() end

local Core = genv.__BF_CORE or require(script.Parent.core)
genv.BF = Core

Core.configure({ verbose = true })
Core.info("core loaded")

local UI = genv.__BF_UI or require(script.Parent.ui)
Core.register("ui", UI)
UI.build(Core)
local TABS = {
    { "Info",     "Player and script info" },
    { "Farm",     "Level farm and quests", "Sea1" },
    { "Farm 2",   "Level farm and quests", "Sea2" },
    { "Farm 3",   "Level farm and quests", "Sea3" },
    { "PVP",      "Combat, aura, aimbot, players" },
    { "Teleport", "Move, islands and waypoints" },
    { "Sea",      "Sea travel and transitions", "Sea1,Sea2" },
    { "Fruit",    "Fruit ESP, collect and dealer" },
    { "Shop",     "Buy Sea 1 items", "Sea1" },
    { "Shop 2",   "Buy Sea 2 items", "Sea2" },
    { "Shop 3",   "Buy Sea 3 items", "Sea3" },
    { "Raids/Events", "Raids, sea events, leviathan", "Sea2,Sea3" },
    { "Extras",   "Race V4, awakening, special bosses", "Sea3" },
    { "Player",   "Player ESP and mobility" },
    { "Config",   "Save and restore settings" },
    { "Logs",     "Actions and proofs" },
}
for _, t in ipairs(TABS) do UI.addTab(t[1], t[2], t[3]) end

local Teleport = genv.__BF_TELEPORT or require(script.Parent.teleport)
Teleport.init(Core, UI)
local Combat = genv.__BF_COMBAT or require(script.Parent.combat)
Combat.init(Core, UI)
local Farm = genv.__BF_FARM or require(script.Parent.farm)
Farm.init(Core, UI)
local Player = genv.__BF_PLAYER or require(script.Parent.player)
Player.init(Core, UI)
local Fruits = genv.__BF_FRUITS or require(script.Parent.fruits)
Fruits.init(Core, UI)
local Shop = genv.__BF_SHOP or require(script.Parent.shop)
Shop.init(Core, UI)
local Events = genv.__BF_EVENTS or require(script.Parent.events)
Events.init(Core, UI)
local Extras = genv.__BF_EXTRAS or require(script.Parent.extras)
Extras.init(Core, UI)
local Info = genv.__BF_INFO or require(script.Parent.info)
Info.init(Core, UI)

do
    local page = UI.page("Config")
    local nameBox = UI.textbox(page, "Config name...")
    UI.button(page, "Save config", "Save current settings under this name", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or "default"
        UI.notify(Core.saveNamedConfig(n) and ("Saved: " .. n) or "Save failed (executor?)")
    end)
    UI.section(page, "LOAD (type the name above, or pick below)")
    local saved = Core.listConfigs()
    if #saved == 0 then saved = { "(type name above)" } end
    local dd = UI.dropdown(page, "Saved", "Existing configs (at launch)", saved, function(_) end)
    UI.button(page, "Load config", "Load the name in the box, else the dropdown", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or dd.Get()
        UI.notify(Core.loadNamedConfig(n) and ("Loaded: " .. n) or "Not found: " .. tostring(n))
    end)
    UI.section(page, "Last config auto-loads on start")
end

do
    local page = UI.page("Logs")
    local out
    UI.button(page, "Refresh", "Reload the log buffer", function() out.Text = Core.dumpLogs() end)
    UI.button(page, "Clear", "Empty the log buffer", function() Core.logs = {}; out.Text = "" end)
    out = UI.output(page)
    out.Text = Core.dumpLogs()
end

-- Start actions off. Saved configurations are restored only through the Load button.

Core.info("all modules loaded")
return Core
]====]}
local function run(name)
    local fn,err=loadstring(sources[name],"@hub/blox/"..name..".lua") assert(fn,err)
    local context=setmetatable({getgenv=getgenv,__hubShared=__hubShared},{__index=getfenv and getfenv() or _G})
    assert(type(setfenv)=="function","ตัวรันต้องรองรับ setfenv") setfenv(fn,context)
    return fn()
end
moduleEnv.__BF_CORE=run("core")
local Core=moduleEnv.__BF_CORE
hub.OnCleanup(function() Core.unload() end)
local UI=makeUI(hub,"blox",{["Info"]="ข้อมูลแมพ",["Farm"]="ฟาร์มทะเล 1",["Farm 2"]="ฟาร์มทะเล 2",["Farm 3"]="ฟาร์มทะเล 3",["PVP"]="ต่อสู้",["Teleport"]="เดินทาง",["Sea"]="ข้ามทะเล",["Fruit"]="ผลไม้",["Shop"]="ร้านทะเล 1",["Shop 2"]="ร้านทะเล 2",["Shop 3"]="ร้านทะเล 3",["Raids/Events"]="เรดและกิจกรรม",["Extras"]="ระบบเพิ่มเติม",["Player"]="ตัวละครแมพ",["Config"]="บันทึกค่าแมพ",["Logs"]="บันทึกการทำงาน",["Auto attack players"]="โจมตีผู้เล่นอัตโนมัติ",["Player range"]="ระยะตรวจผู้เล่น",["Fast attack"]="โจมตีเร็ว",["Attack players while farming"]="โจมตีผู้เล่นระหว่างฟาร์ม",["KILL AURA"]="โจมตีรอบตัว",["Kill aura"]="โจมตีรอบตัว",["Aura range"]="รัศมีโจมตี",["Line of sight"]="ตรวจสิ่งกีดขวาง",["AIMBOT"]="ช่วยเล็ง",["Aimbot"]="ล็อกกล้องไปยังเป้าหมาย",["Smoothness"]="ความนุ่มนวลของกล้อง",["AUTO SKILLS"]="ใช้สกิลอัตโนมัติ",["Auto skills"]="ใช้สกิลอัตโนมัติ",["Skill interval (ms)"]="ช่วงห่างสกิล (มิลลิวินาที)",["PLAYERS"]="ผู้เล่น",["Follow nearest"]="ติดตามผู้เล่นใกล้ที่สุด",["1v1 (attack target)"]="โจมตีเป้าหมายที่ติดตาม",["Spectate nearest"]="ดูมุมมองผู้เล่นใกล้ที่สุด",["Show captured hit id"]="ดูรหัสโจมตีที่ตรวจพบ",["AUTO BOUNTY V4"]="ล่าค่าหัว",["Auto Bounty"]="ล่าค่าหัวอัตโนมัติ",["Target team"]="ทีมเป้าหมาย",["Farm method"]="วิธีเลือกเป้าหมาย",["Don't attack friends"]="ข้ามเพื่อน",["Don't attack Cup holders"]="ข้ามผู้ถือถ้วย",["No stun"]="ลดอาการชะงัก",["Invisible from Ken"]="จัดตำแหน่งโจมตีด้านหลัง",["Chat after kill"]="ส่งแชตหลังชนะ",["Kill message (default: gg)"]="ข้อความหลังชนะ",["Safe zone HP %"]="เลือดขั้นต่ำก่อนถอย (%)",["Max time on target (s)"]="เวลาสูงสุดต่อเป้าหมาย (วินาที)",["RACE V4"]="เผ่า V4",["Check V4 progress"]="ตรวจความคืบหน้า V4",["V4 trial teleport"]="เดินทางไปทดสอบ V4",["Upgrade / Awaken race"]="อัปเกรดหรือปลุกเผ่า",["Reroll race"]="สุ่มเผ่าใหม่",["SPECIAL BOSSES"]="บอสพิเศษ",["Spawn Cake Prince"]="เรียก Cake Prince",["Auto Cake Prince"]="ฟาร์ม Cake Prince",["Talk to Indra"]="คุยกับ Indra",["Auto Rip Indra"]="ฟาร์ม Rip Indra",["AUTO RAID"]="เรดอัตโนมัติ",["Raid element"]="ธาตุสำหรับเรด",["Auto Raid"]="ลงเรดอัตโนมัติ",["Check raid status"]="ตรวจสถานะเรด",["Raid: idle"]="เรด: รอเริ่ม",["SEA EVENTS"]="กิจกรรมกลางทะเล",["Teleport to event"]="เดินทางไปกิจกรรม",["Pull nearby levers / prompts"]="กดคันโยกใกล้ตัว",["Server hop"]="เปลี่ยนเซิร์ฟเวอร์",["ELITE HUNTER"]="ล่าอีลีต",["Claim Elite Hunter"]="รับภารกิจอีลีต",["Elite progress"]="ความคืบหน้าอีลีต",["Open Leviathan gate"]="เปิดประตู Leviathan",["Fruit ESP"]="แสดงผลไม้บนพื้น",["Grab Fruit"]="เก็บผลไม้ใกล้ตัว",["Fruit Store"]="เก็บผลไม้เข้าคลัง",["DEALER"]="ร้านผลไม้",["Fruit snipe"]="ซื้อผลไม้ที่เลือก",["Auto Random Fruit"]="สุ่มผลไม้อัตโนมัติ",["Fruit stock"]="เปิดร้านผลไม้",["Awaken all abilities"]="ปลุกทุกสกิลของผลไม้",["Awaken menu"]="เปิดหน้าปลุกผลไม้",["Gacha: off"]="สุ่มผลไม้: ปิด",["CHESTS"]="หีบ",["Auto Chest"]="เก็บหีบอัตโนมัติ",["Quest"]="ภารกิจ",["Auto level farm"]="ฟาร์มเลเวลอัตโนมัติ",["Auto Next Island"]="ไปเกาะถัดไปอัตโนมัติ",["Auto equip"]="ชนิดอาวุธสำหรับฟาร์ม",["Boss"]="บอส",["Farm Boss"]="ฟาร์มบอส",["Farm Nearest"]="ฟาร์มศัตรูใกล้ที่สุด",["Bring mob"]="รวมศัตรู",["MATERIALS"]="วัตถุดิบ",["Material"]="วัตถุดิบ",["Material Farm"]="ฟาร์มวัตถุดิบ",["STATS"]="ค่าสถานะ",["Stat"]="ค่าสถานะที่จะเพิ่ม",["Amount"]="จำนวนแต้มต่อครั้ง",["Auto add points"]="เพิ่มแต้มอัตโนมัติ",["Player ESP"]="แสดงผู้เล่นของแมพ",["MOBILITY"]="การเคลื่อนที่ของแมพ",["NoClip"]="เดินทะลุสิ่งกีดขวาง",["Walk on Water"]="เดินบนน้ำ",["Speed boost"]="ปรับความเร็วของแมพ",["Walk speed"]="ความเร็วเดินของแมพ",["Super jump"]="กระโดดสูงของแมพ",["Jump power"]="แรงกระโดดของแมพ",["HAKI"]="ฮาคิ",["Auto Ken"]="เปิดฮาคิสังเกตอัตโนมัติ",["Auto Buso"]="เปิดฮาคิเกราะอัตโนมัติ",["UTILITY"]="เครื่องมือ",["Anti-AFK"]="ป้องกันการอยู่นิ่ง",["Notify current position"]="ดูพิกัดปัจจุบัน",["Set Spawn Here"]="ตั้งจุดเกิดที่นี่",["ISLANDS"]="เกาะ",["BOSSES"]="บอส",["Island"]="เกาะทะเล 1",["Island 2"]="เกาะทะเล 2",["Island 3"]="เกาะทะเล 3",["Boss 2"]="บอสทะเล 2",["Boss 3"]="บอสทะเล 3",["WAYPOINTS"]="จุดที่บันทึก",["New waypoint name..."]="ชื่อจุดที่จะบันทึก…",["Save current position"]="บันทึกตำแหน่งปัจจุบัน",["SECOND SEA"]="ทะเล 2",["THIRD SEA"]="ทะเล 3",["Auto Second Sea"]="เดินทางไปทะเล 2 อัตโนมัติ",["Auto Third Sea"]="เดินทางไปทะเล 3 อัตโนมัติ",["Go to Experienced Captain"]="ไปหา Experienced Captain",["Config name..."]="ชื่อชุดการตั้งค่า…",["Save config"]="บันทึกชุดการตั้งค่า",["Load config"]="โหลดชุดการตั้งค่า",["Saved"]="ชุดที่บันทึกไว้",["Refresh"]="รีเฟรช",["Clear"]="ล้างรายการ",["Last config auto-loads on start"]="โหลดชุดการตั้งค่าด้วยปุ่มโหลด",["LOAD (type the name above, or pick below)"]="เลือกชุดการตั้งค่าที่ต้องการโหลด",["SCRIPT"]="ข้อมูลสคริปต์",["PLAYER"]="ข้อมูลผู้เล่น",["LOADOUT"]="อุปกรณ์",["Version"]="เวอร์ชัน",["Executor"]="ตัวรัน",["Uptime"]="เวลาใช้งาน",["Level"]="เลเวล",["Beli"]="เงิน",["Fragments"]="ชิ้นส่วน",["Race"]="เผ่า",["Sword"]="ดาบ",["Gun"]="ปืน",["Melee"]="ต่อสู้ระยะประชิด",["SWORDS"]="ดาบ",["GUNS"]="ปืน",["FIGHTING STYLES"]="วิชาต่อสู้",["HAKI & MOVEMENT"]="ฮาคิและการเคลื่อนที่",["ACCESSORIES"]="เครื่องประดับ",["LEGENDARY SWORD (random dealer)"]="ดาบในตำนาน",["Legendary target"]="ดาบที่ต้องการซื้อ",["Buy now (if present)"]="ซื้อดาบที่มีขายตอนนี้",["Auto Buy Legendary Sword"]="ซื้อดาบในตำนานอัตโนมัติ",["SPECIAL SWORDS"]="ดาบพิเศษ",["Auto Rengoku"]="เก็บ Rengoku อัตโนมัติ",["Both"]="ทั้งสองทีม",["Nearest"]="ใกล้ที่สุด",["Lowest HP"]="เลือดน้อยที่สุด",["Any"]="ทั้งหมด",["Key Z"]="ใช้สกิล Z",["Key X"]="ใช้สกิล X",["Key C"]="ใช้สกิล C",["Key V"]="ใช้สกิล V",["Key F"]="ใช้สกิล F",["Height offset"]="ความสูงเหนือศัตรู",["Auto attack (mobs)"]="โจมตีศัตรูอัตโนมัติ",["Attack range"]="ระยะโจมตีศัตรู",["Auto equip on"]="ถืออาวุธอัตโนมัติ",["BOSS"]="บอส",["Auto Saber"]="ฟาร์ม Saber",["Chest ESP"]="แสดงตำแหน่งหีบ",["Auto collect chests"]="เก็บหีบอัตโนมัติ",["LEVIATHAN"]="Leviathan",["Attack the followed player"]="โจมตีผู้เล่นที่กำลังติดตาม",["Attack the nearby players"]="โจมตีผู้เล่นภายในระยะที่ตั้งไว้",["Attack the nearest mob (standalone)"]="โจมตีศัตรูใกล้ที่สุดโดยไม่ต้องเปิดฟาร์ม",["Auto-press the skill keys"]="กดปุ่มสกิลตามชุดที่เลือก",["Auto-progress: farm the mob matching your level"]="เลือกศัตรูและภารกิจตามเลเวล",["Auto-store fruits in your bar"]="เก็บผลไม้ที่ถืออยู่เข้าคลัง",["Best-effort: strike from behind/above"]="จัดตำแหน่งด้านหลังหรือด้านบน ไม่ได้ทำให้ล่องหน",["Boss to farm (long respawn)"]="เลือกบอสที่จะฟาร์ม บางตัวเกิดใหม่ช้า",["Buy chip, start the raid, then clear all waves"]="ซื้อชิป เริ่มเรด แล้วต่อสู้จนครบ",["Buy every awakening for your held fruit (uses fragments)"]="ใช้ชิ้นส่วนซื้อการปลุกทุกสกิลของผลไม้ที่ถืออยู่",["Buy the next race upgrade (V2/V3)"]="ซื้อการอัปเกรดเผ่าขั้นถัดไป V2/V3",["Buy the selected fruit when on sale"]="ซื้อผลไม้ที่เลือกเมื่อร้านมีขาย ใช้เงินในเกม",["Buy the sword on sale right now"]="ซื้อดาบที่ร้านมีขายตอนนี้ ใช้เงินในเกม",["Camera on the nearest player"]="เปลี่ยนกล้องไปยังผู้เล่นใกล้ที่สุด",["Counter stun (PlatformStand / stun attributes)"]="พยายามลดการชะงักจากสถานะของตัวละคร",["Delay between key series"]="ช่วงห่างระหว่างการกดสกิลแต่ละชุด",["Empty the log buffer"]="ล้างประวัติการทำงานที่แสดงอยู่",["Equip the chosen weapon to farm with"]="หยิบอาวุธที่เลือกสำหรับฟาร์ม",["Existing configs (at launch)"]="ชุดการตั้งค่าที่พบตอนเปิดโมดูล",["Farm the Saber Expert to unlock the Saber"]="ฟาร์ม Saber Expert เพื่อปลดล็อก Saber",["Farm the nearest mob (any type, no quest)"]="ฟาร์มศัตรูใกล้ที่สุดโดยไม่เลือกภารกิจ",["Farm the source mob of the selected material"]="ฟาร์มศัตรูที่ดรอปวัตถุดิบที่เลือก",["Fire ProximityPrompts within 60 studs"]="กดคันโยกหรือจุดโต้ตอบภายใน 60 สตัด",["Fly to the Experienced Captain and sail to Sea 2 (requires Lv 700)"]="เดินทางไปหา Experienced Captain ต้องมีเลเวล 700",["Fly to the Sea 2 ferry NPC"]="เดินทางไปหา NPC ที่พาไปทะเล 2",["Fruit to snipe in the store"]="ผลไม้ที่ต้องการซื้อเมื่อร้านมีสินค้า",["Go to the Ice Castle chest and open it (auto-off when done)"]="ไปยังหีบ Ice Castle แล้วเปิด ปิดระบบเมื่อเสร็จ",["Go to the active sea event"]="เดินทางไปยังกิจกรรมกลางทะเล",["Go to the boss and kill it on respawn"]="เดินทางไปหาบอสและโจมตีเมื่อเกิดใหม่",["Highlight chests on the map"]="แสดงตำแหน่งหีบที่เครื่องโหลดมาแล้ว",["Highlight fruits on the ground"]="แสดงผลไม้ที่ตกอยู่บนพื้น",["Hit everything in range (mobs + players)"]="โจมตีศัตรูและผู้เล่นภายในระยะ",["Hit nearby players during auto-farm too"]="รวมผู้เล่นใกล้ตัวเป็นเป้าหมายระหว่างฟาร์ม",["How to pick the target"]="วิธีเลือกผู้เล่นเป้าหมาย",["Hunt players (fly to target, attack, guards)"]="เดินทางไปหาเป้าหมายและโจมตีเพื่อล่าค่าหัว",["Invisible platform over water"]="สร้างพื้นโปร่งใสสำหรับยืนบนน้ำ",["Keep Armament Haki on (must be unlocked)"]="เปิดฮาคิเกราะซ้ำ ต้องปลดล็อกแล้ว",["Keep Observation Haki on (must be unlocked)"]="เปิดฮาคิสังเกตซ้ำ ต้องปลดล็อกแล้ว",["Load the name in the box, else the dropdown"]="โหลดชื่อตามช่องกรอก หรือรายการที่เลือก อาจเปิดระบบตามค่าที่บันทึก",["Lock camera on the nearest player"]="หมุนกล้องเข้าหาผู้เล่นใกล้ที่สุด",["Lower = smoother"]="ค่าน้อยทำให้กล้องหมุนช้าลง",["Material to farm (its source mob)"]="เลือกวัตถุดิบที่ต้องการฟาร์ม",["Microchip element (your fruit to awaken)"]="เลือกธาตุของไมโครชิปสำหรับเรด",["Minimum delay between hits"]="ลดช่วงห่างระหว่างการโจมตี",["Mob detection radius"]="ระยะตรวจหาศัตรู",["Only hit visible targets"]="เลือกเฉพาะเป้าหมายที่ไม่มีสิ่งกีดขวาง",["Open the awakening menu (full awaken needs a raid)"]="เปิดหน้าปลุกผลไม้ การปลุกครบต้องผ่านเรด",["Open the in-game dealer menu (sea-aware)"]="เปิดร้านผลไม้ของทะเลที่กำลังเล่น",["Open the leviathan gate (if active)"]="เปิดประตูเมื่อกิจกรรม Leviathan พร้อมใช้งาน",["Pick up the nearest ground fruit"]="เดินทางไปเก็บผลไม้บนพื้นใกล้ที่สุด",["Player detection radius"]="ระยะตรวจหาผู้เล่น",["Points per add"]="จำนวนแต้มที่จะเพิ่มแต่ละครั้ง",["Poll the random dealer and buy when it appears"]="ตรวจร้านดาบสุ่มและซื้อเมื่อพบ ใช้เงินในเกม",["Prevent the 20-min idle kick (on by default)"]="จำลองการใช้งานเพื่อป้องกันการหลุดจากการอยู่นิ่ง",["Query the raid NPC"]="ตรวจข้อมูลจาก NPC เรด",["Quest + move to quest mob + attack"]="รับภารกิจ เดินทางไปหาศัตรู และโจมตี",["Radius"]="รัศมีตรวจเป้าหมาย",["Rejoin the game (find another server)"]="ส่งคำขอเข้าเกมใหม่ ไม่รับประกันว่าจะเป็นเซิร์ฟเวอร์อื่น",["Reload the log buffer"]="อัปเดตประวัติการทำงานที่แสดงอยู่",["Reroll your race (needs a reroll item)"]="สุ่มเผ่าใหม่ ต้องมีไอเทมที่ใช้สุ่ม",["Retreat below this health"]="ถอยเมื่อเลือดต่ำกว่าเปอร์เซ็นต์นี้",["Roll the fruit gacha (Zioles) on cooldown"]="สุ่มผลไม้เมื่อหมดเวลารอ ใช้เงินในเกม",["Sail from Sea 2 to Sea 3 via Mr. Captain (requires Lv 1500)"]="เดินทางจากทะเล 2 ไปทะเล 3 ต้องมีเลเวล 1500",["Save current settings under this name"]="บันทึกค่าปัจจุบันด้วยชื่อที่กรอกไว้",["Send a message when a target dies"]="ส่งข้อความแชตที่ตั้งไว้เมื่อเป้าหมายตาย",["Set your respawn point to this location"]="ตั้งจุดเกิดใหม่ ต้องอยู่ใกล้จุดเกิดที่เกมรองรับ",["Show and log your coordinates"]="ดูและบันทึกพิกัดปัจจุบัน",["Show elite hunter progress"]="ตรวจความคืบหน้าการล่าอีลีต",["Show your Race V4 progress"]="ตรวจความคืบหน้าการปลุกเผ่า V4",["Skip players holding a Cup (truce)"]="ข้ามเป้าหมายที่ถือถ้วย",["Skip your Roblox friends"]="ไม่เลือกเพื่อนเป็นเป้าหมาย",["Spend points continuously"]="ใช้แต้มที่มีเพิ่มค่าสถานะที่เลือก",["Stack mobs on one spot under you"]="พยายามรวมศัตรูไว้ใต้ตัวละคร",["Stat to level up"]="ค่าสถานะที่จะใช้แต้มเพิ่ม",["Store your position as a waypoint"]="บันทึกตำแหน่งปัจจุบันพร้อมชื่อ",["Studs above the mob"]="ความสูงเหนือศัตรู หน่วยสตัด",["Summon Cake Prince then farm it"]="เรียก Cake Prince แล้วเริ่มฟาร์ม",["Summon the Cake Prince boss"]="ส่งคำขอเรียก Cake Prince",["Switch after this many seconds"]="เปลี่ยนเป้าหมายเมื่อครบเวลาที่ตั้งไว้",["Talk to Indra then farm rip_indra"]="คุยกับ NPC แล้วฟาร์ม rip_indra",["Target mob (Auto = by your level)"]="เลือกศัตรู หรือใช้โหมดอัตโนมัติตามเลเวล",["Teleport chest to chest (nearest first)"]="เดินทางไปเก็บหีบตามลำดับระยะใกล้",["Teleport onto the nearest player"]="เดินทางไปหาผู้เล่นใกล้ที่สุด",["Teleport to your Race V4 trial"]="เดินทางไปจุดทดสอบเผ่า V4",["Trigger rip_indra (raid boss)"]="ส่งคำขอเรียก rip_indra",["Trigger the elite hunter reward/quest"]="รับภารกิจหรือรางวัลอีลีต",["Weapon to equip while farming"]="เลือกชนิดอาวุธสำหรับฟาร์ม",["Which sword to buy (Any = whatever is on sale)"]="เลือกดาบ หรือทั้งหมดเพื่อซื้อดาบที่ร้านมี",["Which team to hunt"]="ทีมของผู้เล่นที่จะเลือกเป็นเป้าหมาย",["hitId from your last real M1"]="ดูรหัสจากการโจมตีปกติที่ตรวจพบล่าสุด",["Buy this sword"]="ซื้อดาบนี้ ใช้เงินหรือเงื่อนไขตามเกม",["Buy this gun"]="ซื้อปืนนี้ ใช้เงินหรือเงื่อนไขตามเกม",["Buy this style"]="ซื้อวิชาต่อสู้นี้ ใช้เงินหรือเงื่อนไขตามเกม",["Buy this item"]="ซื้อไอเทมนี้ ใช้เงินหรือเงื่อนไขตามเกม",["Go to island"]="เดินทางไปเกาะ",["Go to boss"]="เดินทางไปบอส",["Go to island 2"]="เดินทางไปเกาะ",["Go to boss 2"]="เดินทางไปบอส",["Go to island 3"]="เดินทางไปเกาะ",["Go to boss 3"]="เดินทางไปบอส"})
UI._currentSea=game.PlaceId==4442272183 and "Sea2" or (game.PlaceId==7449423635 and "Sea3" or "Sea1")
moduleEnv.__BF_UI=UI
for _,name in ipairs({"teleport","combat","farm","player","fruits","shop","events","extras","info"}) do
    moduleEnv["__BF_"..name:upper()]=run(name)
end
local core=run("main")
hub.PrimaryPage="blox_page_0_"..(UI._currentSea=="Sea2" and "Farm 2" or (UI._currentSea=="Sea3" and "Farm 3" or "Farm"))
return core
end
builtInMaps.fisch=function(hub)
-- fisch suite v1.0 — cast, bite, minigame, sell, movement, bobber ESP
-- Luau / executor context. One file, no external UI library.
-- Place 16732694052.
-- Input simulation only: nothing here names a RemoteEvent, so a game-side
-- rename cannot break the loop. Names that are read (bobber, minigame,
-- merchant) are discovered at runtime and overridable in CONFIG below.

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local VirtualInput     = game:GetService("VirtualInputManager")
local StarterGui       = game:GetService("StarterGui")
local Workspace        = game:GetService("Workspace")

local PLACE_ID   = 16732694052
local UNIVERSE_ID = 5750914919   -- Fisch; one universe, several serving place ids
local PLACE_IDS  = { 16732694052, 131716211654599 }
local VERSION    = "v1.1"

-- Roblox hands out different place ids for the same universe (PC, mobile,
-- subplace). Gate on universe first, then the known places, then the name.
local function sameGame()
    if game.GameId == UNIVERSE_ID then return true end
    for _, id in ipairs(PLACE_IDS) do
        if game.PlaceId == id then return true end
    end
    return string.find(string.lower(game.Name), "fisch", 1, true) ~= nil
end

if not sameGame() then
    warn(("[fisch] wrong game: place %d, universe %d — join Fisch, then execute")
        :format(game.PlaceId, game.GameId))
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "fisch",
            Text = ("wrong game (place %d) — join Fisch, then execute"):format(game.PlaceId),
            Duration = 6,
        })
    end)
    return
end

local localPlayer = Players.LocalPlayer
if not localPlayer then
    repeat task.wait(0.1) until Players.LocalPlayer
    localPlayer = Players.LocalPlayer
end

-- per-instance liveness: a second execution must not kill the first one's loops
local alive = true
local workers={}
local function spawnWorker(fn) local th=task.spawn(fn); table.insert(workers,th); return th end

local CONFIG = {
    -- fishing
    AutoFish          = false,      -- safe boot: nothing runs until you arm it
    AutoEquipRod      = true,       -- equip the first Tool whose name reads like a rod
    RodPattern        = "rod",
    CastDelayMin      = 0.65,       -- seconds of jitter between casts
    CastDelayMax      = 1.55,
    CastTimeout       = 30,         -- give up if no bobber appears
    BiteTimeout       = 28,         -- give up waiting for a bite
    BiteDrop          = 0.35,       -- studs the bobber must fall to count as a bite
    BitePoll          = 0.03,
    MinigameTimeout   = 45,         -- hard ceiling on one minigame
    MinigamePoll      = 0.05,
    Deadband          = 0.045,      -- fraction of bar height; no steering inside
    LeadTime          = 0.09,       -- seconds of marker travel to aim ahead by
    ToggleFloor       = 0.05,       -- minimum seconds between press/release flips
    PulseHold         = 0.34,       -- fallback rhythm when the minigame cannot be read
    PulseRest         = 0.16,
    ReelClickDelay    = 0.12,

    -- selling
    AutoSell          = false,
    SellKey           = "E",        -- interact key; the merchant opens its own dialog
    SellRadius        = 6,          -- studs in front of the merchant to stand
    SellCycles        = 40,         -- click attempts before giving up
    SellInterval      = 0.45,

    -- movement
    SpeedEnabled      = false,
    WalkSpeed         = 48,
    JumpPower         = 50,
    TeleportOffset    = 6,

    -- visuals
    BobberESP         = false,
    ESPColor          = { 90, 200, 255 },
    ESPShowDistance   = true,

    -- keys
    MenuKeyName       = "RightShift",
    FishKeyName       = "F",
    PanicKeyName      = "End",
    HideKeyName       = "F2",
    HideOnFocusLost   = true,

    -- stability
    Telemetry         = true,       -- heartbeat print; the last line is the culprit
    RequirePlace      = true,

    -- name discovery overrides: leave empty and the probe file finds them,
    -- or paste exact names here after running probe.lua
    BobberNames       = { "bobber", "float", "fishingbobber", "bait" },
    MinigameNames     = { "fishingminigame", "minigame", "fishgame", "fishinggui", "reel" },
    MerchantNames     = { "merchant", "fishmerchant", "salesman", "vendor" },
    SellButtonWords   = { "sell all", "sellall", "sell" },
}

local DEFAULTS = {}
for key, value in pairs(CONFIG) do
    if type(value) == "table" then
        local copy = {}
        for index, inner in ipairs(value) do copy[index] = inner end
        DEFAULTS[key] = copy
    else
        DEFAULTS[key] = value
    end
end

local state = {
    stage          = "idle",        -- idle | casting | waiting | reeling | minigame | error
    casts          = 0,
    catches        = 0,
    startedAt      = os.clock(),
    running        = false,
    mouseDown      = false,
    mouseX         = 0,
    mouseY         = 0,
    lastFlip       = 0,
    bobber         = nil,
    bobberNext     = 0,
    espHighlight   = nil,
    espLabel       = nil,
    espOwner       = nil,
    minigameNext   = 0,
    minigameFrame  = nil,
    lastError      = "",
    telemetryNext  = 0,
    dragStart      = nil,
    dragOrigin     = nil,
    hidden         = false,
    savedPoint     = nil,
    conns          = {},
    statusLabel    = nil,
    statsLabel     = nil,
    stageLabel     = nil,
    chips          = {},
    gui            = nil,
}

-- ======================================================================
-- utilities
-- ======================================================================

local function log(message)
    print("[fisch] " .. message)
end

local function notify(text) hub.Notify("Fisch: "..tostring(text)) end

local function rgb(triple)
    return Color3.fromRGB(triple[1], triple[2], triple[3])
end

local function contains(haystack, needle)
    return string.find(string.lower(haystack), string.lower(needle), 1, true) ~= nil
end

local function matchesAny(name, patterns)
    for _, pattern in ipairs(patterns) do
        if contains(name, pattern) then return true end
    end
    return false
end

local function humanoid()
    local character = localPlayer.Character
    return character and character:FindFirstChildOfClass("Humanoid") or nil
end

local function rootPart()
    local character = localPlayer.Character
    return character and character:FindFirstChild("HumanoidRootPart") or nil
end

local function camera()
    return Workspace.CurrentCamera
end

local function viewportCentre()
    local view = camera()
    if not view then return 256, 256 end
    local size = view.ViewportSize
    return math.floor(size.X * 0.5), math.floor(size.Y * 0.5)
end

local function elapsed()
    return os.clock() - state.startedAt
end

local function track(connection)
    table.insert(state.conns, connection)
    return connection
end

-- ======================================================================
-- input: VirtualInputManager first, executor mouse helpers second.
-- Both are wrapped: a missing destroyer must not throw inside the cast loop.
-- ======================================================================

local function mouseRelease()
    if not state.mouseDown then return end
    state.mouseDown = false
    local x, y = state.mouseX, state.mouseY
    local ok = pcall(function() VirtualInput:SendMouseButtonEvent(x, y, 0, false, game, 1) end)
    if not ok and type(mouse1release) == "function" then
        pcall(mouse1release)
    end
end

local function mousePress(x, y)
    if state.mouseDown then
        if state.mouseX == x and state.mouseY == y then return end
        mouseRelease()
    end
    local ok = pcall(function() VirtualInput:SendMouseButtonEvent(x, y, 0, true, game, 1) end)
    if not ok then
        if type(mouse1press) == "function" then
            pcall(mouse1press)
        else
            state.lastError = "no mouse injection"
            return
        end
    end
    state.mouseDown, state.mouseX, state.mouseY = true, x, y
    state.lastFlip = os.clock()
end

local function mouseClick(x, y)
    if not x or not y then
        x, y = viewportCentre()
    end
    mousePress(x, y)
    task.wait(0.045)
    mouseRelease()
end

local function clickCentre()
    mouseClick(viewportCentre())
end

local function sendKey(keyName)
    local key = Enum.KeyCode[keyName]
    if not key then return false end
    local ok = pcall(function() VirtualInput:SendKeyEvent(true, key, false, game) end)
    if not ok then return false end
    task.wait(0.06)
    pcall(function() VirtualInput:SendKeyEvent(false, key, false, game) end)
    return true
end

-- ======================================================================
-- bobber discovery: nearest part whose name reads like a bobber.
-- Cached for 250 ms; the scan is bounded so a busy workspace cannot stall.
-- ======================================================================

local function findBobber()
    local origin = rootPart()
    if not origin then return nil end

    local best, bestDistance = nil, math.huge
    local scanned = 0

    local function consider(instance)
        if scanned > 4000 then return end
        scanned = scanned + 1
        if not instance:IsA("BasePart") then return end
        if not matchesAny(instance.Name, CONFIG.BobberNames) then return end
        local distance = (instance.Position - origin.Position).Magnitude
        if distance < bestDistance and distance < 260 then
            best, bestDistance = instance, distance
        end
    end

    local character = localPlayer.Character
    if character then
        for _, descendant in ipairs(character:GetDescendants()) do consider(descendant) end
    end

    local container = Workspace:FindFirstChild("Objects") or Workspace
    for _, descendant in ipairs(container:GetDescendants()) do
        consider(descendant)
        if scanned > 4000 then break end
    end

    return best
end

local function currentBobber()
    if state.bobber and state.bobber.Parent then return state.bobber end
    if os.clock() < state.bobberNext then return state.bobber end
    state.bobberNext = os.clock() + 0.25
    state.bobber = findBobber()
    return state.bobber
end

-- ======================================================================
-- minigame: found by name, then classified by observation.
-- The bar is the object that moves when we hold; the marker is the one that
-- moves on its own. No hard-coded GUI paths, so a restyle cannot break it.
-- ======================================================================

local function playerGui()
    return localPlayer:FindFirstChildOfClass("PlayerGui")
end

local function findNamedMinigame()
    local gui = playerGui()
    if not gui then return nil end
    for _, descendant in ipairs(gui:GetDescendants()) do
        if descendant:IsA("GuiObject") and descendant.Visible
            and matchesAny(descendant.Name, CONFIG.MinigameNames) then
            return descendant
        end
    end
    return nil
end

-- Geometric fallback: a visible frame with real children that is not the
-- full screen. Only consulted after the reel click, so a shop dialog can
-- never be mistaken for a bite.
local function findShapedMinigame()
    local gui = playerGui()
    local view = camera()
    if not gui or not view then return nil end

    local limitX = view.ViewportSize.X * 0.95
    local best, bestScore = nil, 0

    for _, descendant in ipairs(gui:GetDescendants()) do
        if descendant:IsA("GuiObject") and descendant.Visible then
            local size = descendant.AbsoluteSize
            if size.X > 180 and size.Y > 100 and size.X < limitX then
                local children = 0
                for _, child in ipairs(descendant:GetChildren()) do
                    if child:IsA("GuiObject") then children = children + 1 end
                end
                local score = children * 1000 + size.X * size.Y / 1000
                if children >= 3 and score > bestScore then
                    best, bestScore = descendant, score
                end
            end
        end
    end
    return best
end

local function findMinigame(allowShaped)
    if state.minigameFrame and state.minigameFrame.Parent and state.minigameFrame.Visible then
        return state.minigameFrame
    end
    if os.clock() < state.minigameNext then return nil end
    state.minigameNext = os.clock() + 0.1
    state.minigameFrame = findNamedMinigame()
    if not state.minigameFrame and allowShaped then
        state.minigameFrame = findShapedMinigame()
    end
    return state.minigameFrame
end

local function snapshot(container)
    local list, positions = {}, {}
    local count = 0
    for _, descendant in ipairs(container:GetDescendants()) do
        if descendant:IsA("GuiObject") and descendant.Visible then
            local size = descendant.AbsoluteSize
            if size.Y > 2 and size.X > 2 then
                count = count + 1
                list[count] = descendant
                positions[descendant] = descendant.AbsolutePosition
                if count >= 200 then break end
            end
        end
    end
    return list, positions
end

local function midY(instance)
    local position, size = instance.AbsolutePosition, instance.AbsoluteSize
    return position.Y + size.Y * 0.5
end

-- Press once, see what moved. Returns bar, marker, holdRaises.
local function calibrate(frame)
    local list, before = snapshot(frame)
    if #list < 2 then return nil end

    local cx, cy = viewportCentre()
    mousePress(cx, cy)
    task.wait(0.18)
    local _, during = snapshot(frame)
    mouseRelease()
    task.wait(0.12)
    local _, after = snapshot(frame)

    local bar, barDelta = nil, 0
    local marker, markerDelta = nil, 0

    for _, instance in ipairs(list) do
        local start = before[instance]
        local held = during[instance]
        local later = after[instance]
        if start and held then
            local delta = math.abs(held.Y - start.Y)
            if delta > barDelta then bar, barDelta = instance, delta end
        end
        if held and later then
            local delta = math.abs(later.Y - held.Y)
            if delta > markerDelta and instance ~= bar then
                marker, markerDelta = instance, delta
            end
        end
    end

    if not bar then return nil end

    local holdRaises = false
    local start = before[bar]
    local held = during[bar]
    if start and held then holdRaises = held.Y < start.Y end

    return bar, marker, holdRaises
end

local function pulseMinigame(frame)
    local start = os.clock()
    while frame.Parent and frame.Visible and alive do
        if os.clock() - start > CONFIG.MinigameTimeout then break end
        mousePress(viewportCentre())
        task.wait(CONFIG.PulseHold)
        mouseRelease()
        task.wait(CONFIG.PulseRest)
    end
    mouseRelease()
end

local function solveMinigame(frame)
    local bar, marker, holdRaises = calibrate(frame)
    if not bar or not marker then
        pulseMinigame(frame)
        return
    end

    local start = os.clock()
    local lastMarkerY = midY(marker)
    local markerVelocity = 0

    while frame.Parent and frame.Visible and alive do
        if os.clock() - start > CONFIG.MinigameTimeout then break end

        local my = midY(bar)
        local barHeight = bar.AbsoluteSize.Y
        local deadband = math.max(barHeight * CONFIG.Deadband, 1.5)

        local markerY = midY(marker)
        markerVelocity = markerVelocity * 0.7 + (markerY - lastMarkerY) * 0.3 * (1 / CONFIG.MinigamePoll)
        lastMarkerY = markerY

        local target = markerY + markerVelocity * CONFIG.LeadTime
        local wantsHold
        if holdRaises then
            wantsHold = my > target + deadband
        else
            wantsHold = my < target - deadband
        end

        if os.clock() - state.lastFlip >= CONFIG.ToggleFloor then
            if wantsHold and not state.mouseDown then
                mousePress(viewportCentre())
            elseif not wantsHold and state.mouseDown then
                mouseRelease()
            end
        end

        task.wait(CONFIG.MinigamePoll)
    end

    mouseRelease()
end

-- ======================================================================
-- tools, selling, movement
-- ======================================================================

local function equipRod()
    if not CONFIG.AutoEquipRod then return false end
    local character = localPlayer.Character
    local human = humanoid()
    local backpack = localPlayer:FindFirstChildOfClass("Backpack")
    if not (character and human and backpack) then return false end

    local equipped = character:FindFirstChildWhichIsA("Tool")
    if equipped and contains(equipped.Name, CONFIG.RodPattern) then return true end

    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") and contains(tool.Name, CONFIG.RodPattern) then
            local ok = pcall(function() human:EquipTool(tool) end)
            if ok then
                task.wait(0.2)
                return true
            end
        end
    end
    return false
end

local function findMerchant()
    local origin = rootPart()
    if not origin then return nil end
    local best, bestDistance = nil, math.huge
    for _, descendant in ipairs(Workspace:GetDescendants()) do
        if descendant:IsA("Model") and matchesAny(descendant.Name, CONFIG.MerchantNames) then
            local anchor = descendant.PrimaryPart or descendant:FindFirstChildWhichIsA("BasePart")
            if anchor then
                local distance = (anchor.Position - origin.Position).Magnitude
                if distance < bestDistance then best, bestDistance = anchor, distance end
            end
        end
    end
    return best
end

local function findSellButton()
    local gui = playerGui()
    if not gui then return nil end
    for _, descendant in ipairs(gui:GetDescendants()) do
        if (descendant:IsA("TextButton") or descendant:IsA("ImageButton"))
            and descendant.Visible and descendant.Active then
            local haystack = descendant.Name
            if descendant:IsA("TextButton") then haystack = haystack .. " " .. descendant.Text end
            for _, word in ipairs(CONFIG.SellButtonWords) do
                if contains(haystack, word) then return descendant end
            end
        end
    end
    return nil
end

local function sellOnce()
    local merchant = findMerchant()
    local character = rootPart()
    local human = humanoid()
    if not (merchant and character and human) then
        notify("merchant not found")
        return false
    end

    -- stand in front of the merchant, facing it
    local stand = CFrame.lookAt(
        merchant.Position + Vector3.new(0, 0, CONFIG.SellRadius),
        merchant.Position
    )
    pcall(function() character.CFrame = stand end)
    task.wait(0.8)

    sendKey(CONFIG.SellKey)
    task.wait(0.6)

    for _ = 1, CONFIG.SellCycles do
        if not (CONFIG.AutoSell and alive) then break end
        local button = findSellButton()
        if button then
            local position, size = button.AbsolutePosition, button.AbsoluteSize
            mouseClick(position.X + size.X * 0.5, position.Y + size.Y * 0.5)
        else
            sendKey(CONFIG.SellKey)
        end
        task.wait(CONFIG.SellInterval)
        if not findSellButton() then break end
    end

    mouseRelease()
    return true
end

local function applyMovement()
    local human = humanoid()
    if not human then return end
    if CONFIG.SpeedEnabled then
        human.WalkSpeed = CONFIG.WalkSpeed
        pcall(function()
            human.UseJumpPower = true
            human.JumpPower = CONFIG.JumpPower
        end)
    else
        human.WalkSpeed = 16
        pcall(function()
            human.UseJumpPower = true
            human.JumpPower = 50
        end)
    end
end

local function savePoint()
    local character = rootPart()
    if character then
        state.savedPoint = character.CFrame
        notify("point saved")
    end
end

local function gotoPoint()
    local character = rootPart()
    if character and state.savedPoint then
        character.CFrame = state.savedPoint
    else
        notify("no saved point")
    end
end

-- ======================================================================
-- bobber ESP: one Highlight, one BillboardGui, both provisional
-- ======================================================================

local function clearESP()
    if state.espHighlight then
        pcall(function() state.espHighlight:Destroy() end)
        state.espHighlight = nil
    end
    if state.espLabel then
        pcall(function() state.espLabel:Destroy() end)
        state.espLabel = nil
    end
    state.espOwner = nil
end

local function updateESP()
    if not CONFIG.BobberESP or state.hidden then
        if state.espHighlight or state.espLabel then clearESP() end
        return
    end

    local bobber = currentBobber()
    if not bobber then
        if state.espHighlight or state.espLabel then clearESP() end
        return
    end

    if state.espOwner ~= bobber then
        clearESP()
        state.espOwner = bobber

        local highlight = Instance.new("Highlight")
        highlight.Name = "FischBobberESP"
        highlight.FillColor = rgb(CONFIG.ESPColor)
        highlight.FillTransparency = 0.55
        highlight.OutlineColor = rgb(CONFIG.ESPColor)
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Adornee = bobber
        highlight.Parent = bobber
        state.espHighlight = highlight

        if CONFIG.ESPShowDistance then
            local billboard = Instance.new("BillboardGui")
            billboard.Name = "FischBobberLabel"
            billboard.Size = UDim2.fromOffset(90, 18)
            billboard.StudsOffset = Vector3.new(0, 1.4, 0)
            billboard.AlwaysOnTop = true
            billboard.Parent = bobber

            local label = Instance.new("TextLabel")
            label.Size = UDim2.fromScale(1, 1)
            label.BackgroundTransparency = 1
            label.Font = Enum.Font.Code
            label.TextSize = 12
            label.TextColor3 = rgb(CONFIG.ESPColor)
            label.Text = ""
            label.Parent = billboard
            state.espLabel = label
        end
    end

    if state.espLabel and state.espLabel.Parent then
        local origin = rootPart()
        if origin then
            local distance = (bobber.Position - origin.Position).Magnitude
            state.espLabel.Text = ("bobber %.0f"):format(distance)
        end
    end
end

-- ======================================================================
-- the cast cycle
-- ======================================================================

local function waitForBite(bobber)
    local lastY = bobber.Position.Y
    local start = os.clock()

    while os.clock() - start < CONFIG.BiteTimeout do
        if not alive or not CONFIG.AutoFish then return false end

        if findMinigame() then return true end
        if not bobber.Parent then return true end

        local position = bobber.Position
        if lastY - position.Y > CONFIG.BiteDrop then return true end
        lastY = position.Y

        task.wait(CONFIG.BitePoll)
    end
    return false
end

local function castOnce()
    local human = humanoid()
    if not human or human.Health <= 0 then return end

    equipRod()

    state.stage = "casting"
    clickCentre()

    local bobber = currentBobber()
    local start = os.clock()
    while not bobber and os.clock() - start < CONFIG.CastTimeout do
        if not (alive and CONFIG.AutoFish) then return end
        task.wait(0.15)
        bobber = currentBobber()
    end

    if not bobber then
        state.stage = "no bobber"
        return
    end

    state.stage = "waiting"
    if not waitForBite(bobber) then
        state.stage = "no bite"
        return
    end

    state.stage = "reeling"
    clickCentre()
    task.wait(CONFIG.ReelClickDelay)

    local frame = nil
    start = os.clock()
    while alive and CONFIG.AutoFish and not frame and os.clock() - start < 6 do
        frame = findMinigame()
        if not frame then task.wait(0.08) end
    end

    if alive and CONFIG.AutoFish and frame then
        state.stage = "minigame"
        solveMinigame(frame)
        state.catches = state.catches + 1
        state.minigameFrame = nil
    end

    state.casts = state.casts + 1
    state.stage = "idle"
    state.bobber = nil
end

local function fishLoop()
    if state.running then return end
    state.running = true
    spawnWorker(function()
        while alive and CONFIG.AutoFish do
            local ok, err = pcall(castOnce)
            if not ok then
                state.stage = "error"
                state.lastError = tostring(err)
                log("cast threw: " .. tostring(err))
                mouseRelease()
                task.wait(1.2)
            end
            task.wait(CONFIG.CastDelayMin + math.random() * (CONFIG.CastDelayMax - CONFIG.CastDelayMin))
        end
        state.running = false
        state.stage = "idle"
        mouseRelease()
    end)
end

-- ======================================================================

local UI=makeUI(hub,"fisch",{})
UI.addTab("ตกปลา") UI.addTab("ขายและตำแหน่ง") UI.addTab("ตั้งค่าตกปลา")
local p=UI.page("ตกปลา")
hub.OnCleanup(function()
    alive=false CONFIG.AutoFish=false CONFIG.AutoSell=false mouseRelease() clearESP()
    for _,c in ipairs(state.conns) do pcall(function() c:Disconnect() end) end
    for _,th in ipairs(workers) do if task.cancel then pcall(task.cancel,th) end end
end)
UI.toggle(p,"ตกปลาอัตโนมัติ","เหวี่ยงเบ็ด รอปลา และควบคุมมินิเกม",false,function(on)
    if on then
        assert(type(VirtualInput.SendMouseButtonEvent)=="function","ตัวรันไม่รองรับการจำลองเมาส์")
        local ok,err=pcall(function() VirtualInput:SendMouseButtonEvent(0,0,0,false,game,0) end)
        assert(ok,"ตัวรันไม่อนุญาตการจำลองอินพุต: "..tostring(err))
    end
    CONFIG.AutoFish=on if on then fishLoop() else mouseRelease() end
end)
UI.toggle(p,"แสดงตำแหน่งทุ่น","ไฮไลต์ทุ่นเบ็ดพร้อมระยะห่าง",false,function(on) CONFIG.BobberESP=on if not on then clearESP() end end)
local status=UI.stat(p,"สถานะตกปลา")
local counts=UI.stat(p,"จำนวนรอบและมินิเกม")
hub.Track(RunService.Heartbeat:Connect(function()
    if not alive then return end
    updateESP()
    status.Text=state.stage..(state.lastError~="" and (" • "..tostring(state.lastError or "")) or "")
    counts.Text=string.format("เหวี่ยง %d • ผ่านรอบมินิเกม %d",state.casts,state.catches)
end))
local sell=UI.page("ขายและตำแหน่ง")
UI.button(sell,"ขายปลาที่ร้านใกล้ที่สุด","เดินทางไปหาร้านค้าแล้วเปิดหน้าขาย",function()
    CONFIG.AutoSell=true
    spawnWorker(function() local ok,err=pcall(sellOnce); CONFIG.AutoSell=false if not ok then hub.Notify(tostring(err)) end end)
end)
UI.button(sell,"บันทึกจุดตกปลา","บันทึกตำแหน่งปัจจุบัน",savePoint)
UI.button(sell,"กลับจุดตกปลา","กลับตำแหน่งที่บันทึกไว้",gotoPoint)
UI.button(sell,"ตรวจวัตถุที่ตรวจพบ","แสดงชื่อทุ่น มินิเกม และร้านค้า",function()
    local b=findBobber() local f=findNamedMinigame() local m=findMerchant()
    hub.Notify("ทุ่น: "..(b and b.Name or "ไม่พบ").." • มินิเกม: "..(f and f.Name or "ไม่พบ").." • ร้านค้า: "..(m and m.Name or "ไม่พบ"))
end)
local options=UI.page("ตั้งค่าตกปลา")
UI.toggle(options,"ถือเบ็ดอัตโนมัติ","หยิบอุปกรณ์ที่ชื่อมีคำว่า rod",true,function(v) CONFIG.AutoEquipRod=v end)
for _,spec in ipairs({
    {"BiteTimeout","เวลารอปลากินเบ็ด",1,180},{"CastTimeout","เวลารอทุ่น",1,180},
    {"MinigameTimeout","เวลาสูงสุดของมินิเกม",5,180},{"CastDelayMin","พักก่อนเหวี่ยงขั้นต่ำ",0,10},
    {"CastDelayMax","พักก่อนเหวี่ยงสูงสุด",0,30},{"BiteDrop","ระยะจมของทุ่น",0.01,5},
    {"Deadband","ความคลาดเคลื่อนของแถบ",0.001,1},{"LeadTime","เวลาคาดการณ์แถบ",0,1},
    {"SellCycles","จำนวนครั้งลองเปิดขาย",1,100},{"SellInterval","ช่วงห่างการขาย",0.1,5}}) do
    local k=spec[1]
    UI.slider(options,spec[2],"",spec[3],spec[4],CONFIG[k],function(v) CONFIG[k]=v end)
end
UI.section(options,"ความเร็วและกระโดด: ใช้แท็บเคลื่อนที่ของเมนูหลัก")
return {Config=CONFIG,State=state}

end
builtInMaps.forest=function(hub)
--[[
    FONDI HUB — 99 Nights in the Forest
    - Bring с выбором количества (штук)
    - Чекбоксы для типов предметов
    - Исправлено перекрытие вкладок
--]]

--// ========== СЕРВИСЫ ==========
local Players          = game:GetService("Players")
local Workspace        = game:GetService("Workspace")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer      = Players.LocalPlayer

--// ========== КОНФИГ ==========
local Config = {
    ESPEnabled      = false,
    ESPColor        = Color3.fromRGB(0, 255, 140),
    ESPTransparency = 0.35,
    ShowNames       = true,
    BringRange      = 250,
    BringAmount     = 5, -- сколько штук тянуть
    Whitelist = {
        ["Log"]      = true,
        ["Coal"]     = true,
        ["Scrap"]    = true,
        ["Fuel"]     = true,
        ["Chest"]    = true,
        ["Diamond"]  = true,
        ["Ammo"]     = true,
        ["Seed"]     = true,
        ["Sapling"]  = true,
        ["Bolt"]     = true,
        ["Gears"]    = true,
        ["Tire"]     = true,
        ["Revolver"] = true,
        ["Rifle"]    = true,
        ["Corpse"]   = true,
        ["Pelt"]     = true,
        ["Foot"]     = true,
        ["Rope"]     = true,
        ["Cloth"]    = true,
        ["Bandage"]  = true,
        ["Meat"]     = true,
        ["Berry"]    = true,
    }
}

local ESPObjects = {}

--// ========== ЖИВОТНЫЕ ==========
local function isAnimal(object)
    if not object then return false end
    local check = object
    for i = 1, 3 do
        if not check then break end
        if check:IsA("Model") and check:FindFirstChildOfClass("Humanoid") then
            return true
        end
        if check.FindFirstChildOfClass and check:FindFirstChildOfClass("Humanoid") then
            return true
        end
        check = check.Parent
    end
    return false
end

--// ========== БЕЛЫЙ СПИСОК ==========
local function isWhitelisted(object)
    if not object or not object.Parent then return false end
    if not object:IsA("BasePart") then return false end
    if isAnimal(object) then return false end

    local nm = object.Name
    local nmLower = nm:lower()

    for wName, enabled in pairs(Config.Whitelist) do
        if enabled then
            local wLower = wName:lower()
            if nmLower == wLower then return true end
            -- Log1, Log_2, Log-3, Log 4
            if nmLower:sub(1, #wLower) == wLower then
                local nextChar = nmLower:sub(#wLower + 1, #wLower + 1)
                if nextChar == "" or nextChar:match("%d") or nextChar == "_" or nextChar == "-" or nextChar == " " then
                    return true
                end
            end
        end
    end
    return false
end

--// ========== ДЕКОР ==========
local function isDecorModel(object)
    local parent = object.Parent
    if not parent then return false end
    if parent:IsA("Model") and not parent:FindFirstChildOfClass("Humanoid") then
        local partCount = 0
        for _, child in ipairs(parent:GetChildren()) do
            if child:IsA("BasePart") then
                partCount = partCount + 1
                if partCount > 2 then return true end
            end
        end
    end
    return false
end

local function isTargetItem(object)
    if not object or not object.Parent then return false end
    if not object:IsA("BasePart") then return false end
    if isAnimal(object) then return false end
    if isDecorModel(object) then return false end
    return isWhitelisted(object)
end

local function getHRP()
    if LocalPlayer.Character then
        return LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    end
    return nil
end

local function getDistance(object)
    local hrp = getHRP()
    if not hrp or not object then return math.huge end
    return math.floor((object.Position - hrp.Position).Magnitude)
end

local function getBringTarget(object)
    if not object then return nil end
    local parent = object.Parent
    if parent and parent:IsA("Model") and parent.PrimaryPart then
        local partCount = 0
        for _, child in ipairs(parent:GetChildren()) do
            if child:IsA("BasePart") then
                partCount = partCount + 1
                if partCount > 2 then return object, false end
            end
        end
        return parent, true
    end
    return object, false
end

--// ========== ESP ==========
local function createESP(object)
    if ESPObjects[object] then return end
    local highlight = Instance.new("Highlight")
    highlight.Name = "FondiESP"
    highlight.Adornee = object
    highlight.FillColor = Config.ESPColor
    highlight.FillTransparency = Config.ESPTransparency
    highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
    highlight.OutlineTransparency = 0.2
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = object

    local billboard, label
    if Config.ShowNames then
        billboard = Instance.new("BillboardGui")
        billboard.Name = "FondiESPName"
        billboard.Adornee = object
        billboard.Size = UDim2.new(0, 110, 0, 22)
        billboard.StudsOffset = Vector3.new(0, 2.2, 0)
        billboard.AlwaysOnTop = true
        billboard.Parent = object

        label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.Text = object.Name
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextStrokeTransparency = 0
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        label.TextScaled = true
        label.Font = Enum.Font.GothamBold
        label.Parent = billboard
    end

    ESPObjects[object] = {highlight, billboard, label}
end

local function removeESP(object)
    if not ESPObjects[object] then return end
    for _, gui in ipairs(ESPObjects[object]) do
        if gui and gui.Parent then gui:Destroy() end
    end
    ESPObjects[object] = nil
end

local function clearAllESP()
    for obj, _ in pairs(ESPObjects) do removeESP(obj) end
end

local function updateESP()
    if not Config.ESPEnabled then return end
    for _, object in ipairs(Workspace:GetDescendants()) do
        if isTargetItem(object) then createESP(object) end
    end
end

hub.Track(Workspace.DescendantAdded:Connect(function(object)
    if Config.ESPEnabled and isTargetItem(object) then createESP(object) end
end))
hub.Track(Workspace.DescendantRemoving:Connect(removeESP))

local running=true
local worker=task.spawn(function()
    while running do task.wait(2) if running then updateESP() end end
end)
local searches={}
hub.OnCleanup(function()
    running=false Config.ESPEnabled=false clearAllESP()
    if task.cancel then pcall(task.cancel,worker) end
    for _,o in ipairs(searches) do o:Destroy() end
end)

--// ========== BRING ==========
local function bringObject(object)
    local hrp = getHRP()
    if not hrp then return false end
    if not isTargetItem(object) then return false end

    local target, isModel = getBringTarget(object)
    if not target then return false end

    local targetPos = hrp.Position + Vector3.new(0, 4, 0)

    if isModel then
        local primary = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart")
        if not primary then return false end
        if not target.PrimaryPart then target.PrimaryPart = primary end
        local offset = target:GetPivot().Position - primary.Position
        local goal = CFrame.new(targetPos + offset)
        local ok = pcall(function() target:PivotTo(goal) end)
        if not ok then
            for _, part in ipairs(target:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.Anchored = false
                    part.CFrame = goal
                end
            end
        end
        return true
    else
        if target.Anchored then target.Anchored = false end
        TweenService:Create(
            target,
            TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {CFrame = CFrame.new(targetPos)}
        ):Play()
        return true
    end
end

--// Bring всех выбранных, но не больше Config.BringAmount на тип
local function bringAllItems()
    local count = 0
    local perTypeCount = {}
    for _, object in ipairs(Workspace:GetDescendants()) do
        if isTargetItem(object) and getDistance(object) <= Config.BringRange then
            -- Определяем базовое имя типа
            local baseName = nil
            local nmLower = object.Name:lower()
            for wName, enabled in pairs(Config.Whitelist) do
                if enabled then
                    local wLower = wName:lower()
                    if nmLower == wLower or nmLower:sub(1, #wLower) == wLower then
                        baseName = wName
                        break
                    end
                end
            end
            if baseName then
                perTypeCount[baseName] = perTypeCount[baseName] or 0
                if perTypeCount[baseName] < Config.BringAmount then
                    if bringObject(object) then
                        count = count + 1
                        perTypeCount[baseName] = perTypeCount[baseName] + 1
                    end
                end
            end
        end
    end
    return count
end

-- Bring конкретного типа с лимитом
local function bringSpecificItem(itemName, amount)
    amount = amount or Config.BringAmount
    local count = 0
    local lowerQuery = itemName:lower()
    for _, object in ipairs(Workspace:GetDescendants()) do
        if count >= amount then break end
        if isTargetItem(object)
            and (object.Name:lower() == lowerQuery
                 or object.Name:lower():sub(1, #lowerQuery) == lowerQuery)
            and getDistance(object) <= Config.BringRange then
            if bringObject(object) then count = count + 1 end
        end
    end
    return count
end

--// ========== ИНВЕНТАРЬ ==========
local function getInventoryList()
    local list, seen = {}, {}
    local containers = {}
    if LocalPlayer:FindFirstChild("Backpack") then table.insert(containers, LocalPlayer.Backpack) end
    if LocalPlayer.Character then table.insert(containers, LocalPlayer.Character) end

    for _, container in ipairs(containers) do
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") or item:IsA("Accessory") then
                if not seen[item.Name] then
                    seen[item.Name] = true
                    table.insert(list, {Name = item.Name, Class = item.ClassName})
                end
            end
        end
    end
    return list
end


local UI=makeUI(hub,"forest",{})
UI.addTab("ไอเทมในป่า") UI.addTab("ค้นหาไอเทม") UI.addTab("กระเป๋าและสี")
local p=UI.page("ไอเทมในป่า")
UI.toggle(p,"แสดงไอเทม","แสดงเฉพาะประเภทที่เลือก ไม่รวมสัตว์",false,function(v) Config.ESPEnabled=v if v then updateESP() else clearAllESP() end end)
UI.toggle(p,"แสดงชื่อไอเทม","ป้ายชื่อขนาดเล็กเหนือไอเทม",true,function(v) Config.ShowNames=v clearAllESP() updateESP() end)
UI.slider(p,"ระยะดึงไอเทม","",1,10000,Config.BringRange,function(v) Config.BringRange=v end)
UI.slider(p,"จำนวนต่อประเภท","",1,100,Config.BringAmount,function(v) Config.BringAmount=math.floor(v) end)
UI.button(p,"ดึงประเภทที่เลือก","ส่งคำขอเปลี่ยนตำแหน่งจากฝั่งผู้เล่น",function()
    hub.Notify("ลองย้ายไอเทม "..bringAllItems().." ชิ้น • ผลจริงขึ้นกับเซิร์ฟเวอร์")
end)
local names={Log="ไม้",Coal="ถ่าน",Scrap="เศษเหล็ก",Fuel="เชื้อเพลิง",Chest="หีบ",Diamond="เพชร",Ammo="กระสุน",Seed="เมล็ด",Sapling="ต้นกล้า",Bolt="สลักเกลียว",Gears="เฟือง",Tire="ยาง",Revolver="ปืนพก",Rifle="ปืนยาว",Corpse="ซาก",Pelt="หนังสัตว์",Foot="เท้า",Rope="เชือก",Cloth="ผ้า",Bandage="ผ้าพันแผล",Meat="เนื้อ",Berry="เบอร์รี"}
local types={} for name in pairs(Config.Whitelist) do table.insert(types,name) end table.sort(types)
local selected=UI.dropdown(p,"ประเภทที่ต้องการดึง","",types)
UI.button(p,"ดึงประเภทเดียว","ใช้จำนวนต่อประเภทที่ตั้งไว้",function()
    hub.Notify("ลองย้าย "..bringSpecificItem(selected.Get()).." ชิ้น • ผลจริงขึ้นกับเซิร์ฟเวอร์")
end)
for _,name in ipairs(types) do
    local n=name
    UI.toggle(p,names[n].." ("..n..")","รวมประเภทนี้ในรายการ",true,function(v) Config.Whitelist[n]=v clearAllESP() updateESP() end)
end
local searchPage=UI.page("ค้นหาไอเทม")
local query=UI.textbox(searchPage,"พิมพ์ชื่อไอเทมภาษาอังกฤษ…")
local found={} local labels={}
local function clearSearch()
    for _,o in ipairs(searches) do o:Destroy() end searches={} found={}
end
UI.button(searchPage,"ค้นหาในแมพ","ค้นหาได้สูงสุด 50 ชิ้น ไม่รวมสัตว์",function()
    clearSearch()
    local q=query.Text:lower()
    if q=="" then hub.Notify("กรุณาพิมพ์ชื่อก่อนค้นหา") return end
    for _,obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and not isAnimal(obj) and obj.Name:lower():find(q,1,true) then
            local hl=Instance.new("Highlight") hl.Name="HubForestSearch" hl.Adornee=obj
            hl.FillColor=Color3.fromRGB(255,200,0) hl.FillTransparency=.4
            hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop hl.Parent=obj
            table.insert(searches,hl) table.insert(found,obj)
            if #found>=50 then break end
        end
    end
    for i,label in ipairs(labels) do
        local obj=found[i]
        label.Text=obj and (obj.Name.." • "..getDistance(obj).." สตัด") or "—"
        label.Parent.Visible=obj~=nil
    end
    hub.Notify("พบ "..#found.." ชิ้น")
end)
UI.button(searchPage,"ล้างผลค้นหา","ลบไฮไลต์และผลค้นหา",function() clearSearch() for _,l in ipairs(labels) do l.Parent.Visible=false end end)
-- Fixed result slots avoid accumulating connections every time a search is refreshed.
for i=1,50 do
    local index=i
    local b=UI.button(searchPage,"ผลค้นหา "..i,"",function()
        local obj=found[index]
        if not obj or not obj.Parent then hub.Notify("ไอเทมนี้หายไปแล้ว") return end
        hub.Notify(bringObject(obj) and "ลองย้ายไอเทมแล้ว • ผลจริงขึ้นกับเซิร์ฟเวอร์" or "ไอเทมนี้ไม่อยู่ในประเภทที่เลือก")
    end)
    local l=b.Parent:FindFirstChildOfClass("TextLabel")
    labels[i]=l b.Parent.Visible=false
end
local settings=UI.page("กระเป๋าและสี")
local inventory=UI.output(settings)
UI.button(settings,"รีเฟรชกระเป๋า","ดูเครื่องมือและอุปกรณ์ที่ถืออยู่",function()
    local rows={} for _,it in ipairs(getInventoryList()) do table.insert(rows,it.Name.." ("..it.Class..")") end
    inventory.Text=#rows>0 and table.concat(rows,"\n") or "กระเป๋าว่าง"
end)
local colors={"เขียว","ฟ้า","ชมพู","ทอง","แดง"}
local values={Color3.fromRGB(0,255,140),Color3.fromRGB(0,200,255),Color3.fromRGB(255,80,200),Color3.fromRGB(255,200,0),Color3.fromRGB(255,60,60)}
UI.dropdown(settings,"สีไอเทม","",colors,function(v)
    for i,n in ipairs(colors) do if n==v then Config.ESPColor=values[i] end end
    clearAllESP() updateESP()
end)
return {Config=Config}

end
builtInMaps.blade=function(hub)
-- Timing engine adapted from ff0l/roblox-scripts at 5da51a506772307cd97eecc342d2ca7b558928c3.
-- Compact threat/speed/ETA display is an original hub implementation informed by MinkBall's feature layout.
local Players=game:GetService("Players")
local UserInputService=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local Workspace=game:GetService("Workspace")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local LocalPlayer=Players.LocalPlayer
local FONT=Enum.Font.SourceSans
local FONT_BOLD=Enum.Font.SourceSansSemibold
local T={text=Color3.fromRGB(235,240,248),muted=Color3.fromRGB(154,166,185),close=Color3.fromRGB(255,95,105),ready=Color3.fromRGB(80,210,160)}
local function new(class,props)
    local o=Instance.new(class) for k,v in pairs(props or {}) do o[k]=v end return o
end
local function round(n,d)
    if type(n)~="number" or n==math.huge or n==-math.huge then return n end
    local m=10^(d or 2) return math.floor(n*m+.5)/m
end
local Core={running=true}
local Log={last={},rows={},firedAt=0,shouldAt=0}
function Log.write(event,data)
    table.insert(Log.rows,string.format("%.2f • %s",os.clock(),event))
    if #Log.rows>80 then table.remove(Log.rows,1) end
end
function Log.once(key,gap,event,data)
    local now=os.clock() if Log.last[key] and now-Log.last[key]<gap then return end
    Log.last[key]=now Log.write(event,data)
end
function Log.snapshot(info,plan,extra) return extra or {} end
local overlayUI={}
local autoControl
local transport="อัตโนมัติ"
local selectedSender
local inputLabel="ยังไม่ได้ตรวจ"
local requests=0
local stopped=false
local inputEnv=(getgenv and getgenv()) or _G
local directInput={mouse1click=mouse1click,mouse1press=mouse1press,mouse1release=mouse1release}
local function capability(name)
    local fn=inputEnv[name] or directInput[name] or _G[name]
    if type(fn)=="function" then return fn end
end
local function chooseSender()
    local click=capability("mouse1click")
    local down,up=capability("mouse1press"),capability("mouse1release")
    local ok,vim=pcall(function() return game:GetService("VirtualInputManager") end)
    local function keySender()
        local success,err=pcall(function() return vim:SendKeyEvent(true,Enum.KeyCode.F,false,game) end)
        local released,releaseErr=pcall(function() return vim:SendKeyEvent(false,Enum.KeyCode.F,false,game) end)
        if not success or not released or err==false or releaseErr==false then error(tostring(err or releaseErr)) end
    end
    if transport~="คลิกของตัวรัน" and ok and vim then
        local allowed,result=pcall(function() return vim:SendKeyEvent(false,Enum.KeyCode.F,false,game) end)
        if allowed and result~=false then return keySender,"ปุ่ม F ผ่านตัวรัน" end
        if transport=="ปุ่ม F" then return nil,"ตัวรันไม่อนุญาตการส่งปุ่ม F" end
    end
    if transport~="ปุ่ม F" then
        if click then return function() local result=click(); if result==false then error("ตัวรันปฏิเสธการคลิก") end end,"คลิกของตัวรัน" end
        if down and up then return function()
            local pressed,result=pcall(down) local released,releaseResult=pcall(up)
            if not pressed or not released or result==false or releaseResult==false then error("ส่งคลิกไม่สำเร็จ") end
        end,"กดและปล่อยคลิกของตัวรัน" end
    end
    return nil,"ตัวรันไม่มีวิธีส่งอินพุตที่เลือก"
end
local function sendParry()
    if stopped then return false,"โมดูลปิดแล้ว" end
    if not selectedSender then selectedSender,inputLabel=chooseSender() end
    if not selectedSender then return false,inputLabel end
    local ok,err=pcall(selectedSender)
    if not ok then inputLabel="ส่งไม่ได้: "..tostring(err) selectedSender=nil return false,inputLabel end
    requests=requests+1
    return true
end
local Config = {
	autoParry = false,
	spam = false,
	humanize = true,
	abilityEsp = false,
	parryWindow = 0.38,
	minSpeed = 5,
	cooldown = 0.08,
	clashCooldown = 0.05,
	clashRange = 36,
	clashSpeed = 40,
	maxReach = 40,
	minSafeEta = 0.12,
	preciseSpeed = 80,
	preciseEta = 0.12,
	contactR = 6,
	maxFireDist = 26,
	rescueLead = 0.08,
	rescueGap = 0.08,
	spamLead = 0.16,
}
local Parry = {
	lastParry = 0,
	parrying = false,
	lastSuccess = 0,
	plans = {},
	prevPos = {},
	prevClock = {},
	lastDist = {},
	prevY = {},
	samples = {},
	ep = nil,
	gateLogAt = 0,
}
local function isCombatReady()
	local character = LocalPlayer.Character
	if not character then
		return false, "no_character"
	end
	if not character:FindFirstChild("HumanoidRootPart") then
		return false, "no_hrp"
	end
	local parent = character.Parent
	if parent and parent.Name == "Dead" then
		return false, "dead"
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health <= 0 then
		return false, "no_health"
	end
	return true
end
local function getRoot()
	local character = LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end
local function nearestEnemyDist(root)
	local alive = Workspace:FindFirstChild("Alive")
	if not alive then
		return math.huge
	end
	local mine = LocalPlayer.Character
	local best = math.huge
	for _, character in ipairs(alive:GetChildren()) do
		if character ~= mine then
			local other = character:FindFirstChild("HumanoidRootPart")
			if other then
				local dist = (other.Position - root.Position).Magnitude
				if dist < best then
					best = dist
				end
			end
		end
	end
	return best
end
local function randRange(a, b)
	return a + math.random() * (b - a)
end
local function wantPrecise(speed)
	return (not Config.humanize) or speed >= Config.preciseSpeed
end
local function planFor(ball, speed)
	local existing = Parry.plans[ball]
	local precise = wantPrecise(speed)
	if existing then
		if precise and not existing.precise then
			existing.precise = true
			existing.react = 0
			existing.hold = 0
			existing.fireEta = Config.preciseEta
			existing.minSafe = Config.preciseEta
		end
		return existing
	end
	if precise then
		local plan = {
			noticedAt = os.clock(),
			react = 0,
			fireEta = Config.preciseEta,
			hold = 0,
			minSafe = Config.preciseEta,
			precise = true,
		}
		Parry.plans[ball] = plan
		return plan
	end
	local minSafe = Config.minSafeEta
	if speed > 180 then
		minSafe = minSafe + 0.05
	elseif speed > 120 then
		minSafe = minSafe + 0.03
	end
	local plan = {
		noticedAt = os.clock(),
		react = randRange(0.02, 0.08),
		fireEta = randRange(minSafe + 0.02, 0.16),
		hold = randRange(0.03, 0.07),
		minSafe = minSafe,
		precise = false,
	}
	if plan.fireEta < plan.minSafe then
		plan.fireEta = plan.minSafe + 0.03
	end
	Parry.plans[ball] = plan
	return plan
end
local function forgetStalePlans(aliveBalls)
	for ball in pairs(Parry.plans) do
		if not ball.Parent or not aliveBalls[ball] then
			Parry.plans[ball] = nil
			Parry.prevPos[ball] = nil
			Parry.prevClock[ball] = nil
			Parry.lastDist[ball] = nil
			Parry.prevY[ball] = nil
			Parry.samples[ball] = nil
		end
	end
end
local function getBallBody(ball)
	if ball:IsA("BasePart") then
		return ball
	end
	local body = ball:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		return body
	end
	return ball:FindFirstChildWhichIsA("BasePart")
end
local function isRealBall(ball)
	return ball:GetAttribute("realBall") == true
end
local AbilitiesMod
local Overlay = {
	labels = {},
}
local function fmtNum(n)
	if type(n) ~= "number" or n ~= n then
		return "—"
	end
	return tostring(math.floor(n + 0.5))
end
local function pickRealBall()
	local folder = Workspace:FindFirstChild("Balls")
	if not folder then
		return nil
	end
	for _, ball in ipairs(folder:GetChildren()) do
		if isRealBall(ball) then
			return ball
		end
	end
	return nil
end
function Overlay.updateStats()
	local labels = overlayUI.stats
	if not labels then
		return
	end
	local ball = pickRealBall()
	if not ball then
		labels.vel.Text = "—"
		labels.target.Text = "—"
		return
	end
	local body = getBallBody(ball)
	local phys = body and body.AssemblyLinearVelocity.Magnitude or 0
	local attr = ball:GetAttribute("CurrentSpeed")
	local vel = (type(attr) == "number" and attr > phys) and attr or phys
	local target = ball:GetAttribute("target")
	if type(target) ~= "string" or target == "" then
		target = "—"
	elseif target == LocalPlayer.Name then
		target = "คุณ"
	end
	labels.vel.Text = fmtNum(vel)
	labels.target.Text = target
end
local function attrString(inst, name)
	if not inst then
		return nil
	end
	local value = inst:GetAttribute(name)
	if type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end
local function remainingFrom(cd)
	if type(cd) == "number" then
		return math.max(0, cd)
	end
	if type(cd) ~= "table" then
		return nil
	end
	for _, key in ipairs({ "remaining", "timeLeft", "left", "cooldown" }) do
		if type(cd[key]) == "number" then
			return math.max(0, cd[key])
		end
	end
	local now = workspace:GetServerTimeNow()
	for _, key in ipairs({ "endsAt", "endTime", "EndTime" }) do
		if type(cd[key]) == "number" then
			local value = cd[key]
			if value > 1e9 then
				return math.max(0, value - now)
			end
			return math.max(0, value)
		end
	end
	if type(cd.usesRemaining) == "number" then
		return cd.usesRemaining <= 0 and 0.01 or 0
	end
	return nil
end
local function readAbility(player, character)
	local name = attrString(player, "CurrentlyEquippedAbility")
		or attrString(character, "CurrentlyEquippedAbility")
	if not name and AbilitiesMod and character and type(AbilitiesMod.getCharacterAbility) == "function" then
		local ok, ability = pcall(AbilitiesMod.getCharacterAbility, character)
		if ok and ability then
			if type(ability) == "string" then
				name = ability
			elseif typeof(ability) == "Instance" then
				name = ability.Name
			elseif type(ability) == "table" then
				name = ability.Name or ability.name
			end
		end
	end
	local second = attrString(player, "CurrentlyEquippedSecondAbility")
		or attrString(character, "CurrentlyEquippedSecondAbility")
	return name, second
end
local function readCooldown(player, character)
	if AbilitiesMod and character and type(AbilitiesMod.getCooldown) == "function" then
		local ok, cd = pcall(AbilitiesMod.getCooldown, character)
		if ok then
			local left = remainingFrom(cd)
			if left ~= nil then
				return left
			end
		end
	end
	if character and character:GetAttribute("AbilityActive") == true then
		return 0.01
	end
	local endTime = character and character:GetAttribute("AbilityBlockEndTime")
	if type(endTime) == "number" then
		return math.max(0, endTime - workspace:GetServerTimeNow())
	end
	local name = attrString(player, "CurrentlyEquippedAbility") or attrString(character, "CurrentlyEquippedAbility")
	if name and character then
		local stamped = character:GetAttribute(name .. "Cooldown") or player:GetAttribute(name .. "Cooldown")
		if type(stamped) == "number" then
			if stamped > 1e8 then
				return math.max(0, stamped - workspace:GetServerTimeNow())
			end
			if stamped > 1 and stamped < 120 then
				return stamped
			end
		end
	end
	return 0
end
local function destroyPack(pack)
	if not pack then
		return
	end
	pcall(function()
		if pack.top then
			pack.top:Destroy()
		end
		if pack.bottom then
			pack.bottom:Destroy()
		end
	end)
end
function Overlay.clearEsp()
	for _, pack in pairs(Overlay.labels) do
		destroyPack(pack)
	end
	Overlay.labels = {}
end
local function makeLabel(offsetY, name, size)
	local gui = overlayUI.gui
	if not gui then
		return nil
	end
	local bill = new("BillboardGui", {
		Name = name,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(160, 20),
		StudsOffset = Vector3.new(0, offsetY, 0),
		MaxDistance = 220,
		LightInfluence = 0,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = gui,
	})
	local text = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = size == "title" and FONT_BOLD or FONT,
		TextSize = size == "title" and 13 or 12,
		TextColor3 = T.text,
		TextStrokeColor3 = Color3.fromRGB(16, 16, 18),
		TextStrokeTransparency = 0.35,
		Text = "—",
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 1,
		Parent = bill,
	})
	return bill, text
end
local function makeEsp()
	local top, topText = makeLabel(3.2, "BB_ESP_Top", "title")
	local bottom, bottomText = makeLabel(-2.4, "BB_ESP_Bottom", "meta")
	if not top or not bottom then
		if top then
			top:Destroy()
		end
		if bottom then
			bottom:Destroy()
		end
		return nil
	end
	return {
		top = top,
		bottom = bottom,
		topText = topText,
		bottomText = bottomText,
	}
end
function Overlay.updateEsp()
	if not Config.abilityEsp or not overlayUI.gui then
		if next(Overlay.labels) then
			Overlay.clearEsp()
		end
		return
	end
	local alive = Workspace:FindFirstChild("Alive")
	local seen = {}
	if alive then
		for _, character in ipairs(alive:GetChildren()) do
			if character ~= LocalPlayer.Character then
				local root = character:FindFirstChild("HumanoidRootPart")
				local player = Players:GetPlayerFromCharacter(character)
				if root and player then
					seen[character] = true
					local pack = Overlay.labels[character]
					if not pack or not pack.top or not pack.top.Parent then
						destroyPack(pack)
						pack = makeEsp()
						Overlay.labels[character] = pack
					end
					if pack then
						pack.top.Adornee = root
						pack.bottom.Adornee = root
						local name, second = readAbility(player, character)
						local left = readCooldown(player, character)
						if name and second then
							name = name .. "  ·  " .. second
						end
						pack.topText.Text = name or "—"
						pack.topText.TextColor3 = name and T.text or T.muted
						if type(left) == "number" and left > 0.05 then
							pack.bottomText.Text = string.format("%.1fs", left)
							pack.bottomText.TextColor3 = T.close
						else
							pack.bottomText.Text = "พร้อม"
							pack.bottomText.TextColor3 = T.ready
						end
					end
				end
			end
		end
	end
	for character, pack in pairs(Overlay.labels) do
		if not seen[character] then
			destroyPack(pack)
			Overlay.labels[character] = nil
		end
	end
end
function Overlay.step()
	Overlay.updateStats()
	Overlay.updateEsp()
end
local function isTargetingUs(ball)
	if (ball:GetAttribute("target") == LocalPlayer.Name or tostring(ball:GetAttribute("target")) == tostring(LocalPlayer.UserId)) then
		return true
	end
	local whitelist = ball:FindFirstChild("CollisionWhitelist")
	return whitelist ~= nil
		and whitelist:IsA("ObjectValue")
		and whitelist.Value == LocalPlayer.Character
end
local function pushSample(ball, pos, now)
	local ring = Parry.samples[ball]
	if not ring then
		ring = {}
		Parry.samples[ball] = ring
	end
	local last = ring[#ring]
	if last and (pos - last.pos).Magnitude > 25 then
		ring = {}
		Parry.samples[ball] = ring
	end
	table.insert(ring, { pos = pos, t = now })
	while #ring > 4 do
		table.remove(ring, 1)
	end
	return ring
end
local function measuredMotion(ball, body)
	local now = os.clock()
	local pos = body.Position
	local ring = pushSample(ball, pos, now)
	local phys = body.AssemblyLinearVelocity
	local attr = ball:GetAttribute("CurrentSpeed")
	if type(attr) ~= "number" or attr ~= attr then
		attr = 0
	end
	local vel = phys
	if #ring >= 2 then
		local a = ring[1]
		local b = ring[#ring]
		local dt = b.t - a.t
		if dt >= 0.03 then
			vel = (b.pos - a.pos) / dt
		end
	end
	if vel.Magnitude < 5 and attr >= 5 then
		if vel.Magnitude > 0.05 then
			vel = vel.Unit * attr
		end
	end
	local accel = Vector3.zero
	if #ring >= 3 then
		local mid = ring[#ring - 1]
		local dt1 = mid.t - ring[1].t
		local dt2 = ring[#ring].t - mid.t
		if dt1 > 0.01 and dt2 > 0.01 then
			local v1 = (mid.pos - ring[1].pos) / dt1
			local v2 = (ring[#ring].pos - mid.pos) / dt2
			accel = (v2 - v1) / ((dt1 + dt2) * 0.5)
			if accel.Magnitude < 20 then
				accel = Vector3.zero
			elseif accel.Magnitude > 250 then
				accel = accel.Unit * 250
			end
		end
	end
	return vel, accel, math.max(vel.Magnitude, attr)
end
local function capsuleDist(point, hrpPos)
	local cy = math.clamp(point.Y, hrpPos.Y - 2.5, hrpPos.Y + 2.5)
	return (point - Vector3.new(hrpPos.X, cy, hrpPos.Z)).Magnitude
end
local function predictLead(ballPos, vel, accel, hrpPos)
	if capsuleDist(ballPos, hrpPos) <= Config.contactR then
		return 0
	end
	local lastD = math.huge
	for i = 1, 50 do
		local t = i * 0.02
		local p = ballPos + vel * t + accel * (0.5 * t * t)
		local d = capsuleDist(p, hrpPos)
		if d <= Config.contactR then
			return t
		end
		if d > lastD + 1.25 and d > 12 then
			break
		end
		lastD = d
	end
	return math.huge
end
local function fallbackLead(dist, xz, height, speed, incoming)
	if not incoming or speed < Config.minSpeed then
		return math.huge
	end
	if dist <= Config.contactR then
		return 0
	end
	if math.abs(height) <= 4 then
		return math.max(0, (xz - Config.contactR) / speed)
	end
	return math.max(0, (dist - Config.contactR) / speed)
end
local function fireLeadFor(speed, ping)
	local base = 0.145
	if speed >= 160 then
		base = 0.118
	elseif speed >= 90 then
		base = 0.128
	end
	return base + math.clamp(ping or 0, 0, 0.08) * 0.35
end
function Parry.fire(_plan, kind)
	local now = os.clock()
	local spamClick = kind == "spam" or kind == "rescue"
	local waitFor = spamClick and Config.clashCooldown or Config.cooldown
	if now - Parry.lastParry < waitFor then
		return false, "cooldown"
	end
	if hub.IsMenuOpen() or game:GetService("GuiService").MenuIsOpen then return false,"menu_open" end
	if UserInputService:GetFocusedTextBox() then return false,"typing" end
	Parry.lastParry = now
	local ok,why=sendParry()
	if not ok then
		if autoControl then autoControl.Set(false) end
		hub.Notify("หยุดปัดลูก: "..tostring(why))
		return false,"input_failed"
	end
	return true
end
local function readBall(ball, root)
	if not isRealBall(ball) then
		return nil
	end
	if not isTargetingUs(ball) then
		return nil
	end
	local body = getBallBody(ball)
	if not body then
		return nil
	end
	local vel, accel, speed = measuredMotion(ball, body)
	local frozen = ball:GetAttribute("Frozen") == true
	local pos = body.Position
	local hrpVel = root.AssemblyLinearVelocity
	local rel = vel - hrpVel
	local offset = root.Position - pos
	local dist = offset.Magnitude
	local xz = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local height = pos.Y - root.Position.Y
	local incoming = offset.Magnitude > 0.05 and rel:Dot(offset) > 0
	local pred = predictLead(pos, rel, accel, root.Position)
	local flat = fallbackLead(dist, xz, height, speed, incoming)
	local lead = pred
	if lead == math.huge then
		lead = flat
	elseif flat ~= math.huge then
		lead = math.min(lead, flat)
	end
	if lead == math.huge and incoming and dist <= 16 then
		lead = 0
	end
	local ping = 0
	pcall(function()
		ping = LocalPlayer:GetNetworkPing()
	end)
	local fireLead = fireLeadFor(speed, ping) + Config.timingOffset
	return {
		eta = lead,
		lead = lead,
		fireLead = fireLead,
		dist = dist,
		xz = xz,
		height = height,
		vy = vel.Y,
		diving = height > 3.5 and vel.Y < -8,
		incoming = incoming,
		speed = speed,
		window = Config.parryWindow + ping,
		reach = Config.maxFireDist,
		precise = wantPrecise(speed),
		ping = ping,
		frozen = frozen,
	}
end
function Parry.step()
	if not Core.running or not Config.autoParry then
		return
	end
	local ready, gate = isCombatReady()
	if not ready then
		if gate and gate ~= "dead" and os.clock() - Parry.gateLogAt > 2 then
			Parry.gateLogAt = os.clock()
			Log.once("gate", 2, "skip", { why = gate })
		end
		return
	end
	local root = getRoot()
	local balls = Workspace:FindFirstChild("Balls")
	if not root or not balls then
		return
	end
	local live = {}
	local now = os.clock()
	local bestBall, bestInfo, bestPlan
	for _, ball in ipairs(balls:GetChildren()) do
		local info = readBall(ball, root)
		if info then
			live[ball] = true
			local plan = planFor(ball, info.speed)
			if not plan.loggedNotice then
				plan.loggedNotice = true
				Log.write("notice", Log.snapshot(info, plan, {}))
			end
			if not bestInfo or (info.lead < bestInfo.lead) then
				bestBall, bestInfo, bestPlan = ball, info, plan
			end
		end
	end
	forgetStalePlans(live)
	if not bestInfo then
		return
	end
	local ep = Parry.ep
	if not ep or ep.ball ~= bestBall then
		ep = { ball = bestBall, clicks = 0, lastClickAt = 0, minDist = bestInfo.dist }
		Parry.ep = ep
	end
	if bestInfo.dist < ep.minDist then
		ep.minDist = bestInfo.dist
	end
	if bestInfo.dist > ep.minDist + 10 or bestInfo.lead > 0.40 then
		ep = { ball = bestBall, clicks = 0, lastClickAt = 0, minDist = bestInfo.dist }
		Parry.ep = ep
	end
	local lead = bestInfo.lead
	local height = bestInfo.height or 0
	local vy = bestInfo.vy or 0
	local fireLead = bestInfo.fireLead
	if Config.humanize and not bestInfo.precise and bestPlan then
		fireLead = math.max(0.09, fireLead - (bestPlan.react or 0))
	end
	local highArc = height > 4.5 and vy > -8 and lead > 0.09
	local panic = (not bestInfo.frozen)
		and bestInfo.incoming
		and bestInfo.dist <= 16
		and (lead == math.huge or lead <= 0.14)
	local inWindow = (not bestInfo.frozen)
		and lead ~= math.huge
		and lead <= fireLead
		and bestInfo.dist <= Config.maxFireDist
		and not highArc
	if panic then
		inWindow = true
	end
	local rescue = (not Config.spam)
		and ep.clicks == 1
		and lead ~= math.huge
		and lead <= Config.rescueLead
		and now - ep.lastClickAt >= Config.rescueGap
	local spamReady = Config.spam
		and ep.clicks >= 1
		and lead ~= math.huge
		and lead <= Config.spamLead
		and bestInfo.dist <= Config.maxFireDist + 2
		and now - ep.lastClickAt >= Config.clashCooldown
	local kind = nil
	if inWindow and ep.clicks == 0 then
		kind = "parry"
	elseif rescue then
		kind = "rescue"
	elseif spamReady then
		kind = "spam"
	end
	if inWindow or rescue then
		Log.once("should", 0.2, "should", Log.snapshot(bestInfo, bestPlan, {
			spam = Config.spam,
			kind = kind,
		}))
		Log.shouldAt = now
		Log.shouldInfo = Log.snapshot(bestInfo, bestPlan, {})
	end
	if kind then
		local ok, why = Parry.fire(bestPlan, kind)
		if ok then
			ep.clicks = ep.clicks + 1
			ep.lastClickAt = now
			Parry.lastSuccess = now
			Log.firedAt = now
			Log.firedInfo = Log.snapshot(bestInfo, bestPlan, { kind = kind, clicks = ep.clicks })
			Log.write(kind, Log.firedInfo)
		elseif kind == "parry" or kind == "rescue" then
			Log.once("skip_" .. (why or "fire"), 0.25, "skip", Log.snapshot(bestInfo, bestPlan, {
				why = why or "fire",
			}))
		end
	end
end

local UI=makeUI(hub,"blade",{})
UI.addTab("ปัดลูก") UI.addTab("สถานะลูก") UI.addTab("ตั้งค่า Blade Ball")
local combat=UI.page("ปัดลูก") local visual=UI.page("สถานะลูก") local settings=UI.page("ตั้งค่า Blade Ball")
Config.timingOffset=0
autoControl=UI.toggle(combat,"ปัดลูกอัตโนมัติ","คำนวณความเร็ว ทิศทาง Ping และเวลาถึงตัว • ย่อเมนูก่อนเล่น",false,function(on)
    if on then
        local sender,label=chooseSender() assert(sender,label)
        selectedSender=sender inputLabel=label
    end
    Config.autoParry=on
    if not on then Parry.ep=nil Parry.plans={} end
end)
UI.toggle(combat,"ปัดต่อเนื่องระยะประชิด","ปัดซ้ำเฉพาะลูกที่เล็งมาหาคุณและอยู่ในระยะ ไม่ใช่ออโต้คลิกทั่วไป",false,function(on) Config.spam=on end)
UI.toggle(combat,"ปรับจังหวะตามความเร็ว","ปรับช่วงปัดให้ต่างกันระหว่างลูกช้าและลูกเร็ว",true,function(on) Config.humanize=on end)
UI.section(combat,"ระบบหยุดส่งอินพุตขณะเมนูเปิดหรือกำลังพิมพ์")
local method=UI.stat(combat,"วิธีส่งปัดลูก")
local sent=UI.stat(combat,"จำนวนคำสั่งที่ส่ง")
local testPending=false
UI.button(combat,"ทดสอบปัดหนึ่งครั้ง","ย่อเมนูภายใน 3 วินาที แล้วดูว่าตัวละครปัดจริงหรือไม่",function()
    if testPending then return end
    selectedSender,inputLabel=chooseSender() assert(selectedSender,inputLabel)
    testPending=true hub.Notify("ย่อเมนู • จะส่งปัดหนึ่งครั้งใน 3 วินาที")
end)
local countdown=0
local metrics={speed=UI.stat(visual,"ความเร็วลูก (สตัด/วินาที)"),target=UI.stat(visual,"เป้าหมายของลูก"),
    distance=UI.stat(visual,"ระยะห่าง (สตัด)"),eta=UI.stat(visual,"เวลาถึงตัวโดยประมาณ"),threat=UI.stat(visual,"สถานะอันตราย")}
local showHUD,showRing,showBall=false,false,false
local visualParent=(gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
local screen=new("ScreenGui",{Name="UniversalBladeHUD",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=51,Parent=visualParent})
overlayUI.gui=screen
local hud=new("Frame",{Name="BladeThreatHUD",Size=UDim2.fromOffset(210,92),Position=UDim2.new(.5,-105,0,64),
    BackgroundColor3=Color3.fromRGB(13,16,22),BackgroundTransparency=.12,BorderSizePixel=0,Visible=false,Parent=screen})
new("UICorner",{CornerRadius=UDim.new(0,8),Parent=hud})
local hudText=new("TextLabel",{Size=UDim2.new(1,-16,1,-12),Position=UDim2.fromOffset(8,6),Font=FONT,TextSize=16,
    TextColor3=T.text,BackgroundTransparency=1,TextWrapped=true,RichText=false,Text="รอลูกบอล",Parent=hud})
local ringParts={}
local highlight=new("Highlight",{Name="BladeBallHighlight",FillTransparency=.7,OutlineTransparency=0,
    FillColor=Color3.fromRGB(75,135,255),OutlineColor=Color3.fromRGB(130,180,255),Enabled=false,Parent=screen})
local function clearRing() for _,p in ipairs(ringParts) do p:Destroy() end ringParts={} end
UI.toggle(visual,"แผงสถานะขนาดเล็ก","แสดงเป้าหมาย ความเร็ว และ ETA ขณะย่อเมนู",false,function(on) showHUD=on hud.Visible=on end)
UI.toggle(visual,"ไฮไลต์ลูกจริง","แสดงลูกที่มี realBall ตามข้อมูลเกม",false,function(on) showBall=on highlight.Enabled=on end)
UI.toggle(visual,"วงระยะปัดลูก","วงบนพื้นแสดงระยะสูงสุดที่ตั้งไว้",false,function(on) showRing=on if not on then clearRing() end end)
UI.toggle(visual,"สกิลและคูลดาวน์ผู้เล่น","อ่านสกิลจากข้อมูลที่เกมส่งมาที่เครื่อง ป้ายขนาดเล็ก",false,function(on)
    Config.abilityEsp=on if not on then Overlay.clearEsp() end
end)
UI.dropdown(settings,"วิธีส่งอินพุต","",{"อัตโนมัติ","ปุ่ม F","คลิกของตัวรัน"},function(value)
    transport=value selectedSender=nil inputLabel="ยังไม่ได้ตรวจ"
    autoControl.Set(false)
end)
for _,spec in ipairs({{"maxFireDist","ระยะปัดสูงสุด",5,80},{"contactR","รัศมีสัมผัสลูก",1,12},
    {"cooldown","ช่วงห่างปัดปกติ (วินาที)",.03,1},{"clashCooldown","ช่วงห่างปัดประชิด (วินาที)",.03,1},
    {"preciseSpeed","ความเร็วที่ใช้จังหวะลูกเร็ว",20,400},{"timingOffset","ชดเชยจังหวะปัด (วินาที)",-.08,.15}}) do
    local key=spec[1] UI.slider(settings,spec[2],"",spec[3],spec[4],Config[key],function(v) Config[key]=v end)
end
UI.section(settings,"จำนวนคำสั่งที่ส่งไม่ใช่จำนวนปัดสำเร็จ • ต้องตรวจผลในเกม")
local output=UI.output(settings)
UI.button(settings,"ดูบันทึกการทำงาน","ประวัติคำสั่งในโมดูลนี้",function() output.Text=table.concat(Log.rows,"\n") end)
local lastVisual=0
local function updateVisuals(now)
    if now-lastVisual<.1 then return end lastVisual=now
    local ball=pickRealBall() local root=getRoot() local body=ball and getBallBody(ball)
    local speed=body and body.AssemblyLinearVelocity.Magnitude or 0
    local target=ball and ball:GetAttribute("target") or nil
    local own=ball and isTargetingUs(ball) or false
    local dist,eta=math.huge,math.huge
    if root and body then
        local offset=root.Position-body.Position dist=offset.Magnitude
        local velocity=body.AssemblyLinearVelocity-root.AssemblyLinearVelocity
        local closing=offset.Magnitude>.01 and velocity:Dot(offset.Unit) or 0
        if closing>.1 then eta=math.max(0,(dist-Config.contactR)/closing) end
    end
    local danger=not ball and "ยังไม่พบลูกจริง" or (own and "ลูกเล็งมาหาคุณ" or "ลูกเล็งผู้เล่นอื่น")
    local etaText=eta~=math.huge and string.format("%.2f วินาที",eta) or "—"
    metrics.speed.Text=string.format("%.0f",speed)
    metrics.target.Text=own and "คุณ" or tostring(target or "—")
    metrics.distance.Text=dist~=math.huge and string.format("%.1f",dist) or "—"
    metrics.eta.Text=etaText metrics.threat.Text=danger
    method.Text=inputLabel sent.Text=tostring(requests).." ครั้ง • ไม่ยืนยันผลในเกม"
    hud.Visible=showHUD hudText.Text=danger.."\n"..string.format("ความเร็ว %.0f • ETA %s",speed,etaText).."\nส่งคำสั่ง "..requests.." ครั้ง"
    hudText.TextColor3=own and T.close or T.text
    highlight.Adornee=body highlight.Enabled=showBall and body~=nil
    if showRing and root then
        for i=1,32 do
            local a=(i-1)/32*math.pi*2 local b=i/32*math.pi*2
            local p1=root.Position+Vector3.new(math.cos(a)*Config.maxFireDist,-3,math.sin(a)*Config.maxFireDist)
            local p2=root.Position+Vector3.new(math.cos(b)*Config.maxFireDist,-3,math.sin(b)*Config.maxFireDist)
            local part=ringParts[i]
            if not part then
                part=new("Part",{Name="BladeRangeSegment",Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,
                    CastShadow=false,Material=Enum.Material.Neon,Transparency=.3,Parent=Workspace}) ringParts[i]=part
            end
            part.Size=Vector3.new(.08,.08,(p2-p1).Magnitude)
            part.CFrame=CFrame.lookAt((p1+p2)/2,p2) part.Color=own and T.close or Color3.fromRGB(75,135,255)
        end
    elseif #ringParts>0 then clearRing() end
    Overlay.updateEsp()
end
hub.OnCleanup(function()
    stopped=true Core.running=false Config.autoParry=false testPending=false
    Overlay.clearEsp() clearRing() screen:Destroy()
    selectedSender=nil Parry.plans={} Parry.samples={}
end)
hub.Track(RunService.Heartbeat:Connect(function(dt)
    if stopped then return end
    if testPending then
        countdown=countdown+(dt or 0)
        if countdown>=3 then
            countdown=0 testPending=false
            if hub.IsMenuOpen() or game:GetService("GuiService").MenuIsOpen or UserInputService:GetFocusedTextBox() then hub.Notify("ยกเลิกทดสอบ: ต้องย่อเมนูและปิดช่องพิมพ์ก่อน")
            else local ok,err=sendParry(); hub.Notify(ok and "ส่งปัดหนึ่งครั้งแล้ว • ตรวจว่าตัวละครปัดจริงหรือไม่" or tostring(err)) end
        end
    end
    local ok,err=pcall(Parry.step)
    if not ok then autoControl.Set(false) hub.Notify("หยุดปัดลูก: "..tostring(err)) end
    local drawn,drawErr=pcall(updateVisuals,os.clock())
    if not drawn then Log.once("visual_error",5,"visual_error",{message=tostring(drawErr)}) end
end))
return {Config=Config,Parry=Parry}

end
local registry= {Places={},Universes={}}
local userRegistry=env.UniversalHubRegistry or {}
for id,item in pairs(userRegistry.Places or {}) do registry.Places[id]=item end
for id,item in pairs(userRegistry.Universes or {}) do registry.Universes[id]=item end
for _,entry in ipairs({
    {Name="Blade Ball",UniverseId=4777817887,PlaceId=13772394625,Start=builtInMaps.blade},
    {Name="Blox Fruits",UniverseId=994732206,PlaceId=2753915549,Start=builtInMaps.blox},
    {Name="Fisch",UniverseId=5750914919,PlaceId=16732694052,Start=builtInMaps.fisch},
    {Name="99 Nights in the Forest",UniverseId=7326934954,PlaceId=79546208627805,Start=builtInMaps.forest}
}) do
    entry.Version="2026 • รวมระบบ" entry.Status="ready" entry.TestStatus="ยังไม่ผ่านการทดสอบในเกม"
    entry.Description=entry.Name=="Blade Ball" and "ปัดลูกตามเป้าหมาย ความเร็วและ Ping • ปัดประชิด • แผงสถานะลูกและวงระยะ • ต้องทดสอบอินพุตกับตัวรัน" or
        entry.Name=="Blox Fruits" and "ฟาร์ม ภารกิจ ต่อสู้ ผลไม้ ร้านค้า เรด และกิจกรรม แยกตามทะเล" or
        (entry.Name=="Fisch" and "ตกปลา ควบคุมมินิเกม ขายปลา และแสดงทุ่น ต้องใช้ตัวรันที่รองรับการจำลองอินพุต" or
        "แสดงและค้นหาไอเทม เลือกประเภทและจำนวน ดึงไอเทม และดูกระเป๋า ผลการย้ายไอเทมขึ้นกับเซิร์ฟเวอร์")
    entry.Thumbnail="rbxthumb://type=GameThumbnail&id="..entry.UniverseId.."&w=768&h=432"
    registry.Universes[entry.UniverseId]=entry
end

local extension=(registry.Places or {})[game.PlaceId] or (registry.Universes or {})[game.GameId]
local config={speed=32,jump=85,flySpeed=45,espDistance=1000,espScale=1,espLayoutVersion=2,teamCheck=true,
    names=true,health=true,distance=true,espColor=1,buttonScale=1,
    waypoints={},slot=1,panelX=.5,panelY=.5,menuX=.04,menuY=.5,upX=.9,upY=.32,downX=.9,downY=.44,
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
    rejoinDelay={5,120},rejoinAttempts={1,10}}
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
            if k=="slot" or k=="espColor" or k=="rejoinAttempts" then value=math.floor(value) end
            config[k]=value
        end
    end
    for _,k in ipairs({"teamCheck","names","health","distance","rejoinFallback"}) do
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
local C={bg=Color3.fromRGB(13,16,22),card=Color3.fromRGB(21,26,35),
    accent=Color3.fromRGB(55,100,204),text=Color3.fromRGB(235,240,248),muted=Color3.fromRGB(154,166,185),icon=Color3.fromRGB(139,171,236)}
local function round(o,n) new("UICorner",{CornerRadius=UDim.new(0,n or 8)},o) end
local function text(value,parent,size,pos,n)
    return new("TextLabel",{Text=value,Size=size,Position=pos,Font=Enum.Font.SourceSans,
        TextSize=n or 17,TextColor3=C.text,BackgroundTransparency=1,TextWrapped=true,
        RichText=false,TextXAlignment=Enum.TextXAlignment.Left},parent)
end
local function button(value,parent,size,pos)
    local o=new("TextButton",{Text=value,Size=size,Position=pos,Font=Enum.Font.SourceSansSemibold,
        TextSize=17,TextColor3=C.text,BackgroundColor3=Color3.fromRGB(32,40,54),
        BorderSizePixel=0,TextWrapped=true,RichText=false},parent)
    round(o) return o
end
-- Distinct vector pictograms: no repeated generic icon or external image dependency.
local shapes={
    fish={{{.08,.5,.3,.23,.65,.23,.86,.5,.65,.77,.3,.77,.08,.5},{.08,.5,.02,.25,.02,.75,.08,.5},{.67,.38,.69,.4}}},
    blade={{{.25,.72,.78,.08,.92,.08,.92,.22,.3,.78},{.15,.6,.4,.85},{.1,.9,.25,.75}}},
    chest={{{.1,.35,.9,.35,.9,.9,.1,.9,.1,.35},{.1,.35,.2,.1,.8,.1,.9,.35},{.42,.35,.42,.6,.58,.6,.58,.35}}},
    leaf={{{.15,.85,.2,.35,.55,.1,.9,.1,.9,.45,.65,.8,.15,.85},{.15,.85,.7,.3},{.4,.6,.4,.35},{.4,.6,.7,.6}}},
    reconnect={{{.15,.4,.3,.15,.65,.15,.85,.4},{.65,.4,.85,.4,.85,.15},{.85,.6,.7,.85,.35,.85,.15,.6},{.15,.85,.15,.6,.35,.6}}},
    clock={{{.5,.08,.8,.2,.92,.5,.8,.8,.5,.92,.2,.8,.08,.5,.2,.2,.5,.08},{.5,.22,.5,.5,.7,.62}}},
    retries={{{.15,.2,.3,.2},{.45,.2,.85,.2},{.15,.5,.3,.5},{.45,.5,.85,.5},{.15,.8,.3,.8},{.45,.8,.85,.8}}},
    shuffle={{{.1,.2,.3,.2,.7,.8,.9,.8},{.72,.64,.9,.8,.72,.94},{.1,.8,.3,.8,.7,.2,.9,.2},{.72,.06,.9,.2,.72,.36}}},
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
                BackgroundColor3=C.icon,Size=UDim2.fromOffset(math.max(2,math.sqrt(dx*dx+dy*dy)),2),
                Position=UDim2.fromOffset((x1+x2)/2,(y1+y2)/2),Rotation=math.deg(math.atan2(dy,dx))},box)
            round(segment,2)
        end
    end
end
local gui=own(new("ScreenGui",{Name="UniversalHub",ResetOnSpawn=false,DisplayOrder=50,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,IgnoreGuiInset=false},LP:WaitForChild("PlayerGui")))
local panel=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(config.panelX,config.panelY),
    Size=UDim2.fromOffset(660,580),BackgroundColor3=C.bg,BorderSizePixel=0,ClipsDescendants=true},gui)
round(panel,14)
new("UIStroke",{Color=Color3.fromRGB(53,74,98)},panel)
local logo=new("Frame",{Position=UDim2.fromOffset(16,16),Size=UDim2.fromOffset(42,42),BackgroundColor3=C.accent,BorderSizePixel=0},panel)
round(logo,10)
logo.BackgroundColor3=Color3.fromRGB(23,33,52)
for index=1,3 do
    local layer=new("Frame",{Size=UDim2.fromOffset(18,12),Position=UDim2.fromOffset(12,8+index*5),
        BackgroundColor3=Color3.fromRGB(31+index*10,52+index*15,94+index*25),BorderSizePixel=0,Rotation=-18},logo)
    round(layer,3)
end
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
        tabButtons[name].TextColor3=name==key and C.text or C.muted
    end
    local tab=tabButtons[key]
    if tab and tab.AbsolutePosition and nav.AbsolutePosition then
        nav.CanvasPosition=Vector2.new(math.max(0,(nav.CanvasPosition and nav.CanvasPosition.X or 0)+tab.AbsolutePosition.X-nav.AbsolutePosition.X),0)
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
    local f=new("Frame",{Size=UDim2.new(1,0,0,height or 96),BackgroundColor3=C.card,
        BorderSizePixel=0,LayoutOrder=orders[page]},pages[page])
    round(f,10) icon(key,f,UDim2.fromOffset(12,14),22)
    local heading=text(name,f,UDim2.new(1,-150,0,44),UDim2.fromOffset(44,4),17)
    heading.Font=Enum.Font.SourceSansSemibold
    local desc=text(description,f,UDim2.new(1,-150,0,40),UDim2.fromOffset(44,48),13)
    desc.TextColor3=C.muted
    return f,heading,desc
end
local function paint(b,on)
    b.Text=on and "เปิด" or "ปิด"
    b.BackgroundColor3=on and C.accent or Color3.fromRGB(32,40,54)
    b.TextColor3=C.text
end
local function set(name,value)
    local f=assert(features[name],"ไม่มีฟีเจอร์")
    if value and selectorActive then notify("เลือกแมพหรือเปิด Universal ก่อน") return false end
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
    local f,h,d=card(page,name,description,iconKey,128)
    h.Size=UDim2.new(1,-56,0,36) d.Size=UDim2.new(1,-56,0,38) d.Position=UDim2.fromOffset(44,38)
    local minus=button("−",f,UDim2.fromOffset(44,44),UDim2.fromOffset(44,76))
    local input=new("TextBox",{Position=UDim2.fromOffset(94,76),Size=UDim2.fromOffset(86,44),
        BackgroundColor3=Color3.fromRGB(35,47,65),TextColor3=C.text,BorderSizePixel=0,
        Font=Enum.Font.SourceSans,TextSize=18,ClearTextOnFocus=false,RichText=false},f)
    round(input)
    local plus=button("+",f,UDim2.fromOffset(44,44),UDim2.fromOffset(186,76))
    local function refresh() input.Text=string.format("%g",config[key])..(suffix or "") end
    local function assign(value)
        if movementNumbers[key] and finite(value) and value>bounds[key][2] then
            notify("ค่าเกินช่วงตัวเลขที่ระบบรองรับ") refresh() return
        end
        if finite(value) then
            value=math.clamp(value,bounds[key][1],bounds[key][2])
            if key=="slot" or key=="espColor" or key=="rejoinAttempts" then value=math.floor(value) end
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
local gameGui
pcall(function() gameGui=game:GetService("GuiService") end)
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
local palette={Color3.fromRGB(73,218,184),Color3.fromRGB(255,185,75),Color3.fromRGB(126,166,255),Color3.fromRGB(245,128,181)}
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
number("settings","buttonScale","ขนาดปุ่มลอย","ปรับขนาดปุ่มเมนูและขึ้นลง","size",.1,"x")
local arrangeButton
arrangeButton=action("settings","จัดตำแหน่งปุ่มลอย","กดจัดวางแล้วลากปุ่ม กดเสร็จเมื่อจัดเรียบร้อย","layout","จัดวาง",function()
    dragMode=not dragMode
    menu.Visible=dragMode or not panel.Visible
    up.Visible=dragMode or state.fly down.Visible=dragMode or state.fly
    arrangeButton.Text=dragMode and "เสร็จ" or "จัดวาง"
    notify(dragMode and "ลากปุ่มเมนู ขึ้น ลง • กดเสร็จเมื่อจัดเรียบร้อย" or "จัดตำแหน่งเสร็จแล้ว • กดบันทึกเพื่อเก็บค่า")
end)
action("settings","คืนค่าทุกฟีเจอร์","ปิดสวิตช์ทั้งหมดและคืนค่าที่แก้","reset","คืนค่า",resetFeatures)
action("settings","ค่าเริ่มต้น","ปิดระบบและคืนค่าปรับ รวมจุดหมายในหน่วยความจำ","trash","คืนค่า",function()
    resetFeatures()
    for k,v in pairs(defaults) do config[k]=v end
    config.waypoints={} refresh() clampPanel() positionFloats()
    notify("คืนค่าเริ่มต้นแล้ว • กดบันทึกหากต้องการเขียนทับไฟล์เดิม")
end)
local overlay=new("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=C.bg,BorderSizePixel=0,Visible=false,ZIndex=10},panel)
round(overlay,14)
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
        "\nอัปเดต: ออกแบบ UI ใหม่และแสดงเฉพาะแมพที่รองรับ"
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
        entry=extension,placeId=game.PlaceId,universeId=game.GameId,current=true,ready=moduleReady(extension)}
    local records={}
    if current.ready then table.insert(records,current) end
    local universal={id="universal",name="Universal",base=true,ready=true,
        description="ระบบพื้นฐานร่วม ใช้กับแมพที่กำลังเล่น"}
    for id,item in pairs(registry.Places or {}) do
        if validPlace(id) and id~=game.PlaceId and moduleReady(item) and #records<200 then
            table.insert(records,{id="place:"..id,name=tostring(item.Name or "แมพ #"..id),
                placeId=id,universeId=validPlace(item.UniverseId) and item.UniverseId or nil,entry=item,ready=true})
        end
    end
    for id,item in pairs(registry.Universes or {}) do
        if validPlace(id) and id~=game.GameId and moduleReady(item) and #records<200 then
            table.insert(records,{id="universe:"..id,name=tostring(item.Name or "จักรวาล #"..id),
                placeId=validPlace(item.PlaceId) and item.PlaceId or nil,universeId=id,entry=item,ready=true})
        end
    end
    local banner=new("Frame",{Name="CurrentMapContext",Size=UDim2.new(1,0,0,80),
        BackgroundColor3=C.card,BorderSizePixel=0,LayoutOrder=1},scroll)
    round(banner,10)
    local currentIcon=new("ImageLabel",{Position=UDim2.fromOffset(12,12),Size=UDim2.fromOffset(56,56),
        BackgroundColor3=Color3.fromRGB(32,40,54),BorderSizePixel=0,ScaleType=Enum.ScaleType.Crop,
        Image="rbxthumb://type=GameIcon&id="..game.GameId.."&w=150&h=150"},banner)
    round(currentIcon,8)
    local currentName=text("กำลังเล่น: "..current.name,banner,UDim2.new(1,-94,0,32),UDim2.fromOffset(80,8),16)
    currentName.Font=Enum.Font.SourceSansSemibold currentName.TextTruncate=Enum.TextTruncate.AtEnd
    currentName.TextWrapped=false
    local currentState=text(current.ready and "มีระบบเฉพาะพร้อมใช้งาน" or "แมพนี้ยังไม่มีระบบเฉพาะ",banner,
        UDim2.new(1,-94,0,28),UDim2.fromOffset(80,42),14)
    currentState.TextColor3=C.muted
    local currentLaunch=button("เปิดแมพนี้",banner,UDim2.fromOffset(136,44),UDim2.new(1,-148,.5,-22))
    currentLaunch.Name="LaunchCurrentMap" currentLaunch.Visible=current.ready
    currentLaunch.BackgroundColor3=C.accent currentLaunch.TextColor3=C.text
    local hero=new("Frame",{Name="UniversalEntry",Size=UDim2.new(1,0,0,164),
        BackgroundColor3=Color3.fromRGB(19,29,48),BorderSizePixel=0,LayoutOrder=2},scroll)
    round(hero,12)
    new("UIStroke",{Color=Color3.fromRGB(43,62,94),Thickness=1},hero)
    local heroHeading=text("ระบบพื้นฐาน Universal",hero,UDim2.new(1,-176,0,34),UDim2.fromOffset(20,10),23)
    heroHeading.Font=Enum.Font.SourceSansSemibold
    local heroDescription=text("การเคลื่อนที่ · ตำแหน่ง · ESP · เซิร์ฟเวอร์",hero,
        UDim2.new(1,-176,0,46),UDim2.fromOffset(20,46),15)
    heroDescription.TextColor3=C.muted
    local universalLaunch=button("เปิด Universal",hero,UDim2.fromOffset(170,44),UDim2.fromOffset(20,108))
    universalLaunch.Name="LaunchUniversal" universalLaunch.BackgroundColor3=C.accent universalLaunch.TextColor3=C.text
    local illustration=new("Frame",{Position=UDim2.new(1,-146,0,20),Size=UDim2.fromOffset(118,118),
        BackgroundTransparency=1},hero)
    for index=1,3 do
        local square=new("Frame",{Position=UDim2.fromOffset(24,12+index*17),Size=UDim2.fromOffset(66,38),
            Rotation=-18,BackgroundColor3=Color3.fromRGB(22+index*8,40+index*13,72+index*23),
            BackgroundTransparency=.2,BorderSizePixel=0},illustration)
        round(square,7) new("UIStroke",{Color=Color3.fromRGB(65,88,131),Transparency=.3},square)
    end
    local sectionHeading=text("แมพที่รองรับ  /  "..#records,scroll,UDim2.new(1,0,0,32),UDim2.new(),18)
    sectionHeading.Font=Enum.Font.SourceSansSemibold sectionHeading.LayoutOrder=3
    local search=new("TextBox",{Name="MapSearch",Size=UDim2.new(1,0,0,44),Text="",PlaceholderText="ค้นหาแมพที่รองรับ",
        PlaceholderColor3=C.muted,ClearTextOnFocus=false,BackgroundColor3=C.card,TextColor3=C.text,
        Font=Enum.Font.SourceSans,TextSize=16,BorderSizePixel=0,RichText=false,LayoutOrder=4},scroll)
    round(search,8)
    local filterRow=new("Frame",{Size=UDim2.new(1,0,0,44),BackgroundTransparency=1,LayoutOrder=5},scroll)
    new("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6)},filterRow)
    search.Visible=#records>0 filterRow.Visible=#records>0
    local filter="all"
    local filterButtons={}
    local grid=new("Frame",{Name="MapGrid",Size=UDim2.new(1,0,0,0),BackgroundTransparency=1,LayoutOrder=6},scroll)
    local gridLayout=new("UIGridLayout",{CellPadding=UDim2.fromOffset(12,12),SortOrder=Enum.SortOrder.LayoutOrder},grid)
    local empty=text(#records==0 and "ยังไม่มีระบบเฉพาะแมพพร้อมใช้งาน\nใช้ระบบพื้นฐานด้านบนได้ทันที" or "ไม่พบแมพในรายการนี้",
        scroll,UDim2.new(1,0,0,72),UDim2.new(),16)
    empty.Name="MapEmptyState" empty.LayoutOrder=7 empty.Visible=false empty.TextColor3=C.muted
    empty.TextXAlignment=Enum.TextXAlignment.Center
    local info=text("รวมระบบเฉพาะแมพแล้ว • ยังต้องทดสอบกับตัวรันจริง",scroll,
        UDim2.new(1,0,0,36),UDim2.new(),13)
    info.LayoutOrder=8 info.TextColor3=C.muted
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
        local wide=panel.AbsoluteSize.X>=600
        local columns=wide and 2 or 1
        illustration.Visible=wide
        banner.Size=UDim2.new(1,0,0,current.ready and not wide and 124 or 80)
        currentLaunch.Position=wide and UDim2.new(1,-148,.5,-22) or UDim2.new(1,-148,1,-52)
        heroHeading.Size=UDim2.new(1,wide and -176 or -40,0,34)
        heroDescription.Size=UDim2.new(1,wide and -176 or -40,0,46)
        currentName.Size=UDim2.new(1,current.ready and wide and -240 or -94,0,32)
        currentState.Size=UDim2.new(1,current.ready and wide and -240 or -94,0,28)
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
        proxy.IsMenuOpen=function() return panel.Visible end
        proxy.New=new proxy.Button=button
        proxy.Guard=function(fn,...) if scope.alive and not dead then return guarded(fn,...) end end
        proxy.AddCard=function(page,name,desc,key,height)
            assert(scope.alive,"โมดูลถูกปิดแล้ว")
            local f,h,d=card(page,name,desc,key,height) table.insert(scope.frames,f) return f,h,d
        end
        proxy.FeatureControl=function(id) local b=features[id].button return b.Parent,b end
        proxy.FeatureValue=function(id) return state[id]==true end
        proxy.InitializeFeature=function(id,value)
            -- Passive defaults need initialization even while the selector is open.
            state[id]=value features[id].callback(value) paint(features[id].button,value)
        end
        proxy.SelectPage=selectTab
        proxy.SetPageVisible=function(key,value)
            if tabButtons[key] then tabButtons[key].Visible=value end
            if not value and pages[key] then pages[key].Visible=false end
        end
        local ok,err=pcall(item.Start,proxy)
        if not ok or not scope.alive or dead then
            stopModule()
            if not ok then notify("เปิดโมดูลแมพไม่สำเร็จ: "..tostring(err)) end
            return false
        end
        scope.primaryPage=proxy.PrimaryPage or scope.pages[1]
        return true
    end
    local function openCore(record)
        resetFeatures() stopModule()
        local item=(record and record.ready and not record.base) and record.entry or nil
        if item and not startModule(item) then return false end
        activeMapName=item and record.name or "ฐานทั่วไป"
        selectorActive=false root.Visible=false detail.Visible=false nav.Visible=true
        title.Text="ศูนย์ควบคุม" sub.Text=activeMapName.." • รุ่น "..VERSION
        selectTab(moduleScope and moduleScope.primaryPage or "move") clampPanel() positionFloats()
        recent(record and record.id or "universal")
        notify("เปิด "..activeMapName.." แล้ว • ระบบอัตโนมัติเริ่มปิด")
        return true
    end
    local render
    local function showSelector()
        if dead then return end
        resetFeatures() stopModule()
        selectorActive=true root.Visible=true detail.Visible=false nav.Visible=false
        activeMapName="ยังไม่ได้เลือก"
        for _,page in pairs(pages) do page.Visible=false end
        up.Visible=false down.Visible=false
        dragMode=false
        title.Text="เลือกแมพ" sub.Text="สคริปต์เดียว • รุ่น "..VERSION
        render() clampPanel()
        notify("เลือกแมพที่รองรับ หรือเปิดระบบพื้นฐาน Universal")
    end
    local function showDetail(record)
        selectedRecord=record detail.Visible=true
        detailTitle.Text=record.name
        local statusText=record.base and "ระบบพื้นฐานพร้อมใช้" or
            (record.entry and record.entry.TestStatus or (record.ready and "รวมระบบแล้ว" or "ระบบเฉพาะยังไม่พร้อม"))
        detailBody.Text=statusText.."\nเวอร์ชัน: "..tostring(record.entry and record.entry.Version or "ยังไม่ระบุ")..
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
            round(f,10) table.insert(cards,f)
            local imageFrame=new("Frame",{Position=UDim2.fromOffset(10,10),Size=UDim2.new(1,-20,0,92),
                BackgroundColor3=Color3.fromRGB(27,35,49),BorderSizePixel=0,ClipsDescendants=true},f)
            round(imageFrame,8)
            icon("layout",imageFrame,UDim2.new(.5,-15,.5,-15),30)
            local image
            if record.entry and type(record.entry.Thumbnail)=="string" and record.entry.Thumbnail~="" then
                image=record.entry.Thumbnail
            elseif record.universeId then
                image="rbxthumb://type=GameIcon&id="..record.universeId.."&w=150&h=150"
            elseif record.placeId then
                image="rbxthumb://type=Asset&id="..record.placeId.."&w=420&h=420"
            end
            if image then
                new("ImageLabel",{Name="MapImage_"..record.id,Size=UDim2.fromScale(1,1),
                    BackgroundTransparency=1,Image=image,ScaleType=Enum.ScaleType.Crop},imageFrame)
            end
            local heading=text(record.name,f,UDim2.new(1,-20,0,42),UDim2.fromOffset(10,106),18)
            heading.Font=Enum.Font.SourceSansSemibold heading.TextTruncate=Enum.TextTruncate.AtEnd
            local stateText=record.base and "ระบบพื้นฐาน • พร้อมใช้" or
                (record.current and (record.ready and "แมพปัจจุบัน • รวมระบบแล้ว" or "แมพปัจจุบัน • ฐานทั่วไป") or
                (record.entry and record.entry.TestStatus or (record.ready and "พร้อมใช้" or "กำลังพัฒนา")))
            local badge=text(stateText,f,UDim2.new(1,-20,0,28),UDim2.fromOffset(10,150),14)
            badge.TextColor3=C.muted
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
            b.BackgroundColor3=key==filter and C.accent or C.card b.TextColor3=key==filter and C.text or C.muted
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








