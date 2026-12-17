--// Servisler
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

--// Ayarlar (Varsayılan her şey aktif)
local Settings = {
    MenuKey = Enum.KeyCode.Insert,
    ESPKey = Enum.KeyCode.P,
    FlyKey = Enum.KeyCode.F,
    WallCheckKey = Enum.KeyCode.V,
    TeamCheckKey = Enum.KeyCode.T,
    AutoLMBKey = Enum.KeyCode.B,
    NextTargetKey = Enum.KeyCode.Right,
    PrevTargetKey = Enum.KeyCode.Left,

    AimButton = Enum.UserInputType.MouseButton2,      -- Sağ tık aim assist
    AutoShootButton = Enum.UserInputType.MouseButton1, -- Sol tık FOV içi headshot

    MenuOpened = true,
    ESPEnabled = true,
    FlyEnabled = false,
    ShowFOV = true,
    WallCheck = true,
    TeamCheck = true,
    AutoHeadshotOnLMB = true,
    UseMousePos = false,       -- false: ekran merkezi (beyaz daire), true: fare imleci

    AimPart = "Head",
    FOV = 450,                 -- Ekrandaki büyük çember yarıçapı
    InstantSnap = true,        -- true: tak diye kafaya kilitler, false: yumuşak takip
    AimSpeed = 32,
    PredictionTime = 0.035,
    TargetGraceTime = 0.25,

    FlySpeed = 52,
}

--// Tema
local Theme = {
    BgMain = Color3.fromRGB(16, 18, 24),
    BgCard = Color3.fromRGB(24, 28, 37),
    BgTopbar = Color3.fromRGB(20, 23, 31),
    Border = Color3.fromRGB(46, 54, 72),
    Accent = Color3.fromRGB(92, 162, 255),
    AccentSoft = Color3.fromRGB(36, 58, 92),
    Success = Color3.fromRGB(68, 214, 152),
    Warning = Color3.fromRGB(255, 194, 71),
    Danger = Color3.fromRGB(255, 96, 108),
    TextPrimary = Color3.fromRGB(238, 242, 248),
    TextMuted = Color3.fromRGB(148, 160, 180),
}

--// Durum
local lockedTarget = nil
local lastVisibleTime = 0
local wasAiming = false
local bodyVelocity, bodyGyro
local highlights = {}
local activeTab = "Ana"
local tabButtons = {}
local tabPages = {}

local function GetCamera()
    return workspace.CurrentCamera
end

local function AddCorner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = inst
    return c
end

local function AddStroke(inst, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Theme.Border
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0.35
    s.Parent = inst
    return s
end

--// ============ TAKIM KONTROLÜ ============
local function IsTeammate(player, character)
    if not player or player == LocalPlayer then
        return true
    end

    local myTeamId = LocalPlayer:GetAttribute("TeamID")
    local theirTeamId = player:GetAttribute("TeamID")
    if myTeamId ~= nil and theirTeamId ~= nil and tostring(myTeamId) == tostring(theirTeamId) then
        return true
    end

    local char = character or player.Character
    if char then
        local allyLabel = char:FindFirstChild("AllyLabel", true)
        if allyLabel and allyLabel:IsA("BillboardGui") and allyLabel.Enabled then
            return true
        end
    end

    if LocalPlayer.Team and player.Team and LocalPlayer.Team == player.Team then
        return true
    end

    return false
end

--// ============ GUI ============
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("ProHubMenu")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ProHubMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Büyük Beyaz FOV Çemberi
local fovCircle = Instance.new("Frame")
fovCircle.Name = "FOVCircle"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.Parent = gui
Instance.new("UICorner", fovCircle).CornerRadius = UDim.new(1, 0)

local fovStroke = Instance.new("UIStroke", fovCircle)
fovStroke.Color = Color3.fromRGB(255, 255, 255)
fovStroke.Thickness = 1.4
fovStroke.Transparency = 0.25

-- Ana Pencere (Sürüklenebilir)
local mainWindow = Instance.new("Frame")
mainWindow.Name = "MainWindow"
mainWindow.Size = UDim2.fromOffset(336, 385)
mainWindow.Position = UDim2.fromOffset(22, 22)
mainWindow.BackgroundColor3 = Theme.BgMain
mainWindow.BackgroundTransparency = 0.08
mainWindow.Active = true
mainWindow.Parent = gui
AddCorner(mainWindow, 10)
AddStroke(mainWindow, Theme.Border, 1.2, 0.25)

-- Üst Bar
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Theme.BgTopbar
topBar.BorderSizePixel = 0
topBar.Parent = mainWindow
AddCorner(topBar, 10)

local titleLbl = Instance.new("TextLabel")
titleLbl.Position = UDim2.fromOffset(14, 0)
titleLbl.Size = UDim2.new(0.65, 0, 1, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "APEX // CONTROL"
titleLbl.TextColor3 = Theme.TextPrimary
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = topBar

local badgeLbl = Instance.new("TextLabel")
badgeLbl.AnchorPoint = Vector2.new(1, 0.5)
badgeLbl.Position = UDim2.new(1, -12, 0.5, 0)
badgeLbl.Size = UDim2.fromOffset(66, 22)
badgeLbl.BackgroundColor3 = Theme.AccentSoft
badgeLbl.Text = "PRO UI"
badgeLbl.TextColor3 = Theme.Accent
badgeLbl.Font = Enum.Font.GothamBold
badgeLbl.TextSize = 11
badgeLbl.Parent = topBar
AddCorner(badgeLbl, 6)

-- Sürükleme Mantığı
do
    local dragging = false
    local dragInput, dragStart, startPos

    topBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = mainWindow.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    topBar.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            mainWindow.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Sekme Çubuğu
local tabBar = Instance.new("Frame")
tabBar.Name = "TabBar"
tabBar.Position = UDim2.fromOffset(10, 48)
tabBar.Size = UDim2.new(1, -20, 0, 32)
tabBar.BackgroundColor3 = Theme.BgCard
tabBar.Parent = mainWindow
AddCorner(tabBar, 8)
AddStroke(tabBar, Theme.Border, 1, 0.45)

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabBar

-- İçerik Alanı
local contentHolder = Instance.new("Frame")
contentHolder.Name = "Content"
contentHolder.Position = UDim2.fromOffset(10, 88)
contentHolder.Size = UDim2.new(1, -20, 1, -98)
contentHolder.BackgroundTransparency = 1
contentHolder.Parent = mainWindow

local function CreatePage(name)
    local page = Instance.new("Frame")
    page.Name = name .. "Page"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = contentHolder

    local list = Instance.new("UIListLayout")
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 8)
    list.Parent = page

    tabPages[name] = page
    return page
end

local function SetActiveTab(name)
    activeTab = name
    for tabName, page in pairs(tabPages) do
        page.Visible = (tabName == name)
    end
    for tabName, btn in pairs(tabButtons) do
        local isSelected = (tabName == name)
        TweenService:Create(btn, TweenInfo.new(0.14), {
            BackgroundColor3 = isSelected and Theme.AccentSoft or Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = isSelected and 0 or 1,
            TextColor3 = isSelected and Theme.Accent or Theme.TextMuted,
        }):Play()
    end
end

local function CreateTab(name, order)
    local btn = Instance.new("TextButton")
    btn.Name = name .. "Tab"
    btn.LayoutOrder = order
    btn.Size = UDim2.new(0.31, 0, 0.78, 0)
    btn.BackgroundTransparency = 1
    btn.Text = name
    btn.TextColor3 = Theme.TextMuted
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12
    btn.Parent = tabBar
    AddCorner(btn, 6)

    btn.MouseButton1Click:Connect(function()
        SetActiveTab(name)
    end)

    tabButtons[name] = btn
    return CreatePage(name)
end

local anaPage = CreateTab("Ana", 1)
local aimPage = CreateTab("Aim & ESP", 2)
local movePage = CreateTab("Hareket", 3)

-- Yardımcı Kart & Satır Oluşturucular
local function CreateCard(parent, order, height)
    local card = Instance.new("Frame")
    card.LayoutOrder = order
    card.Size = UDim2.new(1, 0, 0, height)
    card.BackgroundColor3 = Theme.BgCard
    card.Parent = parent
    AddCorner(card, 8)
    AddStroke(card, Theme.Border, 1, 0.4)
    return card
end

-- Ana Sekme: Canlı Durum Kartı + Kısayollar Kartı
local statusCard = CreateCard(anaPage, 1, 168)
local statusPad = Instance.new("UIPadding", statusCard)
statusPad.PaddingTop = UDim.new(0, 10)
statusPad.PaddingBottom = UDim.new(0, 10)
statusPad.PaddingLeft = UDim.new(0, 12)
statusPad.PaddingRight = UDim.new(0, 12)

local statusTitle = Instance.new("TextLabel")
statusTitle.Size = UDim2.new(1, 0, 0, 18)
statusTitle.BackgroundTransparency = 1
statusTitle.Text = "CANLI DURUM"
statusTitle.TextColor3 = Theme.TextMuted
statusTitle.Font = Enum.Font.GothamBold
statusTitle.TextSize = 11
statusTitle.TextXAlignment = Enum.TextXAlignment.Left
statusTitle.Parent = statusCard

local statusText = Instance.new("TextLabel")
statusText.Position = UDim2.fromOffset(0, 22)
statusText.Size = UDim2.new(1, 0, 1, -22)
statusText.BackgroundTransparency = 1
statusText.RichText = true
statusText.TextColor3 = Theme.TextPrimary
statusText.Font = Enum.Font.Code
statusText.TextSize = 13
statusText.TextXAlignment = Enum.TextXAlignment.Left
statusText.TextYAlignment = Enum.TextYAlignment.Top
statusText.Parent = statusCard

local bindCard = CreateCard(anaPage, 2, 92)
local bindPad = Instance.new("UIPadding", bindCard)
bindPad.PaddingTop = UDim.new(0, 10)
bindPad.PaddingBottom = UDim.new(0, 10)
bindPad.PaddingLeft = UDim.new(0, 12)
bindPad.PaddingRight = UDim.new(0, 12)

local bindLbl = Instance.new("TextLabel")
bindLbl.Size = UDim2.new(1, 0, 1, 0)
bindLbl.BackgroundTransparency = 1
bindLbl.Text = "[INS] Menü  [P] ESP  [F] Uçuş  [V] Duvar  [T] Takım\n[LMB] FOV Oto Headshot  [RMB] Aim Assist\n[← / →] Hedef değiştir  [B] Oto LMB Aç/Kapa"
bindLbl.TextColor3 = Theme.TextMuted
bindLbl.Font = Enum.Font.Code
bindLbl.TextSize = 12
bindLbl.TextXAlignment = Enum.TextXAlignment.Left
bindLbl.TextYAlignment = Enum.TextYAlignment.Top
bindLbl.Parent = bindCard

-- Tıklanabilir Anahtar Satırları
local function CreateToggleRow(parent, order, labelText, initialValue, onToggle)
    local row = CreateCard(parent, order, 40)
    local pad = Instance.new("UIPadding", row)
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 10)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0.68, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = Theme.TextPrimary
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local btn = Instance.new("TextButton")
    btn.AnchorPoint = Vector2.new(1, 0.5)
    btn.Position = UDim2.new(1, 0, 0.5, 0)
    btn.Size = UDim2.fromOffset(72, 24)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.Parent = row
    AddCorner(btn, 6)

    local function paint(state)
        btn.Text = state and "AÇIK" or "KAPALI"
        btn.BackgroundColor3 = state and Color3.fromRGB(24, 66, 52) or Color3.fromRGB(68, 28, 34)
        btn.TextColor3 = state and Theme.Success or Theme.Danger
    end

    paint(initialValue)

    btn.MouseButton1Click:Connect(function()
        local nextVal = onToggle()
        paint(nextVal)
    end)

    return paint
end

--// ============ HEDEF & GÖRÜNÜRLÜK ============
local function GetHeadPart(character)
    if not character then return nil end
    local head = character:FindFirstChild("Head")
    if head and head:IsA("BasePart") then
        return head
    end
    local fallback = character:FindFirstChild(Settings.AimPart)
    return (fallback and fallback:IsA("BasePart")) and fallback or nil
end

local function IsAliveTarget(player, forceHead)
    if not player or player == LocalPlayer or player.Parent ~= Players then
        return false
    end
    local char = player.Character
    if not char or not char.Parent then
        return false
    end
    if Settings.TeamCheck and IsTeammate(player, char) then
        return false
    end

    local part = forceHead and GetHeadPart(char) or (char:FindFirstChild(Settings.AimPart) or GetHeadPart(char))
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not part or not part:IsA("BasePart") or not hum then
        return false
    end

    if hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
        return false
    end

    return true, char, part, hum
end

local function UpdateHighlights()
    for player, h in pairs(highlights) do
        if h and h.Parent then
            local ally = IsTeammate(player, player.Character)
            if Settings.TeamCheck and ally then
                h.Enabled = false
            else
                h.Enabled = Settings.ESPEnabled
                if player == lockedTarget then
                    h.FillColor = Theme.Warning
                    h.OutlineColor = Color3.fromRGB(255, 255, 210)
                    h.FillTransparency = 0.35
                else
                    h.FillColor = Theme.Danger
                    h.OutlineColor = Color3.fromRGB(255, 255, 255)
                    h.FillTransparency = 0.58
                end
            end
        end
    end
end

local paintESP, paintWall, paintTeam, paintAutoLMB, paintFOV, paintSnap, paintFly

local function updateMenu()
    mainWindow.Visible = Settings.MenuOpened

    local function tag(v)
        return v
            and '<font color="#44D698">AÇIK</font>'
            or '<font color="#FF606C">KAPALI</font>'
    end

    local targetName = (lockedTarget and IsAliveTarget(lockedTarget, false))
        and ('<font color="#FFC247">' .. lockedTarget.Name .. '</font>')
        or '<font color="#94A0B4">-</font>'

    statusText.Text = table.concat({
        "ESP:             " .. tag(Settings.ESPEnabled),
        "Uçuş:            " .. tag(Settings.FlyEnabled),
        "Duvar kontrolü:  " .. tag(Settings.WallCheck),
        "Takım kontrolü:  " .. tag(Settings.TeamCheck),
        "Oto LMB HS:      " .. tag(Settings.AutoHeadshotOnLMB),
        "Ani kilit:       " .. tag(Settings.InstantSnap),
        "Hedef:           " .. targetName,
    }, "\n")

    if paintESP then paintESP(Settings.ESPEnabled) end
    if paintWall then paintWall(Settings.WallCheck) end
    if paintTeam then paintTeam(Settings.TeamCheck) end
    if paintAutoLMB then paintAutoLMB(Settings.AutoHeadshotOnLMB) end
    if paintFOV then paintFOV(Settings.ShowFOV) end
    if paintSnap then paintSnap(Settings.InstantSnap) end
    if paintFly then paintFly(Settings.FlyEnabled) end

    UpdateHighlights()
end

paintESP = CreateToggleRow(aimPage, 1, "Oyuncu ESP [P]", Settings.ESPEnabled, function()
    Settings.ESPEnabled = not Settings.ESPEnabled
    updateMenu()
    return Settings.ESPEnabled
end)

paintWall = CreateToggleRow(aimPage, 2, "Duvar Kontrolü [V]", Settings.WallCheck, function()
    Settings.WallCheck = not Settings.WallCheck
    updateMenu()
    return Settings.WallCheck
end)

paintTeam = CreateToggleRow(aimPage, 3, "Takım Kontrolü [T]", Settings.TeamCheck, function()
    Settings.TeamCheck = not Settings.TeamCheck
    if lockedTarget and not IsAliveTarget(lockedTarget, false) then
        lockedTarget = nil
    end
    updateMenu()
    return Settings.TeamCheck
end)

paintAutoLMB = CreateToggleRow(aimPage, 4, "Sol Tık FOV Headshot [B]", Settings.AutoHeadshotOnLMB, function()
    Settings.AutoHeadshotOnLMB = not Settings.AutoHeadshotOnLMB
    updateMenu()
    return Settings.AutoHeadshotOnLMB
end)

paintFOV = CreateToggleRow(aimPage, 5, "FOV Çemberi", Settings.ShowFOV, function()
    Settings.ShowFOV = not Settings.ShowFOV
    updateMenu()
    return Settings.ShowFOV
end)

paintSnap = CreateToggleRow(aimPage, 6, "Ani Kilit (Snap)", Settings.InstantSnap, function()
    Settings.InstantSnap = not Settings.InstantSnap
    updateMenu()
    return Settings.InstantSnap
end)

paintFly = CreateToggleRow(movePage, 1, "Uçuş Modu [F]", Settings.FlyEnabled, function()
    Settings.FlyEnabled = not Settings.FlyEnabled
    ToggleFly(Settings.FlyEnabled)
    updateMenu()
    return Settings.FlyEnabled
end)

SetActiveTab("Ana")

--// ============ UÇUŞ ============
function ClearFlyForces(character)
    if bodyVelocity then bodyVelocity:Destroy() bodyVelocity = nil end
    if bodyGyro then bodyGyro:Destroy() bodyGyro = nil end

    local char = character or LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
end

function ToggleFly(state)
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
    bodyGyro.P = 12000
    bodyGyro.Parent = root

    hum.PlatformStand = true
end

LocalPlayer.CharacterAdded:Connect(function(newChar)
    Settings.FlyEnabled = false
    ClearFlyForces(newChar)
    updateMenu()
end)

Players.PlayerRemoving:Connect(function(player)
    highlights[player] = nil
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
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent = character

        highlights[player] = h
        UpdateHighlights()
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
    for _ = 1, 5 do
        local remaining = goal - currentOrigin
        if remaining.Magnitude <= 0.01 then return true end

        local result = workspace:Raycast(currentOrigin, remaining, params)
        if not result then return true end

        local hit = result.Instance
        if hit.Transparency >= 0.85 or not hit.CanCollide then
            table.insert(ignore, hit)
            params.FilterDescendantsInstances = ignore
            currentOrigin = result.Position + remaining.Unit * 0.05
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

local function GetCandidates(forceHead)
    local list = {}
    local cam = GetCamera()
    if not cam then return list end

    local ref = GetReferencePoint()

    for _, player in ipairs(Players:GetPlayers()) do
        local ok, char, part = IsAliveTarget(player, forceHead)
        if ok then
            local sp, onScreen = cam:WorldToViewportPoint(part.Position)
            if onScreen and sp.Z > 0 then
                local screenDist = (Vector2.new(sp.X, sp.Y) - ref).Magnitude
                if screenDist <= Settings.FOV and IsTargetVisible(char, part) then
                    table.insert(list, { player = player, dist = screenDist, part = part, char = char })
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

local function CycleTarget(direction)
    local list = GetCandidates(false)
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

local function AimAtPart(cam, targetChar, targetPart, dt, forceInstant)
    local aimPos = targetPart.Position

    if Settings.PredictionTime > 0 then
        local root = targetChar:FindFirstChild("HumanoidRootPart")
        local vel = (root and root:IsA("BasePart")) and root.AssemblyLinearVelocity or Vector3.zero
        aimPos += vel * Settings.PredictionTime
    end

    local camPos = cam.CFrame.Position
    if forceInstant or Settings.InstantSnap then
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

--// ============ TUŞLAR ============
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    local key = input.KeyCode

    if key == Settings.MenuKey then
        Settings.MenuOpened = not Settings.MenuOpened
        updateMenu()

    elseif key == Settings.ESPKey then
        Settings.ESPEnabled = not Settings.ESPEnabled
        updateMenu()

    elseif key == Settings.FlyKey then
        Settings.FlyEnabled = not Settings.FlyEnabled
        ToggleFly(Settings.FlyEnabled)
        updateMenu()

    elseif key == Settings.WallCheckKey then
        Settings.WallCheck = not Settings.WallCheck
        updateMenu()

    elseif key == Settings.TeamCheckKey then
        Settings.TeamCheck = not Settings.TeamCheck
        if lockedTarget and not IsAliveTarget(lockedTarget, false) then
            lockedTarget = nil
        end
        updateMenu()

    elseif key == Settings.AutoLMBKey then
        Settings.AutoHeadshotOnLMB = not Settings.AutoHeadshotOnLMB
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
    fovCircle.Visible = Settings.MenuOpened and Settings.ShowFOV
    fovCircle.Size = UDim2.fromOffset(Settings.FOV * 2, Settings.FOV * 2)
    fovCircle.Position = UDim2.fromOffset(ref.X, ref.Y)

    -- Kilitli hedef geçersiz olduysa bırak
    if lockedTarget and not IsAliveTarget(lockedTarget, false) then
        lockedTarget = nil
        updateMenu()
    end

    local rmbDown = UserInputService:IsMouseButtonPressed(Settings.AimButton)
    local lmbDown = Settings.AutoHeadshotOnLMB and UserInputService:IsMouseButtonPressed(Settings.AutoShootButton)

    -- 1. Sol Tık ile FOV içi otomatik headshot
    if lmbDown then
        local fovCandidates = GetCandidates(true)
        local best = fovCandidates[1]
        if best then
            if lockedTarget ~= best.player then
                lockedTarget = best.player
                updateMenu()
            end
            lastVisibleTime = now
            AimAtPart(cam, best.char, best.part, dt, true)
        end
    -- 2. Sağ Tık ile Aim Assist
    elseif rmbDown then
        local valid, char, part = IsAliveTarget(lockedTarget, false)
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
            local list = GetCandidates(false)
            if list[1] then
                lockedTarget = list[1].player
                lastVisibleTime = now
                updateMenu()
            end
        end

        local ok, targetChar, aimPart = IsAliveTarget(lockedTarget, false)
        if ok then
            AimAtPart(cam, targetChar, aimPart, dt, false)
        end
    elseif wasAiming then
        if lockedTarget ~= nil then
            lockedTarget = nil
            updateMenu()
        end
    end
    wasAiming = (rmbDown or lmbDown)

    -- 3. Uçuş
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
