-- ============================================================
-- AUTO CHEST FARM PRO - Blox Fruits
-- Quét workspace.Chests, chống pause, auto hop, auto team,
-- lưu config, menu kéo, tự chạy lại sau khi hop
-- ============================================================

local LP = game.Players.LocalPlayer
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

-- ===== CHỐNG GAMEPLAY PAUSED =====
pcall(function()
    GuiService:SetGameplayPausedNotificationEnabled(false)
end)

-- ===== CẤU HÌNH =====
local CONFIG = {
    ScanRadius     = 500,
    TeleportDelay  = 0.3,
    AutoHop        = true,
    HopDelay       = 2,
    TeamName       = "Marines",
    ConfigFolder   = "AutoChestHub",
    ConfigFile     = "config.json",
    ScriptUrl      = "https://raw.githubusercontent.com/torudz/toru/refs/heads/main/Chess.lua",
}

local isFarming = false
local char, hum, root
local statusLabel, toggleBtn, mainFrame
local collectedCount = 0
local visited = {}

-- ===== LƯU / ĐỌC CONFIG =====
local function getConfigPath()
    return CONFIG.ConfigFolder .. "/" .. CONFIG.ConfigFile
end

local function saveConfig()
    if not writefile then return end
    pcall(function()
        if makefolder then makefolder(CONFIG.ConfigFolder) end
        local data = HttpService:JSONEncode({
            AutoHop = CONFIG.AutoHop,
            TeamName = CONFIG.TeamName,
            TeleportDelay = CONFIG.TeleportDelay,
        })
        writefile(getConfigPath(), data)
    end)
end

local function loadConfig()
    if not (readfile and isfile) then return end
    pcall(function()
        local path = getConfigPath()
        if isfile(path) then
            local data = HttpService:JSONDecode(readfile(path))
            if data.AutoHop ~= nil then CONFIG.AutoHop = data.AutoHop end
            if data.TeamName then CONFIG.TeamName = data.TeamName end
            if data.TeleportDelay then CONFIG.TeleportDelay = data.TeleportDelay end
        end
    end)
end

-- ===== AUTO CHỌN PHE =====
local function autoTeam()
    local remotes = RS:FindFirstChild("Remotes")
    if remotes then
        local teamRemote = remotes:FindFirstChild("TeamChosen")
        if teamRemote then
            pcall(function() teamRemote:FireServer(CONFIG.TeamName) end)
        end
    end
end

-- ===== HOP SERVER =====
local function hopServer()
    saveConfig()
    local placeId = game.PlaceId
    local success, result = pcall(function()
        return HttpService:JSONDecode(
            game:HttpGet("https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100")
        )
    end)
    if success and result and result.data then
        for _, server in ipairs(result.data) do
            if server.id ~= game.JobId and tonumber(server.playing) < tonumber(server.maxPlayers) then
                pcall(function()
                    TeleportService:TeleportToPlaceInstance(placeId, server.id, LP)
                end)
                return
            end
        end
    end
    pcall(function() TeleportService:Teleport(placeId, LP) end)
end

-- ===== TÌM CHEST TRONG workspace.Chests =====
local function getChestsFolder()
    local chests = workspace:FindFirstChild("Chests")
    if chests then return chests end
    return workspace
end

local function findClosestChest()
    if not root then return nil end
    local folder = getChestsFolder()
    local closest, closestDist = nil, CONFIG.ScanRadius
    for _, obj in ipairs(folder:GetDescendants()) do
        local part = nil
        if obj.Name:lower():find("chest") then
            if obj:IsA("BasePart") then part = obj
            elseif obj:IsA("Model") then part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart") end
        end
        if part then
            local hasTouch = part:FindFirstChild("TouchInterest") ~= nil
            local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
            if hasTouch or hasPrompt then
                local key = tostring(math.floor(part.Position.X)) .. "_" .. tostring(math.floor(part.Position.Z))
                if not visited[key] then
                    local dist = (root.Position - part.Position).Magnitude
                    if dist < closestDist then
                        closest = { Part = part, Key = key, Name = obj.Name }
                        closestDist = dist
                    end
                end
            end
        end
    end
    return closest
end

local function teleportToChest(chestPart)
    if not root or not chestPart then return false end
    root.CFrame = CFrame.new(chestPart.Position + Vector3.new(0, 3, 0))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

-- ===== FARM LOOP =====
local function farmLoop()
    local emptyCount = 0
    while isFarming do
        task.wait(0.1)
        char = LP.Character
        if not char then task.wait(1) continue end
        hum = char:FindFirstChildOfClass("Humanoid")
        root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then task.wait(1) continue end

        local chest = findClosestChest()
        if chest then
            emptyCount = 0
            if statusLabel then statusLabel.Text = "Đến: " .. chest.Name .. " | Đã nhặt: " .. collectedCount end
            teleportToChest(chest.Part)
            visited[chest.Key] = true
            collectedCount = collectedCount + 1
            task.wait(CONFIG.TeleportDelay)
            local count = 0
            for _ in pairs(visited) do count = count + 1 end
            if count > 200 then visited = {} end
        else
            emptyCount = emptyCount + 1
            if statusLabel then statusLabel.Text = "Hết chest (" .. emptyCount .. ") | Đã nhặt: " .. collectedCount end
            if CONFIG.AutoHop and emptyCount >= 3 then
                if statusLabel then statusLabel.Text = "Đang hop server..." end
                task.wait(CONFIG.HopDelay)
                hopServer()
                break
            end
            task.wait(1)
        end
    end
end

-- ===== KÉO THẢ MENU =====
local function makeDraggable(frame)
    local dragging, dragStart, startPos
    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- ===== GUI =====
local function createGUI()
    local sg = Instance.new("ScreenGui")
    sg.Name = "AutoChestPro"
    sg.ResetOnSpawn = false
    sg.Parent = LP:WaitForChild("PlayerGui")

    mainFrame = Instance.new("Frame")
    mainFrame.Size = UDim2.new(0, 250, 0, 140)
    mainFrame.Position = UDim2.new(0, 30, 0, 120)
    mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = mainFrame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.Text = "Auto Chest Pro"
    title.TextColor3 = Color3.fromRGB(255, 200, 50)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.Parent = mainFrame

    toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(1, -20, 0, 35)
    toggleBtn.Position = UDim2.new(0, 10, 0, 38)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
    toggleBtn.Text = "TẮT"
    toggleBtn.TextColor3 = Color3.new(1,1,1)
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.TextSize = 16
    toggleBtn.BorderSizePixel = 0
    toggleBtn.Parent = mainFrame

    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(0, 6)
    bc.Parent = toggleBtn

    statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -20, 0, 50)
    statusLabel.Position = UDim2.new(0, 10, 0, 82)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Đang tắt"
    statusLabel.TextColor3 = Color3.fromRGB(200,200,200)
    statusLabel.Font = Enum.Font.Code
    statusLabel.TextSize = 11
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.TextYAlignment = Enum.TextYAlignment.Top
    statusLabel.TextWrapped = true
    statusLabel.Parent = mainFrame

    toggleBtn.MouseButton1Click:Connect(function()
        isFarming = not isFarming
        if isFarming then
            toggleBtn.Text = "BẬT"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            collectedCount = 0
            visited = {}
            task.spawn(farmLoop)
        else
            toggleBtn.Text = "TẮT"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
            statusLabel.Text = "Đã tắt"
        end
    end)

    makeDraggable(mainFrame)
end

-- ===== AUTO RE-EXECUTE SAU KHI TELEPORT =====
local queueFunc = queue_on_teleport or queueteleport
    or (syn and syn.queue_on_teleport)
    or (fluxus and fluxus.queue_on_teleport)

if queueFunc then
    LP.OnTeleport:Connect(function(state)
        if state == Enum.TeleportState.Started then
            saveConfig()
            pcall(function()
                queueFunc('loadstring(game:HttpGet("' .. CONFIG.ScriptUrl .. '"))()')
            end)
        end
    end)
end

-- ===== KHỞI ĐỘNG =====
loadConfig()
createGUI()

task.spawn(function()
    task.wait(3)
    autoTeam()
end)

LP.CharacterAdded:Connect(function()
    task.wait(2)
    autoTeam()
end)

print("[AutoChestPro] Đã chạy. Menu có thể kéo thả. Script URL: " .. CONFIG.ScriptUrl)