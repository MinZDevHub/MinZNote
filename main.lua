--[[
    MINZ NOTE V1.0.0 (Responsive Clean Edition)
    Developer: MinZ
    Tagline: "Manage Your Jobs. Keep Everything Organized."
    Environment: Roblox Executor (Client-side)
--]]

-- ==========================================
-- SECTION 1: SERVICES & CONFIGURATION
-- ==========================================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- Bảng màu Dark Purple Clean (Đã giảm độ chói, tăng độ trong suốt)
local THEME = {
    Background = Color3.fromRGB(15, 13, 22),
    Surface = Color3.fromRGB(22, 19, 32),
    Card = Color3.fromRGB(30, 26, 42),
    Primary = Color3.fromRGB(135, 85, 232),
    Accent = Color3.fromRGB(167, 139, 250),
    Text = Color3.fromRGB(240, 238, 248),
    SubText = Color3.fromRGB(160, 155, 175),
    Success = Color3.fromRGB(80, 220, 120),
    Error = Color3.fromRGB(240, 90, 90)
}

local TOGGLE_ICON_ID = "rbxassetid://84528526044551"
-- Asset ID cho các tab chức năng (thay thế icon)
local TAB_IMAGES = {
    Dashboard = "rbxassetid://6031091004",
    Jobs = "rbxassetid://6031094667",
    Notes = "rbxassetid://6031094678",
    Join = "rbxassetid://6031094689",
    Timer = "rbxassetid://6031094700",
    Stats = "rbxassetid://6031094711",
    Tools = "rbxassetid://6031094722",
    Settings = "rbxassetid://6031094733"
}

-- ==========================================
-- SECTION 2: DATA MANAGER (Persistence)
-- ==========================================
local DataManager = {}
local DataFile = "MinZNote_Data.json"
local HasFileIO = (writefile and readfile and isfile)

DataManager.Data = {
    Jobs = {},
    Notes = {},
    Settings = { UIScale = 1, CompactMode = false, Animations = true, Notifications = true, Transparency = 0.15 },
    TimerData = { TotalTime = 0 },
    RecentJobIDs = {},
    Statistics = { TotalEarnings = 0, UnpaidEarnings = 0, PaidEarnings = 0, CompletedJobs = 0 }
}

function DataManager.Load()
    if HasFileIO then
        local success, result = pcall(function()
            if isfile(DataFile) then
                return game:GetService("HttpService"):JSONDecode(readfile(DataFile))
            end
        end)
        if success and result then
            for k, v in pairs(result) do DataManager.Data[k] = v end
        end
    end
end

local saveDebounce = false
function DataManager.Save(immediate)
    if not HasFileIO then return end
    if not immediate and saveDebounce then return end
    
    saveDebounce = true
    task.spawn(function()
        if not immediate then task.wait(1) end
        local success, encoded = pcall(function()
            return game:GetService("HttpService"):JSONEncode(DataManager.Data)
        end)
        if success then pcall(function() writefile(DataFile, encoded) end) end
        saveDebounce = false
    end)
end

DataManager.Load()

-- ==========================================
-- SECTION 3: UI HELPERS
-- ==========================================
local function Create(className, properties, children)
    local inst = Instance.new(className)
    for k, v in pairs(properties or {}) do inst[k] = v end
    for _, child in ipairs(children or {}) do child.Parent = inst end
    return inst
end

local function Tween(inst, properties, duration)
    local tweenInfo = TweenInfo.new(duration or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tween = TweenService:Create(inst, tweenInfo, properties)
    tween:Play()
    return tween
end

local function Notify(title, text, type)
    if not DataManager.Data.Settings.Notifications then return end
    local toast = Create("TextLabel", {
        Parent = ScreenGui, Size = UDim2.new(0, 260, 0, 44),
        Position = UDim2.new(1, -280, 1, -70),
        BackgroundColor3 = THEME.Surface, BackgroundTransparency = 0.1,
        Text = " " .. title .. ": " .. text,
        TextColor3 = type == "Error" and THEME.Error or THEME.Text,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextWrapped = true,
        ZIndex = 100, AnchorPoint = Vector2.new(0, 1), TextXAlignment = Enum.TextXAlignment.Left
    })
    Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = toast})
    Create("UIStroke", {Color = THEME.Primary, Thickness = 1, Transparency = 0.5, Parent = toast})
    
    Tween(toast, {Position = UDim2.new(1, -280, 1, -20)}, 0.3)
    task.delay(3, function()
        Tween(toast, {Position = UDim2.new(1, -280, 1, 50)}, 0.3)
        task.wait(0.3)
        toast:Destroy()
    end)
end

-- ==========================================
-- SECTION 4: MAIN UI CREATION (Responsive & Clean)
-- ==========================================
local ScreenGui = Create("ScreenGui", {
    Name = "MinZNote",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent = (CoreGui and pcall(function() return CoreGui:GetChildren() end)) and CoreGui or LocalPlayer:WaitForChild("PlayerGui")
})

local MainFrame = Create("Frame", {
    Parent = ScreenGui,
    -- Sử dụng Scale thay vì Offset cố định để đảm bảo hiển thị đúng trên mọi màn hình
    Size = UDim2.new(0, 680, 0, 430),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = THEME.Background,
    BackgroundTransparency = 0.05, -- Làm trong suốt nhẹ
    BorderSizePixel = 0,
    ClipsDescendants = true
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = MainFrame})
Create("UIStroke", {Color = THEME.Surface, Thickness = 1.5, Transparency = 0.3, Parent = MainFrame})

-- Thêm UIScale để phóng to/thu nhỏ toàn bộ UI theo màn hình
local UIScale = Create("UIScale", {Scale = 1, Parent = MainFrame})

-- Hàm cập nhật Scale dựa trên Viewport
local function UpdateUIScale()
    local viewport = Camera.ViewportSize
    -- Công thức: scale = min(viewport.X / 1280, viewport.Y / 720) nhưng giới hạn trong khoảng [0.7, 1.3]
    local baseScale = math.min(viewport.X / 1280, viewport.Y / 720)
    local finalScale = math.clamp(baseScale, 0.65, 1.25)
    
    -- Trên mobile, giới hạn scale thấp hơn để tránh tràn
    if IS_MOBILE then
        finalScale = math.clamp(baseScale, 0.55, 1.0)
    end
    
    if DataManager.Data.Settings.UIScale then
        finalScale = finalScale * DataManager.Data.Settings.UIScale
    end
    
    UIScale.Scale = finalScale
end

UpdateUIScale()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateUIScale)

-- Header
local Header = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = THEME.Surface, BackgroundTransparency = 0.1,
    BorderSizePixel = 0
})
Create("UICorner", {CornerRadius = UDim.new(0, 12), Parent = Header})
Create("Frame", {Size = UDim2.new(1,0,0,10), Position = UDim2.new(0,0,1,-10), BackgroundColor3 = THEME.Surface, BorderSizePixel = 0, Parent = Header})

Create("TextLabel", {
    Parent = Header, Size = UDim2.new(0, 200, 1, 0), Position = UDim2.new(0, 15, 0, 0),
    BackgroundTransparency = 1, Text = "MinZ Note", TextColor3 = THEME.Text,
    Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left
})

local CloseBtn = Create("TextButton", {
    Parent = Header, Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -40, 0, 5),
    BackgroundTransparency = 1, Text = "X", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16
})
local MinBtn = Create("TextButton", {
    Parent = Header, Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -75, 0, 5),
    BackgroundTransparency = 1, Text = "-", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 20
})

-- Sidebar
local Sidebar = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(0, 160, 1, -40), Position = UDim2.new(0, 0, 0, 40),
    BackgroundColor3 = THEME.Surface, BackgroundTransparency = 0.15, BorderSizePixel = 0
})
Create("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Sidebar})
Create("UIPadding", {PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = Sidebar})

-- Content Area
local ContentArea = Create("Frame", {
    Parent = MainFrame, Size = UDim2.new(1, -160, 1, -40), Position = UDim2.new(0, 160, 0, 40),
    BackgroundColor3 = THEME.Background, BackgroundTransparency = 0.1, BorderSizePixel = 0
})
Create("UIPadding", {PaddingTop = UDim.new(0, 15), PaddingBottom = UDim.new(0, 15), PaddingLeft = UDim.new(0, 15), PaddingRight = UDim.new(0, 15), Parent = ContentArea})

-- Pages Container
local Pages = {}
local function CreatePage(name)
    local page = Create("ScrollingFrame", {
        Parent = ContentArea, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Visible = false, ScrollBarThickness = 4, CanvasSize = UDim2.new(0,0,0,0), AutomaticCanvasSize = Enum.AutomaticSize.Y
    })
    Pages[name] = page
    return page
end

-- Sidebar Buttons (Dùng ImageButton thay vì icon)
local currentPage = "Dashboard"
local navButtons = {}
local pageList = {"Dashboard", "Job Manager", "Notes", "Join Job ID", "Timer", "Statistics", "Quick Tools", "Settings"}

for i, pageName in ipairs(pageList) do
    local btn = Create("TextButton", {
        Parent = Sidebar, Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = THEME.Card,
        BackgroundTransparency = 1, Text = "", TextColor3 = THEME.SubText,
        Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left
    })
    Create("UIPadding", {PaddingLeft = UDim.new(0, 10), Parent = btn})
    Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = btn})
    
    -- Thêm ImageLabel chức năng thay vì icon
    local img = Create("ImageLabel", {
        Parent = btn, Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(0, 8, 0.5, -10),
        BackgroundTransparency = 1, Image = TAB_IMAGES[pageName] or TAB_IMAGES.Dashboard,
        ImageColor3 = THEME.SubText
    })
    
    -- Thêm TextLabel bên cạnh ảnh
    local lbl = Create("TextLabel", {
        Parent = btn, Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 32, 0, 0),
        BackgroundTransparency = 1, Text = pageName, TextColor3 = THEME.SubText,
        Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left
    })
    
    navButtons[pageName] = {Button = btn, Image = img, Label = lbl}
    
    btn.MouseButton1Click:Connect(function()
        if currentPage == pageName then return end
        -- Reset tab cũ
        local oldBtn = navButtons[currentPage]
        oldBtn.Button.BackgroundTransparency = 1
        oldBtn.Image.ImageColor3 = THEME.SubText
        oldBtn.Label.TextColor3 = THEME.SubText
        
        -- Kích hoạt tab mới
        currentPage = pageName
        btn.BackgroundTransparency = 0
        btn.BackgroundColor3 = THEME.Primary
        img.ImageColor3 = THEME.Text
        lbl.TextColor3 = THEME.Text
        
        -- Ẩn/hiện trang
        for pName, pFrame in pairs(Pages) do
            pFrame.Visible = (pName == pageName)
        end
    end)
end

-- Khởi tạo Dashboard
navButtons["Dashboard"].Button.BackgroundTransparency = 0
navButtons["Dashboard"].Button.BackgroundColor3 = THEME.Primary
navButtons["Dashboard"].Image.ImageColor3 = THEME.Text
navButtons["Dashboard"].Label.TextColor3 = THEME.Text

-- ==========================================
-- SECTION 5: PAGE IMPLEMENTATIONS (Rút gọn)
-- ==========================================

-- 5.1 DASHBOARD
local DashboardPage = CreatePage("Dashboard")
local function CreateCard(parent, title, pos, size)
    local card = Create("Frame", {Parent = parent, Position = pos, Size = size, BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, BorderSizePixel = 0})
    Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = card})
    Create("UIStroke", {Color = THEME.Surface, Thickness = 1, Transparency = 0.5, Parent = card})
    Create("TextLabel", {Parent = card, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "  " .. title, TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left})
    return card
end

local StatsGrid = Create("Frame", {Parent = DashboardPage, Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1})
Create("UIGridLayout", {CellSize = UDim2.new(0, 155, 0, 70), CellPadding = UDim2.new(0, 10, 0, 10), Parent = StatsGrid})

local statNames = {"Total Jobs", "Active Jobs", "Completed Jobs", "Pending Jobs", "Total Earnings", "Working Time"}
for i, name in ipairs(statNames) do
    local card = CreateCard(StatsGrid, name, UDim2.new(0,0,0,0), UDim2.new(0, 155, 0, 70))
    local valLbl = Create("TextLabel", {Parent = card, Size = UDim2.new(1, 0, 1, -20), Position = UDim2.new(0,0,0,15), BackgroundTransparency = 1, Text = "0", TextColor3 = THEME.Primary, Font = Enum.Font.GothamBold, TextSize = 20})
    _G["UpdateStat_" .. name:gsub(" ", "")] = function(val) valLbl.Text = tostring(val) end
end

local RecentJobsCard = CreateCard(DashboardPage, "Recent Jobs", UDim2.new(0, 0, 0, 160), UDim2.new(1, 0, 0, 150))
local RecentJobsList = Create("ScrollingFrame", {Parent = RecentJobsCard, Size = UDim2.new(1, -20, 1, -40), Position = UDim2.new(0, 10, 0, 35), BackgroundTransparency = 1, ScrollBarThickness = 2})
Create("UIListLayout", {Padding = UDim.new(0, 5), Parent = RecentJobsList})

local function RefreshDashboard()
    local active, completed, pending = 0, 0, 0
    for _, job in ipairs(DataManager.Data.Jobs) do
        if job.Status == "Completed" then completed = completed + 1
        elseif job.Status == "Pending" then pending = pending + 1
        else active = active + 1 end
    end
    _G.UpdateStat_TotalJobs(#DataManager.Data.Jobs)
    _G.UpdateStat_ActiveJobs(active)
    _G.UpdateStat_CompletedJobs(completed)
    _G.UpdateStat_PendingJobs(pending)
    _G.UpdateStat_TotalEarnings("$" .. tostring(DataManager.Data.Statistics.TotalEarnings))
    _G.UpdateStat_WorkingTime("00:00:00")
    
    for _, child in ipairs(RecentJobsList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    
    for i = 1, math.min(3, #DataManager.Data.Jobs) do
        local job = DataManager.Data.Jobs[#DataManager.Data.Jobs - i + 1]
        local item = Create("Frame", {Parent = RecentJobsList, Size = UDim2.new(1, 0, 0, 35), BackgroundColor3 = THEME.Background, BackgroundTransparency = 0.2, BorderSizePixel = 0})
        Create("UICorner", {CornerRadius = UDim.new(0, 4), Parent = item})
        Create("TextLabel", {Parent = item, Size = UDim2.new(1, -10, 1, 0), Position = UDim2.new(0, 5, 0, 0), BackgroundTransparency = 1, Text = job.CustomerName .. " | " .. job.GameName .. " | " .. job.Status, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left})
    end
end

-- 5.2 JOB MANAGER
local JobPage = CreatePage("Job Manager")
local JobList = Create("ScrollingFrame", {Parent = JobPage, Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1, ScrollBarThickness = 4})
Create("UIListLayout", {Padding = UDim.new(0, 5), Parent = JobList})
local AddJobBtn = Create("TextButton", {Parent = JobPage, Size = UDim2.new(0, 100, 0, 30), Position = UDim2.new(1, -100, 1, -30), BackgroundColor3 = THEME.Primary, Text = "+ Add Job", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = AddJobBtn})

local function RefreshJobs()
    for _, child in ipairs(JobList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    for _, job in ipairs(DataManager.Data.Jobs) do
        local card = Create("Frame", {Parent = JobList, Size = UDim2.new(1, -10, 0, 50), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1})
        Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = card})
        Create("TextLabel", {Parent = card, Size = UDim2.new(0.7, 0, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, Text = job.CustomerName .. " (" .. job.RobloxUsername .. ")\n" .. job.GameName, TextColor3 = THEME.Text, Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left})
        Create("TextLabel", {Parent = card, Size = UDim2.new(0.3, -10, 1, 0), Position = UDim2.new(0.7, 0, 0, 0), BackgroundTransparency = 1, Text = job.Status .. " | $" .. tostring(job.Price), TextColor3 = THEME.Accent, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right})
    end
    RefreshDashboard()
end

AddJobBtn.MouseButton1Click:Connect(function()
    local newJob = {
        JobID = "JOB-" .. tostring(math.random(1000, 9999)),
        CustomerName = "New Customer", RobloxUsername = "Username", UserID = 0,
        GameName = "Game", Description = "", Price = 0, Currency = "$",
        Deadline = "N/A", Notes = "", Status = "Pending"
    }
    table.insert(DataManager.Data.Jobs, newJob)
    DataManager.Save()
    RefreshJobs()
    Notify("Jobs", "Job added successfully!", "Success")
end)

-- 5.3 NOTES
local NotesPage = CreatePage("Notes")
local NoteList = Create("ScrollingFrame", {Parent = NotesPage, Size = UDim2.new(0.3, -5, 1, 0), BackgroundTransparency = 1, ScrollBarThickness = 4})
Create("UIListLayout", {Padding = UDim.new(0, 5), Parent = NoteList})
local NoteEditor = Create("TextBox", {Parent = NotesPage, Size = UDim2.new(0.7, -5, 1, 0), Position = UDim2.new(0.3, 5, 0, 0), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14, TextWrapped = true, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top})
Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = NoteEditor})
Create("UIPadding", {PaddingAll = UDim.new(0, 10), Parent = NoteEditor})
NoteEditor.Text = "Select or create a note..."

local currentNoteIndex = 0
local function RefreshNotes()
    for _, child in ipairs(NoteList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for i, note in ipairs(DataManager.Data.Notes) do
        local btn = Create("TextButton", {Parent = NoteList, Size = UDim2.new(1, -5, 0, 30), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, Text = note.Title or "Untitled Note", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 12})
        Create("UICorner", {CornerRadius = UDim.new(0, 4), Parent = btn})
        btn.MouseButton1Click:Connect(function()
            currentNoteIndex = i
            NoteEditor.Text = note.Content or ""
        end)
    end
end

local AddNoteBtn = Create("TextButton", {Parent = NotesPage, Size = UDim2.new(0, 100, 0, 30), Position = UDim2.new(0.3, 5, 1, -30), BackgroundColor3 = THEME.Primary, Text = "+ New Note", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = AddNoteBtn})

AddNoteBtn.MouseButton1Click:Connect(function()
    local newNote = {Title = "Note " .. tostring(#DataManager.Data.Notes + 1), Content = "", LastModified = os.time()}
    table.insert(DataManager.Data.Notes, newNote)
    DataManager.Save()
    RefreshNotes()
end)

NoteEditor:GetPropertyChangedSignal("Text"):Connect(function()
    if currentNoteIndex > 0 and DataManager.Data.Notes[currentNoteIndex] then
        DataManager.Data.Notes[currentNoteIndex].Content = NoteEditor.Text
        DataManager.Save()
    end
end)

-- 5.4 JOIN JOB ID
local JoinPage = CreatePage("Join Job ID")
local PlaceIdBox = Create("TextBox", {Parent = JoinPage, Size = UDim2.new(1, -10, 0, 35), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, PlaceholderText = "Place ID", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
local JobIdBox = Create("TextBox", {Parent = JoinPage, Size = UDim2.new(1, -10, 0, 35), Position = UDim2.new(0, 0, 0, 45), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, PlaceholderText = "Job ID", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
local JoinBtn = Create("TextButton", {Parent = JoinPage, Size = UDim2.new(1, -10, 0, 35), Position = UDim2.new(0, 0, 0, 90), BackgroundColor3 = THEME.Primary, Text = "Join Server", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = JoinBtn})

local HistoryList = Create("ScrollingFrame", {Parent = JoinPage, Size = UDim2.new(1, -10, 1, -140), Position = UDim2.new(0, 0, 0, 135), BackgroundTransparency = 1, ScrollBarThickness = 4})
Create("UIListLayout", {Padding = UDim.new(0, 5), Parent = HistoryList})

local function RefreshHistory()
    for _, child in ipairs(HistoryList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    for i, entry in ipairs(DataManager.Data.RecentJobIDs) do
        local frame = Create("Frame", {Parent = HistoryList, Size = UDim2.new(1, -5, 0, 30), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1})
        Create("UICorner", {CornerRadius = UDim.new(0, 4), Parent = frame})
        Create("TextLabel", {Parent = frame, Size = UDim2.new(1, -10, 1, 0), Position = UDim2.new(0, 5, 0, 0), BackgroundTransparency = 1, Text = entry.PlaceId .. " | " .. entry.JobId, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left})
    end
end

JoinBtn.MouseButton1Click:Connect(function()
    local placeId = tonumber(PlaceIdBox.Text)
    local jobId = JobIdBox.Text
    if not placeId or jobId == "" then
        Notify("Error", "Invalid Place ID or Job ID", "Error")
        return
    end
    local success, err = pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId, jobId, LocalPlayer)
    end)
    if success then
        table.insert(DataManager.Data.RecentJobIDs, 1, {PlaceId = placeId, JobId = jobId})
        if #DataManager.Data.RecentJobIDs > 10 then table.remove(DataManager.Data.RecentJobIDs) end
        DataManager.Save()
        RefreshHistory()
        Notify("Success", "Joining server...", "Success")
    else
        Notify("Error", "Teleport failed: " .. tostring(err), "Error")
    end
end)

-- 5.5 TIMER
local TimerPage = CreatePage("Timer")
local TimerDisplay = Create("TextLabel", {Parent = TimerPage, Size = UDim2.new(1, 0, 0, 80), BackgroundTransparency = 1, Text = "00:00:00", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 48})
local StartTimerBtn = Create("TextButton", {Parent = TimerPage, Size = UDim2.new(0, 100, 0, 40), Position = UDim2.new(0, 0, 0, 100), BackgroundColor3 = THEME.Primary, Text = "Start", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = StartTimerBtn})
local PauseTimerBtn = Create("TextButton", {Parent = TimerPage, Size = UDim2.new(0, 100, 0, 40), Position = UDim2.new(0, 110, 0, 100), BackgroundColor3 = THEME.Card, Text = "Pause", TextColor3 = THEME.Text, Font = Enum.Font.GothamBold, TextSize = 16})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = PauseTimerBtn})

local TimerRunning = false
local ElapsedTime = 0
local TimerConnection = nil

local function UpdateTimerDisplay()
    local h = math.floor(ElapsedTime / 3600)
    local m = math.floor((ElapsedTime % 3600) / 60)
    local s = math.floor(ElapsedTime % 60)
    TimerDisplay.Text = string.format("%02d:%02d:%02d", h, m, s)
    _G.UpdateStat_WorkingTime(TimerDisplay.Text)
end

StartTimerBtn.MouseButton1Click:Connect(function()
    if TimerRunning then return end
    TimerRunning = true
    local startTime = tick() - ElapsedTime
    TimerConnection = RunService.Heartbeat:Connect(function()
        if TimerRunning then
            ElapsedTime = tick() - startTime
            UpdateTimerDisplay()
        end
    end)
    Notify("Timer", "Started", "Success")
end)

PauseTimerBtn.MouseButton1Click:Connect(function()
    if not TimerRunning then return end
    TimerRunning = false
    if TimerConnection then TimerConnection:Disconnect() end
    Notify("Timer", "Paused", "Info")
end)

-- 5.6 STATISTICS
local StatsPage = CreatePage("Statistics")
local StatsText = Create("TextLabel", {Parent = StatsPage, Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top})
local function RefreshStats()
    local totalHrs = math.floor(ElapsedTime / 3600)
    StatsText.Text = string.format("Total Jobs: %d\nCompleted Jobs: %d\nActive Jobs: %d\nTotal Earnings: $%d\nUnpaid Earnings: $%d\nPaid Earnings: $%d\nTotal Working Hours: %d",
        #DataManager.Data.Jobs, DataManager.Data.Statistics.CompletedJobs, 0, DataManager.Data.Statistics.TotalEarnings, DataManager.Data.Statistics.UnpaidEarnings, DataManager.Data.Statistics.PaidEarnings, totalHrs)
end

-- 5.7 QUICK TOOLS
local ToolsPage = CreatePage("Quick Tools")
local CalcBtn = Create("TextButton", {Parent = ToolsPage, Size = UDim2.new(1, -10, 0, 40), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, Text = "Calculator", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = CalcBtn})
CalcBtn.MouseButton1Click:Connect(function()
    Notify("Tool", "Calculator interface would open here.", "Info")
end)
local CopyJobBtn = Create("TextButton", {Parent = ToolsPage, Size = UDim2.new(1, -10, 0, 40), Position = UDim2.new(0,0,0,50), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1, Text = "Copy Job ID", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14})
Create("UICorner", {CornerRadius = UDim.new(0, 6), Parent = CopyJobBtn})
CopyJobBtn.MouseButton1Click:Connect(function()
    if setclipboard then
        setclipboard("JOB-XXXX")
        Notify("Copied", "Job ID copied to clipboard.", "Success")
    else
        Notify("Error", "Clipboard not supported.", "Error")
    end
end)

-- 5.8 SETTINGS
local SettingsPage = CreatePage("Settings")
local ScaleLabel = Create("TextLabel", {Parent = SettingsPage, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "UI Scale: " .. tostring(DataManager.Data.Settings.UIScale * 100) .. "%", TextColor3 = THEME.Text, Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left})
local ScaleSlider = Create("TextButton", {Parent = SettingsPage, Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 0, 35), BackgroundColor3 = THEME.Card, BackgroundTransparency = 0.1})
Create("UICorner", {CornerRadius = UDim.new(0, 5), Parent = ScaleSlider})
local ScaleFill = Create("Frame", {Parent = ScaleSlider, Size = UDim2.new(DataManager.Data.Settings.UIScale, 0, 1, 0), BackgroundColor3 = THEME.Primary})
Create("UICorner", {CornerRadius = UDim.new(0, 5), Parent = ScaleFill})

ScaleSlider.MouseButton1Click:Connect(function()
    local mouse = UserInputService:GetMouseLocation()
    local relX = math.clamp((mouse.X - ScaleSlider.AbsolutePosition.X) / ScaleSlider.AbsoluteSize.X, 0.7, 1.3)
    DataManager.Data.Settings.UIScale = relX
    UpdateUIScale()
    ScaleFill.Size = UDim2.new(relX, 0, 1, 0)
    ScaleLabel.Text = "UI Scale: " .. math.floor(relX * 100) .. "%"
    DataManager.Save(true)
end)

-- ==========================================
-- SECTION 6: INTERACTIONS (Drag, Toggle, Close)
-- ==========================================

-- Dragging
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
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- Close
CloseBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
    Notify("System", "UI hidden. Press RightControl to toggle.", "Info")
end)

-- Minimize
local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        MainFrame.Size = UDim2.new(0, 680, 0, 40)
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

-- Toggle UI (RightControl & Floating Button)
local function ToggleUI()
    MainFrame.Visible = not MainFrame.Visible
    if MainFrame.Visible and DataManager.Data.Settings.Animations then
        MainFrame.Size = UDim2.new(0, 0, 0, 0)
        Tween(MainFrame, {Size = UDim2.new(0, 680, 0, 430)}, 0.2)
    end
end

local FloatingToggle = Create("ImageButton", {
    Parent = ScreenGui, Size = UDim2.new(0, 45, 0, 45), Position = UDim2.new(0, 15, 0, 100),
    BackgroundColor3 = THEME.Primary, BackgroundTransparency = 0.2,
    Image = TOGGLE_ICON_ID, ImageColor3 = THEME.Text, Visible = true, ZIndex = 10
})
Create("UICorner", {CornerRadius = UDim.new(1, 0), Parent = FloatingToggle})
FloatingToggle.MouseButton1Click:Connect(ToggleUI)

-- Floating button drag
local fDragging, fDragInput, fDragStart, fStartPos
FloatingToggle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        fDragging = true
        fDragStart = input.Position
        fStartPos = FloatingToggle.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then fDragging = false end
        end)
    end
end)
FloatingToggle.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        fDragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == fDragInput and fDragging then
        local delta = input.Position - fDragStart
        FloatingToggle.Position = UDim2.new(fStartPos.X.Scale, fStartPos.X.Offset + delta.X, fStartPos.Y.Scale, fStartPos.Y.Offset + delta.Y)
    end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightControl then
        ToggleUI()
    end
end)

-- ==========================================
-- SECTION 7: INITIALIZATION
-- ==========================================
for pName, pFrame in pairs(Pages) do
    pFrame.Visible = (pName == "Dashboard")
end

RefreshDashboard()
RefreshJobs()
RefreshNotes()
RefreshHistory()
RefreshStats()

-- Cleanup
local function Cleanup()
    if ScreenGui then ScreenGui:Destroy() end
    if TimerConnection then TimerConnection:Disconnect() end
end
Cleanup()
