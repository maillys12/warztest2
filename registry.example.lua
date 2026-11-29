-- Developer template: define real map modules before invoking the shared loader.
local env=(getgenv and getgenv()) or _G
env.UniversalHubRegistry={
    Places={
        -- [123456789]={
        --     Name="ชื่อแมพ",
        --     Version="1.0.0",
        --     Description="ฟีเจอร์ที่ทำงานจริงของแมพนี้",
        --     Status="ready", -- development / planned / disabled are not ready
        --     Thumbnail="rbxassetid://YOUR_IMAGE", -- optional; otherwise use Roblox GameIcon
        --     Start=function(api)
        --         api.AddPage("mygame","เฉพาะแมพ")
        --         api.AddAction("mygame","ข้อมูลแมพ","แสดงหมายเลขแมพ","info","ดู",function()
        --             api.Notify("แมพ "..api.PlaceId)
        --         end)
        --         -- api.Track(connection) / api.OnCleanup(function() ... end)
        --     end,
        -- },
    },
    Universes={
        -- [123456789]={Name="ชื่อจักรวาล",PlaceId=987654321,Version="1.0.0",Start=function(api) ... end},
        -- A real target PlaceId is required to join another universe.
    },
}
-- The shared selector lists registered entries. Start runs only after selecting
-- this current map; other-map cards show details and require an explicit join.
-- Missing modules use Universal, without claiming game-specific support.
