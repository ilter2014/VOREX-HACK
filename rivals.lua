--// Servisler
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

--// Ayarlar
local Settings = {
    MenuKey = Enum.KeyCode.Insert,
    ESPKey = Enum.KeyCode.P,
    FlyKey = Enum.KeyCode.F,
    NextTargetKey = Enum.KeyCode.Right,
    PrevTargetKey = Enum.KeyCode.Left,
    AimButton = Enum.UserInputType.MouseButton2,

    MenuOpened = true,
    ESPEnabled = true,
    FlyEnabled = false,

    TeamCheck = false,
    WallCheck = true,
    UseMousePos = false,       -- false: ekran merkezi, true: fare
    AimPart = "Head",
    FOV = 450,
    InstantSnap = true,        -- true: anında kilitlenir, false: yumuşak geçiş
    AimSpeed = 50,
    PredictionTime = 0.03,
    TargetGraceTime = 0.2,

    FlySpeed = 50,
}

--// Durum
local lockedTarget = nil
local lastVisibleTime = 0
local wasAiming = false
local bodyVelocity, bodyGyro

local function GetCamera()
    return workspace.CurrentCamera
end

--// ============ GUI ============
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("AimMenu")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AimMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local fovCircle = Instance.new("Frame")
fovCircle.Name = "FOVCircle"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.Parent = gui
Instance.new("UICorner", fovCircle).CornerRadius = UDim.new(1, 0)

local fovStroke = Instance.new("UIStroke", fovCircle)
fovStroke.Color = Color3.new(1, 1, 1)
fovStroke.Thickness = 1
fovStroke.Transparency = 0.5

local menu = Instance.new("TextLabel")
menu.Name = "MenuPanel"
menu.Size = UDim2.fromOffset(245, 0)
menu.AutomaticSize = Enum.AutomaticSize.Y
menu.Position = UDim2.fromOffset(15, 15)
menu.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
menu.BackgroundTransparency = 0.25
menu.TextColor3 = Color3.new(1, 1, 1)
menu.Font = Enum.Font.Code
menu.TextSize = 14
menu.TextXAlignment = Enum.TextXAlignment.Left
menu.TextYAlignment = Enum.TextYAlignment.Top
menu.Parent = gui
Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 6)

local menuPadding = Instance.new("UIPadding", menu)
menuPadding.PaddingTop = UDim.new(0, 6)
menuPadding.PaddingBottom = UDim.new(0, 8)
menuPadding.PaddingLeft = UDim.new(0, 10)
menuPadding.PaddingRight = UDim.new(0, 10)

local function IsAliveTarget(player)
    if not player or player == LocalPlayer or player.Parent ~= Players then
        return false
    end
    if Settings.TeamCheck and LocalPlayer.Team and player.Team == LocalPlayer.Team then
        return false
    end

    local char = player.Character
    if not char or not char.Parent then
        return false
    end

    local part = char:FindFirstChild(Settings.AimPart)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not part or not part:IsA("BasePart") or not hum then
        return false
    end

    if hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
        return false
    end

    return true, char, part, hum
end

local function updateMenu()
    menu.Visible = Settings.MenuOpened
    local function s(v) return v and "AÇIK" or "KAPALI" end
    local targetName = (lockedTarget and IsAliveTarget(lockedTarget)) and lockedTarget.Name or "-"

    menu.Text = table.concat({
        "[INS]  Menü",
        "[P]    ESP: " .. s(Settings.ESPEnabled),
        "[F]    Uçuş: " .. s(Settings.FlyEnabled),
        "[RMB]  Aimbot (basılı tut)",
        "[← →]  Hedef değiştir",
        "Takım: " .. s(Settings.TeamCheck) .. " | Duvar: " .. s(Settings.WallCheck),
        "Hedef: " .. targetName,
    }, "\n")
end

--// ============ UÇUŞ ============
local function ClearFlyForces(character)
    if bodyVelocity then bodyVelocity:Destroy() bodyVelocity = nil end
    if bodyGyro then bodyGyro:Destroy() bodyGyro = nil end

    local char = character or LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if root and root:IsA("BasePart") then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    if hum then
        hum.PlatformStand = false
    end
end

local function ToggleFly(state)
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local hum = character and character:FindFirstChildOfClass("Humanoid")

    ClearFlyForces(character)
    if not state then return end
    if not root or not hum then
        Settings.FlyEnabled = false
        return
    end

    bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.Velocity = Vector3.zero
    bodyVelocity.MaxForce = Vector3.one * math.huge
    bodyVelocity.Parent = root

    bodyGyro = Instance.new("BodyGyro")
    bodyGyro.CFrame = root.CFrame
    bodyGyro.MaxTorque = Vector3.one * math.huge
    bodyGyro.P = 20000
    bodyGyro.Parent = root

    hum.PlatformStand = true
end

LocalPlayer.CharacterAdded:Connect(function(newChar)
    Settings.FlyEnabled = false
    ClearFlyForces(newChar)
    updateMenu()
end)

Players.PlayerRemoving:Connect(function(player)
    if player == lockedTarget then
        lockedTarget = nil
        updateMenu()
    end
end)

--// ============ ESP ============
local function SetupESP(player)
    if player == LocalPlayer then return end

    local function apply(character)
        if not character then return end
        local old = character:FindFirstChild("ESPHighlight")
        if old then old:Destroy() end

        local h = Instance.new("Highlight")
        h.Name = "ESPHighlight"
        h.Adornee = character
        h.FillColor = Color3.fromRGB(255, 0, 0)
        h.OutlineColor = Color3.new(1, 1, 1)
        h.FillTransparency = 0.5
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Enabled = Settings.ESPEnabled
        h.Parent = character
    end

    player.CharacterAdded:Connect(apply)
    if player.Character then apply(player.Character) end
end

for _, p in ipairs(Players:GetPlayers()) do SetupESP(p) end
Players.PlayerAdded:Connect(SetupESP)

--// ============ GÖRÜNÜRLÜK ============
local function IsTargetVisible(targetCharacter, targetPart)
    if not Settings.WallCheck then return true end
    local cam = GetCamera()
    if not cam then return false end

    local origin = cam.CFrame.Position
    local goal = targetPart.Position
    local delta = goal - origin
    if delta.Magnitude <= 0.01 then return true end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = { targetCharacter }
    if LocalPlayer.Character then table.insert(ignore, LocalPlayer.Character) end
    params.FilterDescendantsInstances = ignore

    local currentOrigin = origin
    for _ = 1, 8 do
        local remaining = goal - currentOrigin
        local dist = remaining.Magnitude
        if dist <= 0.01 then return true end

        local dir = remaining / dist
        local result = workspace:Raycast(currentOrigin, remaining, params)
        if not result then return true end

        local hit = result.Instance
        if hit.Transparency >= 0.85 or not hit.CanCollide then
            table.insert(ignore, hit)
            params.FilterDescendantsInstances = ignore
            currentOrigin = result.Position + dir * 0.06
        else
            return false
        end
    end

    return false
end

--// ============ HEDEF SEÇİMİ ============
local function GetReferencePoint()
    local cam = GetCamera()
    if Settings.UseMousePos then
        return UserInputService:GetMouseLocation()
    end
    return cam and (cam.ViewportSize / 2) or Vector2.zero
end

local function GetCandidates()
    local list = {}
    local cam = GetCamera()
    if not cam then return list end

    local ref = GetReferencePoint()

    for _, player in ipairs(Players:GetPlayers()) do
        local ok, char, part = IsAliveTarget(player)
        if ok then
            local sp, onScreen = cam:WorldToViewportPoint(part.Position)
            if onScreen and sp.Z > 0 then
                local screenDist = (Vector2.new(sp.X, sp.Y) - ref).Magnitude
                if screenDist <= Settings.FOV and IsTargetVisible(char, part) then
                    table.insert(list, { player = player, dist = screenDist })
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

local function CycleTarget(direction)
    local list = GetCandidates()
    if #list == 0 then
        lockedTarget = nil
        updateMenu()
        return
    end

    local index = 0
    for i, c in ipairs(list) do
        if c.player == lockedTarget then
            index = i
            break
        end
    end

    index = ((index - 1 + direction) % #list) + 1
    lockedTarget = list[index].player
    lastVisibleTime = os.clock()
    updateMenu()
end

--// ============ TUŞLAR ============
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    local key = input.KeyCode

    if key == Settings.MenuKey then
        Settings.MenuOpened = not Settings.MenuOpened
        updateMenu()

    elseif key == Settings.ESPKey then
        Settings.ESPEnabled = not Settings.ESPEnabled
        for _, p in ipairs(Players:GetPlayers()) do
            local h = p.Character and p.Character:FindFirstChild("ESPHighlight")
            if h then h.Enabled = Settings.ESPEnabled end
        end
        updateMenu()

    elseif key == Settings.FlyKey then
        Settings.FlyEnabled = not Settings.FlyEnabled
        ToggleFly(Settings.FlyEnabled)
        updateMenu()

    elseif key == Settings.NextTargetKey then
        CycleTarget(1)

    elseif key == Settings.PrevTargetKey then
        CycleTarget(-1)
    end
end)

--// ============ ANA DÖNGÜ ============
pcall(function()
    RunService:UnbindFromRenderStep("AimAndFly")
end)

RunService:BindToRenderStep("AimAndFly", Enum.RenderPriority.Last.Value, function(dt)
    local cam = GetCamera()
    if not cam then return end

    dt = math.clamp(dt, 0, 0.05)
    local now = os.clock()

    -- FOV çemberi
    local ref = GetReferencePoint()
    fovCircle.Visible = Settings.MenuOpened
    fovCircle.Size = UDim2.fromOffset(Settings.FOV * 2, Settings.FOV * 2)
    fovCircle.Position = UDim2.fromOffset(ref.X, ref.Y)

    -- Kilitli hedef öldüyse veya oyundan çıktıysa hemen bırak
    if lockedTarget and not IsAliveTarget(lockedTarget) then
        lockedTarget = nil
        updateMenu()
    end

    -- 1. Aimbot (sadece seçili tek kişiye kilitlenir)
    local aiming = UserInputService:IsMouseButtonPressed(Settings.AimButton)

    if aiming then
        local valid, char, part = IsAliveTarget(lockedTarget)
        if valid then
            local sp, onScreen = cam:WorldToViewportPoint(part.Position)
            local visible = onScreen and sp.Z > 0 and IsTargetVisible(char, part)

            if visible then
                lastVisibleTime = now
            elseif (now - lastVisibleTime) > Settings.TargetGraceTime then
                lockedTarget = nil
                valid = false
                updateMenu()
            end
        end

        if not valid and not lockedTarget then
            local list = GetCandidates()
            if list[1] then
                lockedTarget = list[1].player
                lastVisibleTime = now
                updateMenu()
            end
        end

        local ok, targetChar, aimPart = IsAliveTarget(lockedTarget)
        if ok then
            local aimPos = aimPart.Position

            if Settings.PredictionTime > 0 then
                local root = targetChar:FindFirstChild("HumanoidRootPart")
                local vel = (root and root:IsA("BasePart")) and root.AssemblyLinearVelocity or Vector3.zero
                aimPos += vel * Settings.PredictionTime
            end

            local camPos = cam.CFrame.Position
            if Settings.InstantSnap then
                cam.CFrame = CFrame.lookAt(camPos, aimPos)
            else
                local toTarget = aimPos - camPos
                if toTarget.Magnitude > 0.001 then
                    local targetLook = toTarget.Unit
                    local currentLook = cam.CFrame.LookVector
                    local alpha = math.clamp(1 - math.exp(-Settings.AimSpeed * dt), 0, 1)
                    local blendedLook = currentLook:Lerp(targetLook, alpha)
                    if blendedLook.Magnitude > 0.0001 then
                        cam.CFrame = CFrame.lookAt(camPos, camPos + blendedLook.Unit)
                    end
                end
            end
        end
    elseif wasAiming then
        if lockedTarget ~= nil then
            lockedTarget = nil
            updateMenu()
        end
    end
    wasAiming = aiming

    -- 2. Uçuş
    if Settings.FlyEnabled then
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")

        if not root or not bodyVelocity or not bodyGyro then
            ToggleFly(true)
        end

        if bodyVelocity and bodyGyro and root then
            local dir = Vector3.zero
            local cf = cam.CFrame

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cf.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cf.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end

            if dir.Magnitude > 0 then dir = dir.Unit end

            bodyVelocity.Velocity = dir * Settings.FlySpeed
            bodyGyro.CFrame = cf
        end
    elseif bodyVelocity or bodyGyro then
        ClearFlyForces()
    end
end)

updateMenu()
