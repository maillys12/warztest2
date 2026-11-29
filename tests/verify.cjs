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
run('assert(rowButton("วิ่งเร็ว").Text=="ปิด"); rowButton("บันทึกการตั้งค่า").Activated:Fire(); app.SetFeature("speed",true); tick()');
run('app=(function()\n'+source+'\nend)()');
run('assert(rowButton("วิ่งเร็ว").Text=="ปิด"); assert(hum.WalkSpeed==16); app.Destroy(); assert(activeConnections()==0)');
run('extensionStarted=false; extensionCleaned=false; environment.UniversalHubRegistry={Places={[123]={Name="Test module",Start=function(api) extensionStarted=true; api.OnCleanup(function() extensionCleaned=true end) end}},Universes={}}');
run('app=(function()\n'+source+'\nend)()');
run('assert(extensionStarted); app.Destroy(); assert(extensionCleaned); assert(activeConnections()==0)');
console.log('PASS: Lua syntax, original-war systems removed, reload and memory-only storage');
