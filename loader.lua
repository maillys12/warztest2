-- WarZ Test public repository loader.
local url = "https://raw.githubusercontent.com/maillys12/warztest2/main/main.lua"
local ok, source = pcall(function() return game:HttpGet(url) end)
if not ok then error("WarZ Test download failed. Check URL and network: "..tostring(source)) end
local chunk, compileError = loadstring(source)
if not chunk then error("WarZ Test compile failed: "..tostring(compileError)) end
return chunk()
