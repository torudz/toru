-- Usagi Auto Fruit (Blox Fruits)
-- Hướng dẫn chỉnh setting trước khi chạy (bên ngoài qua getgenv().Config hoặc sửa trực tiếp bảng CONFIG bên dưới, không phân biệt hoa/thường):
--   getgenv().Config = {
--       MinPickRarity = 1,                           -- 0..4 hoặc chữ: "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythical" (dùng khi PickFruits = { "ALL" })
--       PickFruits    = { "ALL" },                   -- { "ALL" }, hoặc theo Rarity: { "Rare+" } / { "Legendary", "Mythical" } / { "GOOD" }, hoặc tên trái: { "Buddha", "Portal" }
--       KeepFruits    = { "GOOD" },                  -- Giữ server khi đầy kho: { "GOOD" } (>=1M / Rarity>=3) | { "Mythical" } | { "Rare+" } | { "Buddha", "Kitsune" } | { "ALL" } | {} (tắt)
--       AutoStoreAll  = true,                        -- true: tự cất mọi trái nhặt được vào rương | false: tắt tự cất
--       FixLag        = true,                        -- true: tắt bóng, sóng nước, hiệu ứng map nặng | false: giữ đồ họa gốc
--       WebhookUrl    = "https://discord.com/...",   -- Link Discord Webhook báo @everyone (để "" nếu muốn tắt)
--       ReloadUrl     = "https://raw.githubusercontent.com/torudz/toru/refs/heads/main/Usagi_AF_BF.lua", -- Link tự chạy lại khi đổi server (để "" nếu dùng file local)
--   }
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/torudz/toru/refs/heads/main/Usagi_AF_BF.lua"))()
local CONFIG = {
	-- Mức độ hiếm tối thiểu để bay tới nhặt (chỉ dùng khi PickFruits = { "ALL" }):
	--   0 = Nhặt tất cả (kể cả Rocket, Spin...)
	--   1 = Bỏ Common (Rocket, Spin, Blade, Spring, Bomb, Smoke, Spike) -> nhặt từ Flame trở lên
	--   2 = Chỉ nhặt Rare+ (từ Light $650k trở lên)
	--   3 = Chỉ nhặt Legendary / Mythical (từ Quake $1M trở lên)
	--   4 = Chỉ nhặt Mythical (từ Gravity $2.5M trở lên)
	MinPickRarity = 1,

	-- Danh sách trái cho phép bay tới nhặt (hỗ trợ cả tên Rarity lẫn tên trái):
	--   { "ALL" } = nhặt mọi trái đạt mức MinPickRarity ở trên
	--   Theo độ hiếm: { "Common" }, { "Uncommon" }, { "Rare" }, { "Legendary" }, { "Mythical" }, { "GOOD" }
	--     hoặc thêm dấu + để lấy từ mức đó trở lên: { "Uncommon+" }, { "Rare+" }, { "Legendary+" }
	--   Kết hợp tên trái + độ hiếm, VD: { "Legendary+", "Buddha", "Portal" }
	PickFruits = { "ALL" },

	-- Trái muốn GIỮ SERVER LẠI nếu nhặt được mà không cất vào rương được (hỗ trợ cả Rarity + tên trái):
	--   { "GOOD" } = giữ mọi trái ngon (Legendary / Mythical, Rarity >= 3 hoặc >= $1,000,000)
	--   { "ALL" }  = giữ lại server cho mọi trái chưa cất được
	--   Theo độ hiếm / tên trái, VD: { "Mythical", "Buddha", "Portal" } hoặc { "Rare+" }
	--   {} = không giữ server nào (kho đầy vẫn hop tiếp)
	KeepFruits = { "GOOD" },

	-- Tự động cất trái trong túi vào rương (true = bật | false = tắt)
	AutoStoreAll = true,

	-- Giảm lag khi treo farm (true = tắt bóng, sóng nước, hiệu ứng nặng | false = tắt)
	FixLag = true,

	-- Discord Webhook gửi @everyone khi cất trái xong hoặc đang giữ trái đầy kho (để "" để tắt)
	WebhookUrl = "https://discord.com/api/webhooks/1587503771842379990/ZwRPGXfojK2J5L8jSMvIz5p-bfLjfXwr3FNHvmNVaCDaz06pyVLnFiuxbxw3dPiZoLbd",

	-- Link raw tự tải lại script khi đổi server (để "" nếu chỉ dùng file Auto Fruit.lua trong Workspace)
	ReloadUrl = "https://raw.githubusercontent.com/torudz/toru/refs/heads/main/Usagi_AF_BF.lua",
}

local RARITY_NAME_MAP = {
	common = 0,
	uncommon = 1,
	rare = 2,
	legendary = 3,
	mythical = 4,
	mythic = 4,
}

local CONFIG_KEY_MAP = {}
for k in pairs(CONFIG) do
	CONFIG_KEY_MAP[k:lower()] = k
end

local function parseRarityNumber(v)
	if type(v) == "number" then return v end
	if type(v) ~= "string" then return nil end
	local n = tonumber(v)
	if n then return n end
	local s = v:lower():gsub("%s*[Ff]ruit%s*$", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%+$", "")
	return RARITY_NAME_MAP[s]
end

local function applyConfigOverride(src)
	if type(src) ~= "table" then return end
	for k, v in pairs(src) do
		local canon = CONFIG_KEY_MAP[tostring(k):lower()]
		if canon ~= nil then
			if canon == "MinPickRarity" then
				local r = parseRarityNumber(v)
				if r ~= nil then CONFIG[canon] = r end
			elseif (canon == "PickFruits" or canon == "KeepFruits") and type(v) == "string" then
				CONFIG[canon] = { v }
			elseif type(v) == type(CONFIG[canon]) then
				CONFIG[canon] = v
			end
		end
	end
end

local function applyConfigFromEnv(env)
	if type(env) ~= "table" then return end
	for _, key in ipairs({ "Config", "config", "CONFIG", "AutoFruitConfig", "autofruitconfig", "AUTOFRUITCONFIG" }) do
		if type(env[key]) == "table" then
			applyConfigOverride(env[key])
		end
	end
end

if getgenv then
	applyConfigFromEnv(getgenv())
end
applyConfigFromEnv(_G)

local _reloadCfg = getgenv and getgenv()._AutoFruitReloadConfig
if getgenv then
	getgenv()._AutoFruitReloadConfig = nil
end
applyConfigOverride(_reloadCfg)

if type(_G.__AutoFruitCleanup) == "function" then
	pcall(_G.__AutoFruitCleanup)
end

local runId = {}
_G.__AutoFruitRunId = runId

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local Lighting = game:GetService("Lighting")
local plr = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CommF = Remotes:WaitForChild("CommF_")
local RequestGateway = Remotes:FindFirstChild("RequestGateway")

local sea1 = game.PlaceId == 2753915549 or game.PlaceId == 85211729168715
local sea2 = game.PlaceId == 4442272183 or game.PlaceId == 79091703265657
local sea3 = game.PlaceId == 7449423635 or game.PlaceId == 100117331123089

local BASE_TWEEN_SPEED = 190
local BASE_WALKSPEED = 36
local HOP_WAIT_SECONDS = 2.5
local JOINED_SERVERS_FILE = "AutoFruit_JoinedServers.json"
local SERVER_REJOIN_COOLDOWN_SEC = 30 * 60

local alive = true
local paused = false
local activeTween = nil
local lastTweenPos = nil
local lastTweenSpeed = nil
local isTweening = false
local conns = {}
local espMarks = {}
local knownTargetCf = {}
local storeSkip = setmetatable({}, { __mode = "k" })
local webhookSentProtected = setmetatable({}, { __mode = "k" })
local portalCooldownUntil = 0
local entranceCooldownUntil = 0
local lastSpeedEquipCheck = 0
local currentAccName = "Không"
local hasSpeedAcc = false
local currentSpeed = BASE_TWEEN_SPEED
local storedCount = 0
local hopAttempts = 0
local startedAt = os.time()
local islandGui = nil
local waterWalkPart = nil
local bagDirty = true
local hasPortalCached = false
local charBaseParts = {}
local waterCheckAcc = 0
local updateUiStatus = function() end

local function trackConn(c)
	table.insert(conns, c)
	return c
end

local function isCurrentRun()
	return alive and _G.__AutoFruitRunId == runId
end

local function autoJoinTeam()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	if not plr.Team or plr.Team.Name == "Neutral" then
		pcall(function()
			CommF:InvokeServer("SetTeam", "Pirates")
		end)
	end
end

local function clearBodyClip()
	isTweening = false
	lastTweenPos = nil
	lastTweenSpeed = nil
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if hrp then
		local bv = hrp:FindFirstChild("AutoFruitBodyClip")
		if bv then bv:Destroy() end
	end
end

local function clearEsp()
	for anchor, bb in pairs(espMarks) do
		if bb and bb.Parent then
			pcall(function() bb:Destroy() end)
		end
		espMarks[anchor] = nil
	end
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj.Name == "AutoFruitESP" or obj.Name == "AutoFruitHL" then
			pcall(function() obj:Destroy() end)
		end
	end
end

-- Gateway [C] Portal resolver & hook
local GATEWAY_ALIASES = {
	["Starter Island"] = "Pirate Starter",
	["Starter Marine"] = "Marine Starter",
	["Volcano"] = "Magma Village",
	["Underwater"] = "Underwater City",
	["Fountain"] = "Fountain City",
	["Colosseum1"] = "Colosseum",
	["Christmas Land"] = "North Pole",
	["Snow Mountain"] = "Snow Mountain",
	["Castle On The Sea"] = "Castle on the Sea",
	["Sea Castle"] = "Castle on the Sea",
}

local function resolveGatewayPos(key)
	if type(key) ~= "string" then
		return nil
	end
	local wo = workspace:FindFirstChild("_WorldOrigin")
	local locs = wo and wo:FindFirstChild("Locations")
	if locs then
		if key == "Upper Sky" or key == "Sky" then
			for _, c in ipairs(locs:GetChildren()) do
				if c:IsA("BasePart") and c.Name == "Skylands" then
					if key == "Upper Sky" and c.Position.Y > 3500 then
						return c.Position
					elseif key == "Sky" and c.Position.Y <= 3500 and c.Position.Y >= 500 then
						return c.Position
					end
				end
			end
		end
		local alias = GATEWAY_ALIASES[key] or key
		local locPart = locs:FindFirstChild(alias) or locs:FindFirstChild(key)
		if locPart and locPart:IsA("BasePart") then
			return locPart.Position
		end
	end
	local okMap, mapPos = pcall(function()
		local Map = require(ReplicatedStorage.Definitions.Map)
		local cur = Map.findCurrentMap()
		if cur then
			local list = Map.getIslandsByReference(cur, "Any", key)
			if list and list[1] and list[1].World and typeof(list[1].World.Position) == "Vector3" then
				return list[1].World.Position
			end
		end
		return nil
	end)
	if okMap and typeof(mapPos) == "Vector3" then
		return mapPos
	end
	return nil
end

local function pickNearestGatewayIsland(islandsTable, targetPos)
	if type(islandsTable) ~= "table" or typeof(targetPos) ~= "Vector3" then
		return false
	end
	local bestKey, bestDist = nil, math.huge
	for key, _ in pairs(islandsTable) do
		local pos = resolveGatewayPos(key)
		if pos then
			local d = (pos - targetPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestKey = key
			end
		end
	end
	return bestKey or false
end

local prevGatewayCallback = nil
if RequestGateway then
	if type(getcallbackvalue) == "function" then
		local okCb, cb = pcall(getcallbackvalue, RequestGateway, "OnClientInvoke")
		if okCb and type(cb) == "function" then
			prevGatewayCallback = cb
		end
	end
	RequestGateway.OnClientInvoke = function(arg1)
		if isCurrentRun() and typeof(_G.__AutoFruitWarpTarget) == "Vector3" then
			local picked = pickNearestGatewayIsland(arg1, _G.__AutoFruitWarpTarget)
			_G.__AutoFruitWarpDone = true
			return picked
		end
		if type(prevGatewayCallback) == "function" then
			return prevGatewayCallback(arg1)
		end
		local okGc, gc = pcall(function()
			return require(plr.PlayerGui.Main.Gateway.GatewayController)
		end)
		if okGc and gc and type(gc.LoadListAndAwaitSelection) == "function" then
			return gc.LoadListAndAwaitSelection(arg1)
		end
		return false
	end
end

_G.__AutoFruitCleanup = function()
	alive = false
	_G.__AutoFruitWarpTarget = nil
	_G.__AutoFruitWarpDone = false
	clearBodyClip()
	clearEsp()
	table.clear(knownTargetCf)
	table.clear(storeSkip)
	table.clear(webhookSentProtected)
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	if islandGui and islandGui.Parent then
		pcall(function() islandGui:Destroy() end)
	end
	islandGui = nil
	if waterWalkPart and waterWalkPart.Parent then
		pcall(function() waterWalkPart:Destroy() end)
	end
	waterWalkPart = nil
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj.Name == "AutoFruitWaterWalk" then
			pcall(function() obj:Destroy() end)
		end
	end
	if RequestGateway then
		pcall(function()
			if type(prevGatewayCallback) == "function" then
				RequestGateway.OnClientInvoke = prevGatewayCallback
			else
				RequestGateway.OnClientInvoke = function(arg1)
					local gc = require(plr.PlayerGui.Main.Gateway.GatewayController)
					return gc.LoadListAndAwaitSelection(arg1)
				end
			end
		end)
	end
end

local function findPortalTool()
	local ch = plr.Character
	local bp = plr:FindFirstChild("Backpack")
	for _, root in ipairs({ ch, bp }) do
		if root then
			for _, t in ipairs(root:GetChildren()) do
				if t:IsA("Tool") and (t.Name == "Portal-Portal" or (t.ToolTip == "Blox Fruit" and string.find(t.Name, "Portal"))) then
					return t
				end
			end
		end
	end
	return nil
end

local function tryPortalWarp(targetPos)
	if typeof(targetPos) ~= "Vector3" or os.clock() < portalCooldownUntil then
		return false
	end
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum and hum.Health > 0) or (targetPos - hrp.Position).Magnitude < 900 then
		return false
	end
	local tool = findPortalTool()
	if not tool or tool:GetAttribute("DisabledSkillC") == true then
		return false
	end

	clearBodyClip()
	if tool.Parent ~= ch then
		pcall(function() hum:EquipTool(tool) end)
		task.wait(0.12)
	end
	if not isCurrentRun() then return false end

	portalCooldownUntil = os.clock() + 4
	_G.__AutoFruitWarpTarget = targetPos
	_G.__AutoFruitWarpDone = false

	pcall(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.C, false, game)
		task.wait(0.06)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.C, false, game)
	end)

	local waitEnd = os.clock() + 1.0
	while isCurrentRun() and not _G.__AutoFruitWarpDone and os.clock() < waitEnd do
		task.wait(0.05)
	end
	local warped = _G.__AutoFruitWarpDone == true
	_G.__AutoFruitWarpTarget = nil
	if warped then
		task.wait(0.45)
	end
	return warped
end

local function tryRequestEntrance(targetPos)
	if typeof(targetPos) ~= "Vector3" or os.clock() < entranceCooldownUntil then
		return false
	end
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end

	local myPos = hrp.Position
	local curDist = (targetPos - myPos).Magnitude
	if curDist < 1000 then
		return false
	end

	local points
	if sea1 then
		if myPos.X < 50000 and targetPos.X > 50000 then
			points = { Vector3.new(61165.19140625, 0.18704631924629211, 1897.379150390625) }
		elseif myPos.X > 50000 and targetPos.X < 50000 then
			points = { Vector3.new(3864.688, 5.374, -1926.214) }
		elseif myPos.Y <= 3500 and targetPos.Y > 3500 then
			points = { Vector3.new(-7894.61767578125, 5547.1416015625, -380.29119873046875) }
		elseif myPos.Y > 3500 and targetPos.Y <= 3500 then
			points = { Vector3.new(-4607.82275390625, 872.5422973632812, -1667.556884765625) }
		else
			return false
		end
	elseif sea2 then
		points = {
			Vector3.new(-390, 332, 673),
			Vector3.new(2285, 15, 905),
			Vector3.new(923.2130126953125, 126.97599792480469, 32852.83203125),
			Vector3.new(-6508.55810546875, 89.03500366210938, -132.83999633789062),
		}
	elseif sea3 then
		points = {
			Vector3.new(5650.94775390625, 1017.2747802734375, -350.3791809082031),
			Vector3.new(-12471.169921875, 374.94024658203, -7551.677734375),
			Vector3.new(-5072.08984375, 314.5412902832, -3151.1098632812),
		}
	else
		return false
	end

	local bestPt, bestDist = nil, math.huge
	for _, pt in ipairs(points) do
		local d = (pt - targetPos).Magnitude
		if d < bestDist then
			bestDist = d
			bestPt = pt
		end
	end

	if bestPt and bestDist + 500 < curDist then
		entranceCooldownUntil = os.clock() + 3
		clearBodyClip()
		pcall(function()
			CommF:InvokeServer("requestEntrance", bestPt)
		end)
		task.wait(0.25)
		return true
	end
	return false
end

local fruitTierCache = nil

local function normalizeFruitKey(s)
	return tostring(s or ""):gsub("%s*[Ff]ruit%s*$", ""):gsub("%s*%b()", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
end

local function compactFruitKey(norm)
	return tostring(norm or ""):gsub("[%s%-_]", "")
end

local function ensureFruitTierCache()
	if fruitTierCache then
		return fruitTierCache
	end
	local map = {}
	local ok, list = pcall(function()
		return CommF:InvokeServer("GetFruits", false)
	end)
	if ok and type(list) == "table" then
		for _, f in ipairs(list) do
			if type(f) == "table" and f.Name then
				local raw = tostring(f.Name)
				local full = raw:lower()
				local entry = { rarity = tonumber(f.Rarity) or 0, price = tonumber(f.Price) or 0 }
				map[full] = entry
				local base
				if #raw % 2 == 1 then
					local mid = math.floor((#raw + 1) / 2)
					local a, sep, b = raw:sub(1, mid - 1), raw:sub(mid, mid), raw:sub(mid + 1)
					if sep == "-" and a:lower() == b:lower() then
						base = a:lower()
					end
				end
				if not base then
					base = (raw:match("^([^%-]+)") or raw):lower()
				end
				map[base] = entry
				local comp = compactFruitKey(base)
				if comp ~= "" then
					map[comp] = entry
				end
			end
		end
		fruitTierCache = map
	end
	return fruitTierCache
end

local function getFruitTierInfo(fruitObjOrName)
	local cache = ensureFruitTierCache()
	if not cache then
		return nil
	end
	local orig = ""
	local rawName = tostring(fruitObjOrName or "")
	if typeof(fruitObjOrName) == "Instance" then
		orig = tostring(fruitObjOrName:GetAttribute("OriginalName") or ""):lower()
		rawName = fruitObjOrName.Name
	end
	local clean = normalizeFruitKey(rawName)
	return cache[orig] or cache[clean] or cache[compactFruitKey(clean)] or cache[clean .. "-" .. clean]
end

local function fruitMatchesList(objOrName, list)
	if type(list) ~= "table" then return false end
	local orig = (typeof(objOrName) == "Instance") and tostring(objOrName:GetAttribute("OriginalName") or ""):lower() or ""
	local clean = normalizeFruitKey(typeof(objOrName) == "Instance" and objOrName.Name or objOrName)
	local compClean, compOrig = compactFruitKey(clean), compactFruitKey(orig)
	local info, infoResolved
	local function tierInfo()
		if not infoResolved then
			info = getFruitTierInfo(objOrName)
			infoResolved = true
		end
		return info
	end
	for _, pat in ipairs(list) do
		local p = normalizeFruitKey(pat)
		if p ~= "" then
			if p == "good" then
				local fi = tierInfo()
				if fi and ((fi.rarity or 0) >= 3 or (fi.price or 0) >= 1000000) then
					return true
				end
			else
				local exactTier = RARITY_NAME_MAP[p]
				if exactTier ~= nil then
					local fi = tierInfo()
					if fi and fi.rarity == exactTier then
						return true
					end
				else
					local plusBase = p:match("^(.+)%+$")
					local minTier = plusBase and RARITY_NAME_MAP[plusBase]
					if minTier ~= nil then
						local fi = tierInfo()
						if fi and (fi.rarity or 0) >= minTier then
							return true
						end
					else
						local compP = compactFruitKey(p)
						if p == clean
							or (compP ~= "" and compP == compClean)
							or (orig ~= "" and (p == orig or (p .. "-" .. p) == orig or (compP ~= "" and (compP == compOrig or (compP .. compP) == compOrig)))) then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

local function listHasToken(list, tokenLower)
	if type(list) ~= "table" then return false end
	for _, pat in ipairs(list) do
		if normalizeFruitKey(pat) == tokenLower then
			return true
		end
	end
	return false
end

local function shouldPickFruit(fruitItem)
	local pickList = CONFIG.PickFruits
	if type(pickList) == "table" and #pickList > 0 and not listHasToken(pickList, "all") and not listHasToken(pickList, "*") then
		return fruitMatchesList(fruitItem, pickList)
	end
	local minRar = tonumber(CONFIG.MinPickRarity) or 0
	if minRar <= 0 then
		return true
	end
	local info = getFruitTierInfo(fruitItem)
	if not info then
		return true
	end
	return (info.rarity or 0) >= minRar
end

local function shouldKeepServerForTool(tool)
	if not tool then return false end
	local keepList = CONFIG.KeepFruits
	if type(keepList) ~= "table" or #keepList == 0 then
		return false
	end
	if listHasToken(keepList, "all") or listHasToken(keepList, "*") then
		return true
	end
	return fruitMatchesList(tool, keepList)
end

local function getFruitAnchor(item)
	if not (item and item.Parent == workspace) then
		return nil
	end
	if not string.find(item.Name, "Fruit") or item:FindFirstChildOfClass("Humanoid") then
		return nil
	end
	local anchor = item:FindFirstChild("Handle")
		or (item:FindFirstChild("Fruit") and (item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart")))
	if anchor and anchor:IsA("BasePart") then
		return anchor
	end
	return nil
end

local function scanWorkspaceFruits()
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position
	local validList = {}
	local bestItem, bestAnchor, bestDist = nil, nil, math.huge
	for _, child in ipairs(workspace:GetChildren()) do
		local anchor = getFruitAnchor(child)
		if anchor and shouldPickFruit(child) then
			local d = myPos and (anchor.Position - myPos).Magnitude or 0
			table.insert(validList, { item = child, anchor = anchor, dist = d })
			if d < bestDist then
				bestDist = d
				bestItem = child
				bestAnchor = anchor
			end
		end
	end
	return bestItem, bestAnchor, bestDist, validList
end

local function pullFruit(hrp, anchor, allowCFramePull)
	if not (hrp and anchor and anchor.Parent) then
		return
	end
	if type(firetouchinterest) == "function" and anchor:FindFirstChildOfClass("TouchTransmitter") then
		pcall(function()
			firetouchinterest(hrp, anchor, 0)
			firetouchinterest(hrp, anchor, 1)
		end)
	end
	local owned = type(isnetworkowner) == "function" and select(2, pcall(isnetworkowner, anchor)) == true
	if allowCFramePull or owned then
		pcall(function()
			anchor.CanCollide = false
			anchor.CFrame = hrp.CFrame
		end)
	end
end

local function getSpeedAccessoryLookup()
	if _G.__speedAccLookup then
		return _G.__speedAccLookup
	end
	local byModel, byItemId = {}, {}
	pcall(function()
		local wearDefs = require(ReplicatedStorage.Definitions.Item.DEFINITIONS.LIBRARY.Accessory.Wear)
		local eqData = require(ReplicatedStorage.ItemConfig.Data.Equipment)
		for _, def in pairs(wearDefs) do
			if type(def) == "table" and type(def.Stats) == "table" then
				local speedBonus = 0
				for _, st in ipairs(def.Stats) do
					if type(st) == "table" and type(st.Index) == "table" and st.Index.Type == "SpeedMultiplier" then
						local amt = (type(st.Effect) == "table" and tonumber(st.Effect.Amount))
							or (tonumber(st.Value) and tonumber(st.Value) - 1)
							or 0
						if amt > speedBonus then
							speedBonus = amt
						end
					end
				end
				if speedBonus > 0 then
					if type(def.Model) == "string" and def.Model ~= "" then
						byModel[def.Model] = speedBonus
					end
					if def.ItemId then
						local eq = eqData[def.ItemId] or eqData[tostring(def.ItemId)]
						local cleanName = eq and type(eq.Id) == "string" and eq.Id:gsub("%s*%[Accessory%-%d+%]$", "") or nil
						if cleanName and cleanName ~= "" then
							byItemId[def.ItemId] = { name = cleanName, bonus = speedBonus }
						end
					end
				end
			end
		end
	end)
	_G.__speedAccLookup = { byModel = byModel, byItemId = byItemId }
	return _G.__speedAccLookup
end

local function resolveEffectiveTweenSpeed()
	local lookup = getSpeedAccessoryLookup()
	local equippedBonus = 0
	local equippedName = "Mặc định"
	if plr.Character then
		for _, child in ipairs(plr.Character:GetChildren()) do
			local b = lookup.byModel[child.Name]
			if b and b > equippedBonus then
				equippedBonus = b
				equippedName = child.Name
			end
		end
	end

	if os.clock() - lastSpeedEquipCheck >= 30 then
		lastSpeedEquipCheck = os.clock()
		pcall(function()
			local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
			local rf = net and net:FindFirstChild("RF/GetAllItemValues")
			local vals = rf and rf:InvokeServer()
			if type(vals) == "table" then
				local highestKey, highestName, highestBonus = nil, nil, 0
				for _, entry in pairs(vals) do
					if type(entry) == "table" and entry.Key == "AccessoryType" then
						local info = lookup.byItemId[entry.ItemId]
						if info and info.bonus > highestBonus then
							highestKey = entry.NetworkedUID or info.name
							highestName = info.name
							highestBonus = info.bonus
						end
					end
				end
				if highestKey and highestBonus > equippedBonus then
					local okEq, resEq = pcall(function()
						return CommF:InvokeServer("LoadItem", highestKey)
					end)
					if okEq and resEq ~= false then
						equippedBonus = highestBonus
						equippedName = highestName or equippedName
					end
				end
			end
		end)
	end

	currentAccName = equippedName
	hasSpeedAcc = equippedBonus > 0
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local wsMult = (hum and hum.WalkSpeed and hum.WalkSpeed > 0) and (hum.WalkSpeed / BASE_WALKSPEED) or 1
	local mult = math.max(1 + equippedBonus, wsMult)
	currentSpeed = math.max(BASE_TWEEN_SPEED, math.floor(BASE_TWEEN_SPEED * mult))
	return currentSpeed
end

local function ensureBodyClip(hrp)
	if hrp and not hrp:FindFirstChild("AutoFruitBodyClip") then
		local bv = Instance.new("BodyVelocity")
		bv.Name = "AutoFruitBodyClip"
		bv.MaxForce = Vector3.new(100000, 100000, 100000)
		bv.Velocity = Vector3.zero
		bv.Parent = hrp
	end
end

local swimSurfaceMod = nil
local function getWaterInfo(ch, pos)
	if swimSurfaceMod == nil then
		local ok, m = pcall(function()
			return require(ReplicatedStorage.Util.SwimSurface)
		end)
		swimSurfaceMod = ok and m or false
	end
	if ch and swimSurfaceMod and type(swimSurfaceMod.get) == "function" then
		local ok, h, _, _, _, canSwim = pcall(swimSurfaceMod.get, ch, pos)
		if ok and type(h) == "number" then
			return h, canSwim ~= false
		end
	end
	return -4, true
end

local waterRayParams = RaycastParams.new()
waterRayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastRayChar = nil
local lastRayWwp = nil

local function isOverWater(hrp)
	if not hrp then return false end
	local ch = plr.Character
	local waterH, canSwim = getWaterInfo(ch, hrp.Position)
	if canSwim and hrp.Position.Y <= waterH + 2.5 then return true end
	if ch ~= lastRayChar or waterWalkPart ~= lastRayWwp then
		local ignore = {}
		if ch then table.insert(ignore, ch) end
		if waterWalkPart then table.insert(ignore, waterWalkPart) end
		waterRayParams.FilterDescendantsInstances = ignore
		lastRayChar = ch
		lastRayWwp = waterWalkPart
	end
	local res = workspace:Raycast(hrp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -150, 0), waterRayParams)
	if not res then return canSwim end
	return res.Material == Enum.Material.Water
end

local function ensureWaterWalkPart()
	if waterWalkPart and waterWalkPart.Parent == workspace then
		return waterWalkPart
	end
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj.Name == "AutoFruitWaterWalk" then
			pcall(function() obj:Destroy() end)
		end
	end
	local p = Instance.new("Part")
	p.Name = "AutoFruitWaterWalk"
	p.Size = Vector3.new(24, 2, 24)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -50000, 0)
	p.Parent = workspace
	waterWalkPart = p
	return p
end

local function findNearestSafeIslandCFrame(hrp)
	if not hrp then return nil, nil end
	local wo = workspace:FindFirstChild("_WorldOrigin")
	local ps = wo and wo:FindFirstChild("PlayerSpawns")
	if not ps then return nil, nil end
	local teamName = (plr.Team and plr.Team.Name) or "Pirates"
	local folder = ps:FindFirstChild(teamName) or ps:FindFirstChild("Pirates") or ps:FindFirstChild("Marines")
	if not folder then return nil, nil end

	local myPos = hrp.Position
	local bestCf, bestName, bestDist = nil, nil, math.huge
	for _, m in ipairs(folder:GetChildren()) do
		if m.Name ~= "SubmergedIsland" then
			local p = m:FindFirstChild("Part") or (m:IsA("Model") and m.PrimaryPart) or m:FindFirstChildWhichIsA("BasePart")
			if p and p:IsA("BasePart") and p.Position.Y >= 5 then
				local sameZone = true
				if sea1 and myPos.X < 50000 and p.Position.X > 50000 then
					sameZone = false
				elseif sea2 and myPos.Z < 20000 and p.Position.Z > 20000 then
					sameZone = false
				end
				if sameZone then
					local d = (p.Position - myPos).Magnitude
					if d < bestDist then
						bestDist = d
						bestCf = p.CFrame + Vector3.new(0, 4, 0)
						bestName = m.Name
					end
				end
			end
		end
	end
	return bestCf, bestName
end

local function tweenToCFrame(targetCf, item)
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum and hum.Health > 0 and targetCf) then
		clearBodyClip()
		return
	end
	if hum.Sit then
		hum.Sit = false
	end
	local dist = (targetCf.Position - hrp.Position).Magnitude
	if dist <= 8 then
		hrp.CFrame = targetCf
		clearBodyClip()
		return
	end
	ensureBodyClip(hrp)
	local speed = resolveEffectiveTweenSpeed()
	isTweening = true
	if activeTween and activeTween.PlaybackState == Enum.PlaybackState.Playing and lastTweenPos and (lastTweenPos - targetCf.Position).Magnitude < 4 and lastTweenSpeed == speed then
		return
	end
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
	lastTweenPos = targetCf.Position
	lastTweenSpeed = speed
	local dur = math.max(dist / speed, 0.08)
	activeTween = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = targetCf })
	activeTween:Play()
end

local RARITY_NAMES = {
	[0] = "Common",
	[1] = "Uncommon",
	[2] = "Rare",
	[3] = "Legendary",
	[4] = "Mythical",
}

local function formatBeli(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextS, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextS
		if k == 0 then break end
	end
	return "$" .. s
end

local function getSeaName()
	if sea1 then return "Sea 1" end
	if sea2 then return "Sea 2" end
	if sea3 then return "Sea 3" end
	return "Place " .. tostring(game.PlaceId)
end

local function formatFruitValueText(fruitObjOrName)
	local info = getFruitTierInfo(fruitObjOrName)
	if not info then
		return "Chưa rõ"
	end
	local rarLabel = RARITY_NAMES[info.rarity or 0] or "Unknown"
	return string.format("%s (%s)", rarLabel, formatBeli(info.price))
end

local function sendWebhook(title, desc, colorDec, fields)
	local webhookUrl = tostring(CONFIG.WebhookUrl or "")
	if webhookUrl == "" then
		return
	end
	local req = request or http_request or (syn and syn.request) or (http and http.request) or (fluxus and fluxus.request)
	if type(req) ~= "function" then
		return
	end
	local payload = {
		username = "Usagi Auto Fruit",
		content = "@everyone",
		allowed_mentions = { parse = { "everyone" } },
		embeds = {
			{
				title = title,
				description = desc,
				color = colorDec or 3447003,
				fields = fields,
				footer = { text = string.format("%s | %s", plr.Name, getSeaName()) },
				timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			},
		},
	}
	task.spawn(function()
		pcall(req, {
			Url = webhookUrl,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
	end)
end

local function findProtectedUnstoredFruit()
	local bp = plr:FindFirstChild("Backpack")
	local ch = plr.Character
	for _, root in ipairs({ bp, ch }) do
		if root then
			for _, tool in ipairs(root:GetChildren()) do
				if tool:IsA("Tool") and tool:FindFirstChild("EatRemote", true) and shouldKeepServerForTool(tool) then
					return tool
				end
			end
		end
	end
	return nil
end

local function storeBagFruits()
	if not CONFIG.AutoStoreAll then
		return false
	end
	local ch = plr.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if ch and hum then
		for _, tool in ipairs(ch:GetChildren()) do
			if tool:IsA("Tool") and not storeSkip[tool] and tool:FindFirstChild("EatRemote", true) then
				hum:UnequipTools()
				task.wait(0.08)
				break
			end
		end
	end
	local bp = plr:FindFirstChild("Backpack")
	if not bp then return false end
	local storedAny = false
	for _, tool in ipairs(bp:GetChildren()) do
		if not storeSkip[tool] and tool:FindFirstChild("EatRemote", true) then
			local fruitKey = tool:GetAttribute("OriginalName") or tool.Name
			local fruitDisplay = tool.Name
			local valueText = formatFruitValueText(tool)
			local okSt, resSt = pcall(function()
				return CommF:InvokeServer("StoreFruit", fruitKey, tool)
			end)
			if okSt and resSt ~= false and (not tool.Parent or tool.Parent ~= bp) then
				storedCount = storedCount + 1
				storedAny = true
				sendWebhook(
					"Đã cất trái vào rương!",
					"Nhặt và cất trái thành công vào kho.",
					3066993,
					{
						{ name = "Trái", value = fruitDisplay, inline = true },
						{ name = "Giá trị", value = valueText, inline = true },
						{ name = "Tổng đã cất", value = tostring(storedCount), inline = true },
						{ name = "Server JobId", value = "`" .. tostring(game.JobId) .. "`", inline = false },
					}
				)
			else
				storeSkip[tool] = true
			end
		end
	end
	return storedAny
end

local function updateEsp(fruitList)
	local seen = {}
	for _, entry in ipairs(fruitList) do
		local child = entry.item
		local anchor = entry.anchor
		seen[anchor] = true
		local distM = math.floor((entry.dist or 0) / 3.57)
		local bb = anchor:FindFirstChild("AutoFruitESP")
		if not bb then
			bb = Instance.new("BillboardGui")
			bb.Name = "AutoFruitESP"
			bb.Adornee = anchor
			bb.AlwaysOnTop = true
			bb.Size = UDim2.fromOffset(170, 38)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
			bb.MaxDistance = math.huge
			bb.ResetOnSpawn = false
			bb.Parent = anchor

			local bg = Instance.new("Frame")
			bg.Name = "Card"
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
			bg.BackgroundTransparency = 0.15
			bg.BorderSizePixel = 0
			bg.Parent = bb
			Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)
			local st = Instance.new("UIStroke", bg)
			st.Color = Color3.fromRGB(70, 225, 160)
			st.Thickness = 1.4

			local lbl = Instance.new("TextLabel")
			lbl.Name = "Title"
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(245, 250, 255)
			lbl.TextStrokeTransparency = 0.4
			lbl.Parent = bg
		end
		local lbl = bb:FindFirstChild("Card") and bb.Card:FindFirstChild("Title")
		if lbl then
			lbl.Text = string.format("%s [%dm]", child.Name, distM)
		end
		espMarks[anchor] = bb
	end
	for anchor, bb in pairs(espMarks) do
		if not seen[anchor] or not anchor.Parent then
			if bb and bb.Parent then
				pcall(function() bb:Destroy() end)
			end
			espMarks[anchor] = nil
		end
	end
end

local function applyFixLag()
	if not CONFIG.FixLag then
		return
	end
	pcall(function()
		local t = workspace:FindFirstChildOfClass("Terrain")
		if t then
			t.WaterWaveSize = 0
			t.WaterWaveSpeed = 0
			t.WaterReflectance = 0
			t.WaterTransparency = 0
		end
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 9e9
		for _, fx in ipairs(Lighting:GetChildren()) do
			if fx:IsA("BloomEffect") or fx:IsA("BlurEffect") or fx:IsA("SunRaysEffect") or fx:IsA("DepthOfFieldEffect") then
				fx.Enabled = false
			end
		end
		if type(settings) == "function" then
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end
	end)

	local function trimObj(d)
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Beam") then
			d.Enabled = false
		elseif d:IsA("BasePart") then
			d.CastShadow = false
		end
	end

	task.spawn(function()
		local count = 0
		for _, containerName in ipairs({ "Map", "_WorldOrigin" }) do
			local root = workspace:FindFirstChild(containerName)
			if root then
				for _, d in ipairs(root:GetDescendants()) do
					if not isCurrentRun() then return end
					trimObj(d)
					count = count + 1
					if count >= 250 then
						count = 0
						task.wait()
					end
				end
			end
		end
	end)

	trackConn(workspace.DescendantAdded:Connect(function(d)
		if not isCurrentRun() then return end
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
			local anc = d.Parent
			if anc and anc:FindFirstAncestor("Characters") then return end
			d.Enabled = false
		end
	end))
end

local function queueAutoFruitReload()
	if not isCurrentRun() then
		return false
	end
	if _G.__autoFruitReloadQueued and _G.__autoFruitReloadRunId == runId then
		return true
	end
	local qFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport) or queueteleport
	if type(qFn) ~= "function" then
		return false
	end
	local function serList(tbl)
		local s = {}
		if type(tbl) == "table" then
			for _, v in ipairs(tbl) do
				table.insert(s, string.format("%q", tostring(v)))
			end
		end
		return "{ " .. table.concat(s, ", ") .. " }"
	end
	local reloadUrl = tostring(CONFIG.ReloadUrl or "")
	local webhookUrl = tostring(CONFIG.WebhookUrl or "")
	local reloadPayload = string.format([[
		repeat task.wait(0.2) until game:IsLoaded()
		task.wait(2)
		if getgenv then
			getgenv()._AutoFruitReloadConfig = {
				MinPickRarity = %d,
				PickFruits = %s,
				KeepFruits = %s,
				AutoStoreAll = %s,
				FixLag = %s,
				WebhookUrl = %q,
				ReloadUrl = %q,
			}
		end
		local url = %q
		local fn = nil
		if url ~= "" then
			local body = nil
			if type(request) == "function" then
				local okR, r = pcall(request, { Url = url, Method = "GET", Headers = { ["Accept-Encoding"] = "identity" } })
				if okR and type(r) == "table" and type(r.Body) == "string" then
					body = r.Body
				end
			end
			if type(body) ~= "string" or #body <= 100 then
				local okH, h = pcall(function() return game:HttpGet(url) end)
				if okH and type(h) == "string" then
					body = h
				end
			end
			if type(body) == "string" and #body > 100 then
				fn = loadstring(body)
			end
		end
		if type(fn) ~= "function" and type(isfile) == "function" and type(readfile) == "function" then
			local f = isfile("Auto Fruit.lua") and "Auto Fruit.lua" or (isfile("AutoFruit.lua") and "AutoFruit.lua" or nil)
			if f then fn = loadstring(readfile(f)) end
		end
		if type(fn) == "function" then
			fn()
		end
	]], tonumber(CONFIG.MinPickRarity) or 0, serList(CONFIG.PickFruits), serList(CONFIG.KeepFruits), tostring(CONFIG.AutoStoreAll == true), tostring(CONFIG.FixLag == true), webhookUrl, reloadUrl, reloadUrl)
	local okQ = pcall(qFn, reloadPayload)
	if okQ then
		_G.__autoFruitReloadQueued = true
		_G.__autoFruitReloadRunId = runId
	end
	return okQ
end

trackConn(plr.OnTeleport:Connect(function(state)
	if isCurrentRun() and state == Enum.TeleportState.Started then
		_G.__autoFruitReloadQueued = nil
		queueAutoFruitReload()
	end
end))

trackConn(TeleportService.TeleportInitFailed:Connect(function()
	_G.__autoFruitReloadQueued = nil
end))

local function saveJoinedServers(map)
	pcall(function()
		if writefile then
			writefile(JOINED_SERVERS_FILE, HttpService:JSONEncode(map))
		end
	end)
end

local function loadAndPruneJoinedServers()
	local map = {}
	local dirty = false
	pcall(function()
		if isfile and readfile and isfile(JOINED_SERVERS_FILE) then
			local raw = HttpService:JSONDecode(readfile(JOINED_SERVERS_FILE))
			if type(raw) == "table" then
				local now = os.time()
				for jobId, joinedAt in pairs(raw) do
					if type(jobId) == "string" and type(joinedAt) == "number" and (now - joinedAt) < SERVER_REJOIN_COOLDOWN_SEC then
						map[jobId] = joinedAt
					else
						dirty = true
					end
				end
			end
		end
	end)
	if dirty then
		saveJoinedServers(map)
	end
	return map
end

local function markServerJoined(jobId)
	if type(jobId) ~= "string" or jobId == "" then
		return
	end
	local map = loadAndPruneJoinedServers()
	map[jobId] = os.time()
	saveJoinedServers(map)
end

local function fetchCandidates(sortOrder, joinedMap)
	local ok, data = pcall(function()
		local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100", game.PlaceId, sortOrder)
		return HttpService:JSONDecode(game:HttpGet(url))
	end)
	if not (ok and type(data) == "table" and type(data.data) == "table") then
		return nil
	end
	local candidates = {}
	for _, s in ipairs(data.data) do
		if type(s) == "table" and s.id and s.id ~= game.JobId and not joinedMap[s.id] and (s.playing or 0) > 0 and (s.playing or 0) < (s.maxPlayers or 12) then
			table.insert(candidates, s)
		end
	end
	return candidates
end

local function hopServer()
	local joinedMap = loadAndPruneJoinedServers()
	if game.JobId and game.JobId ~= "" then
		joinedMap[game.JobId] = os.time()
		saveJoinedServers(joinedMap)
	end

	local firstOrder = (math.random(1, 2) == 1) and "Desc" or "Asc"
	local otherOrder = (firstOrder == "Desc") and "Asc" or "Desc"
	local candidates = fetchCandidates(firstOrder, joinedMap)
	if not candidates then
		return false, "Lỗi lấy list server"
	end
	if #candidates == 0 then
		local alt = fetchCandidates(otherOrder, joinedMap)
		if alt and #alt > 0 then
			candidates = alt
		end
	end
	if #candidates == 0 then
		return false, "Hết SV mới (chờ 30p)"
	end
	for i = #candidates, 2, -1 do
		local j = math.random(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end

	local sb = ReplicatedStorage:FindFirstChild("__ServerBrowser")
	local failed = false
	local failConn = TeleportService.TeleportInitFailed:Connect(function()
		failed = true
		_G.__autoFruitReloadQueued = nil
	end)

	local hopped = false
	for i = 1, math.min(5, #candidates) do
		if not isCurrentRun() then break end
		failed = false
		hopAttempts = hopAttempts + 1
		queueAutoFruitReload()
		local chosen = candidates[i]
		markServerJoined(chosen.id)
		local okTp = false
		if sb then
			okTp = pcall(function() sb:InvokeServer("teleport", chosen.id) end)
		end
		if not okTp then
			okTp = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, chosen.id, plr) end)
		end
		if okTp then
			local waitEnd = os.clock() + 3.5
			while not failed and os.clock() < waitEnd and isCurrentRun() do
				task.wait(0.2)
			end
			if not failed then
				hopped = true
				break
			end
		end
		local cleanupMap = loadAndPruneJoinedServers()
		cleanupMap[chosen.id] = nil
		saveJoinedServers(cleanupMap)
	end
	failConn:Disconnect()
	return hopped, hopped and "Đang chuyển server..." or "Hop thất bại"
end

local function buildDynamicIslandUI()
	local pg = plr:WaitForChild("PlayerGui")
	for _, old in ipairs(pg:GetChildren()) do
		if old.Name == "DynamicIslandUI" or old.Name == "AutoFruitDynamicIslandUI" then
			pcall(function() old:Destroy() end)
		end
	end

	local COLLAPSED_SIZE = UDim2.fromOffset(252, 40)
	local EXPANDED_SIZE = UDim2.fromOffset(360, 218)
	local MORPH_INFO = TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AutoFruitDynamicIslandUI"
	gui.AutoLocalize = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg
	islandGui = gui

	local card = Instance.new("Frame")
	card.Name = "Island"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 14)
	card.Size = EXPANDED_SIZE
	card.BackgroundColor3 = Color3.fromRGB(15, 13, 14)
	card.BackgroundTransparency = 0.1
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Parent = gui

	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 20)
	local stroke = Instance.new("UIStroke", card)
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 1
	stroke.Transparency = 0.91

	local topBar = Instance.new("TextButton")
	topBar.Size = UDim2.new(1, 0, 0, 40)
	topBar.BackgroundTransparency = 1
	topBar.Text = ""
	topBar.AutoButtonColor = false
	topBar.ZIndex = 2
	topBar.Parent = card

	local logo = Instance.new("TextLabel")
	logo.AnchorPoint = Vector2.new(0, 0.5)
	logo.Position = UDim2.new(0, 15, 0.5, 0)
	logo.Size = UDim2.fromOffset(20, 20)
	logo.BackgroundTransparency = 1
	logo.Font = Enum.Font.BuilderSansExtraBold
	logo.TextSize = 15
	logo.TextColor3 = Color3.new(1, 1, 1)
	logo.Text = "T"
	logo.ZIndex = 3
	logo.Parent = topBar

	local brand = Instance.new("TextLabel")
	brand.AnchorPoint = Vector2.new(0, 0.5)
	brand.Position = UDim2.new(0, 38, 0.5, 0)
	brand.Size = UDim2.fromOffset(36, 18)
	brand.BackgroundTransparency = 1
	brand.Font = Enum.Font.BuilderSansBold
	brand.TextSize = 14
	brand.TextColor3 = Color3.new(1, 1, 1)
	brand.TextXAlignment = Enum.TextXAlignment.Left
	brand.Text = "Usagi"
	brand.ZIndex = 3
	brand.Parent = topBar

	local tag = Instance.new("TextLabel")
	tag.AnchorPoint = Vector2.new(0, 0.5)
	tag.Position = UDim2.new(0, 74, 0.5, 0)
	tag.Size = UDim2.fromOffset(82, 18)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.BuilderSansMedium
	tag.TextSize = 13
	tag.TextColor3 = Color3.fromRGB(160, 160, 165)
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Text = "Auto Fruit"
	tag.ZIndex = 3
	tag.Parent = topBar

	local timerLabel = Instance.new("TextLabel")
	timerLabel.AnchorPoint = Vector2.new(1, 0.5)
	timerLabel.Position = UDim2.new(1, -68, 0.5, 0)
	timerLabel.Size = UDim2.fromOffset(44, 18)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.BuilderSansMedium
	timerLabel.TextSize = 13
	timerLabel.TextColor3 = Color3.fromRGB(155, 155, 160)
	timerLabel.TextXAlignment = Enum.TextXAlignment.Right
	timerLabel.Text = "0m"
	timerLabel.ZIndex = 3
	timerLabel.Parent = topBar

	local pauseBtn = Instance.new("TextButton")
	pauseBtn.AnchorPoint = Vector2.new(1, 0.5)
	pauseBtn.Position = UDim2.new(1, -38, 0.5, 0)
	pauseBtn.Size = UDim2.fromOffset(22, 22)
	pauseBtn.BackgroundTransparency = 1
	pauseBtn.Text = ""
	pauseBtn.ZIndex = 4
	pauseBtn.Parent = topBar

	local bar1 = Instance.new("Frame", pauseBtn)
	bar1.AnchorPoint = Vector2.new(0.5, 0.5)
	bar1.Position = UDim2.new(0.5, -3, 0.5, 0)
	bar1.Size = UDim2.fromOffset(2, 10)
	bar1.BackgroundColor3 = Color3.new(1, 1, 1)
	bar1.BorderSizePixel = 0

	local bar2 = Instance.new("Frame", pauseBtn)
	bar2.AnchorPoint = Vector2.new(0.5, 0.5)
	bar2.Position = UDim2.new(0.5, 3, 0.5, 0)
	bar2.Size = UDim2.fromOffset(2, 10)
	bar2.BackgroundColor3 = Color3.new(1, 1, 1)
	bar2.BorderSizePixel = 0

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	toggleBtn.Position = UDim2.new(1, -12, 0.5, 0)
	toggleBtn.Size = UDim2.fromOffset(22, 22)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.Text = ""
	toggleBtn.ZIndex = 4
	toggleBtn.Parent = topBar

	local minusLine = Instance.new("Frame", toggleBtn)
	minusLine.AnchorPoint = Vector2.new(0.5, 0.5)
	minusLine.Position = UDim2.new(0.5, 0, 0.5, 0)
	minusLine.Size = UDim2.fromOffset(10, 1.8)
	minusLine.BackgroundColor3 = Color3.fromRGB(235, 235, 240)
	minusLine.BorderSizePixel = 0

	local chevL = Instance.new("Frame", toggleBtn)
	chevL.AnchorPoint = Vector2.new(0.5, 0.5)
	chevL.Position = UDim2.new(0.5, -2.5, 0.5, 0.5)
	chevL.Size = UDim2.fromOffset(7, 1.8)
	chevL.Rotation = 42
	chevL.BackgroundColor3 = Color3.fromRGB(235, 235, 240)
	chevL.BorderSizePixel = 0
	chevL.Visible = false

	local chevR = Instance.new("Frame", toggleBtn)
	chevR.AnchorPoint = Vector2.new(0.5, 0.5)
	chevR.Position = UDim2.new(0.5, 2.5, 0.5, 0.5)
	chevR.Size = UDim2.fromOffset(7, 1.8)
	chevR.Rotation = -42
	chevR.BackgroundColor3 = Color3.fromRGB(235, 235, 240)
	chevR.BorderSizePixel = 0
	chevR.Visible = false

	local miniStatus = Instance.new("TextLabel")
	miniStatus.AnchorPoint = Vector2.new(0, 0.5)
	miniStatus.Position = UDim2.new(0, 38, 0.5, 0)
	miniStatus.Size = UDim2.fromOffset(122, 20)
	miniStatus.BackgroundTransparency = 1
	miniStatus.Font = Enum.Font.BuilderSansBold
	miniStatus.TextSize = 14
	miniStatus.TextColor3 = Color3.new(1, 1, 1)
	miniStatus.TextXAlignment = Enum.TextXAlignment.Left
	miniStatus.TextTruncate = Enum.TextTruncate.AtEnd
	miniStatus.Text = "Sẵn sàng"
	miniStatus.Visible = false
	miniStatus.ZIndex = 3
	miniStatus.Parent = topBar

	local miniCount = Instance.new("TextLabel")
	miniCount.AnchorPoint = Vector2.new(1, 0.5)
	miniCount.Position = UDim2.new(1, -38, 0.5, 0)
	miniCount.Size = UDim2.fromOffset(48, 20)
	miniCount.BackgroundTransparency = 1
	miniCount.Font = Enum.Font.BuilderSansExtraBold
	miniCount.TextSize = 13
	miniCount.TextColor3 = Color3.fromRGB(240, 240, 245)
	miniCount.TextXAlignment = Enum.TextXAlignment.Right
	miniCount.Text = "0"
	miniCount.Visible = false
	miniCount.ZIndex = 3
	miniCount.Parent = topBar

	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(16, 40)
	body.Size = UDim2.new(1, -32, 1, -52)
	body.BackgroundTransparency = 1
	body.Parent = card

	local heroStatus = Instance.new("TextLabel")
	heroStatus.Size = UDim2.new(1, 0, 0, 28)
	heroStatus.Position = UDim2.fromOffset(0, 0)
	heroStatus.BackgroundTransparency = 1
	heroStatus.Font = Enum.Font.BuilderSansExtraBold
	heroStatus.TextSize = 22
	heroStatus.TextTruncate = Enum.TextTruncate.AtEnd
	heroStatus.TextColor3 = Color3.new(1, 1, 1)
	heroStatus.TextXAlignment = Enum.TextXAlignment.Left
	heroStatus.Text = "Đang khởi động..."
	heroStatus.Parent = body

	local metaLeft = Instance.new("TextLabel")
	metaLeft.Size = UDim2.new(0.55, 0, 0, 16)
	metaLeft.Position = UDim2.fromOffset(0, 28)
	metaLeft.BackgroundTransparency = 1
	metaLeft.Font = Enum.Font.BuilderSansMedium
	metaLeft.TextSize = 13
	metaLeft.TextTruncate = Enum.TextTruncate.AtEnd
	metaLeft.TextColor3 = Color3.fromRGB(175, 175, 180)
	metaLeft.TextXAlignment = Enum.TextXAlignment.Left
	metaLeft.Text = tostring(plr:GetAttribute("CurrentLocation") or "Blox Fruits")
	metaLeft.Parent = body

	local metaRight = Instance.new("TextLabel")
	metaRight.Size = UDim2.new(0.45, 0, 0, 16)
	metaRight.Position = UDim2.new(0.55, 0, 0, 28)
	metaRight.BackgroundTransparency = 1
	metaRight.Font = Enum.Font.BuilderSansMedium
	metaRight.TextSize = 13
	metaRight.TextColor3 = Color3.fromRGB(175, 175, 180)
	metaRight.TextXAlignment = Enum.TextXAlignment.Right
	metaRight.Text = "Speed 190"
	metaRight.Parent = body

	local counterRow = Instance.new("TextLabel")
	counterRow.Size = UDim2.new(1, 0, 0, 36)
	counterRow.Position = UDim2.fromOffset(0, 50)
	counterRow.BackgroundTransparency = 1
	counterRow.Font = Enum.Font.BuilderSansExtraBold
	counterRow.TextSize = 27
	counterRow.TextColor3 = Color3.new(1, 1, 1)
	counterRow.TextXAlignment = Enum.TextXAlignment.Left
	counterRow.Text = "0 trái đã cất"
	counterRow.Parent = body

	local sectionLeft = Instance.new("TextLabel")
	sectionLeft.Size = UDim2.new(0.5, 0, 0, 18)
	sectionLeft.Position = UDim2.fromOffset(0, 98)
	sectionLeft.BackgroundTransparency = 1
	sectionLeft.Font = Enum.Font.BuilderSansBold
	sectionLeft.TextSize = 16
	sectionLeft.TextColor3 = Color3.new(1, 1, 1)
	sectionLeft.TextXAlignment = Enum.TextXAlignment.Left
	sectionLeft.Text = "Trạng thái"
	sectionLeft.Parent = body

	local sectionRight = Instance.new("TextLabel")
	sectionRight.Size = UDim2.new(0.5, 0, 0, 18)
	sectionRight.Position = UDim2.new(0.5, 0, 0, 98)
	sectionRight.BackgroundTransparency = 1
	sectionRight.Font = Enum.Font.BuilderSansMedium
	sectionRight.TextSize = 13
	sectionRight.TextColor3 = Color3.fromRGB(175, 175, 180)
	sectionRight.TextXAlignment = Enum.TextXAlignment.Right
	sectionRight.Text = "Portal • Auto"
	sectionRight.Parent = body

	local function makeStatRow(y, label, valText, ok)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.45, 0, 0, 22)
		lbl.Position = UDim2.fromOffset(0, y)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansMedium
		lbl.TextSize = 14
		lbl.TextColor3 = Color3.fromRGB(220, 220, 225)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = label
		lbl.Parent = body

		local val = Instance.new("TextLabel")
		val.Size = UDim2.new(0.55, -18, 0, 22)
		val.Position = UDim2.new(0.45, 0, 0, y)
		val.BackgroundTransparency = 1
		val.Font = Enum.Font.BuilderSansBold
		val.TextSize = 13
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.TextColor3 = Color3.new(1, 1, 1)
		val.TextXAlignment = Enum.TextXAlignment.Right
		val.Text = valText
		val.Parent = body

		local mark = Instance.new("TextLabel")
		mark.Size = UDim2.fromOffset(14, 22)
		mark.Position = UDim2.new(1, -14, 0, y)
		mark.BackgroundTransparency = 1
		mark.Font = Enum.Font.BuilderSansBold
		mark.TextSize = 13
		mark.TextColor3 = ok and Color3.fromRGB(70, 210, 120) or Color3.fromRGB(235, 85, 85)
		mark.Text = ok and "✓" or "✕"
		mark.Parent = body
		return val, mark
	end

	local row1Val, row1Mark = makeStatRow(122, "Phụ kiện", "Mặc định", false)
	local row2Val, row2Mark = makeStatRow(146, "Mục tiêu", "Không có", false)

	local expanded = true
	local function setExpanded(expand)
		expanded = expand
		if expand then
			miniStatus.Visible = false
			miniCount.Visible = false
			brand.Visible = true
			tag.Visible = true
			timerLabel.Visible = true
			pauseBtn.Visible = true
			minusLine.Visible = true
			chevL.Visible = false
			chevR.Visible = false
			body.Visible = true
			TweenService:Create(card, MORPH_INFO, { Size = EXPANDED_SIZE }):Play()
		else
			brand.Visible = false
			tag.Visible = false
			timerLabel.Visible = false
			pauseBtn.Visible = false
			body.Visible = false
			miniStatus.Visible = true
			miniCount.Visible = true
			minusLine.Visible = false
			chevL.Visible = true
			chevR.Visible = true
			TweenService:Create(card, MORPH_INFO, { Size = COLLAPSED_SIZE }):Play()
		end
	end

	topBar.MouseButton1Click:Connect(function()
		setExpanded(not expanded)
	end)
	toggleBtn.MouseButton1Click:Connect(function()
		setExpanded(not expanded)
	end)
	pauseBtn.MouseButton1Click:Connect(function()
		paused = not paused
		local c = paused and Color3.fromRGB(235, 95, 95) or Color3.new(1, 1, 1)
		bar1.BackgroundColor3 = c
		bar2.BackgroundColor3 = c
		if paused then
			clearBodyClip()
		end
		updateUiStatus(paused and "Tạm dừng" or "Đang quét trái...", nil, nil)
	end)

	trackConn(UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.RightControl then
			setExpanded(not expanded)
		end
	end))

	local prevTexts = {}
	local function setTextIfChanged(lbl, txt)
		if prevTexts[lbl] ~= txt then
			prevTexts[lbl] = txt
			lbl.Text = txt
		end
	end

	updateUiStatus = function(statusText, targetText, hasFruit)
		if not (gui and gui.Parent) then return end
		setTextIfChanged(heroStatus, statusText)
		setTextIfChanged(miniStatus, statusText)
		setTextIfChanged(timerLabel, tostring(math.floor((os.time() - startedAt) / 60)) .. "m")
		setTextIfChanged(metaLeft, tostring(plr:GetAttribute("CurrentLocation") or "Blox Fruits"))
		setTextIfChanged(metaRight, string.format("Speed %d • %s", currentSpeed, hasPortalCached and "Portal C" or "Cổng Map"))
		setTextIfChanged(counterRow, string.format("%d trái đã cất", storedCount))
		setTextIfChanged(miniCount, tostring(storedCount))
		setTextIfChanged(sectionRight, string.format("Hop %d lần", hopAttempts))

		setTextIfChanged(row1Val, currentAccName)
		local mark1 = hasSpeedAcc and "✓" or "✕"
		if prevTexts[row1Mark] ~= mark1 then
			prevTexts[row1Mark] = mark1
			row1Mark.Text = mark1
			row1Mark.TextColor3 = hasSpeedAcc and Color3.fromRGB(70, 210, 120) or Color3.fromRGB(235, 85, 85)
		end

		if targetText ~= nil then
			setTextIfChanged(row2Val, targetText)
			local mark2 = hasFruit and "✓" or "✕"
			if prevTexts[row2Mark] ~= mark2 then
				prevTexts[row2Mark] = mark2
				row2Mark.Text = mark2
				row2Mark.TextColor3 = hasFruit and Color3.fromRGB(70, 210, 120) or Color3.fromRGB(235, 85, 85)
			end
		end
	end
end

local charChildConn = nil
local bpAddConn, bpRemConn = nil, nil

local function hookBackpack(bp)
	if bpAddConn then pcall(function() bpAddConn:Disconnect() end) end
	if bpRemConn then pcall(function() bpRemConn:Disconnect() end) end
	if not bp then return end
	bpAddConn = trackConn(bp.ChildAdded:Connect(function()
		bagDirty = true
		hasPortalCached = findPortalTool() ~= nil
	end))
	bpRemConn = trackConn(bp.ChildRemoved:Connect(function()
		bagDirty = true
		hasPortalCached = findPortalTool() ~= nil
	end))
end

local function refreshCharCache(ch)
	if charChildConn then
		pcall(function() charChildConn:Disconnect() end)
		charChildConn = nil
	end
	table.clear(charBaseParts)
	if not ch then
		hasPortalCached = false
		return
	end
	for _, d in ipairs(ch:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(charBaseParts, d)
		end
	end
	charChildConn = trackConn(ch.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") then
			table.insert(charBaseParts, child)
		elseif child:IsA("Tool") then
			bagDirty = true
			hasPortalCached = findPortalTool() ~= nil
		end
	end))
	bagDirty = true
	hasPortalCached = findPortalTool() ~= nil
end

local function bindInventoryWatchers()
	hookBackpack(plr:FindFirstChild("Backpack"))
	trackConn(plr.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			hookBackpack(child)
			bagDirty = true
		end
	end))
	if plr.Character then
		refreshCharCache(plr.Character)
	end
	trackConn(plr.CharacterAdded:Connect(function(ch)
		task.defer(refreshCharCache, ch)
	end))
end

trackConn(RunService.Heartbeat:Connect(function(dt)
	if not isCurrentRun() then
		return
	end
	waterCheckAcc = waterCheckAcc + dt
	if waterCheckAcc < 0.1 then
		return
	end
	waterCheckAcc = 0

	local p = ensureWaterWalkPart()
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if isTweening or not (hrp and hum and hum.Health > 0) then
		if p.CanCollide then
			p.CanCollide = false
			p.CFrame = CFrame.new(0, -50000, 0)
		end
		return
	end
	if hrp.Position.Y > 30 and not p.CanCollide then
		return
	end
	local waterH, canSwim = getWaterInfo(ch, hrp.Position)
	if not canSwim or hrp.Position.Y > waterH + 12 or not isOverWater(hrp) then
		if p.CanCollide then
			p.CanCollide = false
			p.CFrame = CFrame.new(0, -50000, 0)
		end
		return
	end
	p.CanCollide = true
	p.CFrame = CFrame.new(hrp.Position.X, waterH + 0.1, hrp.Position.Z)
	if hrp.Position.Y < waterH + 2.2 then
		hrp.CFrame = CFrame.new(hrp.Position.X, waterH + 3.8, hrp.Position.Z) * (hrp.CFrame - hrp.CFrame.Position)
	end
end))

trackConn(RunService.Stepped:Connect(function()
	if not isCurrentRun() or not isTweening then
		return
	end
	for _, part in ipairs(charBaseParts) do
		if part.Parent and part.CanCollide then
			part.CanCollide = false
		end
	end
end))

task.spawn(function()
	pcall(buildDynamicIslandUI)
	applyFixLag()
	bindInventoryWatchers()
	markServerJoined(game.JobId)
	updateUiStatus("Vào team Pirates...", "Đang chờ...", false)
	autoJoinTeam()
	local waitCharEnd = os.clock() + 6
	while isCurrentRun() and os.clock() < waitCharEnd do
		if plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
			break
		end
		task.wait(0.2)
	end

	refreshCharCache(plr.Character)
	resolveEffectiveTweenSpeed()
	updateUiStatus("Đang quét trái...", "Không có", false)
	local noFruitSince = nil

	while isCurrentRun() do
		if paused then
			local _, _, _, fruitList = scanWorkspaceFruits()
			updateEsp(fruitList)
			local pHrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if pHrp and isOverWater(pHrp) then
				local safeCf, islandName = findNearestSafeIslandCFrame(pHrp)
				if safeCf then
					updateUiStatus("Về đảo: " .. tostring(islandName), "Tạm dừng", false)
					tweenToCFrame(safeCf)
				else
					ensureBodyClip(pHrp)
					updateUiStatus("Tạm dừng", nil, nil)
				end
			else
				clearBodyClip()
				updateUiStatus("Tạm dừng", nil, nil)
			end
			task.wait(0.25)
			continue
		end

		local hasBagFruit = false
		if bagDirty then
			bagDirty = false
			hasBagFruit = storeBagFruits()
			if hasBagFruit then
				noFruitSince = nil
				updateUiStatus("Đang cất trái...", "Trong túi", true)
			end
		end

		local fruitItem, anchor, _, fruitList = scanWorkspaceFruits()
		updateEsp(fruitList)

		if fruitItem and anchor then
			noFruitSince = nil
			local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				if (anchor.Position - hrp.Position).Magnitude > 20 or not knownTargetCf[fruitItem] then
					knownTargetCf[fruitItem] = anchor.CFrame
				end
				local targetCf = knownTargetCf[fruitItem]
				local targetDist = (targetCf.Position - hrp.Position).Magnitude
				local distM = math.floor(targetDist / 3.57)
				if targetDist > 900 then
					if findPortalTool() and os.clock() >= portalCooldownUntil then
						updateUiStatus("Dùng C Portal...", string.format("%s (%dm)", fruitItem.Name, distM), true)
					end
					if not tryPortalWarp(targetCf.Position) then
						if os.clock() >= entranceCooldownUntil then
							updateUiStatus("Nhảy cổng map...", string.format("%s (%dm)", fruitItem.Name, distM), true)
						end
						tryRequestEntrance(targetCf.Position)
					end
				end
				hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					targetDist = (targetCf.Position - hrp.Position).Magnitude
					distM = math.floor(targetDist / 3.57)
					updateUiStatus("Bay tới " .. fruitItem.Name, string.format("%s (%dm)", fruitItem.Name, distM), true)
					tweenToCFrame(targetCf, fruitItem)
					pullFruit(hrp, anchor, targetDist <= 35)
				end
			else
				clearBodyClip()
				updateUiStatus("Chờ nhân vật...", nil, false)
			end
		else
			table.clear(knownTargetCf)
			local protectedFruit = findProtectedUnstoredFruit()
			local idleHrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if protectedFruit then
				noFruitSince = nil
				if not webhookSentProtected[protectedFruit] then
					webhookSentProtected[protectedFruit] = true
					sendWebhook(
						"Giữ trái ngon — ĐÃ DỪNG HOP!",
						"Kho chứa trái này đã đầy, script đang giữ nguyên server để tránh mất trái.",
						15158332,
						{
							{ name = "Trái đang giữ", value = tostring(protectedFruit.Name), inline = true },
							{ name = "Giá trị", value = formatFruitValueText(protectedFruit), inline = true },
							{ name = "Server JobId", value = "`" .. tostring(game.JobId) .. "`", inline = false },
						}
					)
				end
				if idleHrp and isOverWater(idleHrp) then
					local safeCf, islandName = findNearestSafeIslandCFrame(idleHrp)
					if safeCf then
						if (safeCf.Position - idleHrp.Position).Magnitude > 1200 then
							if not tryPortalWarp(safeCf.Position) then
								tryRequestEntrance(safeCf.Position)
							end
						end
						idleHrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
						if idleHrp and isOverWater(idleHrp) then
							tweenToCFrame(safeCf)
						else
							clearBodyClip()
						end
						updateUiStatus("Về đảo: " .. tostring(islandName), protectedFruit.Name .. " (Đầy kho)", true)
					else
						ensureBodyClip(idleHrp)
						updateUiStatus("Giữ trái ngon: " .. protectedFruit.Name, protectedFruit.Name .. " (Đầy kho)", true)
					end
				else
					clearBodyClip()
					updateUiStatus("Giữ trái ngon: " .. protectedFruit.Name, protectedFruit.Name .. " (Đầy kho)", true)
				end
			elseif not hasBagFruit then
				if idleHrp and isOverWater(idleHrp) then
					ensureBodyClip(idleHrp)
				else
					clearBodyClip()
				end
				if not noFruitSince then
					noFruitSince = os.clock()
				end
				local left = math.max(0, HOP_WAIT_SECONDS - (os.clock() - noFruitSince))
				if left <= 0 then
					updateUiStatus("Đang hop server...", "Đang tìm SV", false)
					local okHop, hopMsg = hopServer()
					if not okHop then
						updateUiStatus(hopMsg or "Hop lỗi", "Không có", false)
					end
					noFruitSince = os.clock()
					task.wait(4)
				else
					updateUiStatus(string.format("Hop sau %.1fs", left), "Không có", false)
				end
			else
				clearBodyClip()
			end
		end

		task.wait(0.25)
	end
end)
