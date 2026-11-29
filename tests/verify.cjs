const fs=require('fs'),assert=require('assert'),p=require('luaparse');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
const source=fs.readFileSync(require('path').join(__dirname,'../main.lua'),'utf8');
p.parse(source,{luaVersion:'5.3'});
assert(!source.includes('No Recoil')&&!source.includes('Auto Heal')&&!source.includes('970/1280'));
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(s){if(lauxlib.luaL_dostring(L,to_luastring(s))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
run(fs.readFileSync(require('path').join(__dirname,'mock.lua'),'utf8'));
run('app=(function()\n'+source+'\nend)()');
run('runUniversalTests(app)');
// Fresh load: capabilities missing must degrade to memory storage, switches stay off.
run('environment.readfile=nil; environment.writefile=nil; files={}; char,hum,root=spawnCharacter()');
run('app=(function()\n'+source+'\nend)()');
run('assert(rowButton("วิ่งเร็ว").Text=="ปิด"); app.OpenUniversal(); rowButton("บันทึกการตั้งค่า").Activated:Fire(); app.SetFeature("speed",true); tick()');
run('app=(function()\n'+source+'\nend)()');
run('assert(rowButton("วิ่งเร็ว").Text=="ปิด"); assert(hum.WalkSpeed==16); app.Destroy(); assert(activeConnections()==0)');
run('extensionStarted=false; extensionCleaned=false; environment.UniversalHubRegistry={Places={[123]={Name="Test module",Start=function(api) extensionStarted=true; api.OnCleanup(function() extensionCleaned=true end) end}},Universes={}}');
run('app=(function()\n'+source+'\nend)()');
run('assert(not extensionStarted); app.OpenCurrentMap(); assert(extensionStarted); app.ShowSelector(); assert(extensionCleaned); app.Destroy(); assert(activeConnections()==0)');
run(`
moduleStarts=0; moduleStops=0; otherStarted=false; featureEnabled=false; moduleJumps=0
environment.UniversalHubRegistry={
 Places={
  [123]={Name="Current ready",Version="1.0",Start=function(api)
    moduleStarts=moduleStarts+1
    api.AddPage("game","เฉพาะแมพ")
    api.AddToggle("game","game.test","ฟีเจอร์แมพ","ตรวจ cleanup","info",function(on) featureEnabled=on end)
    api.Track(input.JumpRequest:Connect(function() moduleJumps=moduleJumps+1 end))
    api.OnCleanup(function() moduleStops=moduleStops+1 end)
  end},
  [789]={Name="Other ready",UniverseId=987,Version="1.0",Start=function() otherStarted=true end},
  [222]={Name="Not ready",Status="development",Start=function() error("must not start") end}
 },
 Universes={[999]={Name="No place id",Start=function() otherStarted=true end}}
}
`);
run('app=(function()\n'+source+'\nend)()');
run(`
assert(moduleStarts==0)
for _,o in ipairs(objects) do
 assert(not (o.Name=="MapCard_place:222" and not o._destroyed),"development map listed as ready")
end
assert(byName("MapImage_place:123").Image=="rbxthumb://type=GameIcon&id=456&w=150&h=150")
assert(byName("MapImage_place:789").Image=="rbxthumb://type=GameIcon&id=987&w=150&h=150")
byName("FavoriteMap_place:123").Activated:Fire()
byName("MapFilter_favorites").Activated:Fire()
assert(byName("MapCard_place:123"))
byName("FavoriteMap_place:123").Activated:Fire()
assert(byName("MapEmptyState").Visible)
byName("MapFilter_all").Activated:Fire()
local search=byName("MapSearch")
search.Text="no matching map" search:GetPropertyChangedSignal("Text"):Fire()
assert(byName("MapEmptyState").Visible)
search.Text="other" search:GetPropertyChangedSignal("Text"):Fire()
assert(byName("MapCard_place:789") and not byName("MapEmptyState").Visible)
search.Text="" search:GetPropertyChangedSignal("Text"):Fire()
local before=#teleport.calls
byName("OpenMap_place:789").Activated:Fire()
assert(byName("MapDetails").Visible and #teleport.calls==before and not otherStarted)
byName("JoinSelectedMap").Activated:Fire()
assert(#teleport.calls==before+1 and teleport.calls[#teleport.calls].place==789 and not otherStarted)
byText("กลับรายการแมพ").Activated:Fire()
byName("OpenMap_universe:999").Activated:Fire()
byName("JoinSelectedMap").Activated:Fire()
assert(#teleport.calls==before+1,"guessed an unknown PlaceId")
byText("กลับรายการแมพ").Activated:Fire()
byName("LaunchCurrentMap").Activated:Fire()
assert(moduleStarts==1 and not byName("MapSelector").Visible)
assert(app.SetFeature("game.test",true) and featureEnabled)
input.JumpRequest:Fire(); assert(moduleJumps==1)
app.ShowSelector()
assert(moduleStops==1 and not featureEnabled)
byName("MapFilter_recent").Activated:Fire()
assert(byName("MapCard_place:123"))
byName("MapFilter_all").Activated:Fire()
input.JumpRequest:Fire(); assert(moduleJumps==1,"module event leaked after return")
assert(app.OpenCurrentMap() and moduleStarts==2)
app.ShowSelector(); assert(moduleStops==2)
app.OpenUniversal(); app.Destroy(); assert(activeConnections()==0)
environment.UniversalHubRegistry={Places={[123]={Name="Broken",Start=function(api)
 api.AddPage("broken","ทดสอบ")
 api.AddToggle("broken","broken.test","ทดสอบ","ทดสอบ","info",function() end)
 api.Track(input.JumpRequest:Connect(function() error("leaked") end))
 api.OnCleanup(function() brokenCleaned=true end)
 error("intentional startup failure")
end}},Universes={}}
`);
run('app=(function()\n'+source+'\nend)()');
run('assert(not app.OpenCurrentMap()); assert(brokenCleaned and byName("MapSelector").Visible); input.JumpRequest:Fire(); app.Destroy(); assert(activeConnections()==0)');
console.log('PASS: deferred modules, explicit cross-map teleport, unknown PlaceId guard, module teardown/reopen and startup failure cleanup');
console.log('PASS: Lua syntax, original-war systems removed, reload and memory-only storage');
