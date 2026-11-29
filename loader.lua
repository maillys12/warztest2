-- Universal Hub | public entry point
local url="https://raw.githubusercontent.com/maillys12/warztest2/main/main.lua"
local ok,source=pcall(function() return game:HttpGet(url) end)
assert(ok,"ดาวน์โหลดสคริปต์ไม่ได้: "..tostring(source))
local chunk,err=loadstring(source,"@UniversalHub")
assert(chunk,"อ่านโค้ดไม่ได้: "..tostring(err))
return chunk()
