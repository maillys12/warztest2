const fs=require('fs'),path=require('path'),assert=require('assert'),p=require('luaparse');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
const file=process.argv[2]||path.join(__dirname,'../loader.lua');
const source=fs.readFileSync(file,'utf8');
p.parse(source,{luaVersion:'5.3'});
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function run(s){if(lauxlib.luaL_dostring(L,to_luastring(s))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));}
run(`
loadstring=load
executions=0 destroyed=0 calls={} head=string.rep("a",40) failure=nil uuid=0
environment={}
getgenv=function() return environment end
local sources={}
sources[string.rep("a",40)]='local VERSION="3.1.3"; executions=executions+1; return {Version=VERSION}'
sources[string.rep("b",40)]='local VERSION="3.1.4"; executions=executions+1; return {Version=VERSION}'
Http={}
function Http:GenerateGUID() uuid=uuid+1 return "unique-"..uuid end
function Http:JSONDecode(body)
    if failure=="bad-head" then return {sha="invalid"} end
    assert(body:sub(1,5)=="head:")
    return {sha=body:sub(6)}
end
function response(url)
    assert(url:find("nocache=unique-",1,true),"missing unique URL")
    table.insert(calls,url)
    if failure=="http" then error("network unavailable") end
    if url:find("api.github.com",1,true) then return "head:"..head end
    local sha=url:match("/warztest2/(%x+)/main.lua")
    assert(sha and sources[sha],"not immutable commit URL")
    if failure=="compile" then return 'local VERSION="3.1.3"; !!!' end
    if failure=="version" then
        return 'local VERSION="3.1.3"; return {Version="old",Destroy=function() destroyed=destroyed+1 end}'
    end
    return sources[sha]
end
game={}
function game:GetService(name) assert(name=="HttpService") return Http end
function game:HttpGet(url,noCache) assert(noCache==true) return response(url) end
function requestImpl(options)
    assert(options.Headers["Cache-Control"]=="no-cache, no-store")
    assert(options.Method=="GET")
    if failure=="status" then return {StatusCode=429,Body="rate limit"} end
    return {StatusCode=200,Body=response(options.Url)}
end
environment.request=requestImpl
print=function() end
`);
const wrapped='(function()\n'+source+'\nend)()';
run('result='+wrapped);
run('assert(result.Version=="3.1.3"); assert(result.Commit==head); assert(executions==1)');
run('head=string.rep("b",40)');
run('result='+wrapped);
run('assert(result.Version=="3.1.4" and result.Commit==head); assert(executions==2); assert(calls[1]~=calls[3])');
run('environment.request=nil');
run('result='+wrapped);
run('assert(result.Version=="3.1.4"); assert(executions==3)');
for(const failure of ['status','http','bad-head','compile','version']){
  run('environment.request=requestImpl; failure='+JSON.stringify(failure));
  run('local before=executions; local previous=environment.UniversalHubBuildInfo; local ok=pcall(function() return '+wrapped+' end); assert(not ok); assert(executions==before); assert(environment.UniversalHubBuildInfo==previous)');
}
run('assert(destroyed==1)');
console.log('PASS: fresh HEAD each run, unique URLs, immutable source, request headers and HttpGet fallback');
console.log('PASS: HTTP failure/429, invalid SHA, compile errors and version mismatch never fall back to old code');
