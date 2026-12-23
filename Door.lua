local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local LocalPlayer = Players.LocalPlayer
local CurrentRooms = workspace:WaitForChild("CurrentRooms")

local ESP_TAG = "__DOORS_ESP_V4_INSTANCE__"
local CLEANUP_KEY = "__DOORS_ESP_CLEANUP__"

-- Xóa toàn bộ instance, connection, GUI & khôi phục Lighting nếu chạy lại script
if typeof(shared[CLEANUP_KEY]) == "function" then
	pcall(shared[CLEANUP_KEY])
	shared[CLEANUP_KEY] = nil
end

for _, inst in ipairs(workspace:GetChildren()) do
	if inst:GetAttribute(ESP_TAG) == true then
		inst:Destroy()
	end
end

local CONFIG = {
	DoorColor = Color3.fromRGB(0, 255, 140),
	LockedDoorColor = Color3.fromRGB(255, 90, 90),
	ChestColor = Color3.fromRGB(255, 200, 60),
	LeverColor = Color3.fromRGB(80, 200, 255),
	KeyColor = Color3.fromRGB(220, 90, 255),
	ItemColor = Color3.fromRGB(255, 220, 120),
	BookColor = Color3.fromRGB(255, 100, 220),
	PaperColor = Color3.fromRGB(255, 245, 140),
	PadlockColor = Color3.fromRGB(255, 120, 80),
	EntityColor = Color3.fromRGB(225, 75, 105),
	FillTransparency = 0.75,
	OutlineTransparency = 0.05,
	EspUpdateInterval = 0.12,
	SpeedEnabled = true,
	SpeedBonus = 7,
	AutoCrouchEnabled = true,
	AutoCrouchRange = 5,

	FullbrightEnabled = true,
	AutoOnlyWhenDark = false,
	DarkBrightnessThreshold = 1.2,
	TargetBrightness = 2.2,
	TargetAmbient = Color3.fromRGB(165, 165, 175),
	TargetOutdoorAmbient = Color3.fromRGB(175, 175, 185),

	AutoLootGold = true,
	AutoOpenDrawers = true,
	AutoOpenChests = true,
	AutoUnlockDoors = true,
	AutoPickupBooks = true,
	AutoPickupPaper = true,
	AutoSolveLibrary = true,
	AutoPadlockRange = 22,
	AutoInteractRange = 14,
	AutoUnlockRange = 20,
	InteractCooldown = 0.25,

	EntityAlertEnabled = true,
	EntityAlertSound = true,
	EntityHighlight = true,
	EntityAlertRange = 180,
	EntitySoundInterval = 1.5,
	EntityNames = {
		"RushMoving",
		"AmbushMoving",
		"Eyes",
		"Screech",
		"SeekMoving",
		"A90",
		"Dread",
		"FigureRig",
		"Dupe",
		"Halt",
	},
}

local ENTITY_SET: { [string]: boolean } = {}
for _, name in ipairs(CONFIG.EntityNames) do
	ENTITY_SET[name] = true
end

local connections: { RBXScriptConnection } = {}
local roomConnections: { [Instance]: RBXScriptConnection } = {}
local tracked = {} -- [Instance] = { kind, highlight, billboard, label, adornee, room }
local trackedEntities: { [Instance]: { highlight: Highlight?, billboard: BillboardGui?, label: TextLabel? } } = {}
local promptCooldowns: { [ProximityPrompt]: number } = {}
local autoPrompts: { [ProximityPrompt]: string } = {}
local scriptActive = true

-- Alert GUI (ưu tiên CoreGui nếu executor cho phép, fallback PlayerGui)
local alertGui: ScreenGui?
local alertLabel: TextLabel?
local alertBorder: Frame?
local alertBorderStroke: UIStroke?
local alertSound: Sound?
local lastEntitySoundAt = -math.huge

local function createAlertUi()
	local parent: Instance = LocalPlayer:WaitForChild("PlayerGui")
	pcall(function()
		if typeof(gethui) == "function" then
			parent = gethui()
		elseif game:GetService("CoreGui") then
			parent = game:GetService("CoreGui")
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "DOORS_EntityAlert_UI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999
	gui:SetAttribute(ESP_TAG, true)

	local banner = Instance.new("TextLabel")
	banner.Name = "AlertBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0.10, 0)
	banner.Size = UDim2.new(0.72, 0, 0, 90)
	banner.BackgroundColor3 = Color3.fromRGB(55, 18, 28)
	banner.BackgroundTransparency = 0.2
	banner.BorderSizePixel = 0
	banner.Font = Enum.Font.GothamBlack
	banner.TextSize = 24
	banner.TextWrapped = true
	banner.TextColor3 = Color3.fromRGB(245, 225, 230)
	banner.TextStrokeTransparency = 0.65
	banner.Visible = false
	banner.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = Vector2.new(300, 90)
	sizeLimit.MaxSize = Vector2.new(760, 90)
	sizeLimit.Parent = banner

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner

	local stroke = Instance.new("UIStroke")
	stroke.Color = CONFIG.EntityColor
	stroke.Thickness = 1.5
	stroke.Parent = banner

	local border = Instance.new("Frame")
	border.Name = "DangerBorder"
	border.Size = UDim2.fromScale(1, 1)
	border.BackgroundTransparency = 1
	border.BorderSizePixel = 0
	border.Visible = false
	border.Parent = gui

	local borderStroke = Instance.new("UIStroke")
	borderStroke.Color = CONFIG.EntityColor
	borderStroke.Thickness = 5
	borderStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	borderStroke.Parent = border

	local ok = pcall(function()
		gui.Parent = parent
	end)
	if not ok then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end

	local snd = Instance.new("Sound")
	snd.Name = "DOORS_AlertSound"
	snd.SoundId = "rbxassetid://9118823101"
	snd.Volume = 1
	snd.Parent = SoundService

	alertGui = gui
	alertLabel = banner
	alertBorder = border
	alertBorderStroke = borderStroke
	alertSound = snd
end

createAlertUi()

-- Lưu Lighting gốc để khôi phục khi chạy lại / cleanup
local originalLighting = {
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	GlobalShadows = Lighting.GlobalShadows,
	FogEnd = Lighting.FogEnd,
}
local fullbrightApplied = false

local function restoreLighting()
	if not fullbrightApplied then return end
	Lighting.Brightness = originalLighting.Brightness
	Lighting.Ambient = originalLighting.Ambient
	Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient
	Lighting.GlobalShadows = originalLighting.GlobalShadows
	Lighting.FogEnd = originalLighting.FogEnd
	fullbrightApplied = false
end

local function updateLighting()
	if not CONFIG.FullbrightEnabled then
		restoreLighting()
		return
	end

	if not CONFIG.AutoOnlyWhenDark then
		fullbrightApplied = true
		Lighting.Brightness = CONFIG.TargetBrightness
		Lighting.Ambient = CONFIG.TargetAmbient
		Lighting.OutdoorAmbient = CONFIG.TargetOutdoorAmbient
		Lighting.GlobalShadows = false
		if Lighting.FogEnd > 0 and Lighting.FogEnd < 250 then
			Lighting.FogEnd = 1000
		end
		return
	end

	if not fullbrightApplied then
		originalLighting.Brightness = Lighting.Brightness
		originalLighting.Ambient = Lighting.Ambient
		originalLighting.OutdoorAmbient = Lighting.OutdoorAmbient
		originalLighting.GlobalShadows = Lighting.GlobalShadows
		originalLighting.FogEnd = Lighting.FogEnd
	end

	local lum = (originalLighting.Ambient.R + originalLighting.Ambient.G + originalLighting.Ambient.B) / 3
	local hour = Lighting.ClockTime
	local isDark = (originalLighting.Brightness <= CONFIG.DarkBrightnessThreshold)
		or (lum < 0.25)
		or (hour < 6 or hour > 19)

	if isDark then
		fullbrightApplied = true
		Lighting.Brightness = CONFIG.TargetBrightness
		Lighting.Ambient = CONFIG.TargetAmbient
		Lighting.OutdoorAmbient = CONFIG.TargetOutdoorAmbient
		Lighting.GlobalShadows = false
		if Lighting.FogEnd > 0 and Lighting.FogEnd < 250 then
			Lighting.FogEnd = 1000
		end
	else
		restoreLighting()
	end
end

local speedCharacter: Model? = nil
local baseSpeedBoost = 0
local appliedSpeedBoost: number? = nil

local function restoreSpeed()
	if speedCharacter and speedCharacter.Parent and appliedSpeedBoost
		and speedCharacter:GetAttribute("SpeedBoost") == appliedSpeedBoost then
		speedCharacter:SetAttribute("SpeedBoost", baseSpeedBoost)
	end
	speedCharacter = nil
	baseSpeedBoost = 0
	appliedSpeedBoost = nil
end

local function updateSpeed()
	local char = LocalPlayer.Character
	if char ~= speedCharacter then
		restoreSpeed()
		speedCharacter = char
		baseSpeedBoost = char and (tonumber(char:GetAttribute("SpeedBoost")) or 0) or 0
	end
	if not CONFIG.SpeedEnabled or not char or char:GetAttribute("Alive") == false then return end
	local currentBoost = tonumber(char:GetAttribute("SpeedBoost")) or 0
	if appliedSpeedBoost == nil or currentBoost ~= appliedSpeedBoost then
		baseSpeedBoost = currentBoost
	end
	local desiredBoost = baseSpeedBoost + CONFIG.SpeedBonus
	if currentBoost ~= desiredBoost then
		char:SetAttribute("SpeedBoost", desiredBoost)
		appliedSpeedBoost = desiredBoost
	end
end

local crouchCharacter: Model? = nil
local crouchState = nil
local autoCrouched = false
local crouchParts: { [BasePart]: boolean } = {}
local crouchRayParams = RaycastParams.new()
crouchRayParams.FilterType = Enum.RaycastFilterType.Exclude
crouchRayParams.CollisionGroup = "Player"
crouchRayParams.RespectCanCollide = true

local crouchOverlapParams = OverlapParams.new()
crouchOverlapParams.FilterType = Enum.RaycastFilterType.Exclude
crouchOverlapParams.CollisionGroup = "Player"
crouchOverlapParams.RespectCanCollide = true
crouchOverlapParams.MaxParts = 1

local function updateAutoCrouch()
	local char = LocalPlayer.Character
	if char ~= crouchCharacter then
		crouchCharacter = char
		crouchState = nil
		autoCrouched = false
		if char then
			crouchRayParams.FilterDescendantsInstances = { char }
			crouchOverlapParams.FilterDescendantsInstances = { char }
		end
	end
	if not CONFIG.AutoCrouchEnabled or not char or char:GetAttribute("Alive") == false then return end

	if not crouchState then
		local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local mainUI = gui and gui:FindFirstChild("MainUI")
		local initiator = mainUI and mainUI:FindFirstChild("Initiator")
		local module = initiator and initiator:FindFirstChild("Main_Game")
		if not module or not module:IsA("ModuleScript") then return end
		local ok, state = pcall(require, module)
		if not ok or type(state) ~= "table" or type(state.crouch) ~= "function" then return end
		crouchState = state
	end
	if crouchState.char ~= char then return end

	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local collision = char:FindFirstChild("Collision")
	local crouchCollision = collision and collision:FindFirstChild("CollisionCrouch")
	if not humanoid or not collision or not collision:IsA("BasePart")
		or not crouchCollision or not crouchCollision:IsA("BasePart") then return end

	local movement = humanoid.MoveDirection * Vector3.new(1, 0, 1)
	local needsCrouch = false
	local currentRoomNumber = LocalPlayer:GetAttribute("CurrentRoom")
	local currentRoom = currentRoomNumber and CurrentRooms:FindFirstChild(tostring(currentRoomNumber))
	local rawRoomName = currentRoom and currentRoom:GetAttribute("RawName")
	if type(rawRoomName) == "string" and rawRoomName:lower():find("crouch", 1, true) then
		needsCrouch = true
	end
	-- DOORS đánh dấu xe hành lý phải cúi bằng CrouchPart. Raycast vào
	-- mesh/Collision của xe có thể trượt qua khoảng trống ở chính giữa.
	for part in pairs(crouchParts) do
		if not part:IsDescendantOf(CurrentRooms) then
			crouchParts[part] = nil
		else
			local delta = part.Position - collision.Position
			local flatDistance = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDistance <= (autoCrouched and 11.5 or 9.5)
				and math.abs(delta.Y) <= 6 then
				needsCrouch = true
				break
			end
		end
	end
	if movement.Magnitude > 0.15 then
		local forward = movement.Unit * CONFIG.AutoCrouchRange
		local right = Vector3.new(-movement.Unit.Z, 0, movement.Unit.X)
		local standingOrigin = collision.Position + Vector3.new(0, collision.Size.Y * 0.28, 0)
		local crouchingOrigin = crouchCollision.Position + Vector3.new(0, crouchCollision.Size.Y * 0.2, 0)
		local upperHit = workspace:Raycast(standingOrigin, forward, crouchRayParams)
		if upperHit and upperHit.Instance:IsDescendantOf(CurrentRooms) then
			local rayNeedsCrouch = true
			for side = -1, 1 do
				local offset = side * 0.8
				if workspace:Raycast(crouchingOrigin + right * offset, forward, crouchRayParams) then
					rayNeedsCrouch = false
					break
				end
			end
			needsCrouch = needsCrouch or rayNeedsCrouch
		end
	end

	if needsCrouch and not crouchState.crouching then
		local ok = pcall(crouchState.crouch, true)
		if ok and crouchState.crouching then autoCrouched = true end
	elseif autoCrouched then
		if not crouchState.crouching then
			autoCrouched = false
		elseif not needsCrouch and #workspace:GetPartsInPart(collision, crouchOverlapParams) == 0 then
			pcall(crouchState.crouch)
			if not crouchState.crouching then autoCrouched = false end
		end
	end
end

local function getPart(inst: Instance, preferredName: string?): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		if preferredName then
			local named = inst:FindFirstChild(preferredName)
			if named and named:IsA("BasePart") then
				return named
			end
		end
		local nested = preferredName and inst:FindFirstChild(preferredName, true)
		return inst.PrimaryPart
			or (nested and nested:IsA("BasePart") and nested)
			or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function isDoorLocked(room: Instance, door: Instance): boolean
	if door:GetAttribute("Opened") == true then
		return false
	end
	local lock = door:FindFirstChild("Lock") or room:FindFirstChild("Lock")
	if lock then
		local unlockPrompt = lock:FindFirstChild("UnlockPrompt", true)
		if unlockPrompt and unlockPrompt:IsA("ProximityPrompt") then
			return unlockPrompt.Enabled
		end
		return true
	end
	if door:GetAttribute("Locked") == true or room:GetAttribute("Locked") == true then
		return true
	end
	return false
end

local function isLeverActivated(leverModel: Instance): boolean
	if leverModel:GetAttribute("Activated") == true or leverModel:GetAttribute("Pulled") == true then
		return true
	end
	local prompt = leverModel:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and not prompt.Enabled then
		return true
	end
	return false
end

local function isKeyTaken(keyInst: Instance): boolean
	if not keyInst.Parent then
		return true
	end
	if not keyInst:IsDescendantOf(CurrentRooms) or keyInst:IsDescendantOf(LocalPlayer) then
		return true
	end
	return false
end

local function removeEsp(target: Instance)
	local entry = tracked[target]
	if not entry then return end
	if entry.highlight then entry.highlight:Destroy() end
	if entry.billboard then entry.billboard:Destroy() end
	tracked[target] = nil
end

local function createEsp(room: Instance, target: Instance, kind: "Door" | "Chest" | "Lever" | "Key" | "Item" | "Book" | "Paper" | "Padlock")
	if tracked[target] then return end

	local adornee: BasePart?
	if kind == "Door" then
		adornee = getPart(target, "Door")
	elseif kind == "Lever" then
		adornee = target:IsA("BasePart") and target or getPart(target, "Main")
	elseif kind == "Key" then
		adornee = getPart(target, "Key") or getPart(target, "Handle") or getPart(target, nil)
	elseif kind == "Book" then
		adornee = getPart(target, "Base")
	elseif kind == "Paper" then
		adornee = getPart(target, "Handle")
	else
		adornee = getPart(target, nil)
	end
	if not adornee then return end

	local highlightTarget: Instance = adornee
	if kind == "Lever" and target:IsA("BasePart") and target.Parent and target.Parent.Name == "LeverForGate" then
		highlightTarget = target.Parent
	elseif kind ~= "Door" and target:IsA("Model") then
		highlightTarget = target
	end

	local highlight: Instance
	if kind == "Door" then
		-- SelectionBox vẽ khung bao trọn cánh cửa, không bám các lỗ của mesh.
		local box = Instance.new("SelectionBox")
		box.Name = "DoorESP_Box"
		box.Adornee = adornee
		box.LineThickness = 0.045
		box.SurfaceTransparency = 1
		highlight = box
	else
		local h = Instance.new("Highlight")
		h.Name = kind .. "ESP_Highlight"
		h.Adornee = highlightTarget
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillTransparency = CONFIG.FillTransparency
		h.OutlineTransparency = CONFIG.OutlineTransparency
		highlight = h
	end
	highlight:SetAttribute(ESP_TAG, true)
	highlight.Parent = workspace

	local billboard = Instance.new("BillboardGui")
	billboard.Name = kind .. "ESP_Label"
	billboard:SetAttribute(ESP_TAG, true)
	billboard.Adornee = adornee
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(165, 42)
	billboard.StudsOffset = Vector3.new(0, kind == "Door" and 3.5 or (kind == "Key" and 2.0 or 2.4), 0)
	billboard.Parent = workspace

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextStrokeTransparency = 0.25
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = billboard

	tracked[target] = {
		kind = kind,
		highlight = highlight,
		billboard = billboard,
		label = label,
		adornee = adornee,
		room = room,
	}
end

local function ensureEntityLabel(inst: Instance, data)
	if data.billboard then return end
	local part = getPart(inst, nil)
	if not part then return end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "EntityESP_Label"
	billboard:SetAttribute(ESP_TAG, true)
	billboard.Adornee = part
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(240, 54)
	billboard.StudsOffset = Vector3.new(0, 5, 0)
	billboard.Parent = workspace

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(65, 20, 30)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(245, 225, 230)
	label.TextStrokeTransparency = 0.6
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label

	data.billboard = billboard
	data.label = label
end

local function registerEntity(inst: Instance)
	if not CONFIG.EntityAlertEnabled then return end
	if not ENTITY_SET[inst.Name] then return end
	if trackedEntities[inst] then return end

	local hl: Highlight? = nil
	if CONFIG.EntityHighlight and (inst:IsA("Model") or inst:IsA("BasePart")) then
		local h = Instance.new("Highlight")
		h.Name = "EntityESP_Highlight"
		h:SetAttribute(ESP_TAG, true)
		h.Adornee = inst
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillColor = CONFIG.EntityColor
		h.OutlineColor = CONFIG.EntityColor
		h.FillTransparency = 0.7
		h.OutlineTransparency = 0.25
		h.Parent = workspace
		hl = h
	end

	local data = { highlight = hl, billboard = nil, label = nil }
	trackedEntities[inst] = data
	ensureEntityLabel(inst, data)
end

local function scanEntities()
	for _, child in ipairs(workspace:GetChildren()) do
		if ENTITY_SET[child.Name] then
			registerEntity(child)
		end
	end
	for _, desc in ipairs(CurrentRooms:GetDescendants()) do
		if ENTITY_SET[desc.Name] then
			registerEntity(desc)
		end
	end
end

table.insert(connections, workspace.ChildAdded:Connect(function(child)
	if ENTITY_SET[child.Name] then
		registerEntity(child)
	end
end))

table.insert(connections, CurrentRooms.DescendantAdded:Connect(function(desc)
	if ENTITY_SET[desc.Name] then
		registerEntity(desc)
	end
end))

scanEntities()

local function handleDescendant(room: Instance, desc: Instance)
	if desc.Name == "CrouchPart" and desc:IsA("BasePart") then
		crouchParts[desc] = true
	end
	if desc.Name == "Door" and desc.Parent == room then
		createEsp(room, desc, "Door")
	elseif desc.Name == "ChestBox" or desc.Name == "ChestBoxLocked" then
		createEsp(room, desc, "Chest")
	elseif desc.Name == "LeverForGate" then
		createEsp(room, desc, "Lever")
	elseif desc.Name == "Main" and desc.Parent and desc.Parent.Name == "LeverForGate" then
		createEsp(room, desc.Parent, "Lever")
	elseif desc.Name == "KeyObtain" then
		createEsp(room, desc, "Key")
	elseif desc.Name == "LiveHintBook" then
		createEsp(room, desc, "Book")
	elseif desc.Name == "LibraryHintPaper" then
		createEsp(room, desc, "Paper")
	elseif desc.Name == "Padlock" and desc.Parent and desc.Parent.Name == "Door" then
		createEsp(room, desc, "Padlock")
	elseif desc:IsA("ProximityPrompt") and desc.Name == "ModulePrompt" then
		local item = desc.Parent
		if item and item.Name ~= "KeyObtain" and item.Name ~= "LibraryHintPaper"
			and not item:FindFirstAncestor("KeyObtain") and not item:FindFirstAncestor("LibraryHintPaper") then
			createEsp(room, item, "Item")
		end
	end

	-- KeyObtain có thể xuất hiện trước các BasePart bên trong nó.
	local key = desc:FindFirstAncestor("KeyObtain")
	if key and key:IsDescendantOf(room) then
		createEsp(room, key, "Key")
	end
	local book = desc:FindFirstAncestor("LiveHintBook")
	if book and book:IsDescendantOf(room) then
		createEsp(room, book, "Book")
	end
	local paper = desc:FindFirstAncestor("LibraryHintPaper")
	if paper and paper:IsDescendantOf(room) then
		createEsp(room, paper, "Paper")
	end
	local padlock = desc:FindFirstAncestor("Padlock")
	if padlock and padlock.Parent and padlock.Parent.Name == "Door" then
		createEsp(room, padlock, "Padlock")
	end
end

local function scanRoom(room: Instance)
	if roomConnections[room] then return end
	roomConnections[room] = room.DescendantAdded:Connect(function(desc)
		handleDescendant(room, desc)
	end)

	local directDoor = room:FindFirstChild("Door")
	if directDoor then
		createEsp(room, directDoor, "Door")
	end

	for _, desc in ipairs(room:GetDescendants()) do
		handleDescendant(room, desc)
	end

end

table.insert(connections, CurrentRooms.ChildAdded:Connect(scanRoom))
for _, room in ipairs(CurrentRooms:GetChildren()) do
	scanRoom(room)
end

table.insert(connections, CurrentRooms.ChildRemoved:Connect(function(room)
	local conn = roomConnections[room]
	if conn then
		conn:Disconnect()
		roomConnections[room] = nil
	end
	for target, entry in pairs(tracked) do
		if entry.room == room then
			removeEsp(target)
		end
	end
end))

-- Auto-loot Gold & Auto-open Drawers
local function getPromptPosition(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if not parent then return nil end
	if parent:IsA("BasePart") then
		return parent.Position
	end
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	if parent:IsA("Model") then
		local pivot = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
		return pivot and pivot.Position or parent:GetPivot().Position
	end
	local part = parent:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

local function isGoldLootPrompt(prompt: ProximityPrompt): boolean
	if prompt.Name ~= "LootPrompt" then return false end
	local parent = prompt.Parent
	if not parent then return false end
	return parent.Name == "GoldPile" or parent:FindFirstAncestor("GoldPile") ~= nil
end

local function isDrawerPrompt(prompt: ProximityPrompt): boolean
	if prompt.Name ~= "ActivateEventPrompt" then return false end
	local parent = prompt.Parent
	while parent and parent ~= workspace do
		if parent.Name == "DrawerContainer" then
			return true
		end
		parent = parent.Parent
	end
	return false
end

local function isDoorUnlockPrompt(prompt: ProximityPrompt): boolean
	if prompt.Name ~= "UnlockPrompt" then return false end
	local lock = prompt:FindFirstAncestor("Lock")
	local door = lock and lock.Parent
	return door ~= nil and door.Name == "Door" and door:IsDescendantOf(CurrentRooms)
end

local function isChestPrompt(prompt: ProximityPrompt): boolean
	return prompt.Name == "ActivateEventPrompt"
		and prompt:FindFirstAncestor("ChestBox") ~= nil
end

local function isBookPrompt(prompt: ProximityPrompt): boolean
	return prompt.Name == "ActivateEventPrompt"
		and prompt:FindFirstAncestor("LiveHintBook") ~= nil
end

local function isPaperPrompt(prompt: ProximityPrompt): boolean
	return prompt.Name == "ModulePrompt"
		and prompt:FindFirstAncestor("LibraryHintPaper") ~= nil
end

-- Theo dõi prompt ở mọi vị trí trong CurrentRooms, kể cả ngoài Assets.
local function registerAutoPrompt(inst: Instance)
	if not inst:IsA("ProximityPrompt") then return end
	local kind = isGoldLootPrompt(inst) and "Gold"
		or isDrawerPrompt(inst) and "Drawer"
		or isChestPrompt(inst) and "Chest"
		or isDoorUnlockPrompt(inst) and "Unlock"
		or isBookPrompt(inst) and "Book"
		or isPaperPrompt(inst) and "Paper"
	if kind then autoPrompts[inst] = kind end
end

for _, desc in ipairs(CurrentRooms:GetDescendants()) do
	registerAutoPrompt(desc)
end
table.insert(connections, CurrentRooms.DescendantAdded:Connect(registerAutoPrompt))

local function tryTriggerPrompt(prompt: ProximityPrompt, origin: Vector3, now: number, unlockDoor: boolean?, strictRange: boolean?)
	if not prompt or not prompt.Parent or not prompt.Enabled then return end

	local lastTime = promptCooldowns[prompt]
	local cooldown = unlockDoor and math.max(1.5, prompt.HoldDuration + 0.5) or CONFIG.InteractCooldown
	if lastTime and (now - lastTime) < cooldown then
		return
	end

	local pos = getPromptPosition(prompt)
	if not pos then return end

	local allowedRange = strictRange and math.min(CONFIG.AutoInteractRange, prompt.MaxActivationDistance)
		or unlockDoor and (prompt.MaxActivationDistance > 0
		and math.min(CONFIG.AutoUnlockRange, prompt.MaxActivationDistance)
		or CONFIG.AutoUnlockRange) or (prompt.MaxActivationDistance > 0
		and math.min(CONFIG.AutoInteractRange, prompt.MaxActivationDistance + 4)
		or CONFIG.AutoInteractRange)

	if (pos - origin).Magnitude > allowedRange then
		return
	end

	promptCooldowns[prompt] = now

	local fired = false
	if typeof(fireproximityprompt) == "function" then
		fired = pcall(fireproximityprompt, prompt)
	end

	-- UnlockPrompt đôi khi vẫn Enabled sau khi executor gọi fireproximityprompt.
	-- Khi đó thử giữ prompt như thao tác tay, với cooldown riêng để không spam.
	if unlockDoor then
		task.delay(0.2, function()
			if not scriptActive or not prompt.Parent or not prompt.Enabled
				or not prompt:IsDescendantOf(CurrentRooms) then return end
			pcall(function()
				prompt:InputHoldBegin()
				task.delay(math.max(prompt.HoldDuration, 0.05), function()
					if scriptActive and prompt.Parent then
						pcall(prompt.InputHoldEnd, prompt)
					end
				end)
			end)
		end)
	elseif not fired then
		pcall(function()
			prompt:InputHoldBegin()
			task.delay(math.max(prompt.HoldDuration, 0.05), function()
				if prompt and prompt.Parent then
					pcall(prompt.InputHoldEnd, prompt)
				end
			end)
		end)
	end
end

local autoAccum = 0
local lastPadlockCode = ""
local lastPadlockAttempt = -math.huge

local function getLibraryCode(): string?
	local char = LocalPlayer.Character
	local paper = (char and char:FindFirstChild("LibraryHintPaper"))
		or LocalPlayer.Backpack:FindFirstChild("LibraryHintPaper")
	if not paper then return nil end
	local paperUi = paper:FindFirstChild("UI")
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local permUi = playerGui and playerGui:FindFirstChild("PermUI")
	local hints = permUi and permUi:FindFirstChild("Hints")
	if not paperUi or not hints then return nil end

	local code = table.create(5)
	for index = 1, 5 do
		local symbol = paperUi:FindFirstChild(tostring(index))
		if not symbol or not symbol:IsA("ImageLabel") then return nil end
		for _, icon in ipairs(hints:GetChildren()) do
			if icon.Name == "Icon" and icon:IsA("ImageLabel")
				and icon.ImageRectOffset == symbol.ImageRectOffset then
				local digit = icon:FindFirstChild("TextLabel")
				if digit and digit:IsA("TextLabel") and digit.Text:match("^%d$") then
					code[index] = digit.Text
					break
				end
			end
		end
		if not code[index] then return nil end
	end
	return table.concat(code)
end

local function trySolveLibrary(origin: Vector3, now: number)
	if not CONFIG.AutoSolveLibrary then return end
	local room = CurrentRooms:FindFirstChild("50")
	local door = room and room:FindFirstChild("Door")
	local padlock = door and door:FindFirstChild("Padlock")
	local locked = padlock and padlock:FindFirstChild("Padlocked")
	if not locked or not locked:IsA("BoolValue") or not locked.Value then return end
	local padlockPart = getPart(padlock, nil)
	if not padlockPart or (padlockPart.Position - origin).Magnitude > CONFIG.AutoPadlockRange then return end

	local code = getLibraryCode()
	if not code or (code == lastPadlockCode and now - lastPadlockAttempt < 3) then return end
	local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("RemotesFolder")
	local pl = remotes and remotes:FindFirstChild("PL")
	if not pl or not pl:IsA("RemoteEvent") then return end
	lastPadlockCode = code
	lastPadlockAttempt = now
	pl:FireServer(code)
end

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not CONFIG.AutoLootGold and not CONFIG.AutoOpenDrawers
		and not CONFIG.AutoOpenChests and not CONFIG.AutoUnlockDoors
		and not CONFIG.AutoPickupBooks and not CONFIG.AutoPickupPaper
		and not CONFIG.AutoSolveLibrary then return end
	autoAccum += dt
	if autoAccum < 0.12 then return end
	autoAccum = 0

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local origin = root.Position
	local now = os.clock()
	trySolveLibrary(origin, now)

	for prompt, kind in pairs(autoPrompts) do
		if not prompt:IsDescendantOf(CurrentRooms) then
			autoPrompts[prompt] = nil
			promptCooldowns[prompt] = nil
		elseif prompt.Enabled then
			if kind == "Gold" and CONFIG.AutoLootGold then
				tryTriggerPrompt(prompt, origin, now)
			elseif kind == "Drawer" and CONFIG.AutoOpenDrawers then
				tryTriggerPrompt(prompt, origin, now)
			elseif kind == "Chest" and CONFIG.AutoOpenChests then
				tryTriggerPrompt(prompt, origin, now)
			elseif kind == "Unlock" and CONFIG.AutoUnlockDoors then
				tryTriggerPrompt(prompt, origin, now, true)
			elseif kind == "Book" and CONFIG.AutoPickupBooks then
				tryTriggerPrompt(prompt, origin, now, false, true)
			elseif kind == "Paper" and CONFIG.AutoPickupPaper then
				tryTriggerPrompt(prompt, origin, now, false, true)
			end
		end
	end
end))

local function getEntityDirection(origin: Vector3, position: Vector3): string
	local camera = workspace.CurrentCamera
	if not camera then return "NEARBY" end
	local offset = position - origin
	if offset.Magnitude < 0.01 then return "HERE" end
	local direction = offset.Unit
	local forward = camera.CFrame.LookVector:Dot(direction)
	local right = camera.CFrame.RightVector:Dot(direction)
	if forward < -0.35 then return "BEHIND" end
	if right > 0.35 then return "RIGHT" end
	if right < -0.35 then return "LEFT" end
	return "AHEAD"
end

-- Cập nhật ESP và cảnh báo theo nhịp cố định thay vì mỗi khung hình.
local espAccum = 0
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	espAccum += dt
	if espAccum < CONFIG.EspUpdateInterval then return end
	espAccum = 0
	updateLighting()
	updateSpeed()
	updateAutoCrouch()

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position

	-- Cập nhật cảnh báo entity
	local nearestEntity: Instance? = nil
	local nearestDistance = math.huge
	local nearestPosition: Vector3? = nil
	local entityCount = 0
	for ent, data in pairs(trackedEntities) do
		if not ent:IsDescendantOf(workspace) then
			if data.highlight then data.highlight:Destroy() end
			if data.billboard then data.billboard:Destroy() end
			trackedEntities[ent] = nil
			continue
		end
		if not data.billboard or not data.billboard.Adornee or not data.billboard.Adornee.Parent then
			if data.billboard then data.billboard:Destroy() end
			data.billboard = nil
			data.label = nil
			ensureEntityLabel(ent, data)
		end
		local part = getPart(ent, nil)
		local distance = origin and part and (part.Position - origin).Magnitude or math.huge
		if data.label then
			data.label.Text = distance < math.huge
				and string.format("!! %s | %.0f studs !!", ent.Name, distance)
				or "!! " .. ent.Name .. " !!"
		end
		if ent.Name ~= "Dupe" or distance <= 45 then
			entityCount += 1
			if distance < nearestDistance then
				nearestEntity = ent
				nearestDistance = distance
				nearestPosition = part and part.Position or nil
			elseif not nearestEntity then
				nearestEntity = ent
			end
		end
	end

	if alertLabel then
		if CONFIG.EntityAlertEnabled and nearestEntity then
			local isNear = nearestDistance <= CONFIG.EntityAlertRange
			local direction = origin and nearestPosition and getEntityDirection(origin, nearestPosition) or "NEARBY"
			local distanceText = nearestDistance < math.huge and string.format("%.0f studs", nearestDistance) or "distance unknown"
			alertLabel.Text = string.format("!! DANGER: %s !!\n%s | %s%s", nearestEntity.Name, distanceText, direction,
				entityCount > 1 and string.format(" | +%d more", entityCount - 1) or "")
			alertLabel.BackgroundColor3 = isNear and Color3.fromRGB(55, 18, 28) or Color3.fromRGB(48, 37, 27)
			alertLabel.BackgroundTransparency = isNear and 0.2 or 0.3
			alertLabel.Visible = true
			if alertBorder then alertBorder.Visible = isNear end
			if alertBorderStroke and isNear then
				alertBorderStroke.Transparency = 0.62 + 0.15 * math.abs(math.sin(os.clock() * 4))
			end
			if isNear and CONFIG.EntityAlertSound and alertSound
				and os.clock() - lastEntitySoundAt >= CONFIG.EntitySoundInterval then
				lastEntitySoundAt = os.clock()
				pcall(function()
					alertSound:Stop()
					alertSound:Play()
				end)
			end
		else
			alertLabel.Visible = false
			if alertBorder then alertBorder.Visible = false end
			lastEntitySoundAt = -math.huge
		end
	end

	-- Cập nhật ESP
	local list = {}
	for target, entry in pairs(tracked) do
		if not target.Parent or not entry.adornee.Parent then
			removeEsp(target)
			if entry.kind == "Key" and target:IsDescendantOf(CurrentRooms) then
				createEsp(entry.room, target, "Key")
			end
			continue
		end
		if entry.kind == "Key" and isKeyTaken(target) then
			removeEsp(target)
			continue
		end
		if entry.kind == "Book" or entry.kind == "Paper" then
			local prompt = target:FindFirstChildWhichIsA("ProximityPrompt", true)
			if not prompt or not prompt.Enabled then
				removeEsp(target)
				continue
			end
		end
		if entry.kind == "Padlock" then
			local locked = target:FindFirstChild("Padlocked")
			if locked and locked:IsA("BoolValue") and not locked.Value then
				removeEsp(target)
				continue
			end
		end
		local dist = origin and (entry.adornee.Position - origin).Magnitude or 0
		table.insert(list, { target = target, entry = entry, dist = dist })
	end

	for _, item in ipairs(list) do
		local entry = item.entry
		local color = CONFIG.ChestColor
		local text = ""

		if entry.kind == "Door" then
			local locked = isDoorLocked(entry.room, item.target)
			color = locked and CONFIG.LockedDoorColor or CONFIG.DoorColor
			local roomNum = tonumber(entry.room.Name)
			local displayDoor = roomNum and tostring(roomNum + 1) or entry.room.Name
			text = string.format("Door %s%s\n%.0f studs", displayDoor, locked and " [LOCKED]" or "", item.dist)
		elseif entry.kind == "Lever" then
			local leverModel = item.target.Name == "Main" and item.target.Parent or item.target
			local done = leverModel and isLeverActivated(leverModel) or false
			color = done and Color3.fromRGB(130, 140, 160) or CONFIG.LeverColor
			text = string.format("LeverForGate%s\n%.0f studs", done and " [DONE]" or "", item.dist)
		elseif entry.kind == "Key" then
			color = CONFIG.KeyColor
			text = string.format("KeyObtain [Room %s]\n%.0f studs", entry.room.Name, item.dist)
		elseif entry.kind == "Item" then
			color = CONFIG.ItemColor
			local prompt = item.target:FindFirstChild("ModulePrompt", true)
			local itemName = prompt and prompt:IsA("ProximityPrompt") and prompt.ObjectText ~= ""
				and prompt.ObjectText or item.target.Name
			text = string.format("%s [ITEM]\n%.0f studs", itemName, item.dist)
		elseif entry.kind == "Book" then
			color = CONFIG.BookColor
			local symbol = "?"
			for _, child in ipairs(item.target:GetChildren()) do
				if child:IsA("MeshPart") and child.Name ~= "Neon" and child.Name ~= "Bindings"
					and child.Name ~= "BookBase" and child.Name ~= "Pages" then
					symbol = child.Name
					break
				end
			end
			text = string.format("Book [%s]\n%.0f studs", symbol, item.dist)
		elseif entry.kind == "Paper" then
			color = CONFIG.PaperColor
			text = string.format("Code Paper\n%.0f studs", item.dist)
		elseif entry.kind == "Padlock" then
			color = CONFIG.PadlockColor
			text = string.format("Library Padlock\n%.0f studs", item.dist)
		else
			local sideName = item.target.Parent and item.target.Parent.Parent and item.target.Parent.Parent.Name or "Side"
			text = string.format("%s (%s)\n%.0f studs", item.target.Name, sideName, item.dist)
		end

		if entry.kind == "Door" then
			entry.highlight.Visible = true
			entry.highlight.Color3 = color
		else
			entry.highlight.Enabled = true
			entry.highlight.FillColor = color
			entry.highlight.OutlineColor = color
		end

		entry.billboard.Enabled = true
		entry.label.Text = text
		entry.label.TextColor3 = color
	end
end))

-- Đăng ký hàm dọn dẹp cho lần chạy lại tiếp theo hoặc gọi tắt thủ công
shared[CLEANUP_KEY] = function()
	scriptActive = false
	for _, conn in ipairs(connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(connections)
	for room, conn in pairs(roomConnections) do
		conn:Disconnect()
		roomConnections[room] = nil
	end
	table.clear(promptCooldowns)
	table.clear(autoPrompts)
	table.clear(crouchParts)

	for target in pairs(tracked) do
		removeEsp(target)
	end

	for ent, data in pairs(trackedEntities) do
		if data.highlight then data.highlight:Destroy() end
		if data.billboard then data.billboard:Destroy() end
		trackedEntities[ent] = nil
	end

	if alertGui then alertGui:Destroy() end
	if alertSound then alertSound:Destroy() end

	for _, inst in ipairs(workspace:GetChildren()) do
		if inst:GetAttribute(ESP_TAG) == true then
			inst:Destroy()
		end
	end

	restoreLighting()
	restoreSpeed()
	if autoCrouched and crouchState and crouchState.crouching then
		local collision = crouchCharacter and crouchCharacter:FindFirstChild("Collision")
		if collision and collision:IsA("BasePart")
			and #workspace:GetPartsInPart(collision, crouchOverlapParams) == 0 then
			pcall(crouchState.crouch)
		end
	end
end
