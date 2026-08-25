-- Ensure script only runs once

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local lp = Players.LocalPlayer

-- --- CORE STATE VARIABLES ---
local selectedPlayers = {}
local assignedItems = {}
local voidedPlayers = {}
local propsCache = {}

local activeMode = "None"
local targetMode = "Orbit"

-- Dual Geometry States
local activeRevolve = "Spin"
local activeRotate = "Normal Rotate"

local rgbMode = "OFF" -- Dyna, Shift, Disco, OFF

local robotSwitchToggle = false
local lastNetworkUpdate = 0
local NETWORK_RATE = 1 / 16 -- Throttled network updates for anti-lag/anti-kick limit

local lastRobotTick = 0
local ROBOT_RATE = 0.1 -- Heavily optimized, low frame rate specifically for Robot mode (~3 FPS)

-- Velocity Prediction: Predicts position based on relative speed (e.g., speed 40 * 0.375 = 15 studs ahead)
local PREDICTION_FACTOR = 0.3

local lastStartTick = 0
local angle = 0

-- --- THEME & COLORS ---
local Colors = {
    Background = Color3.fromRGB(15, 15, 17),
    Surface = Color3.fromRGB(24, 24, 28),
    Primary = Color3.fromRGB(30, 215, 96),
    Danger = Color3.fromRGB(235, 64, 52),
    Warning = Color3.fromRGB(220, 150, 40),
    Purple = Color3.fromRGB(120, 70, 200),
    Text = Color3.fromRGB(240, 240, 240),
    SubText = Color3.fromRGB(150, 150, 150)
}

-- --- NOTIFICATION HELPER ---
local function sendNotif(title, text, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = duration or 5})
    end)
end

-- --- REMOTE UTILITIES ---
local function clearProps()
    pcall(function()
        ReplicatedStorage:WaitForChild("RE"):WaitForChild("1Clea1rTool1s"):FireServer("ClearAllProps")
    end)
    task.wait(0.6)
end

local function spawnProp(propName, category)
    pcall(function()
        ReplicatedStorage:WaitForChild("RE"):WaitForChild("1Clea1rTool1s"):FireServer("RequestingPropName", propName, category)
    end)
end

-- --- BANKAI PROP PANEL GUI DESIGN ---
local gui = Instance.new("ScreenGui")
gui.Parent = CoreGui
gui.Name = "OrbitalPremiumUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local ClickSound = Instance.new("Sound")
ClickSound.SoundId = "rbxassetid://876939830"
ClickSound.Volume = 1
ClickSound.Parent = gui
local function PlayClick() ClickSound:Play() end

local mainFrame = Instance.new("Frame")
mainFrame.Parent = gui
mainFrame.Size = UDim2.new(0, 300, 0, 560)
mainFrame.Position = UDim2.new(0.5, -150, 0.5, -280)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 20)

local mainStroke = Instance.new("UIStroke")
mainStroke.Parent = mainFrame
mainStroke.Thickness = 2

local gradient = Instance.new("UIGradient")
gradient.Parent = mainFrame
gradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(25,25,25)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10,10,10))
}

task.spawn(function()
    while gui.Parent do
        mainStroke.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        task.wait(0.03)
    end
end)

local header = Instance.new("Frame")
header.Parent = mainFrame
header.Size = UDim2.new(1, -20, 0, 50)
header.Position = UDim2.new(0, 10, 0, 0)
header.BackgroundTransparency = 1
header.ZIndex = 10

local headerTitle = Instance.new("TextLabel")
headerTitle.Parent = header
headerTitle.Size = UDim2.new(1, -75, 0, 50)
headerTitle.Position = UDim2.new(0, 2, 0, 0)
headerTitle.BackgroundTransparency = 1
headerTitle.Text = "BANKAI PROP PANEL"
headerTitle.Font = Enum.Font.GothamBold
headerTitle.TextSize = 18
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.ZIndex = 11

task.spawn(function()
    while gui.Parent do
        headerTitle.TextColor3 = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        task.wait(0.03)
    end
end)

local minimizeBtn = Instance.new("TextButton")
minimizeBtn.Parent = header
minimizeBtn.Size = UDim2.new(0, 30, 0, 30)
minimizeBtn.Position = UDim2.new(1, -65, 0, 10)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(0,170,255)
minimizeBtn.Text = "-"
minimizeBtn.TextColor3 = Color3.new(1,1,1)
minimizeBtn.Font = Enum.Font.GothamBold
minimizeBtn.TextSize = 20
minimizeBtn.BorderSizePixel = 0
minimizeBtn.ZIndex = 15
Instance.new("UICorner", minimizeBtn).CornerRadius = UDim.new(1,0)

local closeBtn = Instance.new("TextButton")
closeBtn.Parent = header
closeBtn.Size = UDim2.new(0, 30, 0, 30)
closeBtn.Position = UDim2.new(1, -30, 0, 10)
closeBtn.BackgroundColor3 = Color3.fromRGB(255,60,60)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.new(1,1,1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.BorderSizePixel = 0
closeBtn.ZIndex = 15
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1,0)

local openBtn = Instance.new("TextButton")
openBtn.Parent = gui
openBtn.Size = UDim2.new(0, 70, 0, 70)
openBtn.Position = UDim2.new(0.1, 0, 0.5, 0)
openBtn.BackgroundColor3 = Color3.fromRGB(20,20,20)
openBtn.Text = "ARUP"
openBtn.Font = Enum.Font.GothamBold
openBtn.TextSize = 16
openBtn.Visible = false
openBtn.BorderSizePixel = 0
openBtn.ZIndex = 50
Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1,0)

local openStroke = Instance.new("UIStroke")
openStroke.Parent = openBtn
openStroke.Thickness = 2

task.spawn(function()
    while gui.Parent do
        local rgb = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        openBtn.TextColor3 = rgb
        openStroke.Color = rgb
        task.wait(0.03)
    end
end)

-- Universal Drag
local function makeDraggable(frame, handle)
    local dragging, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)
    handle.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end
makeDraggable(mainFrame, header)
makeDraggable(openBtn, openBtn)

local mainList = Instance.new("ScrollingFrame")
mainList.Parent = mainFrame
mainList.Size = UDim2.new(1, -20, 1, -60)
mainList.Position = UDim2.new(0, 10, 0, 52)
mainList.BackgroundTransparency = 1
mainList.BorderSizePixel = 0
mainList.ScrollBarThickness = 3
mainList.ScrollBarImageTransparency = 0.15
mainList.CanvasSize = UDim2.new(0,0,0,0)
mainList.ZIndex = 5

local listLayout = Instance.new("UIListLayout")
listLayout.Parent = mainList
listLayout.Padding = UDim.new(0, 7)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder

listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    mainList.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)

closeBtn.MouseButton1Click:Connect(function()
    gui:Destroy()
    _G.OrbitalTrollExecuted = false
    activeMode = "None"
    assignedItems = {}
end)

minimizeBtn.MouseButton1Click:Connect(function()
    mainFrame.Visible = false
    openBtn.Visible = true
end)

openBtn.MouseButton1Click:Connect(function()
    mainFrame.Visible = true
    openBtn.Visible = false
end)

-- --- SUB MENUS ---
local function createMenu(titleStr)
    local menu = Instance.new("Frame")
    menu.Parent = mainFrame
    menu.Size = UDim2.new(1, 0, 1, 0)
    menu.Position = UDim2.fromScale(1, 0)
    menu.BackgroundColor3 = Color3.fromRGB(18,18,18)
    menu.ZIndex = 20
    Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 20)

    local menuStroke = Instance.new("UIStroke")
    menuStroke.Parent = menu
    menuStroke.Thickness = 2

    local menuGradient = Instance.new("UIGradient")
    menuGradient.Parent = menu
    menuGradient.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(25,25,25)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(10,10,10))
    }

    menuStroke.Color = Color3.fromRGB(70, 70, 70)

    local top = Instance.new("Frame")
    top.Parent = menu
    top.Size = UDim2.new(1, -20, 0, 50)
    top.Position = UDim2.new(0, 10, 0, 0)
    top.BackgroundTransparency = 1
    top.ZIndex = 21

    local title = Instance.new("TextLabel")
    title.Parent = top
    title.Size = UDim2.new(1, -50, 1, 0)
    title.Position = UDim2.new(0, 2, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = titleStr
    title.TextColor3 = Color3.new(1,1,1)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 17
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 22

    local backBtn = Instance.new("TextButton")
    backBtn.Parent = top
    backBtn.Size = UDim2.new(0, 55, 0, 30)
    backBtn.Position = UDim2.new(1, -55, 0, 10)
    backBtn.BackgroundColor3 = Color3.fromRGB(40,40,40)
    backBtn.Text = "BACK"
    backBtn.TextColor3 = Color3.new(1,1,1)
    backBtn.Font = Enum.Font.GothamBold
    backBtn.TextSize = 10
    backBtn.BorderSizePixel = 0
    backBtn.ZIndex = 22
    Instance.new("UICorner", backBtn).CornerRadius = UDim.new(0, 10)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Parent = menu
    scroll.Size = UDim2.new(1, -20, 1, -60)
    scroll.Position = UDim2.new(0, 10, 0, 52)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageTransparency = 0.15
    scroll.CanvasSize = UDim2.new(0,0,0,0)
    scroll.ZIndex = 21

    local lay = Instance.new("UIListLayout")
    lay.Parent = scroll
    lay.Padding = UDim.new(0, 7)
    lay.SortOrder = Enum.SortOrder.LayoutOrder

    lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.new(0, 0, 0, lay.AbsoluteContentSize.Y + 12)
    end)

    backBtn.MouseButton1Click:Connect(function()
        TweenService:Create(menu, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromScale(1, 0)}):Play()
        task.delay(0.3, function() mainList.Visible = true end)
    end)

    return menu, scroll
end

-- Option state colors: RED when unselected, GREEN when selected.
local function setOptionState(btn, selected)
    if not btn then return end
    if selected then
        btn.BackgroundColor3 = Colors.Primary
        btn.TextColor3 = Color3.new(0, 0, 0)
    else
        btn.BackgroundColor3 = Colors.Danger
        btn.TextColor3 = Color3.new(1, 1, 1)
    end
end

local playerMenu, playerScroll = createMenu("TARGETS")
local revolveMenu, revolveScroll = createMenu("REVOLVE TYPE")
local rotateMenu, rotateScroll = createMenu("ROTATE TYPE")

-- Population Logic: Players
local function refreshPlayers()
    for _, child in ipairs(playerScroll:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        local btn = Instance.new("TextButton", playerScroll)
        btn.Size = UDim2.new(1, -2, 0, 22)
        btn.Text = " " .. plr.DisplayName
        setOptionState(btn, selectedPlayers[plr] == true)
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 9
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.ZIndex = 22
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
        
        btn.MouseButton1Click:Connect(function()
            if selectedPlayers[plr] then
                selectedPlayers[plr] = nil
                setOptionState(btn, false)
            else
                selectedPlayers[plr] = true
                setOptionState(btn, true)
            end
        end)
    end
end
Players.PlayerAdded:Connect(refreshPlayers); Players.PlayerRemoving:Connect(refreshPlayers); refreshPlayers()

-- --- POPULATE REVOLVE & ROTATE ---
local revolves = {
    "Spin", "Reverse Spin", "Bobbing Orbit", "Vertical Halo", "Atom", 
    "Galaxy Spiral", "Crown", "DNA", "Snake Body", "Wings", 
    "Discipline Army", "Flower", "Domain Expansion",
    "Back Chakra", "Line Wise", "2 Ring", "3 Ring", "Spiral", "Tornado", "Wheel", "Modern Spin", "Wave", "Cross"
}

local rotates = {
    "Normal Rotate", "Up Down", "Wave", "Side to Side", "Side Wave", "Glitchy",
    "Tilt Axis", "Roll Axis", "Chaos", "Heartbeat", "Nodding", "Shaking",
    "Orbit Self", "Propeller", "Pendulum", "Breathing", "Tremor", "Flipping",
    "Bounce", "ZigZag", "Spiral Self"
}

local function popGeometries(list, scroll, stateVarName)
    for _, geo in ipairs(list) do
        local btn = Instance.new("TextButton", scroll)
        btn.Size = UDim2.new(1, -2, 0, 22)
        btn.Text = geo
        local isSelected = (stateVarName == "Revolve" and activeRevolve == geo) or (stateVarName == "Rotate" and activeRotate == geo)
        setOptionState(btn, isSelected)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 9
        btn.ZIndex = 22
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
        
        btn.MouseButton1Click:Connect(function()
            if stateVarName == "Revolve" then
                activeRevolve = geo
            else
                activeRotate = geo
            end
            for _, b in ipairs(scroll:GetChildren()) do
                if b:IsA("TextButton") then
                    setOptionState(b, b == btn)
                end
            end
            sendNotif("Pattern Set", stateVarName .. " changed to: " .. geo, 2)
            TweenService:Create(scroll.Parent, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromScale(1, 0)}):Play()
            task.delay(0.3, function() mainList.Visible = true end)
        end)
    end
end
popGeometries(revolves, revolveScroll, "Revolve")
popGeometries(rotates, rotateScroll, "Rotate")

-- --- MAIN MENU BUILDERS ---
local layoutIdx = 1
local function getOrder() layoutIdx = layoutIdx + 1; return layoutIdx end

local function createMainBtn(text, color, textColor)
    local btn = Instance.new("TextButton", mainList)
    btn.Size = UDim2.new(1, -2, 0, 24)
    btn.BackgroundColor3 = color
    btn.Text = text
    btn.TextColor3 = textColor or Colors.Text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    btn.LayoutOrder = getOrder()
    btn.ZIndex = 6
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

    local stroke = Instance.new("UIStroke")
    stroke.Parent = btn
    stroke.Thickness = 1.5
    stroke.Transparency = 0.05
    stroke.Color = Colors.Danger
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    return btn
end

-- Updated createSlider to accept parentFrame
local function createSlider(name, min, max, defaultVal, parentFrame)
    local container = Instance.new("Frame", parentFrame or mainList)
    container.Size = UDim2.new(1, -10, 0, 28)
    container.BackgroundTransparency = 1
    container.LayoutOrder = getOrder()

    local label = Instance.new("TextLabel", container)
    label.Size = UDim2.new(1, 0, 0, 12)
    label.BackgroundTransparency = 1
    label.TextColor3 = Colors.Text
    label.Text = name .. ": " .. tostring(defaultVal)
    label.Font = Enum.Font.GothamSemibold
    label.TextSize = 8
    label.TextXAlignment = Enum.TextXAlignment.Left

    local bg = Instance.new("TextButton", container)
    bg.Size = UDim2.new(1, 0, 0, 6)
    bg.Position = UDim2.new(0, 0, 0, 16)
    bg.BackgroundColor3 = Colors.Surface
    bg.Text = ""
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 3)

    local fill = Instance.new("Frame", bg)
    fill.Size = UDim2.new((defaultVal - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Colors.Primary
    Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)

    local value = defaultVal
    local dragging = false
    local function update(input)
        local pos = math.clamp((input.Position.X - bg.AbsolutePosition.X) / bg.AbsoluteSize.X, 0, 1)
        fill.Size = UDim2.new(pos, 0, 1, 0)
        value = math.floor(min + pos * (max - min))
        label.Text = name .. ": " .. tostring(value)
    end
    bg.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = true; update(input) end
    end)
    bg.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then update(input) end
    end)
    local function setValue(newValue)
    value = math.clamp(newValue, min, max)

    local pos = (value - min) / (max - min)
    fill.Size = UDim2.new(pos, 0, 1, 0)
    label.Text = name .. ": " .. tostring(value)
end

return {
    Get = function()
        return value
    end,
    Set = setValue
}
end

-- --- BUILD INTERFACE ---

-- 1. Create the toggle button for Sliders
local radiusSpeedBtn = createMainBtn("💫SETTINGS", Colors.Danger)

-- 2. Create a collapsible ScrollingFrame to house sliders
local sliderContainer = Instance.new("ScrollingFrame", mainList)
sliderContainer.Size = UDim2.new(1, -2, 0, 0)
sliderContainer.Visible = false
sliderContainer.BackgroundTransparency = 1

sliderContainer.ScrollBarThickness = 2
sliderContainer.ScrollBarImageColor3 = Colors.SubText
sliderContainer.LayoutOrder = getOrder()

local sliderLayout = Instance.new("UIListLayout", sliderContainer)
sliderLayout.Padding = UDim.new(0, 4)
sliderLayout.SortOrder = Enum.SortOrder.LayoutOrder

sliderLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    sliderContainer.CanvasSize = UDim2.new(0, 0, 0, sliderLayout.AbsoluteContentSize.Y + 5)
    if sliderContainer.Visible then
        sliderContainer.Size = UDim2.new(1, -2, 0, math.min(sliderLayout.AbsoluteContentSize.Y + 5, 200))
    end
end)

radiusSpeedBtn.MouseButton1Click:Connect(function()
    sliderContainer.Visible = not sliderContainer.Visible
    if sliderContainer.Visible then
        sliderContainer.Size = UDim2.new(1, -2, 0, math.min(sliderLayout.AbsoluteContentSize.Y + 5, 160))
        setOptionState(radiusSpeedBtn, true)
    else
        sliderContainer.Size = UDim2.new(1, -2, 0, 0)
        setOptionState(radiusSpeedBtn, false)
    end
end)

--- 3. Populate Sliders inside the Container
local radiusSlider = createSlider("Radius Spread", 0, 50, 10, sliderContainer)
local speedSlider = createSlider("Orbital Speed", 0, 50, 10, sliderContainer)
local centerYSlider = createSlider("Center Up/Down", -50, 50, 0, sliderContainer)
local rotXSlider = createSlider("Center Rot X", -180, 180, 0, sliderContainer)
local rotYSlider = createSlider("Center Rot Y", -180, 180, 0, sliderContainer)
local rotZSlider = createSlider("Center Rot Z", -180, 180, 0, sliderContainer)

-- Added Red Reset Button
local resetBtn = Instance.new("TextButton", sliderContainer)
resetBtn.Size = UDim2.new(1, -2, 0, 24)
resetBtn.BackgroundColor3 = Colors.Danger
resetBtn.Text = "RESET SETTINGS"
resetBtn.TextColor3 = Color3.new(1, 1, 1)
resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextSize = 9
resetBtn.LayoutOrder = 999 
Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 4)

resetBtn.MouseButton1Click:Connect(function()
    PlayClick()
    radiusSlider.Set(10)
    speedSlider.Set(10)
    centerYSlider.Set(0)
    rotXSlider.Set(0)
    rotYSlider.Set(0)
    rotZSlider.Set(0)
    sendNotif("System", "Settings Reset", 2)
end)

-- Other UI Buttons
local openTargetBtn = createMainBtn("👥 Targets", Colors.Danger)
openTargetBtn.MouseButton1Click:Connect(function()
    setOptionState(openTargetBtn, true)
    setOptionState(openRevolveBtn, false)
    setOptionState(openRotateBtn, false)
    mainList.Visible = false
    TweenService:Create(playerMenu, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromScale(0, 0)}):Play()
end)

local openRevolveBtn = createMainBtn("🍥ORBIT PATTERN", Colors.Danger)
openRevolveBtn.MouseButton1Click:Connect(function()
    setOptionState(openRevolveBtn, true)
    setOptionState(openTargetBtn, false)
    setOptionState(openRotateBtn, false)
    mainList.Visible = false
    TweenService:Create(revolveMenu, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromScale(0, 0)}):Play()
end)

local openRotateBtn = createMainBtn("⚙ROTATE STYLE", Colors.Danger)
openRotateBtn.MouseButton1Click:Connect(function()
    setOptionState(openRotateBtn, true)
    setOptionState(openTargetBtn, false)
    setOptionState(openRevolveBtn, false)
    mainList.Visible = false
    TweenService:Create(rotateMenu, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.fromScale(0, 0)}):Play()
end)


local orbitToggleBtn = createMainBtn("ORBIT MODE🌐", Colors.Danger)
local robotToggleBtn = createMainBtn("ROBOT MODE🤖", Colors.Danger)
local bedToggleBtn = createMainBtn("CHAIR KILL💀", Colors.Danger)

local function updateModeUI()
    setOptionState(orbitToggleBtn, targetMode == "Orbit")
    setOptionState(robotToggleBtn, targetMode == "Robot")
    setOptionState(bedToggleBtn, targetMode == "Chair")
end

updateModeUI()

orbitToggleBtn.MouseButton1Click:Connect(function() 
    targetMode = "Orbit"; updateModeUI() 
end)

robotToggleBtn.MouseButton1Click:Connect(function() 
    targetMode = "Robot"; updateModeUI() 
    clearProps(); spawnProp("ScreensRobotBig", "Screens")
end)

bedToggleBtn.MouseButton1Click:Connect(function() 
    targetMode = "Chair"; updateModeUI() 
    clearProps(); spawnProp("FurnitureBleachers", "Furniture")
end)

-- RGB Controls
local rgbLabel = Instance.new("TextLabel", mainList)
rgbLabel.Size = UDim2.new(1, 0, 0, 12)
rgbLabel.BackgroundTransparency = 1
rgbLabel.Text = "RGB Options"
rgbLabel.TextColor3 = Colors.Text
rgbLabel.Font = Enum.Font.GothamSemibold
rgbLabel.TextSize = 8
rgbLabel.TextXAlignment = Enum.TextXAlignment.Center
rgbLabel.LayoutOrder = getOrder()

local rgbRow = Instance.new("Frame", mainList)
rgbRow.Size = UDim2.new(1, -2, 0, 20)
rgbRow.BackgroundTransparency = 1
rgbRow.LayoutOrder = getOrder()

local function createRgbBtn(text, posScale, modeName)
    local btn = Instance.new("TextButton", rgbRow)
    btn.Size = UDim2.new(0.23, 0, 1, 0)
    btn.Position = UDim2.new(posScale, 0, 0, 0)
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 7
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local stroke = Instance.new("UIStroke", btn)
    stroke.Thickness = 1.5
    stroke.Transparency = 0.05
    stroke.Color = Colors.Danger

    btn.MouseButton1Click:Connect(function()
        for _, b in ipairs(rgbRow:GetChildren()) do
            if b:IsA("TextButton") then setOptionState(b, false) end
        end
        setOptionState(btn, true)
        rgbMode = modeName
    end)

    setOptionState(btn, modeName == rgbMode)
    return btn
end

createRgbBtn("Dyna", 0, "Dyna")
createRgbBtn("Shift", 0.25, "Shift")
createRgbBtn("Disco", 0.50, "Disco")
local offRgb = createRgbBtn("OFF", 0.75, "OFF")
setOptionState(offRgb, true)

-- BANKAI ROBO LAUNCHER
local bankaiRoboBtn = createMainBtn("BANKAI ROBO", Colors.Danger)
local bankaiRoboStroke = bankaiRoboBtn:FindFirstChildOfClass("UIStroke")
local bankaiRoboRunning = false
local bankaiRoboSource = [[
-- !strict
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local lp = Players.LocalPlayer
local activeTracking = false
local beRobotEnabled = false
local rgbMode = "OFF"
local trackingConnection: RBXScriptConnection? = nil
local customPropInstructionThread: thread? = nil

local character = lp.Character or lp.CharacterAdded:Wait()
local hum = character:WaitForChild("Humanoid")

local defaultUserHipHeight = hum.HipHeight
local defaultUserWalkSpeed = hum.WalkSpeed
local defaultUserJumpPower = hum.JumpPower
local defaultGravity = workspace.Gravity

-- --- MECH CONFIGURATION & SLIDER VARIABLES ---
local SCALE_MULTIPLIER = 9.5 
local MECH_HEIGHT_OFFSET = defaultUserHipHeight * SCALE_MULTIPLIER
local BACKWARD_OFFSET_Z = 25  
local BACKWARD_OFFSET_X = 0   
local PROP_ROTATION_X = 270   -- -90 degrees
local PROP_ROTATION_Y = 0     
local PROP_ROTATION_Z = 0     

local FOLLOW_SMOOTHNESS = 0.15 
local propsCache: { [number]: Model } = {}
local currentMechOrigin: CFrame? = nil

local function playClickSound()
    local s = Instance.new("Sound")
    s.SoundId = "rbxassetid://876939830"
    s.Parent = CoreGui
    s:Play()
    Debris:AddItem(s, 2)
end

local function getCharacterPart(char: Model, index: number): BasePart?
    local isR15 = char:FindFirstChild("UpperTorso") ~= nil
    local rMap = isR15 and {
        [1]="UpperTorso", [2]="Head", [3]="LeftUpperArm", [4]="LeftLowerArm",
        [5]="RightUpperArm", [6]="RightLowerArm", [7]="LeftUpperLeg", [8]="LeftLowerLeg",
        [9]="RightUpperLeg", [10]="RightLowerLeg", [11]="LeftHand", [12]="RightHand",
        [13]="LowerTorso", [14]="LeftFoot", [15]="RightFoot"
    } or {
        [1]="Torso", [2]="Head", [3]="Left Arm", [4]="Left Arm",
        [5]="Right Arm", [6]="Right Arm", [7]="Left Leg", [8]="Left Leg",
        [9]="Left Leg", [10]="Right Leg", [11]="Right Leg", [12]="Torso",
        [13]="Torso", [14]="Torso", [15]="Torso"
    }
    return char:FindFirstChild(rMap[index] or (isR15 and "LowerTorso" or "Torso")) :: BasePart
end

local function updatePropsCache()
    table.clear(propsCache)
    local workspaceCom = workspace:FindFirstChild("WorkspaceCom")
    if workspaceCom then
        for _, folder in ipairs(workspaceCom:GetChildren()) do
            for _, child in ipairs(folder:GetChildren()) do
                if child.Name:sub(1, 4) == "Prop" and child.Name:find(lp.Name) then
                    table.insert(propsCache, child)
                end
            end
        end
    end
end

local function setAvatarVisibility(visible: boolean)
    local char = lp.Character
    if not char then return end
    for _, desc in pairs(char:GetDescendants()) do
        if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
            desc.LocalTransparencyModifier = visible and 0 or 1
        elseif desc:IsA("Decal") then
            desc.LocalTransparencyModifier = visible and 0 or 1
        end
    end
end

StarterGui:SetCore("SendNotification", {Title="Bankai Robo🗿", Text="hold propbox - click On Ground without selecting any prop", Duration=15})

-- --- PROFESSIONAL UI DESIGN (STRICT SCALE) ---
local gui = Instance.new("ScreenGui", CoreGui)
gui.Name = "BankaiRoboUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- BANKAI ROBO uses the same premium visual language as BANKAI PROP PANEL
local mainFrame = Instance.new("Frame", gui)
mainFrame.Size = UDim2.new(0, 300, 0, 560)
mainFrame.Position = UDim2.new(0.5, -150, 0.5, -280)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 20)

local mainStroke = Instance.new("UIStroke", mainFrame)
mainStroke.Thickness = 2

local mainGradient = Instance.new("UIGradient", mainFrame)
mainGradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(25,25,25)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10,10,10))
}

task.spawn(function()
    while gui.Parent do
        mainStroke.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        task.wait(0.03)
    end
end)

-- Draggable Logic
local dragging, dragStart, startPos
mainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true; dragStart = input.Position; startPos = mainFrame.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

-- Top Bar
local topBar = Instance.new("Frame", mainFrame)
topBar.Size = UDim2.new(1, -20, 0, 50)
topBar.Position = UDim2.new(0, 10, 0, 0)
topBar.BackgroundTransparency = 1
topBar.ZIndex = 10
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0.2, 0)
local bottomCover = Instance.new("Frame", topBar)
bottomCover.Size = UDim2.fromScale(1, 0.5)
bottomCover.Position = UDim2.fromScale(0, 0.5)
bottomCover.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
bottomCover.ZIndex = 10
bottomCover.BorderSizePixel = 0

local mainTitle = Instance.new("TextLabel", topBar)
mainTitle.Size = UDim2.new(1, -75, 0, 50)
mainTitle.Position = UDim2.new(0, 2, 0, 0)
mainTitle.ZIndex = 11
mainTitle.BackgroundTransparency = 1
mainTitle.Text = "BANKAI ROBO🗿"
mainTitle.TextColor3 = Color3.fromRGB(255,255,255)
mainTitle.Font = Enum.Font.GothamBold
mainTitle.TextScaled = true
mainTitle.TextXAlignment = Enum.TextXAlignment.Left

task.spawn(function()
    while gui.Parent do
        mainTitle.TextColor3 = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        task.wait(0.03)
    end
end)

local minimizeBtn = Instance.new("TextButton", topBar)
minimizeBtn.Size = UDim2.new(0, 30, 0, 30)
minimizeBtn.Position = UDim2.new(1, -65, 0, 10)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(0,170,255)
minimizeBtn.ZIndex = 15
minimizeBtn.Text = "-"
minimizeBtn.TextColor3 = Color3.fromRGB(255,255,255)
minimizeBtn.Font = Enum.Font.GothamBold
minimizeBtn.TextScaled = true
Instance.new("UICorner", minimizeBtn).CornerRadius = UDim.new(0.2, 0)

local mainCloseBtn = Instance.new("TextButton", topBar)
mainCloseBtn.Size = UDim2.new(0, 30, 0, 30)
mainCloseBtn.Position = UDim2.new(1, -30, 0, 10)
mainCloseBtn.BackgroundColor3 = Color3.fromRGB(255,60,60)
mainCloseBtn.ZIndex = 15
mainCloseBtn.Text = "X"
mainCloseBtn.TextColor3 = Color3.fromRGB(255,255,255)
mainCloseBtn.Font = Enum.Font.GothamBold
mainCloseBtn.TextScaled = true
Instance.new("UICorner", mainCloseBtn).CornerRadius = UDim.new(0.2, 0)

local reopenBtn = Instance.new("TextButton", gui)
reopenBtn.Size = UDim2.fromScale(0.05, 0.35)
reopenBtn.Position = UDim2.fromScale(0.1, 0.5)
reopenBtn.BackgroundColor3 = Color3.fromRGB(25,25,25)
reopenBtn.Text = "ARUP"
reopenBtn.TextScaled = true
reopenBtn.Visible = false
Instance.new("UICorner", reopenBtn).CornerRadius = UDim.new(1,0)
Instance.new("UIAspectRatioConstraint", reopenBtn).AspectRatio = 1

local reopenDragging, reopenDragStart, reopenStartPos
reopenBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        reopenDragging = true; reopenDragStart = input.Position; reopenStartPos = reopenBtn.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if reopenDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - reopenDragStart
        reopenBtn.Position = UDim2.new(reopenStartPos.X.Scale, reopenStartPos.X.Offset + delta.X, reopenStartPos.Y.Scale, reopenStartPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then reopenDragging = false end
end)

-- Main Menu & Settings Containers
local menuScroll = Instance.new("ScrollingFrame", mainFrame)
menuScroll.Size = UDim2.new(1, -20, 1, -65)
menuScroll.Position = UDim2.new(0, 10, 0, 55)
menuScroll.BackgroundTransparency = 1
 menuScroll.ScrollBarThickness = 4
menuScroll.Parent = mainFrame
menuScroll.CanvasSize = UDim2.fromScale(0, 1.8)

local menuLayout = Instance.new("UIListLayout", menuScroll)
menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLayout.Padding = UDim.new(0.04, 0)
menuLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local settingsScroll = Instance.new("ScrollingFrame", mainFrame)
settingsScroll.Size = UDim2.new(1, -20, 1, -65)
settingsScroll.Position = UDim2.new(0, 10, 0, 55)
settingsScroll.BackgroundTransparency = 1
settingsScroll.ScrollBarThickness = 4
settingsScroll.CanvasSize = UDim2.fromScale(0, 2)
settingsScroll.Visible = false

local settingsLayout = Instance.new("UIListLayout", settingsScroll)
settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
settingsLayout.Padding = UDim.new(0.02, 0)
settingsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local function createButton(parent, text, isToggle, callback)
    local btn = Instance.new("TextButton", parent)
    btn.Size = UDim2.new(0.9, 0, 0, 42)
    btn.BackgroundColor3 = Color3.fromRGB(235, 64, 52)
    btn.Text = isToggle and text.." : OFF" or text
    btn.TextColor3 = Color3.fromRGB(255,255,255)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 14
    btn.BorderSizePixel = 0
    Instance.new("UICorner",btn).CornerRadius = UDim.new(0, 12)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Thickness = 2
    stroke.Transparency = 1
    local padding = Instance.new("UIPadding", btn)
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 10)

    local state = false
    local rgbToken = 0
    local function setState(on)
        state = on
        btn.Text = isToggle and text .. (state and " : ON" or " : OFF") or text
        btn.BackgroundColor3 = state and Color3.fromRGB(30,215,96) or Color3.fromRGB(235,64,52)
        btn.TextColor3 = Color3.fromRGB(255,255,255)
        rgbToken += 1
        local token = rgbToken
        if state then
            stroke.Transparency = 0
            task.spawn(function()
                while token == rgbToken and btn.Parent do
                    stroke.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
                    task.wait(0.03)
                end
            end)
        else
            stroke.Transparency = 1
        end
    end
    btn.MouseButton1Click:Connect(function()
        playClickSound()
        if isToggle then
            setState(not state)
        end
        callback(state, btn)
    end)
    return btn
end

-- MAIN MENU BUTTONS
-- Instruction Banner UI (Hidden by default)
local customPropBanner = Instance.new("Frame", gui)
customPropBanner.Size = UDim2.fromScale(0.4, 0.1)
customPropBanner.Position = UDim2.fromScale(0.1, 0.05)
customPropBanner.BackgroundColor3 = Color3.fromRGB(0,0,0)
customPropBanner.Visible = false
Instance.new("UICorner", customPropBanner).CornerRadius = UDim.new(0.1, 0)
local bannerText = Instance.new("TextLabel", customPropBanner)
bannerText.Size = UDim2.fromScale(0.8, 1)
bannerText.Position = UDim2.fromScale(0.05, 0)
bannerText.BackgroundTransparency = 1
bannerText.TextColor3 = Color3.fromRGB(255,255,255)
bannerText.Font = Enum.Font.GothamBold
bannerText.TextScaled = true
local bannerClose = Instance.new("TextButton", customPropBanner)
bannerClose.Size = UDim2.fromScale(0.1, 0.6)
bannerClose.Position = UDim2.fromScale(0.88, 0.2)
bannerClose.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
bannerClose.Text = "X"
bannerClose.TextColor3 = Color3.fromRGB(255,255,255)
bannerClose.Font = Enum.Font.GothamBold
bannerClose.TextScaled = true
Instance.new("UICorner", bannerClose).CornerRadius = UDim.new(0.2, 0)

local partsList = {"Upper Torso", "Head", "Left Upper Arm", "Left Lower Arm", "Right Upper Arm", "Right Lower Arm", "Left Upper Leg", "Left Lower Leg", "Right Upper Leg", "Right Lower Leg", "Left Hand", "Right Hand", "Lower Torso", "Left Foot", "Right Foot"}

bannerClose.MouseButton1Click:Connect(function()
    customPropBanner.Visible = false
    if customPropInstructionThread then task.cancel(customPropInstructionThread) end
end)

createButton(menuScroll, "Custom body Parts", false, function()
    customPropBanner.Visible = true
    if customPropInstructionThread then task.cancel(customPropInstructionThread) end
    customPropInstructionThread = task.spawn(function()
        while customPropBanner.Visible do
            updatePropsCache()
            local count = #propsCache
            if count == 0 then
                bannerText.Text = "Spawn Prop For: " .. partsList[1]
            elseif count < 15 then
                bannerText.Text = "Spawn Prop For: " .. partsList[count + 1] .. " ("..count.."/15)"
            else
                bannerText.Text = "All 15 Props Spawned! Ready."
            end
            task.wait(0.5)
        end
    end)
end)

createButton(menuScroll, "Be Robot", true, function(state)
    beRobotEnabled = state
    if activeTracking then setAvatarVisibility(not state) end
end)

-- RGB Frame
local rgbFrame = Instance.new("Frame", menuScroll)
rgbFrame.Size = UDim2.new(0.9, 0, 0, 42)
rgbFrame.BackgroundTransparency = 1
local rgbLayout = Instance.new("UIListLayout", rgbFrame)
rgbLayout.FillDirection = Enum.FillDirection.Horizontal
rgbLayout.SortOrder = Enum.SortOrder.LayoutOrder
rgbLayout.Padding = UDim.new(0.02, 0)

local modes = {"Dyna", "Shift", "Disco", "OFF"}
local rgbBtns = {}
for _, mode in ipairs(modes) do
    local btn = Instance.new("TextButton", rgbFrame)
    btn.Size = UDim2.fromScale(0.235, 1)
    btn.BackgroundColor3 = (mode == "OFF") and Color3.fromRGB(30,215,96) or Color3.fromRGB(40,40,40)
    btn.Text = mode
    btn.TextColor3 = (mode == "OFF") and Color3.fromRGB(0,0,0) or Color3.fromRGB(220,220,220)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextScaled = true
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0.2, 0)
    
    btn.MouseButton1Click:Connect(function()
        playClickSound()
        rgbMode = mode
        for _, b in ipairs(rgbBtns) do
            b.BackgroundColor3 = Color3.fromRGB(235,64,52)
            b.TextColor3 = Color3.fromRGB(255,255,255)
            local st = b:FindFirstChildOfClass("UIStroke")
            if st then st.Transparency = 1 end
        end
        btn.BackgroundColor3 = Color3.fromRGB(30,215,96)
        btn.TextColor3 = Color3.fromRGB(255,255,255)
        local st = btn:FindFirstChildOfClass("UIStroke")
        if st then
            st.Transparency = 0
            task.spawn(function()
                while btn.Parent and rgbMode == mode do
                    st.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
                    task.wait(0.03)
                end
            end)
        end
    end)
    table.insert(rgbBtns, btn)
end

createButton(menuScroll, "SETTINGS", false, function()
    menuScroll.Visible = false
    settingsScroll.Visible = true
    mainTitle.Text = "Configuration ⚙️"
end)

local actionBtn = createButton(menuScroll, "MAKE ROBO", false, function(_, btn)
    activeTracking = not activeTracking
    if activeTracking then
        updatePropsCache()
        if #propsCache == 0 then
    btn.Text = "NO PROPS DETECTED"
    activeTracking = false

    task.delay(2, function()
        btn.Text = "MAKE ROBO"
        btn.BackgroundColor3 = Color3.fromRGB(235, 64, 52)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    end)

    return
end
        
        local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
        if hum then 
            defaultUserHipHeight = hum.HipHeight 
            defaultUserWalkSpeed = hum.WalkSpeed
            defaultUserJumpPower = hum.JumpPower
        end
        defaultGravity = workspace.Gravity
        
        btn.Text = "TERMINATE ROBO"
        btn.BackgroundColor3 = Color3.fromRGB(30, 215, 96)
        btn.TextColor3 = Color3.fromRGB(255,255,255)
        if actionStroke then
            task.spawn(function()
                while activeTracking and btn.Parent do
                    actionStroke.Transparency = 0
                    actionStroke.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
                    task.wait(0.03)
                end
                if actionStroke then actionStroke.Transparency = 1 end
            end)
        end
        startReplication()
        
        if beRobotEnabled then setAvatarVisibility(false) end
    else
        btn.Text = "MAKE ROBO"
        btn.BackgroundColor3 = Color3.fromRGB(235,64,52)
        btn.TextColor3 = Color3.fromRGB(255,255,255)
        
        if trackingConnection then 
            trackingConnection:Disconnect()
            trackingConnection = nil 
        end
        
      
        setAvatarVisibility(true)
    end
end)
actionBtn.Size = UDim2.new(0.9, 0, 0, 50)
local actionStroke = actionBtn:FindFirstChildOfClass("UIStroke")

-- Slider Engine (Returns a function to visually force update)
local function createSlider(parent, text, min, max, defaultVal, callback)
    local frame = Instance.new("Frame", parent)
    frame.Size = UDim2.fromScale(0.9, 0.12)
    frame.BackgroundTransparency = 1
    
    local label = Instance.new("TextLabel", frame)
    label.Size = UDim2.fromScale(1, 0.4)
    label.BackgroundTransparency = 1
    label.Text = string.format("%s: %.1f", text, defaultVal)
    label.TextColor3 = Color3.fromRGB(255,255,255)
    label.Font = Enum.Font.GothamSemibold
    label.TextScaled = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    
    local sliderBg = Instance.new("Frame", frame)
    sliderBg.Size = UDim2.fromScale(1, 0.2)
    sliderBg.Position = UDim2.fromScale(0, 0.6)
    sliderBg.BackgroundColor3 = Color3.fromRGB(60,60,60)
    Instance.new("UICorner", sliderBg).CornerRadius = UDim.new(1, 0)
    
    local sliderFill = Instance.new("Frame", sliderBg)
    sliderFill.Size = UDim2.fromScale((defaultVal - min) / (max - min), 1)
    sliderFill.BackgroundColor3 = Color3.fromRGB(30, 215, 96)
    Instance.new("UICorner", sliderFill).CornerRadius = UDim.new(1, 0)
    
    local knob = Instance.new("TextButton", sliderBg)
    knob.Size = UDim2.fromScale(0.05, 2)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.fromScale((defaultVal - min) / (max - min), 0.5)
    knob.BackgroundColor3 = Color3.fromRGB(255,255,255)
    knob.Text = ""
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function applyValue(relativeX)
        relativeX = math.clamp(relativeX, 0, 1)
        knob.Position = UDim2.fromScale(relativeX, 0.5)
        sliderFill.Size = UDim2.fromScale(relativeX, 1)
        local val = min + (max - min) * relativeX
        label.Text = string.format("%s: %.1f", text, val)
        callback(val)
    end

    local isDragging = false
    knob.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then isDragging = true end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then isDragging = false end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local relativeX = (input.Position.X - sliderBg.AbsolutePosition.X) / sliderBg.AbsoluteSize.X
            applyValue(relativeX)
        end
    end)
    
    -- Expose direct value setter
    return function(setVal)
        local rel = (setVal - min) / (max - min)
        applyValue(rel)
    end
end

-- Populate Settings Menu
createButton(settingsScroll, "← Back to Menu", false, function()
    settingsScroll.Visible = false
    menuScroll.Visible = true
    mainTitle.Text = "BANKAI ROBO🗿"
end)

-- Preset Container
local presetFrame = Instance.new("Frame", settingsScroll)
presetFrame.Size = UDim2.fromScale(0.9, 0.08)
presetFrame.BackgroundTransparency = 1
local presetLayout = Instance.new("UIListLayout", presetFrame)
presetLayout.FillDirection = Enum.FillDirection.Horizontal
presetLayout.SortOrder = Enum.SortOrder.LayoutOrder
presetLayout.Padding = UDim.new(0.04, 0)

local mechaBtn = Instance.new("TextButton", presetFrame)
mechaBtn.Size = UDim2.fromScale(0.48, 1)
mechaBtn.BackgroundColor3 = Color3.fromRGB(40,40,40)
mechaBtn.Text = "ROBO"
mechaBtn.TextColor3 = Color3.fromRGB(220,220,220)
mechaBtn.Font = Enum.Font.GothamBold
mechaBtn.TextScaled = true
Instance.new("UICorner", mechaBtn).CornerRadius = UDim.new(0.2, 0)

local humanBtn = Instance.new("TextButton", presetFrame)
humanBtn.Size = UDim2.fromScale(0.48, 1)
humanBtn.BackgroundColor3 = Color3.fromRGB(40,40,40)
humanBtn.Text = "HUMAN"
humanBtn.TextColor3 = Color3.fromRGB(220,220,220)
humanBtn.Font = Enum.Font.GothamBold
humanBtn.TextScaled = true
Instance.new("UICorner", humanBtn).CornerRadius = UDim.new(0.2, 0)

-- Connect Updaters
local updateScale = createSlider(settingsScroll, " Size  ", 0, 11, SCALE_MULTIPLIER, function(val) SCALE_MULTIPLIER = val; MECH_HEIGHT_OFFSET = (defaultUserHipHeight or 2) * val end)
local updateHeight = createSlider(settingsScroll, " Height ", 0, 100, MECH_HEIGHT_OFFSET, function(val) MECH_HEIGHT_OFFSET = val end)
local updatePosX = createSlider(settingsScroll, "Position Z", -40, 40, BACKWARD_OFFSET_Z, function(val) BACKWARD_OFFSET_Z = val end)
local updatePosZ = createSlider(settingsScroll, "Position X", -40, 40, BACKWARD_OFFSET_X, function(val) BACKWARD_OFFSET_X = val end)
local updateRotX = createSlider(settingsScroll, "Rotation X", 0, 360, PROP_ROTATION_X, function(val) PROP_ROTATION_X = val end) 
local updateRotY = createSlider(settingsScroll, "Rotation Y", 0, 360, PROP_ROTATION_Y, function(val) PROP_ROTATION_Y = val end) 
local updateRotZ = createSlider(settingsScroll, "Rotation Z", 0, 360, PROP_ROTATION_Z, function(val) PROP_ROTATION_Z = val end) 

mechaBtn.MouseButton1Click:Connect(function()
    playClickSound()
    updateScale(9.5)
    updateHeight((defaultUserHipHeight or 2) * 9.5)
    updatePosX(25)
    updatePosZ(0)
    updateRotX(270)
    updateRotY(0)
    updateRotZ(0)
end)

humanBtn.MouseButton1Click:Connect(function()
    playClickSound()
    updateScale(1.7)
    updateHeight(5)
    updatePosX(0)
    updatePosZ(0)
    updateRotX(0)
    updateRotY(0)
    updateRotZ(0)
end)

-- --- UI INTERACTIONS ---
mainCloseBtn.MouseButton1Click:Connect(function()
    playClickSound()

    -- Terminate robot
    activeTracking = false

    if trackingConnection then
        trackingConnection:Disconnect()
        trackingConnection = nil
    end

    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        workspace.CurrentCamera.CameraSubject = hum

        -- Restore defaults
        hum.WalkSpeed = defaultUserWalkSpeed
        hum.JumpPower = defaultUserJumpPower
        hum.UseJumpPower = true

        -- Restore HipHeight using the scaled default
        hum.HipHeight = defaultUserHipHeight

        workspace.Gravity = defaultGravity
    end

    setAvatarVisibility(true)

    pcall(function()
        ReplicatedStorage:WaitForChild("RE")
            :WaitForChild("1Clea1rTool1s")
            :FireServer("ClearAllProps")
    end)

    gui:Destroy()
end)

minimizeBtn.MouseButton1Click:Connect(function()
    playClickSound()
    mainFrame.Visible = false
    reopenBtn.Visible = true
end)

reopenBtn.MouseButton1Click:Connect(function()
    playClickSound()
    reopenBtn.Visible = false
    mainFrame.Visible = true
end)

-- --- RGB GLOW COROUTINE ---
task.spawn(function()
    local hue, lastShift = 0, 0
    while true do
        if rgbMode ~= "OFF" then 
            updatePropsCache()
            local now = tick()
            
            if rgbMode == "Dyna" then
                hue = (hue + 0.01) % 1
                local color = Color3.fromHSV(hue, 1, 1)
                for _, prop in ipairs(propsCache) do for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end end
            elseif rgbMode == "Shift" then
                if now - lastShift > 0.5 then
                    lastShift = now
                    local color = Color3.fromHSV(math.random(), 1, 1)
                    for _, prop in ipairs(propsCache) do for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end end
                end
            elseif rgbMode == "Disco" then
                if now - lastShift > 0.2 then
                    lastShift = now
                    for _, prop in ipairs(propsCache) do
                        local color = Color3.fromHSV(math.random(), 1, 1)
                        for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end
                    end
                end
            end
        end
        RunService.Heartbeat:Wait()
    end
end)

-- --- DYNAMIC OPTIMIZED MECH REPLICATION LOOP ---
function startReplication()
    currentMechOrigin = nil 
    local nextNetworkUpdate = 0
    
    trackingConnection = RunService.Heartbeat:Connect(function(deltaTime)
        if not activeTracking then return end
        
        local char = lp.Character
        local rootPart = char and char:FindFirstChild("HumanoidRootPart") :: BasePart
        local head = char and char:FindFirstChild("Head") :: BasePart
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        
        if char and rootPart and hum and head then
            local dynBackwardOffset = CFrame.new(BACKWARD_OFFSET_X, 0, BACKWARD_OFFSET_Z)
            -- Apply all 3 Rotations dynamically
            local dynPropRotation = CFrame.Angles(
                math.rad(PROP_ROTATION_X - 360), 
                math.rad(PROP_ROTATION_Y - 360), 
                math.rad(PROP_ROTATION_Z - 360)
            )

            if beRobotEnabled then
                local headProp = propsCache[2]
                if headProp then workspace.CurrentCamera.CameraSubject = headProp end
                hum.WalkSpeed = defaultUserWalkSpeed * SCALE_MULTIPLIER
                hum.JumpPower = defaultUserJumpPower * SCALE_MULTIPLIER
                hum.UseJumpPower = true
                hum.HipHeight = defaultUserHipHeight * SCALE_MULTIPLIER 
                workspace.Gravity = defaultGravity * SCALE_MULTIPLIER
            else
                workspace.CurrentCamera.CameraSubject = hum
                hum.WalkSpeed = defaultUserWalkSpeed
                hum.JumpPower = defaultUserJumpPower
                hum.HipHeight = defaultUserHipHeight
                workspace.Gravity = defaultGravity
            end

            local _, yaw, _ = rootPart.CFrame:ToEulerAnglesYXZ()
            local flatCFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0, yaw, 0)
            local targetOriginFrame
            
          if beRobotEnabled then
    targetOriginFrame = flatCFrame * CFrame.new(0, MECH_HEIGHT_OFFSET, 0)
else
    targetOriginFrame = flatCFrame * dynBackwardOffset * CFrame.new(0, MECH_HEIGHT_OFFSET, 0)
end
            
            if not currentMechOrigin then 
                currentMechOrigin = targetOriginFrame 
            else
                currentMechOrigin = currentMechOrigin:Lerp(targetOriginFrame, FOLLOW_SMOOTHNESS)
            end
            
            local shouldNetworkUpdate = tick() >= nextNetworkUpdate
            if shouldNetworkUpdate then nextNetworkUpdate = tick() + 0.1 end

            for index, prop in ipairs(propsCache) do
                if index > 15 then break end
                local remote = prop:FindFirstChild("SetCurrentCFrame")
                local sourcePart = getCharacterPart(char, index)
                
                if sourcePart then
                    local relativeTransform = rootPart.CFrame:ToObjectSpace(sourcePart.CFrame)
                    local scaledPosition = relativeTransform.Position * SCALE_MULTIPLIER
                    local scaledRelativeCFrame = CFrame.new(scaledPosition) * relativeTransform.Rotation
                    local finalPropCFrame = currentMechOrigin * scaledRelativeCFrame * dynPropRotation
                    
                    if prop.PrimaryPart then
                        prop:SetPrimaryPartCFrame(finalPropCFrame)
                    end
                    
                    if shouldNetworkUpdate and remote and remote:IsA("RemoteFunction") then
                        task.spawn(function() pcall(function() remote:InvokeServer(finalPropCFrame) end) end)
                    end
                end
            end
        end
    end)
end

]]

local function setBankaiRoboState(selected)
    bankaiRoboRunning = selected
    setOptionState(bankaiRoboBtn, selected)
    if bankaiRoboStroke then
        bankaiRoboStroke.Color = selected and Color3.fromHSV((tick() % 5) / 5, 1, 1) or Colors.Danger
        bankaiRoboStroke.Thickness = selected and 2 or 1.5
    end
end

task.spawn(function()
    while gui.Parent do
        if bankaiRoboRunning and bankaiRoboStroke then
            bankaiRoboStroke.Color = Color3.fromHSV((tick() % 5) / 5, 1, 1)
        end
        task.wait(0.03)
    end
end)

bankaiRoboBtn.MouseButton1Click:Connect(function()
    PlayClick()
    if not bankaiRoboRunning then
        local ok, err = pcall(function()
            local fn = loadstring(bankaiRoboSource)
            if not fn then error("loadstring unavailable") end
            fn()
        end)
        if ok then
            setBankaiRoboState(true)
            sendNotif("BANKAI ROBO", "Bankai Robo launched.", 2)
        else
            setBankaiRoboState(false)
            sendNotif("BANKAI ROBO", "Launch failed: " .. tostring(err), 4)
        end
    else
        local roboGui = CoreGui:FindFirstChild("BankaiRoboUI")
        if roboGui then roboGui:Destroy() end
        setBankaiRoboState(false)
        sendNotif("BANKAI ROBO", "Bankai Robo closed.", 2)
    end
end)

-- Operations Grouping
local toggleRow = Instance.new("Frame", mainList)
toggleRow.Size = UDim2.new(1, -2, 0, 26)
toggleRow.BackgroundTransparency = 1
toggleRow.LayoutOrder = getOrder()

local onBtn = Instance.new("TextButton", toggleRow)
onBtn.Size = UDim2.new(0.48, 0, 1, 0)
onBtn.BackgroundColor3 = Color3.fromRGB(20, 180, 255)
onBtn.Text = "▶ START"
onBtn.TextColor3 = Color3.new(0,0,0)
onBtn.Font = Enum.Font.GothamBold
onBtn.TextSize = 9
Instance.new("UICorner", onBtn).CornerRadius = UDim.new(0, 6)
local onStroke = Instance.new("UIStroke", onBtn)
onStroke.Thickness = 2
onStroke.Color = Color3.fromRGB(20, 180, 255)
onStroke.Transparency = 0.15

local offBtn = Instance.new("TextButton", toggleRow)
offBtn.Size = UDim2.new(0.48, 0, 1, 0)
offBtn.Position = UDim2.new(0.52, 0, 0, 0)
offBtn.BackgroundColor3 = Colors.Danger
offBtn.Text = "⏹ STOP"
offBtn.TextColor3 = Colors.Text
offBtn.Font = Enum.Font.GothamBold
offBtn.TextSize = 9
Instance.new("UICorner", offBtn).CornerRadius = UDim.new(0, 6)
local offStroke = Instance.new("UIStroke", offBtn)
offStroke.Thickness = 1.5
offStroke.Color = Color3.fromRGB(255, 60, 60)
offStroke.Transparency = 0.05
onStroke.Color = Colors.Danger
offStroke.Color = Colors.Danger
setOptionState(onBtn, false)
setOptionState(offBtn, true)

-- --- UTILITY ENGINE ---
local function updatePropsCache()
    table.clear(propsCache)
    local com = workspace:FindFirstChild("WorkspaceCom")
    if com then
        for _, folder in ipairs(com:GetChildren()) do
            for _, child in ipairs(folder:GetChildren()) do
                if child.Name == "Prop" .. lp.Name then table.insert(propsCache, child) end
            end
        end
    end
end

local function getAvailablePropsData()
    local data = {}
    updatePropsCache()
    for _, prop in ipairs(propsCache) do
        local remote = prop:FindFirstChild("SetCurrentCFrame")
        if remote then table.insert(data, {prop = prop, remote = remote}) end
    end
    return data
end

local function isItemAssigned(itemToCheck)
    for _, assignedItem in pairs(assignedItems) do
        if assignedItem.remote == itemToCheck.remote then return true end
    end
    return false
end

-- --- EXECUTION LOGIC ---
onBtn.MouseButton1Click:Connect(function()
    activeMode = targetMode
    assignedItems = {}
    voidedPlayers = {}
    lastStartTick = tick()
    setOptionState(onBtn, true)
    setOptionState(offBtn, false)
    onStroke.Color = Colors.Primary
    offStroke.Color = Colors.Danger
    onStroke.Thickness = 2
    offStroke.Thickness = 1.5
end)

offBtn.MouseButton1Click:Connect(function()
    activeMode = "None"
    assignedItems = {}
    voidedPlayers = {}
    setOptionState(onBtn, false)
    setOptionState(offBtn, true)
    onStroke.Color = Colors.Danger
    offStroke.Color = Colors.Primary
end)


-- --- DUAL MATH GEOMETRY ENGINE ---
local function getRevolveOffset(idx, totalProps, radius, localTime)
    local x, y, z = 0, 0, 0
    local pRatio = idx / totalProps
    local radRatio = pRatio * math.pi * 2

    if activeRevolve == "Spin" then
        x, z = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
    elseif activeRevolve == "Reverse Spin" then
        x, z = math.cos(radRatio - localTime) * radius, math.sin(radRatio - localTime) * radius
    elseif activeRevolve == "Bobbing Orbit" then
        x, z = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
        y = math.sin((localTime * 2) + radRatio) * (radius / 1.5)
    elseif activeRevolve == "Vertical Halo" then
        z = (radius / 1.5) + 2
        x, y = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
    elseif activeRevolve == "Back Chakra" then
        z = 3; x, y = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
    elseif activeRevolve == "Line Wise" then
        x = (idx - totalProps/2) * (radius/5)
        y = math.sin(localTime + idx) * (radius/3)
    elseif activeRevolve == "2 Ring" then
        local r2 = (idx % 2 == 0) and radius or radius/1.5
        local speedMult = (idx % 2 == 0) and 1 or -1
        x, z = math.cos(radRatio + (localTime * speedMult)) * r2, math.sin(radRatio + (localTime * speedMult)) * r2
    elseif activeRevolve == "3 Ring" then
        local ring = idx % 3
        local ang = radRatio + localTime
        if ring == 0 then x, z = math.cos(ang) * radius, math.sin(ang) * radius
        elseif ring == 1 then x, y = math.cos(ang) * radius, math.sin(ang) * radius
        else y, z = math.cos(ang) * radius, math.sin(ang) * radius end
    elseif activeRevolve == "Spiral" then
        local arm = (idx/totalProps) * math.pi * 4
        x, z = math.cos(arm + localTime) * radius, math.sin(arm + localTime) * radius
        y = ((totalProps - idx) - totalProps/2) * (radius/5)
    elseif activeRevolve == "Tornado" then
        local heightRatio = idx / totalProps
        local curRadius = radius * heightRatio
        y = (heightRatio * radius) - (radius / 2)
        x, z = math.cos(radRatio + localTime * 2) * curRadius, math.sin(radRatio + localTime * 2) * curRadius
    elseif activeRevolve == "Wheel" then
        x, y = math.cos(radRatio) * radius, math.sin(radRatio) * radius
        local rotAng = localTime
        local nx = x * math.cos(rotAng) - y * math.sin(rotAng)
        local ny = x * math.sin(rotAng) + y * math.cos(rotAng)
        x, y = nx, ny
    elseif activeRevolve == "Modern Spin" then
        x, z = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
        local tilt = math.rad(90)
        local ny = z * math.sin(tilt)
        z = z * math.cos(tilt)
        y = ny
    elseif activeRevolve == "Wave" then
        z = -radius + 2
        x = (idx - totalProps/2) * (radius/3)
        y = math.sin(localTime + x) * (radius/2)
    elseif activeRevolve == "Cross" then
        local arm = idx % 4
        local dist = (math.ceil(idx/4) / (totalProps/4)) * radius
        if arm == 0 then x = dist elseif arm == 1 then x = -dist elseif arm == 2 then z = dist else z = -dist end
    elseif activeRevolve == "Atom" then
        local ring = idx % 3; local ang = radRatio + localTime
        if ring == 0 then x, z = math.cos(ang)*radius, math.sin(ang)*radius
        elseif ring == 1 then x, y = math.cos(ang)*radius, math.sin(ang)*radius
        else y, z = math.cos(ang)*radius, math.sin(ang)*radius end
    elseif activeRevolve == "Galaxy Spiral" then
        local r = (idx / totalProps) * radius + (radius * 0.2)
        local sAng = (idx / totalProps) * math.pi * 2 + localTime
        if idx % 2 == 1 then sAng = sAng + math.pi end
        x, z = math.cos(sAng) * r, math.sin(sAng) * r
    elseif activeRevolve == "Crown" then
        y = (radius / 1.5) + 3
        x, z = math.cos(radRatio + localTime) * radius, math.sin(radRatio + localTime) * radius
        y = y + math.sin(radRatio) * (radius * 0.2)
    elseif activeRevolve == "DNA" then
        y = (idx - (totalProps/2)) * (radius/10)
        local phase = (idx % 2 == 0) and 0 or math.pi
        x, z = math.cos((idx * 0.5) + localTime + phase) * radius, math.sin((idx * 0.5) + localTime + phase) * radius
    elseif activeRevolve == "Wings" then
        local side = (idx % 2 == 0) and 1 or -1
        local iOff = math.ceil(idx / 2)
        x, y, z = side * (iOff * (radius/5)), iOff * (radius/10), iOff * (radius/5)
    elseif activeRevolve == "Discipline Army" then
        local cols = math.ceil(math.sqrt(totalProps))
        local col, row = (idx - 1) % cols, math.floor((idx - 1) / cols)
        x, z = (col - cols/2) * (radius/2), (row - cols/2) * (radius/2)
    elseif activeRevolve == "Flower" then
        local r = radius * math.cos(5 * radRatio + localTime)
        x, z = r * math.cos(radRatio), r * math.sin(radRatio)
    elseif activeRevolve == "Domain Expansion" then
        local phi = math.acos(1 - 2 * (idx / totalProps))
        local theta = math.sqrt(totalProps * math.pi) * phi + localTime
        x = radius * math.sin(phi) * math.cos(theta)
        y = radius * math.sin(phi) * math.sin(theta)
        z = radius * math.cos(phi)
    elseif activeRevolve == "Snake Body" then
        x, z = math.sin(localTime - (idx * 0.2)) * radius, (idx * (radius/5))
    end
    
    return Vector3.new(x, y, z)
end

local function getRotateCFrame(idx, radius, localTime)
    local cf = CFrame.new()
    if activeRotate == "Normal Rotate" then cf = CFrame.Angles(0, localTime * 2, 0)
    elseif activeRotate == "Up Down" then cf = CFrame.new(0, math.sin(localTime * 4) * (radius/3), 0)
    elseif activeRotate == "Wave" then cf = CFrame.new(0, math.sin(localTime * 4 + (idx%2 == 0 and 0 or math.pi)) * (radius/3), 0)
    elseif activeRotate == "Side to Side" then cf = CFrame.new(0, 0, math.sin(localTime * 4) * (radius/3))
    elseif activeRotate == "Side Wave" then cf = CFrame.new(0, 0, math.sin(localTime * 4 + (idx%2 == 0 and 0 or math.pi)) * (radius/3))
    elseif activeRotate == "Glitchy" then cf = CFrame.new(math.random(-1,1)*(radius/10), math.random(-1,1)*(radius/10), math.random(-1,1)*(radius/10)) * CFrame.Angles(math.random(), math.random(), math.random())
    elseif activeRotate == "Tilt Axis" then cf = CFrame.Angles(localTime * 2, 0, 0)
    elseif activeRotate == "Roll Axis" then cf = CFrame.Angles(0, 0, localTime * 2)
    elseif activeRotate == "Chaos" then cf = CFrame.Angles(localTime * 3, localTime * 2.5, localTime * 3.5)
    elseif activeRotate == "Heartbeat" then cf = CFrame.new(0, 0, (math.sin(localTime * 8) > 0.8 and radius/2 or 0))
    elseif activeRotate == "Nodding" then cf = CFrame.Angles(math.sin(localTime * 4), 0, 0)
    elseif activeRotate == "Shaking" then cf = CFrame.Angles(0, math.sin(localTime * 8), 0)
    elseif activeRotate == "Orbit Self" then cf = CFrame.Angles(0, localTime * 5, 0)
    elseif activeRotate == "Propeller" then cf = CFrame.Angles(0, 0, localTime * 5)
    elseif activeRotate == "Pendulum" then cf = CFrame.Angles(0, 0, math.sin(localTime * 3)) * CFrame.new(0, -radius/4, 0)
    elseif activeRotate == "Breathing" then cf = CFrame.new(0, 0, math.sin(localTime * 2) * (radius/4))
    elseif activeRotate == "Tremor" then cf = CFrame.new(math.sin(localTime*20)*0.5, 0, math.cos(localTime*20)*0.5)
    elseif activeRotate == "Flipping" then cf = CFrame.Angles(localTime * 4, 0, 0)
    elseif activeRotate == "Bounce" then cf = CFrame.new(0, math.abs(math.sin(localTime * 4)) * (radius/2), 0)
    elseif activeRotate == "ZigZag" then cf = CFrame.new(0, (localTime * 5 % 2) - 1, (localTime * 3 % 2) - 1)
    elseif activeRotate == "Spiral Self" then cf = CFrame.new(0, math.sin(localTime*3)*(radius/4), 0) * CFrame.Angles(0, localTime * 4, 0)
    end
    return cf
end

local function getRobotOffset(localIdx, globalToggle)
    local t = (localIdx % 2 == 0) and not globalToggle or globalToggle
    local flip = CFrame.Angles(0, math.pi, 0)
    
    if localIdx == 1 then
        local off = t and CFrame.new(0, -4, 1.8) or CFrame.new(0, -4, -0.5)
        return off * flip
    elseif localIdx == 2 then
        local off = t and CFrame.new(-1.5, -4, -2.5) or CFrame.new(1.5, -4, -2.5)
        return off 
    elseif localIdx == 3 then
        local off = t and CFrame.new(0, -1, -3.5) or CFrame.new(0, -1, -1.5)
        return off 
    elseif localIdx == 4 then
        local off = t and CFrame.new(3, -4, 0) or CFrame.new(1.5, -4, 0)
        return off * CFrame.Angles(0, -math.pi/2, 0)
    elseif localIdx == 5 then
        local off = t and CFrame.new(-3, -4, 0) or CFrame.new(-1.5, -4, 0)
        return off * CFrame.Angles(0, -math.pi/2, 0)
    else
        local dynamicAngle = (localIdx * math.pi * 2) / 7 
        local dynamicDist = t and 3.5 or 1.5
        local x = math.sin(dynamicAngle) * dynamicDist
        local z = math.cos(dynamicAngle) * dynamicDist
        local y = -4 + ((localIdx % 4) * 1.2)
        local pos = Vector3.new(x, y, z)
        return CFrame.lookAt(pos, Vector3.new(0, y, 0)) * flip
    end
end

-- --- MASTER EXECUTION LOOP ---
RunService.Heartbeat:Connect(function()
    if activeMode == "None" then return end

    local propsData = getAvailablePropsData()
    
    if #propsData == 0 then
        if tick() - lastStartTick > 3 then
            activeMode = "None"
            assignedItems = {}
            voidedPlayers = {}
            sendNotif("System", "No props exist. Stopped logic automatically.", 3)
        end
        return
    end

    local tCount = 0
    local targetList = {}
    for plr, _ in pairs(selectedPlayers) do
        if plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") and plr.Character:FindFirstChild("Humanoid") then
            table.insert(targetList, plr)
            tCount = tCount + 1
        end
    end

    if tCount == 0 then return end

    local now = tick()
    local doNetworkUpdate = false
    if (now - lastNetworkUpdate) >= NETWORK_RATE then
        lastNetworkUpdate = now
        doNetworkUpdate = true
    end
        
    if activeMode == "Orbit" then
        local radius = radiusSlider.Get()
local speed = speedSlider.Get() / 100
local cY = centerYSlider.Get()

local rX = math.rad(rotXSlider.Get())
local rY = math.rad(rotYSlider.Get())
local rZ = math.rad(rotZSlider.Get())
            
        angle = angle + speed

        for idx, item in ipairs(propsData) do
            local targetIdx = ((idx - 1) % tCount) + 1
            local tRoot = targetList[targetIdx].Character.HumanoidRootPart
            local propsForThisTarget = math.ceil(#propsData / tCount)
            local localIdx = idx % propsForThisTarget

            local revOffset = getRevolveOffset(localIdx, propsForThisTarget, radius, angle)
            local rotCFrame = getRotateCFrame(localIdx, radius, angle)
            
            local centerOffset = CFrame.new(0, cY, 0) * CFrame.Angles(rX, rY, rZ)
            local baseCFrame = tRoot.CFrame * centerOffset
            local calcCFrame = baseCFrame * CFrame.new(revOffset) * rotCFrame
            
            pcall(function() item.prop:PivotTo(calcCFrame) end)
            if doNetworkUpdate then
                task.spawn(function() pcall(function() item.remote:InvokeServer(calcCFrame) end) end)
            end
        end

    elseif activeMode == "Robot" then
        if (now - lastRobotTick) >= ROBOT_RATE then
            lastRobotTick = now
            robotSwitchToggle = not robotSwitchToggle
            
            for tIdx, plr in ipairs(targetList) do
                local tRoot = plr.Character.HumanoidRootPart
                
                -- Velocity offset prediction (+15 studs ahead math based on speed)
                local velocity = tRoot.AssemblyLinearVelocity
                local predictedCF = tRoot.CFrame + (velocity * PREDICTION_FACTOR)
                
                local propsPerTarget = math.floor(#propsData / tCount)
                if propsPerTarget == 0 then propsPerTarget = 1 end
                local startIdx = ((tIdx - 1) * propsPerTarget) + 1
                local endIdx = (tIdx == tCount) and #propsData or (tIdx * propsPerTarget)
                
                local localIdx = 1
                for i = startIdx, endIdx do
                    local item = propsData[i]
                    if item then
                        local finalCFrame
                        
                        -- Target logic based on amount selected
                        if tCount < 6 then
                            -- Fibonacci Spherical Distribution 
                            local phi = math.acos(1 - 2 * (localIdx / propsPerTarget))
                            local theta = math.pi * (1 + math.sqrt(5)) * localIdx
                            
                            -- Half at 2x speed, half at 1x
                            local speedMult = (localIdx % 2 == 0) and 2 or 1
                            
                            -- Forward / Backward pulsing oscillation
                            local oscillation = math.sin(now * 100 * speedMult) * 2
                            local radius = 2 + oscillation
                            
                            local x = radius * math.sin(phi) * math.cos(theta)
                            local y = radius * math.sin(phi) * math.sin(theta)
                            local z = radius * math.cos(phi)
                            
                            local pos = predictedCF.Position + Vector3.new(x, y, z)
                            
                            -- Focus on target root part, flipping 180 degrees to look at the player correctly
                            finalCFrame = CFrame.lookAt(pos, predictedCF.Position) * CFrame.Angles(0, math.pi, 0)
                        else
                            -- Traditional distributed robot logic
                            local offsetCFrame = getRobotOffset(localIdx, robotSwitchToggle)
                            finalCFrame = predictedCF * offsetCFrame
                        end
                        
                        task.spawn(function() pcall(function() item.remote:InvokeServer(finalCFrame) end) end)
                        
                        localIdx = localIdx + 1
                    end
                end
            end
        end

    elseif activeMode == "Chair" then
        for _, plr in ipairs(targetList) do
            local char = plr.Character
            if char and char:FindFirstChild("HumanoidRootPart") and char:FindFirstChild("Humanoid") then
                local tRoot = char.HumanoidRootPart
                local humanoid = char.Humanoid
                
                -- Check if target is already successfully voided
                if tRoot.Position.Y < -500 then
                    voidedPlayers[plr] = true
                else
                    voidedPlayers[plr] = false
                end
                
                -- Ensure exactly ONE prop is assigned per target
                local myItem = assignedItems[plr]
                if not myItem or not myItem.prop.Parent then
                    for _, rItem in ipairs(propsData) do
                        if not isItemAssigned(rItem) then
                            myItem = rItem
                            assignedItems[plr] = rItem
                            break
                        end
                    end
                end
                
                if myItem then
                    -- If condition is false (they are not voided yet), execute the loop process
                    if not voidedPlayers[plr] then
                        task.spawn(function()
                            pcall(function()
                                if humanoid.Sit then
                                    -- Target is sitting! Teleport the prop into the void to drag them down
                                    myItem.remote:InvokeServer(CFrame.new(tRoot.Position.X, -1000, tRoot.Position.Z))
                                else
                                    -- Target is not sitting yet, keep teleporting the prop to their legs
                                    -- Offset ~2.5 studs down from HumanoidRootPart to target the legs universally (R6 & R15)
                                    local legCF = tRoot.CFrame * CFrame.new(0, -2.5, 0)
                                    myItem.remote:InvokeServer(legCF)
                                end
                            end)
                        end)
                    end
                    -- If voidedPlayers[plr] is true, the script does nothing with the prop (stopping it) 
                    -- until the target resets or moves back above Y = -500.
                end
            end
        end
    end
end)

-- --- RGB GLOW COROUTINE ---
task.spawn(function()
    local hue = 0
    local lastShift = 0
    while true do
        if rgbMode ~= "OFF" then 
            updatePropsCache()
            local now = tick()
            
            if rgbMode == "Dyna" then
                hue = (hue + 0.01) % 1
                local color = Color3.fromHSV(hue, 1, 1)
                for _, prop in ipairs(propsCache) do
                    for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end
                end
            elseif rgbMode == "Shift" then
                if now - lastShift > 0.5 then
                    lastShift = now
                    local color = Color3.fromHSV(math.random(), 1, 1)
                    for _, prop in ipairs(propsCache) do
                        for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end
                    end
                end
            elseif rgbMode == "Disco" then
                if now - lastShift > 0.2 then
                    lastShift = now
                    for _, prop in ipairs(propsCache) do
                        local color = Color3.fromHSV(math.random(), 1, 1)
                        for _, desc in ipairs(prop:GetDescendants()) do if desc:IsA("BasePart") then desc.Color = color end end
                    end
                end
            end
        end
        RunService.Heartbeat:Wait()
    end
end)
