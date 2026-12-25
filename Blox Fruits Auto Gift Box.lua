-- Blox Fruits Auto Gift Box + Fast Attack (fixed tween on box break)
-- Chay truc tiep bang Madium.
-- Hop qua: tween toi gan + CombatController:Attack + Fast Attack (AttackSpeedMultiplier)
-- Khi hop vo + co quai: tween len attackHeight NGAY LAP TUC de ne quai
-- Quai vat (Enemies): LUON tween len dau quai + RegisterAttack + RegisterHit
--   Fast Attack BAT -> toc do nhanh 0.12s
--   Fast Attack TAT -> toc do mac dinh 0.5s

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local env = getgenv and getgenv() or _G
local TWEEN_SPEED = 190

-- Remote cho danh xa
local Net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local RegisterAttack = Net and (Net:FindFirstChild("RE/RegisterAttack") or Net:FindFirstChild("RegisterAttack"))
local RegisterHit = Net and (Net:FindFirstChild("RE/RegisterHit") or Net:FindFirstChild("RegisterHit"))

if env.BloxFruitsAutoGiftBox then
    env.BloxFruitsAutoGiftBox.running = false
    if env.BloxFruitsAutoGiftBox.restoreSpeed then env.BloxFruitsAutoGiftBox.restoreSpeed() end
    if env.BloxFruitsAutoGiftBox.stopTween then env.BloxFruitsAutoGiftBox.stopTween() end
    if env.BloxFruitsAutoGiftBox.gui then env.BloxFruitsAutoGiftBox.gui:Destroy() end
    if env.BloxFruitsAutoGiftBox.connections then
        for _, c in ipairs(env.BloxFruitsAutoGiftBox.connections) do c:Disconnect() end
    end
    if env.BloxFruitsAutoGiftBox.boxConnections then
        for _, c in pairs(env.BloxFruitsAutoGiftBox.boxConnections) do c:Disconnect() end
    end
end

local state = {
    running = true, enabled = true, opened = 0, killed = 0, storedFruits = 0,
    mode = 1, weaponType = "Sword", attackPos = "Tren dau",
    fastAttack = true,
    rangeFastAttack = true,
    autoPresent = true,
    gui = nil, connections = {},
    attackHeight = 7.5,
    flyHeight = 45,
    lastError = nil,
}
env.BloxFruitsAutoGiftBox = state
local blocked = {}
local collisionBefore = {}
local tweenCharacter, tweenHumanoid, tweenRoot, platformStandBefore, tweenHold, tweenNoclipConn
local tweenParts = {}
local originalAttackSpeed = {}

local function restoreSpeed()
    for character, original in pairs(originalAttackSpeed) do
        if character.Parent then
            character:SetAttribute("AttackSpeedMultiplier", original == false and nil or original)
        end
        originalAttackSpeed[character] = nil
    end
end
state.restoreSpeed = restoreSpeed

local function applyAttackSpeed(character)
    if state.fastAttack then
        if originalAttackSpeed[character] == nil then
            originalAttackSpeed[character] = character:GetAttribute("AttackSpeedMultiplier") or false
        end
        character:SetAttribute("AttackSpeedMultiplier", math.max(character:GetAttribute("AttackSpeedMultiplier") or 1, 2.5))
    elseif originalAttackSpeed[character] ~= nil then
        character:SetAttribute("AttackSpeedMultiplier", originalAttackSpeed[character] == false and nil or originalAttackSpeed[character])
        originalAttackSpeed[character] = nil
    end
end

local function stopTween()
    if tweenNoclipConn then tweenNoclipConn:Disconnect(); tweenNoclipConn = nil end
    if tweenHold then tweenHold:Destroy(); tweenHold = nil end
    if tweenHumanoid and tweenHumanoid.Parent then tweenHumanoid.PlatformStand = platformStandBefore or false end
    if tweenRoot and tweenRoot.Parent then
        tweenRoot.AssemblyLinearVelocity = Vector3.zero
        tweenRoot.AssemblyAngularVelocity = Vector3.zero
    end
    for part, oldValue in pairs(collisionBefore) do
        if part.Parent then part.CanCollide = oldValue end
        collisionBefore[part] = nil
    end
    table.clear(tweenParts)
    tweenCharacter, tweenHumanoid, tweenRoot, platformStandBefore = nil, nil, nil, nil
end
state.stopTween = stopTween

local function startTween(character, root, humanoid)
    stopTween()
    tweenCharacter, tweenHumanoid, tweenRoot = character, humanoid, root
    platformStandBefore = humanoid.PlatformStand
    humanoid.PlatformStand = true
    local hold = Instance.new("BodyVelocity")
    hold.Name = "AutoGiftTweenHold"
    hold.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    hold.Velocity = Vector3.zero
    hold.Parent = root
    tweenHold = hold
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            if collisionBefore[part] == nil then collisionBefore[part] = part.CanCollide end
            part.CanCollide = false
            table.insert(tweenParts, part)
        end
    end
    tweenNoclipConn = RunService.Stepped:Connect(function()
        for _, part in ipairs(tweenParts) do
            if part.Parent and part.CanCollide then part.CanCollide = false end
        end
    end)
end

local characterParts

local gui = Instance.new("ScreenGui")
gui.Name = "BloxFruitsAutoGiftBox"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
state.gui = gui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(256, 305)
frame.Position = UDim2.new(0, 16, 0.38, 0)
frame.BackgroundColor3 = Color3.fromRGB(25, 30, 39)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local button = Instance.new("TextButton")
button.Size = UDim2.new(1, -12, 0, 29)
button.Position = UDim2.fromOffset(6, 6)
button.BackgroundColor3 = Color3.fromRGB(39, 143, 83)
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 15
button.Font = Enum.Font.GothamBold
button.Text = "Auto Gift Box: BAT"
button.Parent = frame
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)

local function makeOption(y)
    local option = Instance.new("TextButton")
    option.Size = UDim2.new(1, -12, 0, 26)
    option.Position = UDim2.fromOffset(6, y)
    option.BackgroundColor3 = Color3.fromRGB(43, 53, 68)
    option.TextColor3 = Color3.fromRGB(235, 240, 247)
    option.TextSize = 11
    option.Font = Enum.Font.GothamBold
    option.Parent = frame
    Instance.new("UICorner", option).CornerRadius = UDim.new(0, 6)
    return option
end

local modeButton = makeOption(39)
local weaponButton = makeOption(68)
local posButton = makeOption(97)
local rangeButton = makeOption(126)
local heightButton = makeOption(155)
local presentButton = makeOption(184)
local testPresentButton = makeOption(213)
local modes = {"1: Mo hop + danh quai", "2: Mo hop, bo qua quai", "3: Chi danh quai ban mo"}
local weapons = {"Melee", "Fruit", "Gun", "Sword"}
local attackPositions = {"Tren dau", "Danh xa", "Gan"}
local heightValues = {5, 7.5, 10, 12.5, 15, 20}

local function refreshOptions()
    modeButton.Text = "Che do " .. modes[state.mode]
    weaponButton.Text = "Vu khi: " .. state.weaponType
    posButton.Text = "Vi tri danh: " .. state.attackPos
    rangeButton.Text = "Fast Attack: " .. (state.rangeFastAttack and "BAT" or "TAT")
    heightButton.Text = "Do cao danh: " .. state.attackHeight
    presentButton.Text = "Nhan qua gio: " .. (state.autoPresent and "BAT" or "TAT")
    testPresentButton.Text = "Test nhan qua (la ban)"
end
refreshOptions()

modeButton.MouseButton1Click:Connect(function()
    state.mode = state.mode % #modes + 1
    stopTween(); restoreSpeed(); refreshOptions()
end)
weaponButton.MouseButton1Click:Connect(function()
    local index = table.find(weapons, state.weaponType) or 0
    state.weaponType = weapons[index % #weapons + 1]
    refreshOptions()
end)
posButton.MouseButton1Click:Connect(function()
    local index = table.find(attackPositions, state.attackPos) or 0
    state.attackPos = attackPositions[index % #attackPositions + 1]
    refreshOptions()
end)
rangeButton.MouseButton1Click:Connect(function()
    state.rangeFastAttack = not state.rangeFastAttack
    refreshOptions()
end)
heightButton.MouseButton1Click:Connect(function()
    local index = table.find(heightValues, state.attackHeight) or 0
    state.attackHeight = heightValues[index % #heightValues + 1]
    refreshOptions()
end)
presentButton.MouseButton1Click:Connect(function()
    state.autoPresent = not state.autoPresent
    refreshOptions()
end)
testPresentButton.MouseButton1Click:Connect(function()
    state.forcePresentTest = true
    stopTween()
    setStatus("Dang test nut la ban + PresentPad...")
end)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -12, 0, 45)
status.Position = UDim2.fromOffset(6, 248)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(230, 235, 242)
status.TextSize = 11
status.TextWrapped = true
status.Font = Enum.Font.Gotham
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "Dang tim hop qua..."
status.Parent = frame

local function setStatus(message)
    if state.running and status.Parent then status.Text = message end
end

button.MouseButton1Click:Connect(function()
    state.enabled = not state.enabled
    button.Text = state.enabled and "Auto Gift Box: BAT" or "Auto Gift Box: TAT"
    button.BackgroundColor3 = state.enabled and Color3.fromRGB(39, 143, 83) or Color3.fromRGB(115, 57, 57)
    if not state.enabled then
        stopTween(); restoreSpeed()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if humanoid and root then humanoid:MoveTo(root.Position) end
        setStatus("Tam dung | Da mo: " .. state.opened)
    end
end)

local function tweenToBox(box, heightOffset)
    local character, root, humanoid = characterParts()
    if not character then return false end
    startTween(character, root, humanoid)
    local lastDistance = math.huge
    local lastProgress = os.clock()
    local lastStatus = 0
    local wasHigh = false

    while state.running and state.enabled and box.Parent and box:GetAttribute("GiftBoxState") == "Idle" do
        local dt = RunService.Heartbeat:Wait()
        if not state.running or not state.enabled or not box.Parent
            or player.Character ~= character or humanoid.Health <= 0 or not root.Parent then break end
        local core = box:FindFirstChild("Core")
        local baseTarget = (core and core:IsA("BasePart") and core.Position or box:GetPivot().Position)
            + Vector3.new(0, heightOffset or 3, 0)
        local actualDist = (baseTarget - root.Position).Magnitude
        if actualDist <= 8 then stopTween(); return true end
        local horizDist = Vector3.new(baseTarget.X - root.Position.X, 0, baseTarget.Z - root.Position.Z).Magnitude
        local flyHigh = horizDist > 40
        if flyHigh ~= wasHigh then wasHigh = flyHigh; lastDistance = math.huge end
        local target = flyHigh and (baseTarget + Vector3.new(0, state.flyHeight, 0)) or baseTarget
        local delta = target - root.Position
        local moveDist = delta.Magnitude
        if moveDist < lastDistance - 1 then lastDistance = moveDist; lastProgress = os.clock()
        elseif os.clock() - lastProgress > 6 then break end
        if moveDist > 0.01 then
            local step = math.min(moveDist, TWEEN_SPEED * math.min(dt, 0.1))
            root.CFrame = CFrame.new(root.Position + delta.Unit * step) * root.CFrame.Rotation
        end
        if os.clock() - lastStatus >= 0.15 then
            lastStatus = os.clock()
            setStatus(string.format("Tween: %.0f studs | Da mo: %d", actualDist, state.opened))
        end
    end
    stopTween()
    local finalDist = box.Parent and (box:GetPivot().Position - root.Position).Magnitude or math.huge
    return box.Parent ~= nil and finalDist <= 12
end

-- Tween len do cao attackHeight khi hop vo + co quai
local function tweenToHeight(targetPosition, height)
    local character, root, humanoid = characterParts()
    if not character then return false end
    startTween(character, root, humanoid)
    local target = targetPosition + Vector3.new(0, height, 0)
    local lastDistance = math.huge
    local lastProgress = os.clock()
    local lastStatus = 0
    local timeout = os.clock() + 5

    while state.running and state.enabled and os.clock() < timeout do
        local dt = RunService.Heartbeat:Wait()
        if not state.running or not state.enabled
            or player.Character ~= character or humanoid.Health <= 0 or not root.Parent then break end
        local delta = target - root.Position
        local distance = delta.Magnitude
        if distance <= 3 then stopTween(); return true end
        if distance < lastDistance - 1 then lastDistance = distance; lastProgress = os.clock()
        elseif os.clock() - lastProgress > 2 then break end
        if distance > 0.01 then
            local step = math.min(distance, TWEEN_SPEED * math.min(dt, 0.1))
            root.CFrame = CFrame.new(root.Position + delta.Unit * step) * root.CFrame.Rotation
        end
        if os.clock() - lastStatus >= 0.15 then
            lastStatus = os.clock()
            setStatus(string.format("Ne quai: %.0f studs", distance))
        end
    end
    stopTween()
    return false
end

-- KHONG quay vong quanh dau quai, chi dung tren dau
local function getEnemyTarget(enemyRoot, root)
    if state.attackPos == "Tren dau" then
        return enemyRoot.Position + Vector3.new(0, state.attackHeight, 0)
    elseif state.attackPos == "Danh xa" then
        local flat = Vector3.new(root.Position.X - enemyRoot.Position.X, 0, root.Position.Z - enemyRoot.Position.Z)
        local dir = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, 1)
        return enemyRoot.Position + dir * 25 + Vector3.new(0, state.attackHeight + 0.5, 0)
    end
    return enemyRoot.Position + Vector3.new(0, state.attackHeight, 0)
end

local function tweenToEnemy(enemy)
    local character, root, humanoid = characterParts()
    if not character then return false end
    startTween(character, root, humanoid)
    local lastDistance = math.huge
    local lastProgress = os.clock()
    local lastStatus = 0

    while state.running and state.enabled and enemy.Parent do
        local dt = RunService.Heartbeat:Wait()
        if not state.running or not state.enabled or not enemy.Parent then break end
        local enemyRoot = enemy:FindFirstChild("HumanoidRootPart")
        local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
        if not enemyRoot or not enemyHumanoid or enemyHumanoid.Health <= 0
            or player.Character ~= character or humanoid.Health <= 0 or not root.Parent then break end
        local target = getEnemyTarget(enemyRoot, root)
        local delta = target - root.Position
        local distance = delta.Magnitude
        if distance <= 3 then stopTween(); return true end
        if distance < lastDistance - 1 then lastDistance = distance; lastProgress = os.clock()
        elseif os.clock() - lastProgress > 3 then break end
        if distance > 0.01 then
            local step = math.min(distance, TWEEN_SPEED * math.min(dt, 0.1))
            root.CFrame = CFrame.new(root.Position + delta.Unit * step) * root.CFrame.Rotation
        end
        if os.clock() - lastStatus >= 0.15 then
            lastStatus = os.clock()
            setStatus(string.format("Den quai %s: %.0f", enemy.Name, distance))
        end
    end
    stopTween()
    return false
end

characterParts = function()
    local character = player.Character
    if not character then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if root and humanoid and humanoid.Health > 0 then return character, root, humanoid end
end

local function findBox(root)
    local folder = workspace:FindFirstChild("ChristmasGiftBoxes")
    if not folder then return end
    local best, bestDistance = nil, math.huge
    for _, box in ipairs(folder:GetChildren()) do
        if box.Name == "ChristmasGiftBox" and box:GetAttribute("GiftBoxState") == "Idle"
            and (blocked[box] or 0) < os.clock() then
            local distance = (box:GetPivot().Position - root.Position).Magnitude
            if distance < bestDistance then best, bestDistance = box, distance end
        end
    end
    return best, bestDistance
end

local function getWeapon(character, humanoid)
    local function matches(tool)
        if not tool or not tool:IsA("Tool") then return false end
        if state.weaponType == "Fruit" then
            return tool.ToolTip == "Blox Fruit" or tool.ToolTip == "Demon Fruit"
        end
        return tool.ToolTip == state.weaponType
    end
    local equipped = character:FindFirstChildOfClass("Tool")
    if matches(equipped) then return equipped end
    local backpack = player:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, tool in ipairs(backpack:GetChildren()) do
            if matches(tool) then
                humanoid:EquipTool(tool)
                task.wait(0.2)
                return character:FindFirstChild(tool.Name)
            end
        end
    end
    return nil
end

local combatUtil
local function getCombatUtil()
    if combatUtil then return combatUtil end
    local ok, mod = pcall(function() return require(game.ReplicatedStorage.Modules.CombatUtil) end)
    if ok and type(mod) == "table" then combatUtil = mod end
    return combatUtil
end

local function attackRange(enemyModel)
    if not RegisterAttack or not RegisterHit then return false end
    local hits = {}
    for _, part in pairs(enemyModel:GetChildren()) do
        if part:IsA("BasePart") then table.insert(hits, {enemyModel, part}) end
    end
    local primaryPart = enemyModel:FindFirstChild("Head") or enemyModel:FindFirstChild("HumanoidRootPart")
    if not primaryPart or #hits == 0 then return false end
    local ok, err = pcall(function()
        RegisterAttack:FireServer(0.0001)
        RegisterHit:FireServer(primaryPart, hits)
    end)
    if not ok then state.lastError = tostring(err); return false end
    return true
end

local function attackWith(tool, combat, enemyModel)
    if not tool then return false end
    local character = player.Character
    if character then applyAttackSpeed(character) end

    local EnemiesFolder = workspace:FindFirstChild("Enemies")
    if enemyModel and EnemiesFolder and enemyModel:IsDescendantOf(EnemiesFolder) then
        if attackRange(enemyModel) then return true end
    end

    local util = getCombatUtil()
    local weaponData = util and util:GetWeaponData(util:GetWeaponName(tool))
    if state.weaponType == "Fruit" and util and not weaponData then
        state.lastError = "Fruit nay khong co don M1"
        return false
    end
    local ok, err = pcall(function()
        if state.weaponType == "Gun" then
            if weaponData and weaponData.ShootStyle == "Gatling" then tool:Activate()
            else
                local input = {
                    UserInputType = Enum.UserInputType.MouseButton1,
                    UserInputState = Enum.UserInputState.Begin,
                    Position = UserInputService:GetMouseLocation(),
                    Changed = tool.Deactivated
                }
                combat:Attack(tool, input)
            end
        else
            combat:Attack(tool)
        end
    end)
    if not ok then state.lastError = tostring(err) end
    return ok
end

local function killGiftMob(enemy, combat, group, giftPosition)
    local deadline = os.clock() + 30
    local lastProgress = os.clock()
    local lastHealth = math.huge
    while state.running and state.enabled and state.mode ~= 2
        and enemy.Parent == workspace:FindFirstChild("Enemies")
        and os.clock() < deadline do
        local enemyRoot = enemy:FindFirstChild("HumanoidRootPart")
        local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
        if not enemyRoot or not enemyHumanoid then task.wait(0.2); continue end
        if enemyHumanoid.Health <= 0 then
            stopTween()
            state.killed += 1
            return
        end
        local character, root, humanoid = characterParts()
        if not character then stopTween(); return end
        local target = getEnemyTarget(enemyRoot, root)
        local distance = (target - root.Position).Magnitude
        if distance > 40 then
            if not tweenToEnemy(enemy) then return end
        else
            if tweenRoot ~= root or not tweenHold then
                startTween(character, root, humanoid)
            end
            if distance > 2.5 then
                root.CFrame = CFrame.lookAt(root.Position:Lerp(target, 0.5), enemyRoot.Position)
            else
                root.CFrame = CFrame.lookAt(root.Position, enemyRoot.Position)
            end
            local weapon = getWeapon(character, humanoid)
            if weapon then
                if not attackWith(weapon, combat, enemy) then
                    stopTween()
                    setStatus(state.lastError or "Vu khi khong danh duoc")
                    return
                end
            else
                stopTween()
                setStatus("Can vu khi: " .. state.weaponType)
                return
            end
            setStatus(string.format("Danh %s: %.0f HP | Ha: %d", enemy.Name, enemyHumanoid.Health, state.killed))
            task.wait(state.rangeFastAttack and 0.12 or 0.5)
        end
        if enemyHumanoid.Health < lastHealth then lastHealth = enemyHumanoid.Health; lastProgress = os.clock()
        elseif os.clock() - lastProgress > 7 then stopTween(); return end
    end
    stopTween()
    local finalHumanoid = enemy:FindFirstChildOfClass("Humanoid")
    if finalHumanoid and finalHumanoid.Health <= 0 then state.killed += 1 end
end

local mobQueue = {}
local pendingGifts = {}
local queuedEnemies = {}
local boxConnections = {}
local giftFolder = workspace:FindFirstChild("ChristmasGiftBoxes")
local enemiesFolder = workspace:FindFirstChild("Enemies")

local function prunePendingGifts()
    local now = os.clock()
    for i = #pendingGifts, 1, -1 do
        if now > pendingGifts[i].expires then table.remove(pendingGifts, i) end
    end
end

local function watchGift(box)
    if not box:IsA("Model") or boxConnections[box] then return end
    boxConnections[box] = box:GetAttributeChangedSignal("GiftBoxState"):Connect(function()
        if not state.running or state.mode ~= 3
            or box:GetAttribute("GiftBoxState") ~= "Broken"
            or box:GetAttribute("GiftBoxMob") ~= true then return end
        local character, root = characterParts()
        if not character then return end
        local position = box:GetPivot().Position
        local hitFrom = box:GetAttribute("GiftBoxHitFrom")
        if (position - root.Position).Magnitude > 30
            or typeof(hitFrom) ~= "Vector3"
            or (hitFrom - root.Position).Magnitude > 20 then return end
        prunePendingGifts()
        table.insert(pendingGifts, {position = position, expires = os.clock() + 2.5})
    end)
end

local watchedFolders = {}
local function bindGiftFolder(folder)
    if not folder or watchedFolders[folder] then return end
    watchedFolders[folder] = true
    for _, box in ipairs(folder:GetChildren()) do watchGift(box) end
    table.insert(state.connections, folder.ChildAdded:Connect(watchGift))
    table.insert(state.connections, folder.ChildRemoved:Connect(function(box)
        if boxConnections[box] then boxConnections[box]:Disconnect(); boxConnections[box] = nil end
    end))
end

local function bindEnemiesFolder(folder)
    if not folder or watchedFolders[folder] then return end
    watchedFolders[folder] = true
    table.insert(state.connections, folder.ChildAdded:Connect(function(enemy)
        task.delay(0.15, function()
            if not state.running or state.mode ~= 3 or queuedEnemies[enemy]
                or not enemy:IsA("Model") or enemy.Parent ~= folder then return end
            prunePendingGifts()
            for _, gift in ipairs(pendingGifts) do
                if (enemy:GetPivot().Position - gift.position).Magnitude <= 25 then
                    queuedEnemies[enemy] = true
                    table.insert(mobQueue, {enemy = enemy, position = gift.position})
                    break
                end
            end
        end)
    end))
end

bindGiftFolder(giftFolder)
bindEnemiesFolder(enemiesFolder)
table.insert(state.connections, workspace.ChildAdded:Connect(function(child)
    if child.Name == "ChristmasGiftBoxes" then bindGiftFolder(child)
    elseif child.Name == "Enemies" then bindEnemiesFolder(child) end
end))
state.boxConnections = boxConnections

local function isPresentWindow()
    local m = os.date("!*t").min
    return m >= 59 or m <= 2
end

local function tweenToPosition(targetPos, label)
    local character, root, humanoid = characterParts()
    if not character then return false end
    startTween(character, root, humanoid)
    local lastDistance = math.huge
    local lastProgress = os.clock()
    local lastStatus = 0
    local wasHigh = false

    while state.running and state.enabled and state.autoPresent do
        local dt = RunService.Heartbeat:Wait()
        if not state.running or not state.enabled
            or player.Character ~= character or humanoid.Health <= 0 or not root.Parent then break end
        local actualDist = (targetPos - root.Position).Magnitude
        if actualDist <= 8 then stopTween(); return true end
        local horizDist = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z).Magnitude
        local flyHigh = horizDist > 40
        if flyHigh ~= wasHigh then wasHigh = flyHigh; lastDistance = math.huge end
        local target = flyHigh and (targetPos + Vector3.new(0, state.flyHeight, 0)) or targetPos
        local delta = target - root.Position
        local moveDist = delta.Magnitude
        if moveDist < lastDistance - 1 then lastDistance = moveDist; lastProgress = os.clock()
        elseif os.clock() - lastProgress > 8 then break end
        if moveDist > 0.01 then
            local step = math.min(moveDist, TWEEN_SPEED * math.min(dt, 0.1))
            root.CFrame = CFrame.new(root.Position + delta.Unit * step) * root.CFrame.Rotation
        end
        if os.clock() - lastStatus >= 0.15 then
            lastStatus = os.clock()
            setStatus(string.format("%s: %.0f studs", label or "Den PresentPad", actualDist))
        end
    end
    stopTween()
    return false
end

local function clickDialogueStore()
    local pg = player:FindFirstChild("PlayerGui")
    local dlg = pg and pg:FindFirstChild("DialogueGui")
    local win = dlg and dlg:FindFirstChild("DialogueWindow")
    local opts = win and win:FindFirstChild("OptionsList")
    local scroller = opts and opts:FindFirstChild("Scroller")
    local opt3 = scroller and scroller:FindFirstChild("Option3")
    local btn = opt3 and opt3:FindFirstChild("Button")
    if btn and btn:IsA("GuiButton") and btn.Visible then
        if type(firesignal) == "function" then
            return pcall(firesignal, btn.Activated)
        elseif type(getconnections) == "function" then
            local ok, conns = pcall(getconnections, btn.Activated)
            if ok and conns[1] then
                return pcall(function() conns[1]:Fire() end)
            end
        end
    end
    return false
end

local function storeFruitsInBag()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local commF = remotes and remotes:FindFirstChild("CommF_")
    local character, _, humanoid = characterParts()
    local containers = { player:FindFirstChildOfClass("Backpack"), character }
    for _, container in ipairs(containers) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") then
                    if tool:GetAttribute("ToolType") == "HolidayGift" or string.find(tool.Name, "Holiday Gift", 1, true) then
                        if character and humanoid and tool.Parent ~= character then
                            humanoid:EquipTool(tool)
                            task.wait(0.25)
                        end
                        if not clickDialogueStore() then
                            pcall(function() tool:Activate() end)
                            local deadline = os.clock() + 2.5
                            while os.clock() < deadline do
                                if clickDialogueStore() then break end
                                task.wait(0.15)
                            end
                        end
                        task.wait(0.4)
                        if tool.Parent == nil or not tool:IsDescendantOf(game) then
                            state.storedFruits += 1
                        end
                    elseif commF and (tool.ToolTip == "Blox Fruit" or tool.ToolTip == "Demon Fruit"
                        or string.find(tool.Name, "Fruit", 1, true)) then
                        local origName = tool:GetAttribute("OriginalName") or tool.Name
                        local ok, res = pcall(function()
                            return commF:InvokeServer("StoreFruit", origName, tool)
                        end)
                        if ok and res ~= nil and res ~= false then
                            state.storedFruits += 1
                        end
                    end
                end
            end
        end
    end
end

local function teleportViaCompassButton()
    local pg = player:FindFirstChild("PlayerGui")
    local btn = pg and pg:FindFirstChild("HUDRoot")
    btn = btn and btn:FindFirstChild("Root")
    btn = btn and btn:FindFirstChild("HUD")
    btn = btn and btn:FindFirstChild("CoreSafeArea")
    btn = btn and btn:FindFirstChild("Compass")
    btn = btn and btn:FindFirstChild("Dial")
    btn = btn and btn:FindFirstChild("Events")
    btn = btn and btn:FindFirstChild("Event_Christmas Event")
    if not (btn and btn:IsA("GuiButton") and btn.Visible) then return false end
    if type(firesignal) == "function" then
        local ok = pcall(firesignal, btn.Activated)
        if ok then return true end
    end
    if type(getconnections) == "function" then
        local ok, conns = pcall(getconnections, btn.Activated)
        if ok and conns[1] then
            pcall(function() conns[1]:Fire() end)
            return true
        end
    end
    return false
end

local function findMyPresent()
    local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
    if not worldOrigin then return end
    for _, obj in ipairs(worldOrigin:GetChildren()) do
        if obj.Name == "Present" then
            local rh = obj:FindFirstChild("renderHighlight")
            local ownerVal = rh and rh:FindFirstChild("Value")
            if ownerVal and (ownerVal.Value == player or tostring(ownerVal.Value) == player.Name) then
                local box = obj:FindFirstChild("Box")
                local prompt = box and box:FindFirstChildOfClass("ProximityPrompt")
                if box and prompt then
                    return obj, box, prompt
                end
            end
        end
    end
end

local function handlePresentEvent(isTest)
    local pad = workspace:FindFirstChild("PresentPad")
    if not pad then
        setStatus("Khong tim thay PresentPad")
        task.wait(1)
        return
    end
    local padPos = pad.Position + Vector3.new(0, 12, 0)
    local _, startRoot = characterParts()
    if isTest or (startRoot and (padPos - startRoot.Position).Magnitude > 350) then
        if teleportViaCompassButton() then
            setStatus("Bam nut hop qua o la ban...")
            task.wait(1.5)
        elseif isTest then
            setStatus("Khong tim thay nut hop qua o la ban")
        end
    end
    local _, afterRoot = characterParts()
    if afterRoot and (padPos - afterRoot.Position).Magnitude > 25 then
        tweenToPosition(padPos, isTest and "Test: bay toi PresentPad" or "Sap phat qua! Bay toi")
    end
    local lastStore = 0
    local claimed = false
    local testEnd = isTest and (os.clock() + 3) or math.huge
    while state.running and state.enabled
        and ((isTest and os.clock() < testEnd) or (not isTest and state.autoPresent and isPresentWindow())) do
        local character, root = characterParts()
        if not character then task.wait(0.5); continue end
        local present, box, prompt = findMyPresent()
        if present and box and prompt then
            local boxTarget = box.Position + Vector3.new(0, 3, 0)
            if (boxTarget - root.Position).Magnitude > 8 then
                tweenToPosition(boxTarget, "Bay toi hop qua cua ban")
            end
            if type(fireproximityprompt) == "function" and prompt.Enabled then
                pcall(fireproximityprompt, prompt)
                claimed = true
                setStatus("Da mo hop qua cua ban! Dang cat trai...")
                task.wait(0.8)
                storeFruitsInBag()
            end
        elseif claimed and not isTest then
            break
        elseif (padPos - root.Position).Magnitude > 20 then
            tweenToPosition(padPos, "Quay lai PresentPad")
        end
        if os.clock() - lastStore >= 1 then
            lastStore = os.clock()
            storeFruitsInBag()
        end
        setStatus(string.format("Cho nhan qua @ PresentPad | Cat trai: %d", state.storedFruits))
        task.wait(0.5)
    end
    storeFruitsInBag()
    stopTween()
end

task.spawn(function()
    local ok, combat = pcall(function() return require(game.ReplicatedStorage.Controllers.CombatController) end)
    if not ok or type(combat) ~= "table" or type(combat.Attack) ~= "function" then
        setStatus("Khong tai duoc CombatController")
        return
    end

    while state.running do
        if state.forcePresentTest then
            state.forcePresentTest = false
            handlePresentEvent(true)
        elseif not state.enabled then task.wait(0.3)
        elseif state.autoPresent and isPresentWindow() then
            handlePresentEvent(false)
        elseif state.mode == 3 then
            local nextMob = table.remove(mobQueue, 1)
            if nextMob then killGiftMob(nextMob.enemy, combat, {nextMob.enemy}, nextMob.position)
            else setStatus("Cho quai tu hop ban mo | Ha: " .. state.killed); task.wait(0.2) end
        else
            local character, root, humanoid = characterParts()
            if not character then setStatus("Dang cho nhan vat..."); task.wait(1)
            else
                local box, distance = findBox(root)
                if not box then setStatus("Khong co hop gan | Da mo: " .. state.opened); task.wait(1)
                else
                    local giftPosition = box:GetPivot().Position
                    local giftEnemies = {}
                    local seenEnemies = {}
                    local enemies = workspace:FindFirstChild("Enemies")
                    local enemyConnection = enemies and enemies.ChildAdded:Connect(function(enemy)
                        task.delay(0.15, function()
                            if not seenEnemies[enemy] and enemy:IsA("Model") and enemy.Parent == enemies
                                and box:GetAttribute("GiftBoxMob") == true
                                and (enemy:GetPivot().Position - giftPosition).Magnitude <= 25 then
                                seenEnemies[enemy] = true
                                table.insert(giftEnemies, enemy)
                            end
                        end)
                    end)
                    local lastDistance = distance
                    local lastProgress = os.clock()
                    local lastHits = box:GetAttribute("GiftBoxHits") or 0
                    while state.running and state.enabled and state.mode ~= 3 and box.Parent
                        and not (state.autoPresent and isPresentWindow())
                        and box:GetAttribute("GiftBoxState") == "Idle" do
                        character, root, humanoid = characterParts()
                        if not character then break end
                        local target = box:GetPivot().Position
                        distance = (target - root.Position).Magnitude
                        if distance > 12 then
                            if not tweenToBox(box, 3) then
                                local stillIdle = box.Parent and box:GetAttribute("GiftBoxState") == "Idle"
                                local nowDist = box.Parent and (box:GetPivot().Position - root.Position).Magnitude or math.huge
                                if stillIdle and nowDist > 12 then
                                    blocked[box] = os.clock() + 20
                                    setStatus("Bo qua hop tween bi ket")
                                end
                                break
                            end
                            lastProgress = os.clock()
                            lastDistance = (box:GetPivot().Position - root.Position).Magnitude
                        else
                            local weapon = getWeapon(character, humanoid)
                            if weapon then
                                local attackOk = attackWith(weapon, combat, box)
                                if not attackOk then
                                    setStatus(state.lastError or ("Loi danh hop: " .. state.weaponType))
                                    if state.weaponType == "Fruit" and state.lastError == "Fruit nay khong co don M1" then task.wait(1) end
                                end
                            else
                                setStatus("Can vu khi: " .. state.weaponType)
                            end
                        end
                        local hits = box:GetAttribute("GiftBoxHits") or 0
                        if hits > lastHits or distance < lastDistance - 1 then
                            lastProgress = os.clock(); lastHits = hits; lastDistance = distance
                        end
                        if os.clock() - lastProgress > 8 then
                            blocked[box] = os.clock() + 20
                            setStatus("Bo qua hop bi ket")
                            break
                        end
                        task.wait(distance > 12 and 0.1 or (state.fastAttack and 0.12 or 0.55))
                    end
                    local broken = box:GetAttribute("GiftBoxState") == "Broken"
                    local spawnedMob = broken and box:GetAttribute("GiftBoxMob") == true
                    if spawnedMob and state.mode == 1 and state.running and state.enabled then
                        setStatus("Hop sinh quai; dang bay len tranh quai")
                        tweenToHeight(giftPosition, state.attackHeight)
                        local c, r, h = characterParts()
                        if c then startTween(c, r, h) end
                        task.wait(2.0)
                        if enemies then
                            for _, enemy in ipairs(enemies:GetChildren()) do
                                local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
                                if not seenEnemies[enemy] and enemy:IsA("Model")
                                    and enemyHumanoid and enemyHumanoid.Health > 0
                                    and (enemy:GetPivot().Position - giftPosition).Magnitude <= 25 then
                                    seenEnemies[enemy] = true
                                    table.insert(giftEnemies, enemy)
                                end
                            end
                        end
                        if #giftEnemies == 0 then stopTween() end
                    end
                    if enemyConnection then enemyConnection:Disconnect() end
                    if broken then state.opened += 1; setStatus("Da mo: " .. state.opened .. " | Tim hop tiep") end
                    if spawnedMob and state.mode == 1 then
                        for _, enemy in ipairs(giftEnemies) do
                            if not state.running or not state.enabled then break end
                            killGiftMob(enemy, combat, giftEnemies, giftPosition)
                        end
                    end
                end
            end
        end
    end
end)

print("Auto Gift Box + Fast Attack da tai.")
print("Fast Attack: " .. (state.rangeFastAttack and "BAT" or "TAT") .. " | Nut 'Fast Attack' tren GUI de doi")