--[[
    MINZ NOTE V3.0.0
    Developer: MinZ
    UI Toggle Asset: rbxassetid://84528526044551
--]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Bảng màu hiện đại, không neon
local THEME = {
    Background = Color3.fromRGB(13, 11, 20),
    Sidebar = Color3.fromRGB(20, 17, 31),
    Card = Color3.fromRGB(29, 24, 42),
    Primary = Color3.fromRGB(135, 85, 232),
    Accent = Color3.fromRGB(167, 139, 250),
    Text = Color3.fromRGB(245, 243, 250),
    SubText = Color3.fromRGB(169, 162, 184),
    Success = Color3.fromRGB(85, 255, 120),
    Error = Color3.fromRGB(255, 85, 85)
}

local ASSET_ID = "rbxassetid://84528526044551"

-- ==========================================
-- HÀM HỖ TRỢ (UTILS)
-- ==========================================
local function Create(className, properties, children)
    local inst = Instance.new(className)
    for k, v in pairs(properties or {}) do inst[k] = v end
    for _, child in ipairs(children or {}) do child.Parent = inst end
    return inst
end

local function Tween(inst, props, duration)
    local tweenInfo = TweenInfo.new(duration or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tween = TweenService:Create(inst, tweenInfo, props)
    tween:Play()
    return tween
end

-- ==========================================
-- QUẢN LÝ DỮ LIỆU (DATA MANAGER)
-- ==========================================
local DataManager = {
    FileName = "MinZ_Data.json",
    Data = {
        Notes = "Ghi chú của bạn ở đây...",
        Settings = { UIScale = 1 }
    }
}

local function SaveData()
    if writefile then
        local success, encoded = pcall(function()
            return game:GetService("HttpService"):JSONEncode(DataManager.Data)
        end)
        if success then
            pcall(function() writefile(DataManager.FileName, encoded) end)
        end
    end
end

local function LoadData()
    if readfile and isfile and isfile(DataManager.FileName) then
        local success, decoded = pcall(function()
            return game:GetService("HttpService"):JSONDecode(readfile(DataManager.FileName))
        end)
        if success and type(decoded) == "table" then
            for k, v in pairs(decoded) do
                DataManager.Data[k] = v
            end
        end
    end
end
LoadData()

-- ==========================================
-- TÍNH NĂNG FIX LAG (TỪ BEEZ)
-- ==========================================
local function ExecuteFixLag(statusLabel)
    statusLabel.Text = "Đang dọn dẹp ánh sáng..."
    task.wait(0.1)
    
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 100000
    Lighting.Brightness = 1
    for _, v in ipairs(Lighting:GetChildren()) do
        if v:IsA("PostEffect") or v:IsA("Sky") or v:IsA("Atmosphere") then
            pcall(function() v:Destroy() end)
        end
    end

    statusLabel.Text = "Đang xóa Texture & Effect..."
    local descendants = workspace:GetDescendants()
    for i, obj in ipairs(descendants) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") 
        or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") 
        or obj:IsA("Texture") or obj:IsA("Decal") then
            pcall(function() obj:Destroy() end)
        elseif obj:IsA("BasePart") then
            pcall(function()
                obj.CastShadow = false
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
            end)
        end
        if i % 1000 == 0 then task.wait() end
    end
    
    statusLabel.Text = "✅ Đã Fix Lag Xong!"
    statusLabel.TextColor3 = THEME.Success
end

-- ==========================================
-- KHỞI TẠO GIAO DIỆN CHÍNH
-- ==========================================
-- Xóa UI cũ nếu có
if CoreGui:FindFirstChild("MinZNoteUI") then CoreGui.MinZNoteUI:Destroy() end
if LocalPlayer.PlayerGui:FindFirstChild("MinZNoteUI") then LocalPlayer.PlayerGui.MinZNoteUI:Destroy() end

local ScreenGui = Create("ScreenGui", {
    Name = "MinZNoteUI",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent = (pcall(function() return CoreGui:GetChildren() end)) and CoreGui or LocalPlayer.PlayerGui
})

-- Khung chính
local MainFrame = Create("Frame", {
    Parent = ScreenGui,
    Size = UDim2.new(0, 680, 0, 430),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = THEME.Background,
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Visible = true
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = MainFrame})
Create("UIStroke", {Color = THEME.Primary, Thickness = 1.5, Transparency = 0.5, Parent = MainFrame})

-- Tự động Scale theo màn hình
local UIScale = Create("UIScale", {Scale = 1, Parent = MainFrame})
local function UpdateScale()
    local vp = Camera.ViewportSize
    local scale = math.min(vp.X / 1100, vp.Y / 700)
    UIScale.Scale = math.clamp(scale, 0.55, 1.1) * DataManager.Data.Settings.UIScale
end
UpdateScale()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateScale)

-- ==========================================
-- HEADER
-- ==========================================
local Header = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(1, 0, 0, 50),
    BackgroundColor3 = THEME.Sidebar, BackgroundTransparency = 0.1, BorderSizePixel = 0
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = Header})
Create("Frame", {Size = UDim2.new(1,0,0,15), Position = UDim2.new(0,0,1,-15), BackgroundColor3 = THEME.Sidebar, BorderSizePixel = 0, Parent = Header})

-- Logo sử dụng Asset ID của bạn
Create("ImageLabel", {
    Parent = Header, Size = UDim2.new(0, 32, 0, 32), Position = UDim2.new(0, 15, 0, 9),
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

-- ==========================================
-- SIDEBAR (THANH ĐIỀU HƯỚNG)
-- ==========================================
local Sidebar = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(0, 160, 1, -50), Position = UDim2.new(0, 0, 0, 50),
    BackgroundColor3 = THEME.Sidebar, BackgroundTransparency = 0.2, BorderSizePixel = 0
})
Create("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Sidebar})
Create("UIPadding", {PaddingTop = UDim.new(0, 15), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = Sidebar})

-- ==========================================
-- CONTENT AREA (VÙNG CHỨA NỘI DUNG)
-- ==========================================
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

-- LOGIC CHUYỂN TAB
local currentPage = "Dashboard"
local navButtons = {}
local pageList = {"Dashboard", "Notes", "Join Job ID", "Quick Tools", "Settings"}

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
        -- Reset nút cũ
        navButtons[currentPage].BackgroundTransparency = 1
        navButtons[currentPage].TextColor3 = THEME.SubText
        
        -- Kích hoạt nút mới
        currentPage = pageName
        btn.BackgroundTransparency = 0
        btn.BackgroundColor3 = THEME.Primary
        btn.TextColor3 = THEME.Text
        
        -- Đổi trang
        for pName, pFrame in pairs(Pages) do
            pFrame.Visible = (pName == pageName)
        end
    end)
end
navButtons["Dashboard"].BackgroundTransparency = 0
navButtons["Dashboard"].BackgroundColor3 = THEME.Primary
navButtons["Dashboard"].TextColor3 = THEME.Text

-- ==========================================
-- NỘI DUNG CÁC TRANG (PAGE IMPLEMENTATIONS)
-- ==========================================

-- 1. DASHBOARD
local DashboardPage = CreatePage("Dashboard")
Create("TextLabel", {Parent = DashboardPage, Size = UDim2.new(1,0,0,40), BackgroundTransparency = 1, Text = "Chào mừng đến với MinZ Note!", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left})

-- 2. NOTES
local NotesPage = CreatePage("Notes")
local NoteEditor = Create("TextBox", {
    Parent = NotesPage, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = THEME.Card,
    BackgroundTransparency = 0.2, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14,
    TextWrapped = true, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = DataManager.Data.Notes or ""
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = NoteEditor})
Create("UIPadding", {PaddingAll = UDim.new(0, 15), Parent = NoteEditor})

-- Auto save Notes
NoteEditor:GetPropertyChangedSignal("Text"):Connect(function()
    DataManager.Data.Notes = NoteEditor.Text
    SaveData()
end)

-- 3. JOIN JOB ID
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
        JoinBtn.Text = "Đang kết nối..."
        pcall(function() TeleportService:TeleportToPlaceInstance(pid, jid, LocalPlayer) end)
        task.wait(2)
        JoinBtn.Text = "Teleport"
    end
end)

-- 4. QUICK TOOLS (BAO GỒM FIX LAG)
local ToolsPage = CreatePage("Quick Tools")
Create("TextLabel", {Parent = ToolsPage, Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1, Text = "Công cụ tối ưu & Tiện ích", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left})

local FixLagBtn = Create("TextButton", {
    Parent = ToolsPage, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.Card, Text = "🚀 Xóa Texture & Fix Lag Game", 
    TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 15
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = FixLagBtn})
Create("UIStroke", {Color = THEME.Primary, Thickness = 1, Transparency = 0.5, Parent = FixLagBtn})

local LagStatus = Create("TextLabel", {
    Parent = ToolsPage, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0, 100),
    BackgroundTransparency = 1, Text = "Trạng thái: Chưa chạy", TextColor3 = THEME.SubText, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left
})

FixLagBtn.MouseButton1Click:Connect(function()
    FixLagBtn.Text = "⏳ Đang xử lý, vui lòng đợi..."
    FixLagBtn.BackgroundColor3 = THEME.Sidebar
    LagStatus.TextColor3 = THEME.Text
    ExecuteFixLag(LagStatus)
    task.wait(2)
    FixLagBtn.Text = "🚀 Xóa Texture & Fix Lag Game"
    FixLagBtn.BackgroundColor3 = THEME.Card
end)

-- 5. SETTINGS
local SettingsPage = CreatePage("Settings")
Create("TextLabel", {Parent = SettingsPage, Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1, Text = "Cài đặt hệ thống", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left})

local ResetDataBtn = Create("TextButton", {
    Parent = SettingsPage, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.Card, Text = "Xóa toàn bộ dữ liệu (Note)", 
    TextColor3 = THEME.Error, Font = Enum.Font.GothamBold, TextSize = 14
})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = ResetDataBtn})
ResetDataBtn.MouseButton1Click:Connect(function()
    DataManager.Data.Notes = ""
    NoteEditor.Text = ""
    SaveData()
    ResetDataBtn.Text = "✅ Đã xóa!"
    task.wait(1.5)
    ResetDataBtn.Text = "Xóa toàn bộ dữ liệu (Note)"
end)


-- ==========================================
-- INTERACTIVITY (KÉO THẢ, THU NHỎ, ĐÓNG)
-- ==========================================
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

-- Nút Đóng & Thu nhỏ
CloseBtn.MouseButton1Click:Connect(function() MainFrame.Visible = false end)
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

-- ==========================================
-- TOGGLE UI (NÚT NỔI - SỬ DỤNG ASSET ID CỦA BẠN)
-- ==========================================
local ToggleBtn = Create("ImageButton", {
    Parent = ScreenGui, 
    Size = UDim2.new(0, 50, 0, 50), 
    Position = UDim2.new(0, 20, 0.5, -25), -- Nằm bên trái màn hình
    BackgroundColor3 = THEME.Primary, 
    BackgroundTransparency = 0.1,
    Image = ASSET_ID, 
    ImageColor3 = THEME.Text, 
    ZIndex = 999
})
Create("UICorner", {CornerRadius = UDim.new(1, 0), Parent = ToggleBtn})
Create("UIStroke", {Color = THEME.Text, Thickness = 1, Transparency = 0.5, Parent = ToggleBtn})

-- Logic kéo thả thông minh cho Toggle
local tDragging = false
local tDragStart = nil
local tStartPos = nil
local hasMoved = false

ToggleBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tDragging = true
        hasMoved = false
        tDragStart = input.Position
        tStartPos = ToggleBtn.Position
        
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                tDragging = false
                -- Nếu kéo < 5 pixel thì tính là Click (Bật/tắt UI)
                if not hasMoved then
                    MainFrame.Visible = not MainFrame.Visible
                    if MainFrame.Visible and DataManager.Data.Settings then
                        -- Hiệu ứng hiện ra
                        MainFrame.Size = UDim2.new(0, 680, 0, 0)
                        Tween(MainFrame, {Size = UDim2.new(0, 680, 0, 430)}, 0.2)
                    end
                end
            end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if tDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - tDragStart
        if delta.Magnitude > 5 then hasMoved = true end
        
        if hasMoved then
            local vp = Camera.ViewportSize
            local newX = math.clamp(tStartPos.X.Offset + delta.X, 0, vp.X - 50)
            local newY = math.clamp(tStartPos.Y.Offset + delta.Y, 0, vp.Y - 50)
            ToggleBtn.Position = UDim2.new(0, newX, 0, newY)
        end
    end
end)

-- Hỗ trợ phím tắt RightControl
UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightControl then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

-- Khởi tạo trạng thái ban đầu
Pages["Dashboard"].Visible = true
