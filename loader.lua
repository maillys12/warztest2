-- Universal Hub fresh loader: resolve HEAD, then fetch immutable source.
local Http=game:GetService("HttpService")
local env=(getgenv and getgenv()) or _G
local requestFn=env.request or request or env.http_request or http_request
if type(requestFn)~="function" and syn then requestFn=syn.request end
local function fresh(url)
    local separator=url:find("?",1,true) and "&" or "?"
    url=url..separator.."nocache="..Http:GenerateGUID(false)
    if type(requestFn)=="function" then
        local response=requestFn({Url=url,Method="GET",Headers={
            ["Cache-Control"]="no-cache, no-store",["Pragma"]="no-cache",
            ["Accept"]="application/vnd.github+json",["User-Agent"]="UniversalHub-Loader"}})
        assert(type(response)=="table","ตัวรันส่งผลดาวน์โหลดไม่ถูกต้อง")
        local status=response.StatusCode or response.status_code
        local body=response.Body or response.body
        assert(status==200,"ดาวน์โหลดข้อมูลล่าสุดไม่ได้ HTTP "..tostring(status).." • กรุณาลองใหม่")
        assert(type(body)=="string" and #body>0,"ได้รับไฟล์ว่าง")
        return body
    end
    -- The unique URL also handles runtimes that ignore HttpGet's cache flag.
    local body=game:HttpGet(url,true)
    assert(type(body)=="string" and #body>0,"ได้รับไฟล์ว่าง")
    return body
end
local ok,metadata=pcall(function()
    return Http:JSONDecode(fresh("https://api.github.com/repos/maillys12/warztest2/commits/main"))
end)
assert(ok,"ตรวจรุ่นล่าสุดไม่ได้: "..tostring(metadata).." • ไม่โหลดไฟล์เก่าแทน")
local sha=type(metadata)=="table" and metadata.sha
assert(type(sha)=="string" and #sha==40 and sha:match("^%x+$"),"หมายเลข commit ล่าสุดไม่ถูกต้อง")
local downloadOK,source=pcall(fresh,"https://raw.githubusercontent.com/maillys12/warztest2/"..sha.."/main.lua")
assert(downloadOK,"โหลดไฟล์ของ commit ล่าสุดไม่ได้: "..tostring(source))
local version=source:match('local%s+VERSION%s*=%s*"([^"]+)"')
assert(version,"ไฟล์ล่าสุดไม่มีข้อมูลรุ่น")
local chunk,compileError=loadstring(source,"@UniversalHub/"..sha)
assert(chunk,"โค้ดล่าสุดอ่านไม่ได้: "..tostring(compileError))
local previousInfo=env.UniversalHubBuildInfo
local info={Commit=sha,Version=version,LoadedAt=os.date("!%Y-%m-%d %H:%M:%S UTC")}
env.UniversalHubBuildInfo=info
local runOK,api=pcall(chunk)
if not runOK then
    env.UniversalHubBuildInfo=previousInfo
    error("เริ่มสคริปต์ล่าสุดไม่ได้: "..tostring(api))
end
if type(api)~="table" or api.Version~=version then
    if type(api)=="table" and type(api.Destroy)=="function" then pcall(api.Destroy) end
    env.UniversalHubBuildInfo=previousInfo
    error("รุ่นที่เริ่มทำงานไม่ตรงกับไฟล์ที่ดาวน์โหลด")
end
api.Commit=sha
api.LoadedAt=info.LoadedAt
print("[Universal Hub] รุ่น "..version.." • commit "..sha:sub(1,7).." • "..info.LoadedAt)
return api
