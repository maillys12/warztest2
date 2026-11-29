-- Developer template. Register actual PlaceId/GameId values before starting main.lua.
-- No games are falsely marked as supported; unregistered games use the shared base.
local env=(getgenv and getgenv()) or _G
env.UniversalHubRegistry={
    Places={
        -- [123456789]={
        --     Name="ชื่อแมพ",
        --     Start=function(api)
        --         api.AddPage("mygame","เฉพาะแมพ")
        --         api.AddAction("mygame","ข้อมูลแมพ","แสดงหมายเลขแมพ","info","ดู",function()
        --             api.Notify("แมพ "..api.PlaceId)
        --         end)
        --         -- api.Track(connection) / api.OnCleanup(function() ... end)
        --     end,
        -- },
    },
    Universes={},
}
-- Then run the normal loader. PlaceId matches take priority over GameId matches.
