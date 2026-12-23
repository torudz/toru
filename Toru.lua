local hub = "https://raw.githubusercontent.com/torudz/toru/refs/heads/main/"
local routes = {
    games = { [10775182046] = hub .. "Toru_TAS.lua" },
    places = {
        [129081220403721] = hub .. "Toru_TAS.lua",
        [123969755970816] = hub .. "Toru_AE.lua",
        [6839171747] = hub .. "Door.lua",
    },
}

local address = routes.games[game.GameId] or routes.places[game.PlaceId]
if not address then return end

for attempt = 1, 3 do
    local fetched, body = pcall(function() return game:HttpGet(address) end)
    if fetched and type(body) == "string" and body ~= "" then
        local launch, message = loadstring(body)
        assert(launch, message)
        return launch()
    end
    if attempt < 3 then task.wait(0.5) end
end
warn("[Toru] The script could not be downloaded. Please try again.")
