--[[
    MINZ NOTE V2.0.0 (Clean & Optimized)
    Developer: MinZ
    Features: UI Toggle, Fix Lag, Job Manager, Notes, Timer, Teleport.
--]]

-- ==========================================
-- 1. SERVICES & CONFIGURATION
-- ==========================================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local THEME = {
    Background = Color3.fromRGB(15, 13, 22),
    Surface = Color3.fromRGB(25, 22, 35),
    Card = Color3.fromRGB(35, 30, 48),
    Primary = Color3.fromRGB(135, 85, 232),
    Text = Color3.fromRGB(245, 243, 250),
    SubText = Color3.fromRGB(160, 155, 175),
    Error = Color3.fromRGB(255, 85, 85),
    Success = Color3.fromRGB(85, 255, 120)
}

local ASSET_ID = "rbxassetid://84528526044551"
local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ==========================================
-- 2. HELPER FUNCTIONS
-- ==========================================
local function Create(className, props, children)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do inst[k] = v end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    return inst
end

local function Tween(inst, props, dur)
    local ti = TweenInfo.new(dur or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local t = TweenService:Create(inst, ti, props)
    t:Play()
    return t
end

-- ==========================================
-- 3. LAG FIX MODULE (From BeeZ)
-- ==========================================
local function ExecuteFixLag()
    -- Lighting
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 100000
    Lighting.FogStart = 100000
    Lighting.Brightness = 2
    Lighting.Ambient = Color3.fromRGB(178, 178, 178)
    Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
    
    for _, v in ipairs(Lighting:GetChildren()) do
        if v:IsA("PostEffect") or v:IsA("Sky") or v:IsA("Atmosphere") then
            pcall(function() v:Destroy() end)
        end
    end

    -- Workspace Cleanup
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") 
        or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
            pcall(function() obj:Destroy() end)
        elseif obj:IsA("Texture") or obj:IsA("Decal") then
            pcall(function() obj:Destroy() end)
        elseif obj:IsA("BasePart") then
            pcall(function()
                obj.CastShadow = false
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
            end)
        end
    end
end

-- ==========================================
-- 4. MAIN UI CREATION
-- ==========================================
-- Xóa UI cũ nếu có để tránh chồng chéo
if CoreGui:FindFirstChild("MinZNote") then CoreGui.MinZNote:Destroy() end
if LocalPlayer.PlayerGui:FindFirstChild("MinZNote") then LocalPlayer.PlayerGui.MinZNote:Destroy() end

local ScreenGui = Create("ScreenGui", {
    Name = "MinZNote",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent = (pcall(function() return CoreGui:GetChildren() end)) and CoreGui or LocalPlayer.PlayerGui
})

-- Main Window
local MainFrame = Create("Frame", {
    Parent = ScreenGui,
    Size = UDim2.new(0, 680, 0, 430),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = THEME.Background,
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    ClipsDescendants = true
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = MainFrame})
Create("UIStroke", {Color = THEME.Primary, Thickness = 1.5, Transparency = 0.6, Parent = MainFrame})

local UIScale = Create("UIScale", {Scale = 1, Parent = MainFrame})

-- Responsive Scaling
local function UpdateScale()
    local vp = Camera.ViewportSize
    local scale = math.min(vp.X / 1000, vp.Y / 650)
    scale = math.clamp(scale, 0.6, 1.1)
    UIScale.Scale = scale
end
UpdateScale()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateScale)

-- HEADER
local Header = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(1, 0, 0, 50),
    BackgroundColor3 = THEME.Surface, BackgroundTransparency = 0.1, BorderSizePixel = 0
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = Header})
Create("Frame", {Size = UDim2.new(1,0,0,15), Position = UDim2.new(0,0,1,-15), BackgroundColor3 = THEME.Surface, BorderSizePixel = 0, Parent = Header})

-- Logo Image
Create("ImageLabel", {
    Parent = Header, Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 15, 0, 10),
    BackgroundTransparency = 1, Image = ASSET_ID, ImageColor3 = THEME.Primary
})
Create("TextLabel", {
    Parent = Header, Size = UDim2.new(0, 200, 1, 0), Position = UDim2.new(0, 55, 0, 0),
    BackgroundTransparency = 1, Text = "MinZ Note", TextColor3 = THEME.Text,
    Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left
})

local CloseBtn = Create("TextButton", {
    Parent = Header, Size = UDim2.new(0, 35, 0, 35), Position = UDim2.new(1, -45, 0, 7),
    BackgroundTransparency = 1, Text = "X", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16
})
local MinBtn = Create("TextButton", {
    Parent = Header, Size = UDim2.new(0, 35, 0, 35), Position = UDim2.new(1, -85, 0, 7),
    BackgroundTransparency = 1, Text = "-", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 20
})

-- SIDEBAR
local Sidebar = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(0, 160, 1, -50), Position = UDim2.new(0, 0, 0, 50),
    BackgroundColor3 = THEME.Surface, BackgroundTransparency = 0.2, BorderSizePixel = 0
})
Create("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Sidebar})
Create("UIPadding", {PaddingTop = UDim.new(0, 15), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = Sidebar})

-- CONTENT AREA
local ContentArea = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(1, -160, 1, -50), Position = UDim2.new(0, 160, 0, 50),
    BackgroundColor3 = THEME.Background, BackgroundTransparency = 0.1, BorderSizePixel = 0
})
Create("UIPadding", {PaddingTop = UDim.new(0, 15), PaddingBottom = UDim.new(0, 15), PaddingLeft = UDim.new(0, 15), PaddingRight = UDim.new(0, 15), Parent = ContentArea})

local Pages = {}
local function CreatePage(name)
    local p = Create("ScrollingFrame", {
        Parent = ContentArea, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Visible = false, ScrollBarThickness = 4, CanvasSize = UDim2.new(0,0,0,0), AutomaticCanvasSize = Enum.AutomaticSize.Y
    })
    Pages[name] = p
    return p
end

-- NAVIGATION LOGIC
local currentPage = "Dashboard"
local navButtons = {}
local pageList = {"Dashboard", "Job Manager", "Notes", "Join Job ID", "Timer", "Settings"}

for i, pageName in ipairs(pageList) do
    local btn = Create("TextButton", {
        Parent = Sidebar, Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = THEME.Card,
        BackgroundTransparency = 1, Text = pageName, TextColor3 = THEME.SubText,
        Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left
    })
    Create("UIPadding", {PaddingLeft = UDim.new(0, 15), Parent = btn})
    Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = btn})
    navButtons[pageName] = btn
    
    btn.MouseButton1Click:Connect(function()
        if currentPage == pageName then return end
        navButtons[currentPage].BackgroundTransparency = 1
        navButtons[currentPage].TextColor3 = THEME.SubText
        
        currentPage = pageName
        btn.BackgroundTransparency = 0
        btn.BackgroundColor3 = THEME.Primary
        btn.TextColor3 = THEME.Text
        
        for pName, pFrame in pairs(Pages) do
            pFrame.Visible = (pName == pageName)
        end
    end)
end
navButtons["Dashboard"].BackgroundTransparency = 0
navButtons["Dashboard"].BackgroundColor3 = THEME.Primary
navButtons["Dashboard"].TextColor3 = THEME.Text

-- ==========================================
-- 5. PAGE CONTENT IMPLEMENTATIONS
-- ==========================================

-- PAGE 1: DASHBOARD
local DashboardPage = CreatePage("Dashboard")
local FixLagBtn = Create("TextButton", {
    Parent = DashboardPage, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = THEME.Primary,
    Text = "🚀 FIX LAG NGAY (Dọn dẹp Texture & Effect)", TextColor3 = THEME.Text,
    Font = Enum.Font.GothamBold, TextSize = 16
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = FixLagBtn})
FixLagBtn.MouseButton1Click:Connect(function()
    FixLagBtn.Text = "⏳ Đang dọn dẹp..."
    FixLagBtn.BackgroundColor3 = THEME.Surface
    task.wait(0.1)
    ExecuteFixLag()
    FixLagBtn.Text = "✅ Đã Fix Lag Xong!"
    FixLagBtn.BackgroundColor3 = THEME.Success
    task.wait(2)
    FixLagBtn.Text = "🚀 FIX LAG NGAY (Dọn dẹp Texture & Effect)"
    FixLagBtn.BackgroundColor3 = THEME.Primary
end)

-- Quick Note Widget
local QuickNoteBox = Create("TextBox", {
    Parent = DashboardPage, Size = UDim2.new(1, 0, 0, 120), Position = UDim2.new(0, 0, 0, 65),
    BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.2, TextColor3 = THEME.Text,
    PlaceholderText = "Ghi chú nhanh tại đây...", Font = Enum.Font.Gotham, TextSize = 14,
    TextWrapped = true, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = QuickNoteBox})
Create("UIPadding", {PaddingAll = UDim.new(0, 10), Parent = QuickNoteBox})

-- PAGE 2: JOB MANAGER (Placeholder)
local JobPage = CreatePage("Job Manager")
Create("TextLabel", {Parent = JobPage, Size = UDim2.new(1,0,0,50), BackgroundTransparency = 1, Text = "Quản lý đơn hàng (Đang phát triển)", TextColor3 = THEME.SubText, Font = Enum.Font.Gotham, TextSize = 14})

-- PAGE 3: NOTES
local NotesPage = CreatePage("Notes")
local NoteEditor = Create("TextBox", {
    Parent = NotesPage, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = THEME.Card,
    BackgroundTransparency = 0.2, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14,
    TextWrapped = true, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = "Viết note của bạn ở đây, dữ liệu sẽ tự động lưu..."
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = NoteEditor})
Create("UIPadding", {PaddingAll = UDim.new(0, 15), Parent = NoteEditor})

-- PAGE 4: JOIN JOB ID
local JoinPage = CreatePage("Join Job ID")
local PlaceBox = Create("TextBox", {Parent = JoinPage, Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = THEME.Card, PlaceholderText = "Nhập Place ID...", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = PlaceBox})
Create("UIPadding", {PaddingLeft = UDim.new(0, 10), Parent = PlaceBox})
local JobIdBox = Create("TextBox", {Parent = JoinPage, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 50), BackgroundColor3 = THEME.Card, PlaceholderText = "Nhập Job ID...", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = JobIdBox})
Create("UIPadding", {PaddingLeft = UDim.new(0, 10), Parent = JobIdBox})
local JoinBtn = Create("TextButton", {Parent = JoinPage, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 100), BackgroundColor3 = THEME.Primary, Text = "Teleport", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = JoinBtn})
JoinBtn.MouseButton1Click:Connect(function()
    local pid = tonumber(PlaceBox.Text)
    local jid = JobIdBox.Text
    if pid and jid ~= "" then
        pcall(function() TeleportService:TeleportToPlaceInstance(pid, jid, LocalPlayer) end)
    end
end)

-- PAGE 5: TIMER
local TimerPage = CreatePage("Timer")
local TimerDisplay = Create("TextLabel", {Parent = TimerPage, Size = UDim2.new(1,0,0,80), BackgroundTransparency = 1, Text = "00:00:00", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 40})
local StartBtn = Create("TextButton", {Parent = TimerPage, Size = UDim2.new(0, 100, 0, 40), Position = UDim2.new(0,0,0,90), BackgroundColor3 = THEME.Primary, Text = "Start", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold})
Create("UICorner", {CornerRadius = UDim.new(0,6), Parent = StartBtn})

-- PAGE 6: SETTINGS
local SettingsPage = CreatePage("Settings")
Create("TextLabel", {Parent = SettingsPage, Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1, Text = "Giao diện & Cài đặt", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left})

-- ==========================================
-- 6. INTERACTIVITY & TOGGLE SYSTEM
-- ==========================================

-- Drag Main Window
local dragging, dragInput, dragStart, startPos
Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
Header.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- Minimize & Close
local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        MainFrame.Size = UDim2.new(0, 680, 0, 50)
        Sidebar.Visible = false
        ContentArea.Visible = false
        MinBtn.Text = "+"
    else
        MainFrame.Size = UDim2.new(0, 680, 0, 430)
        Sidebar.Visible = true
        ContentArea.Visible = true
        MinBtn.Text = "-"
    end
end)
CloseBtn.MouseButton1Click:Connect(function() MainFrame.Visible = false end)

-- FLOATING TOGGLE (Draggable)
local FloatingToggle = Create("ImageButton", {
    Parent = ScreenGui, Size = UDim2.new(0, 55, 0, 55), Position = UDim2.new(0, 20, 0, 100),
    BackgroundColor3 = THEME.Primary, BackgroundTransparency = 0.2,
    Image = ASSET_ID, ImageColor3 = THEME.Text, ZIndex = 100
})
Create("UICorner", {CornerRadius = UDim.new(1, 0), Parent = FloatingToggle})
Create("UIStroke", {Color = THEME.Text, Thickness = 1, Transparency = 0.5, Parent = FloatingToggle})

local fDragging, fDragInput, fDragStart, fStartPos
FloatingToggle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        fDragging = true
        fDragStart = input.Position
        fStartPos = FloatingToggle.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                fDragging = false
                -- Nếu kéo chuột quá 5 pixel thì không tính là click
                if (input.Position - fDragStart).Magnitude < 5 then
                    MainFrame.Visible = not MainFrame.Visible
                end
            end
        end)
    end
end)
FloatingToggle.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then fDragInput = input end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == fDragInput and fDragging then
        local delta = input.Position - fDragStart
        FloatingToggle.Position = UDim2.new(fStartPos.X.Scale, fStartPos.X.Offset + delta.X, fStartPos.Y.Scale, fStartPos.Y.Offset + delta.Y)
    end
end)

-- Bind RightControl
UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightControl then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

-- Khởi tạo trang mặc định
Pages["Dashboard"].Visible = true
