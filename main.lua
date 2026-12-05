--[[
	MINZ NOTE v1.0.0
	Developer: MinZ
	Tagline: "Manage Your Jobs. Keep Everything Organized."
	Single-file Roblox Executor LocalScript (Desktop & Mobile)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============================================================================
-- CAPABILITY DETECTION & SAFE FALLBACKS
-- ============================================================================
local Capabilities = {
	HasWriteFile = typeof(writefile) == "function",
	HasReadFile = typeof(readfile) == "function",
	HasIsFile = typeof(isfile) == "function",
	HasMakeFolder = typeof(makefolder) == "function",
	HasIsFolder = typeof(isfolder) == "function",
	HasSetClipboard = typeof(setclipboard) == "function",
	HasGetClipboard = typeof(getclipboard) == "function",
	HasQueueOnTeleport = typeof(queue_on_teleport) == "function",
	HasTeleportService = false,
}

Capabilities.HasLocalPersistence = Capabilities.HasWriteFile and Capabilities.HasReadFile and Capabilities.HasIsFile

local TeleportService = nil
pcall(function()
	TeleportService = game:GetService("TeleportService")
	if TeleportService and typeof(TeleportService.TeleportToPlaceInstance) == "function" then
		Capabilities.HasTeleportService = true
	end
end)

local function safeClipboardWrite(text)
	if Capabilities.HasSetClipboard then
		local ok = pcall(setclipboard, tostring(text or ""))
		return ok
	end
	return false
end

local function safeClipboardRead()
	if Capabilities.HasGetClipboard then
		local ok, res = pcall(getclipboard)
		if ok and type(res) == "string" then
			return res
		end
	end
	return nil
end

-- ============================================================================
-- THEME & CONSTANTS (DARK PURPLE MINIMALIST)
-- ============================================================================
local Theme = {
	Background = Color3.fromHex("#0D0B14"),
	Sidebar = Color3.fromHex("#14111F"),
	Card = Color3.fromHex("#1D182A"),
	CardAlt = Color3.fromHex("#251F36"),
	Primary = Color3.fromHex("#8755E8"),
	PrimaryHover = Color3.fromHex("#7342D6"),
	Accent = Color3.fromHex("#A78BFA"),
	Text = Color3.fromHex("#F5F3FA"),
	SecondaryText = Color3.fromHex("#A9A2B8"),
	Border = Color3.fromHex("#2D2640"),
	Success = Color3.fromHex("#34D399"),
	Warning = Color3.fromHex("#FBBF24"),
	Error = Color3.fromHex("#F87171"),
	Info = Color3.fromHex("#A78BFA"),
}

local DEFAULT_WINDOW_SIZE = Vector2.new(680, 430)
local STORAGE_FOLDER = "MinZNote"
local STORAGE_FILE = "MinZNote/MinZData_v1.json"

-- Clean up previous instance if executed again
local function getExistingGui()
	local okCore, coreGui = pcall(function() return game:GetService("CoreGui") end)
	if okCore and coreGui then
		local found = coreGui:FindFirstChild("MinZNote_v1")
		if found then return found end
	end
	return PlayerGui:FindFirstChild("MinZNote_v1")
end

local prevGui = getExistingGui()
if prevGui then
	prevGui:Destroy()
end

-- ============================================================================
-- DATA MODEL & DATAMANAGER (AUTO SAVE + DEBOUNCE + SESSION FALLBACK)
-- ============================================================================
local function createDefaultData()
	return {
		Version = "1.0.0",
		Jobs = {
			{
				Id = "JOB-1001",
				CustomerName = "Minh Khoi",
				RobloxUsername = "KhoiDev_VN",
				UserId = "10293847",
				GameName = "Blox Fruits",
				Description = "Cày mastery & raid theo yêu cầu",
				Price = 50000,
				Currency = "VND",
				Deadline = "2026-12-10",
				JobId = "",
				PrivateNotes = "Ưu tiên làm buổi tối sau 19h.",
				Status = "In Progress",
				Paid = false,
				Favorite = true,
				TimeSpent = 1850,
				CreatedAt = os.time() - 7200,
			},
			{
				Id = "JOB-1002",
				CustomerName = "Bao Anh",
				RobloxUsername = "BaoAnh_Play",
				UserId = "55443322",
				GameName = "Jujutsu Shenanigans",
				Description = "Mở khóa kỹ năng & hỗ trợ nhiệm vụ",
				Price = 35000,
				Currency = "VND",
				Deadline = "2026-12-08",
				JobId = "",
				PrivateNotes = "Đã gửi ảnh tiến độ lần 1.",
				Status = "Completed",
				Paid = true,
				Favorite = false,
				TimeSpent = 3600,
				CreatedAt = os.time() - 86400,
			},
		},
		Notes = {
			{
				Id = "NOTE-1",
				Title = "Checklist cày đơn hôm nay",
				Category = "Đơn cày thuê",
				Tags = "job, urgent",
				Pinned = true,
				Favorite = true,
				UpdatedAt = os.time(),
				Content = "Kiểm tra đơn đang chạy, cập nhật tiến độ cho khách và lưu Job ID server.",
				Checklist = {
					{ Text = "Kiểm tra đơn In Progress", Checked = true },
					{ Text = "Gửi báo cáo tiến độ khách", Checked = false },
					{ Text = "Sao lưu dữ liệu trước khi thoát", Checked = false },
				},
			},
		},
		Settings = {
			ScaleMode = "Medium", -- Small (85%), Medium (100%), Large (115%), Custom
			ScalePercent = 100, -- 70 to 130
			CompactMode = false,
			EnableAnimations = true,
			EnableNotifications = true,
			Transparency = 0, -- 0 to 0.35
			LastPage = "Dashboard",
		},
		TimerData = {
			Elapsed = 0,
			Running = false,
			SelectedJobId = "JOB-1001",
			LastTick = os.clock(),
		},
		RecentJobIDs = {},
		Statistics = {
			BonusEarnings = 0,
		},
	}
end

local function deepCopy(tbl)
	if type(tbl) ~= "table" then return tbl end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function reconcileTable(target, template)
	if type(target) ~= "table" then return deepCopy(template) end
	for k, v in pairs(template) do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" and k ~= "Jobs" and k ~= "Notes" and k ~= "RecentJobIDs" then
			reconcileTable(target[k], v)
		end
	end
	return target
end

local DataManager = {}
DataManager.Data = createDefaultData()
DataManager.SaveStatus = Capabilities.HasLocalPersistence and "Saved" or "Session Only"
DataManager.Listeners = {}
DataManager._debounceToken = 0
DataManager._destroyed = false

function DataManager:Subscribe(fn)
	table.insert(self.Listeners, fn)
end

function DataManager:Notify(statusOverride)
	if statusOverride then
		self.SaveStatus = statusOverride
	end
	for _, fn in ipairs(self.Listeners) do
		pcall(fn, self.SaveStatus, self.Data)
	end
end

function DataManager:PersistNow()
	if self._destroyed then return false end
	if not Capabilities.HasLocalPersistence then
		self:Notify("Session Only")
		return false
	end

	self:Notify("Saving...")
	local okEncode, encoded = pcall(function()
		return HttpService:JSONEncode(self.Data)
	end)
	if not okEncode or type(encoded) ~= "string" then
		self:Notify("Save Failed")
		return false
	end

	if Capabilities.HasMakeFolder and Capabilities.HasIsFolder then
		pcall(function()
			if not isfolder(STORAGE_FOLDER) then
				makefolder(STORAGE_FOLDER)
			end
		end)
	end

	local okWrite = pcall(function()
		writefile(STORAGE_FILE, encoded)
	end)
	if okWrite then
		self:Notify("Saved")
		return true
	else
		self:Notify("Save Failed")
		return false
	end
end

function DataManager:ScheduleSave(immediate)
	if self._destroyed then return end
	if not Capabilities.HasLocalPersistence then
		self:Notify("Session Only")
		return
	end
	if immediate then
		self:PersistNow()
		return
	end

	self._debounceToken += 1
	local currentToken = self._debounceToken
	self:Notify("Saving...")

	task.delay(0.45, function()
		if self._destroyed or self._debounceToken ~= currentToken then
			return
		end
		self:PersistNow()
	end)
end

function DataManager:Load()
	if not Capabilities.HasLocalPersistence then
		self.Data = createDefaultData()
		self:Notify("Session Only")
		return
	end

	local exists = false
	pcall(function()
		exists = isfile(STORAGE_FILE)
	end)

	if not exists then
		self.Data = createDefaultData()
		self:PersistNow()
		return
	end

	local okRead, raw = pcall(readfile, STORAGE_FILE)
	if not okRead or type(raw) ~= "string" or #raw == 0 then
		self.Data = createDefaultData()
		self:Notify("Save Failed")
		return
	end

	local okDecode, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if okDecode and type(decoded) == "table" then
		self.Data = reconcileTable(decoded, createDefaultData())
		self:Notify("Saved")
	else
		self.Data = createDefaultData()
		self:Notify("Save Failed")
	end
end

function DataManager:ExportJSON()
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(self.Data)
	end)
	return ok and encoded or nil
end

function DataManager:ImportJSON(jsonStr)
	if type(jsonStr) ~= "string" or #jsonStr < 2 then
		return false, "Chuỗi JSON không hợp lệ."
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(jsonStr)
	end)
	if not ok or type(decoded) ~= "table" then
		return false, "Không thể phân tích JSON."
	end
	self.Data = reconcileTable(decoded, createDefaultData())
	self:ScheduleSave(true)
	return true, "Đã nhập dữ liệu thành công."
end

function DataManager:ResetAllData()
	self.Data = createDefaultData()
	self:ScheduleSave(true)
end

DataManager:Load()

-- ============================================================================
-- COMPUTED METRICS HELPER
-- ============================================================================
local function formatDuration(seconds)
	local s = math.max(0, math.floor(tonumber(seconds) or 0))
	local hrs = math.floor(s / 3600)
	local mins = math.floor((s % 3600) / 60)
	local secs = s % 60
	return string.format("%02d:%02d:%02d", hrs, mins, secs)
end

local function formatCurrency(amount, currency)
	local n = math.floor(tonumber(amount) or 0)
	local formatted = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return formatted .. " " .. tostring(currency or "VND")
end

local function computeStats()
	local jobs = DataManager.Data.Jobs
	local totalJobs = #jobs
	local activeJobs = 0
	local completedJobs = 0
	local pendingJobs = 0
	local totalEarnings = 0
	local paidEarnings = 0
	local unpaidEarnings = 0
	local totalWorkSeconds = 0

	for _, job in ipairs(jobs) do
		local price = tonumber(job.Price) or 0
		local spent = tonumber(job.TimeSpent) or 0
		totalWorkSeconds += spent

		if job.Status == "Completed" then
			completedJobs += 1
			totalEarnings += price
			if job.Paid then
				paidEarnings += price
			else
				unpaidEarnings += price
			end
		elseif job.Status == "In Progress" then
			activeJobs += 1
			unpaidEarnings += price
		elseif job.Status == "Pending" then
			pendingJobs += 1
		end
	end

	totalWorkSeconds += (tonumber(DataManager.Data.TimerData.Elapsed) or 0)

	return {
		TotalJobs = totalJobs,
		ActiveJobs = activeJobs,
		CompletedJobs = completedJobs,
		PendingJobs = pendingJobs,
		TotalEarnings = totalEarnings,
		PaidEarnings = paidEarnings,
		UnpaidEarnings = unpaidEarnings,
		TotalWorkSeconds = totalWorkSeconds,
	}
end

-- ============================================================================
-- GUI ROOT & NOTIFICATION SYSTEM
-- ============================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MinZNote_v1"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local parentSet = false
pcall(function()
	local coreGui = game:GetService("CoreGui")
	if coreGui then
		ScreenGui.Parent = coreGui
		parentSet = true
	end
end)
if not parentSet then
	ScreenGui.Parent = PlayerGui
end

local AllConnections = {}
local function trackConn(conn)
	if conn then
		table.insert(AllConnections, conn)
	end
	return conn
end

local function tweenProp(obj, props, duration)
	if not obj or not obj.Parent then return end
	local dur = duration or 0.18
	if not DataManager.Data.Settings.EnableAnimations then
		for k, v in pairs(props) do
			obj[k] = v
		end
		return
	end
	local info = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tw = TweenService:Create(obj, info, props)
	tw:Play()
	return tw
end

local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function addStroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Border
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addPadding(parent, top, bottom, left, right)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top or 8)
	p.PaddingBottom = UDim.new(0, bottom or 8)
	p.PaddingLeft = UDim.new(0, left or 8)
	p.PaddingRight = UDim.new(0, right or 8)
	p.Parent = parent
	return p
end

-- Toast Notification Container (prevents overlapping)
local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "ToastContainer"
ToastContainer.Size = UDim2.new(0, 290, 1, -24)
ToastContainer.Position = UDim2.new(1, -302, 0, 12)
ToastContainer.BackgroundTransparency = 1
ToastContainer.ZIndex = 90
ToastContainer.Parent = ScreenGui

local ToastLayout = Instance.new("UIListLayout")
ToastLayout.Padding = UDim.new(0, 6)
ToastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
ToastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
ToastLayout.Parent = ToastContainer

local activeToasts = {}
local function notifyToast(toastType, titleText, messageText)
	if not DataManager.Data.Settings.EnableNotifications then return end

	if #activeToasts >= 3 then
		local oldest = table.remove(activeToasts, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	local accentColor = Theme.Info
	if toastType == "Success" then
		accentColor = Theme.Success
	elseif toastType == "Error" then
		accentColor = Theme.Error
	elseif toastType == "Warning" then
		accentColor = Theme.Warning
	end

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(1, 0, 0, 56)
	toast.BackgroundColor3 = Theme.Card
	toast.BackgroundTransparency = 1
	toast.BorderSizePixel = 0
	toast.ZIndex = 92
	toast.Parent = ToastContainer
	addCorner(toast, 8)
	local stroke = addStroke(toast, accentColor, 1)
	stroke.Transparency = 1

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 4, 1, -12)
	bar.Position = UDim2.new(0, 6, 0, 6)
	bar.BackgroundColor3 = accentColor
	bar.BorderSizePixel = 0
	bar.ZIndex = 93
	bar.Parent = toast
	addCorner(bar, 2)

	local tLabel = Instance.new("TextLabel")
	tLabel.Size = UDim2.new(1, -22, 0, 18)
	tLabel.Position = UDim2.new(0, 16, 0, 6)
	tLabel.BackgroundTransparency = 1
	tLabel.Text = tostring(titleText or toastType)
	tLabel.TextColor3 = Theme.Text
	tLabel.TextTransparency = 1
	tLabel.Font = Enum.Font.GothamBold
	tLabel.TextSize = 12
	tLabel.TextXAlignment = Enum.TextXAlignment.Left
	tLabel.ZIndex = 93
	tLabel.Parent = toast

	local mLabel = Instance.new("TextLabel")
	mLabel.Size = UDim2.new(1, -22, 0, 24)
	mLabel.Position = UDim2.new(0, 16, 0, 24)
	mLabel.BackgroundTransparency = 1
	mLabel.Text = tostring(messageText or "")
	mLabel.TextColor3 = Theme.SecondaryText
	mLabel.TextTransparency = 1
	mLabel.TextWrapped = true
	mLabel.Font = Enum.Font.Gotham
	mLabel.TextSize = 11
	mLabel.TextXAlignment = Enum.TextXAlignment.Left
	mLabel.ZIndex = 93
	mLabel.Parent = toast

	table.insert(activeToasts, toast)

	tweenProp(toast, { BackgroundTransparency = 0.04 }, 0.18)
	tweenProp(stroke, { Transparency = 0.25 }, 0.18)
	tweenProp(tLabel, { TextTransparency = 0 }, 0.18)
	tweenProp(mLabel, { TextTransparency = 0 }, 0.18)

	task.delay(2.8, function()
		if not toast or not toast.Parent then return end
		tweenProp(toast, { BackgroundTransparency = 1 }, 0.16)
		tweenProp(stroke, { Transparency = 1 }, 0.16)
		tweenProp(tLabel, { TextTransparency = 1 }, 0.16)
		tweenProp(mLabel, { TextTransparency = 1 }, 0.16)
		task.wait(0.18)
		for i, item in ipairs(activeToasts) do
			if item == toast then
				table.remove(activeToasts, i)
				break
			end
		end
		if toast.Parent then
			toast:Destroy()
		end
	end)
end

-- Confirmation & Detail Modal Layer
local ModalBackdrop = Instance.new("TextButton")
ModalBackdrop.Name = "ModalBackdrop"
ModalBackdrop.Size = UDim2.new(1, 0, 1, 0)
ModalBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
ModalBackdrop.BackgroundTransparency = 0.55
ModalBackdrop.Text = ""
ModalBackdrop.AutoButtonColor = false
ModalBackdrop.Visible = false
ModalBackdrop.ZIndex = 70
ModalBackdrop.Parent = ScreenGui

local ModalCard = Instance.new("Frame")
ModalCard.Name = "ModalCard"
ModalCard.Size = UDim2.new(0, 380, 0, 210)
ModalCard.Position = UDim2.new(0.5, -190, 0.5, -105)
ModalCard.BackgroundColor3 = Theme.Card
ModalCard.BorderSizePixel = 0
ModalCard.ZIndex = 72
ModalCard.Parent = ModalBackdrop
addCorner(ModalCard, 10)
addStroke(ModalCard, Theme.Primary, 1)

local ModalTitle = Instance.new("TextLabel")
ModalTitle.Size = UDim2.new(1, -24, 0, 28)
ModalTitle.Position = UDim2.new(0, 12, 0, 10)
ModalTitle.BackgroundTransparency = 1
ModalTitle.Text = "Xác nhận"
ModalTitle.TextColor3 = Theme.Text
ModalTitle.Font = Enum.Font.GothamBold
ModalTitle.TextSize = 14
ModalTitle.TextXAlignment = Enum.TextXAlignment.Left
ModalTitle.ZIndex = 73
ModalTitle.Parent = ModalCard

local ModalBody = Instance.new("TextLabel")
ModalBody.Size = UDim2.new(1, -24, 1, -92)
ModalBody.Position = UDim2.new(0, 12, 0, 40)
ModalBody.BackgroundTransparency = 1
ModalBody.Text = ""
ModalBody.TextColor3 = Theme.SecondaryText
ModalBody.TextWrapped = true
ModalBody.Font = Enum.Font.Gotham
ModalBody.TextSize = 12
ModalBody.TextXAlignment = Enum.TextXAlignment.Left
ModalBody.TextYAlignment = Enum.TextYAlignment.Top
ModalBody.ZIndex = 73
ModalBody.Parent = ModalCard

local ModalCancelBtn = Instance.new("TextButton")
ModalCancelBtn.Size = UDim2.new(0, 110, 0, 32)
ModalCancelBtn.Position = UDim2.new(1, -234, 1, -42)
ModalCancelBtn.BackgroundColor3 = Theme.CardAlt
ModalCancelBtn.Text = "Hủy"
ModalCancelBtn.TextColor3 = Theme.Text
ModalCancelBtn.Font = Enum.Font.GothamSemibold
ModalCancelBtn.TextSize = 12
ModalCancelBtn.ZIndex = 73
ModalCancelBtn.Parent = ModalCard
addCorner(ModalCancelBtn, 6)

local ModalConfirmBtn = Instance.new("TextButton")
ModalConfirmBtn.Size = UDim2.new(0, 110, 0, 32)
ModalConfirmBtn.Position = UDim2.new(1, -120, 1, -42)
ModalConfirmBtn.BackgroundColor3 = Theme.Primary
ModalConfirmBtn.Text = "Xác nhận"
ModalConfirmBtn.TextColor3 = Theme.Text
ModalConfirmBtn.Font = Enum.Font.GothamBold
ModalConfirmBtn.TextSize = 12
ModalConfirmBtn.ZIndex = 73
ModalConfirmBtn.Parent = ModalCard
addCorner(ModalConfirmBtn, 6)

local onModalConfirmCallback = nil
local function hideModal()
	onModalConfirmCallback = nil
	ModalBackdrop.Visible = false
end

local function showConfirmModal(titleStr, bodyStr, confirmLabel, onConfirm)
	ModalTitle.Text = titleStr or "Xác nhận"
	ModalBody.Text = bodyStr or ""
	ModalConfirmBtn.Text = confirmLabel or "Xác nhận"
	ModalCancelBtn.Visible = true
	onModalConfirmCallback = onConfirm
	ModalBackdrop.Visible = true
	ModalCard.Size = UDim2.new(0, 350, 0, 190)
	tweenProp(ModalCard, { Size = UDim2.new(0, 380, 0, 210) }, 0.16)
end

local function showInfoModal(titleStr, bodyStr)
	ModalTitle.Text = titleStr or "Chi tiết"
	ModalBody.Text = bodyStr or ""
	ModalConfirmBtn.Text = "Đóng"
	ModalCancelBtn.Visible = false
	onModalConfirmCallback = hideModal
	ModalBackdrop.Visible = true
	ModalCard.Size = UDim2.new(0, 380, 0, 210)
	tweenProp(ModalCard, { Size = UDim2.new(0, 410, 0, 235) }, 0.16)
end

trackConn(ModalCancelBtn.MouseButton1Click:Connect(hideModal))
trackConn(ModalConfirmBtn.MouseButton1Click:Connect(function()
	local cb = onModalConfirmCallback
	hideModal()
	if cb then
		pcall(cb)
	end
end))

-- ============================================================================
-- MAIN WINDOW (680x430 REFERENCE, DRAGGABLE, RESIZABLE, RESPONSIVE)
-- ============================================================================
local MainHolder = Instance.new("Frame")
MainHolder.Name = "MainHolder"
MainHolder.Size = UDim2.new(0, DEFAULT_WINDOW_SIZE.X, 0, DEFAULT_WINDOW_SIZE.Y)
MainHolder.Position = UDim2.new(0.5, -DEFAULT_WINDOW_SIZE.X / 2, 0.5, -DEFAULT_WINDOW_SIZE.Y / 2)
MainHolder.BackgroundColor3 = Theme.Background
MainHolder.BorderSizePixel = 0
MainHolder.ClipsDescendants = true
MainHolder.ZIndex = 10
MainHolder.Parent = ScreenGui
addCorner(MainHolder, 12)
local MainBorder = addStroke(MainHolder, Theme.Border, 1)

local UIScaleObj = Instance.new("UIScale")
UIScaleObj.Scale = 1
UIScaleObj.Parent = MainHolder

-- Mobile / Floating Toggle Button
local MobileToggleBtn = Instance.new("TextButton")
MobileToggleBtn.Name = "MobileToggleBtn"
MobileToggleBtn.Size = UDim2.new(0, 46, 0, 46)
MobileToggleBtn.Position = UDim2.new(0, 14, 0.5, -23)
MobileToggleBtn.BackgroundColor3 = Theme.Primary
MobileToggleBtn.Text = "M"
MobileToggleBtn.TextColor3 = Theme.Text
MobileToggleBtn.Font = Enum.Font.GothamBold
MobileToggleBtn.TextSize = 16
MobileToggleBtn.Visible = false
MobileToggleBtn.ZIndex = 60
MobileToggleBtn.Parent = ScreenGui
addCorner(MobileToggleBtn, 23)
addStroke(MobileToggleBtn, Theme.Accent, 1.5)

local uiVisible = true
local function setUIVisibility(visible)
	uiVisible = visible
	if visible then
		MainHolder.Visible = true
		MobileToggleBtn.Visible = false
		tweenProp(UIScaleObj, { Scale = DataManager.Data.Settings.ScalePercent / 100 }, 0.18)
	else
		MobileToggleBtn.Visible = true
		if DataManager.Data.Settings.EnableAnimations then
			local tw = tweenProp(UIScaleObj, { Scale = 0.85 }, 0.15)
			if tw then
				tw.Completed:Connect(function()
					if not uiVisible then
						MainHolder.Visible = false
					end
				end)
			else
				MainHolder.Visible = false
			end
		else
			MainHolder.Visible = false
		end
	end
end

trackConn(MobileToggleBtn.MouseButton1Click:Connect(function()
	setUIVisibility(true)
end))

-- Top Header Bar
local TOPBAR_HEIGHT = 42
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT)
TopBar.BackgroundColor3 = Theme.Sidebar
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 20
TopBar.Parent = MainHolder

local TopDivider = Instance.new("Frame")
TopDivider.Size = UDim2.new(1, 0, 0, 1)
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.BackgroundColor3 = Theme.Border
TopDivider.BorderSizePixel = 0
TopDivider.ZIndex = 21
TopDivider.Parent = TopBar

local BrandBadge = Instance.new("Frame")
BrandBadge.Size = UDim2.new(0, 24, 0, 24)
BrandBadge.Position = UDim2.new(0, 12, 0.5, -12)
BrandBadge.BackgroundColor3 = Theme.Primary
BrandBadge.BorderSizePixel = 0
BrandBadge.ZIndex = 22
BrandBadge.Parent = TopBar
addCorner(BrandBadge, 6)

local BrandM = Instance.new("TextLabel")
BrandM.Size = UDim2.new(1, 0, 1, 0)
BrandM.BackgroundTransparency = 1
BrandM.Text = "M"
BrandM.TextColor3 = Theme.Text
BrandM.Font = Enum.Font.GothamBold
BrandM.TextSize = 13
BrandM.ZIndex = 23
BrandM.Parent = BrandBadge

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 190, 1, 0)
TitleLabel.Position = UDim2.new(0, 42, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "MinZ Note"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 14
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.ZIndex = 22
TitleLabel.Parent = TopBar

local SaveStatusPill = Instance.new("TextLabel")
SaveStatusPill.Size = UDim2.new(0, 96, 0, 22)
SaveStatusPill.Position = UDim2.new(1, -172, 0.5, -11)
SaveStatusPill.BackgroundColor3 = Theme.Card
SaveStatusPill.Text = DataManager.SaveStatus
SaveStatusPill.TextColor3 = Theme.SecondaryText
SaveStatusPill.Font = Enum.Font.GothamMedium
SaveStatusPill.TextSize = 10
SaveStatusPill.ZIndex = 22
SaveStatusPill.Parent = TopBar
addCorner(SaveStatusPill, 6)
addStroke(SaveStatusPill, Theme.Border, 1)

DataManager:Subscribe(function(status)
	SaveStatusPill.Text = tostring(status)
	if status == "Saved" then
		SaveStatusPill.TextColor3 = Theme.Success
	elseif status == "Saving..." then
		SaveStatusPill.TextColor3 = Theme.Warning
	elseif status == "Save Failed" then
		SaveStatusPill.TextColor3 = Theme.Error
	else
		SaveStatusPill.TextColor3 = Theme.SecondaryText
	end
end)

local MinButton = Instance.new("TextButton")
MinButton.Size = UDim2.new(0, 28, 0, 28)
MinButton.Position = UDim2.new(1, -68, 0.5, -14)
MinButton.BackgroundColor3 = Theme.Card
MinButton.Text = "-"
MinButton.TextColor3 = Theme.Text
MinButton.Font = Enum.Font.GothamBold
MinButton.TextSize = 14
MinButton.ZIndex = 22
MinButton.Parent = TopBar
addCorner(MinButton, 6)

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.new(0, 28, 0, 28)
CloseButton.Position = UDim2.new(1, -34, 0.5, -14)
CloseButton.BackgroundColor3 = Theme.Card
CloseButton.Text = "X"
CloseButton.TextColor3 = Theme.Text
CloseButton.Font = Enum.Font.GothamBold
CloseButton.TextSize = 12
CloseButton.ZIndex = 22
CloseButton.Parent = TopBar
addCorner(CloseButton, 6)

trackConn(MinButton.MouseButton1Click:Connect(function()
	setUIVisibility(false)
end))

-- Dragging TopBar
do
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = UDim2.new()

	trackConn(TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = MainHolder.Position
		end
	end))

	trackConn(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			MainHolder.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))

	trackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

-- Resize Handle (Bottom-Right)
local ResizeHandle = Instance.new("TextButton")
ResizeHandle.Name = "ResizeHandle"
ResizeHandle.Size = UDim2.new(0, 16, 0, 16)
ResizeHandle.Position = UDim2.new(1, -16, 1, -16)
ResizeHandle.BackgroundColor3 = Theme.CardAlt
ResizeHandle.Text = "◢"
ResizeHandle.TextColor3 = Theme.SecondaryText
ResizeHandle.Font = Enum.Font.Gotham
ResizeHandle.TextSize = 10
ResizeHandle.ZIndex = 35
ResizeHandle.Parent = MainHolder
addCorner(ResizeHandle, 4)

do
	local resizing = false
	local resizeStart = Vector2.zero
	local initSize = Vector2.new()

	trackConn(ResizeHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			resizeStart = Vector2.new(input.Position.X, input.Position.Y)
			initSize = Vector2.new(MainHolder.Size.X.Offset, MainHolder.Size.Y.Offset)
		end
	end))

	trackConn(UserInputService.InputChanged:Connect(function(input)
		if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - resizeStart
			local newW = math.clamp(initSize.X + delta.X, 460, 920)
			local newH = math.clamp(initSize.Y + delta.Y, 310, 620)
			MainHolder.Size = UDim2.new(0, newW, 0, newH)
		end
	end))

	trackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = false
		end
	end))
end

-- ============================================================================
-- BODY LAYOUT: SIDEBAR (8 PAGES) + CONTENT AREA
-- ============================================================================
local BodyFrame = Instance.new("Frame")
BodyFrame.Name = "BodyFrame"
BodyFrame.Size = UDim2.new(1, 0, 1, -TOPBAR_HEIGHT)
BodyFrame.Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT)
BodyFrame.BackgroundTransparency = 1
BodyFrame.ZIndex = 12
BodyFrame.Parent = MainHolder

local SIDEBAR_WIDTH = 152
local SidebarFrame = Instance.new("Frame")
SidebarFrame.Name = "Sidebar"
SidebarFrame.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0)
SidebarFrame.BackgroundColor3 = Theme.Sidebar
SidebarFrame.BorderSizePixel = 0
SidebarFrame.ZIndex = 14
SidebarFrame.Parent = BodyFrame

local SidebarRightBorder = Instance.new("Frame")
SidebarRightBorder.Size = UDim2.new(0, 1, 1, 0)
SidebarRightBorder.Position = UDim2.new(1, -1, 0, 0)
SidebarRightBorder.BackgroundColor3 = Theme.Border
SidebarRightBorder.BorderSizePixel = 0
SidebarRightBorder.ZIndex = 15
SidebarRightBorder.Parent = SidebarFrame

local NavList = Instance.new("ScrollingFrame")
NavList.Size = UDim2.new(1, 0, 1, -56)
NavList.Position = UDim2.new(0, 0, 0, 6)
NavList.BackgroundTransparency = 1
NavList.ScrollBarThickness = 2
NavList.CanvasSize = UDim2.new(0, 0, 0, 340)
NavList.ZIndex = 15
NavList.Parent = SidebarFrame
addPadding(NavList, 4, 4, 6, 6)

local NavLayout = Instance.new("UIListLayout")
NavLayout.Padding = UDim.new(0, 4)
NavLayout.Parent = NavList

-- Sidebar Footer Tagline Card
local SidebarFooter = Instance.new("Frame")
SidebarFooter.Size = UDim2.new(1, -12, 0, 44)
SidebarFooter.Position = UDim2.new(0, 6, 1, -50)
SidebarFooter.BackgroundColor3 = Theme.Card
SidebarFooter.BorderSizePixel = 0
SidebarFooter.ZIndex = 15
SidebarFooter.Parent = SidebarFrame
addCorner(SidebarFooter, 8)
addStroke(SidebarFooter, Theme.Border, 1)

local FooterTitle = Instance.new("TextLabel")
FooterTitle.Size = UDim2.new(1, -8, 0, 16)
FooterTitle.Position = UDim2.new(0, 4, 0, 5)
FooterTitle.BackgroundTransparency = 1
FooterTitle.Text = "MinZ Note v1.0.0"
FooterTitle.TextColor3 = Theme.Accent
FooterTitle.Font = Enum.Font.GothamBold
FooterTitle.TextSize = 10
FooterTitle.ZIndex = 16
FooterTitle.Parent = SidebarFooter

local FooterTag = Instance.new("TextLabel")
FooterTag.Size = UDim2.new(1, -8, 0, 16)
FooterTag.Position = UDim2.new(0, 4, 0, 22)
FooterTag.BackgroundTransparency = 1
FooterTag.Text = "Keep Everything Organized"
FooterTag.TextColor3 = Theme.SecondaryText
FooterTag.Font = Enum.Font.Gotham
FooterTag.TextSize = 9
FooterTag.ZIndex = 16
FooterTag.Parent = SidebarFooter

local ContentArea = Instance.new("Frame")
ContentArea.Name = "ContentArea"
ContentArea.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, 0)
ContentArea.Position = UDim2.new(0, SIDEBAR_WIDTH, 0, 0)
ContentArea.BackgroundColor3 = Theme.Background
ContentArea.BorderSizePixel = 0
ContentArea.ClipsDescendants = true
ContentArea.ZIndex = 13
ContentArea.Parent = BodyFrame

-- Responsive adaptation for narrow/mobile viewports
local function updateResponsiveLayout()
	local w = MainHolder.Size.X.Offset
	if w < 540 then
		SidebarFrame.Size = UDim2.new(0, 118, 1, 0)
		ContentArea.Size = UDim2.new(1, -118, 1, 0)
		ContentArea.Position = UDim2.new(0, 118, 0, 0)
		FooterTag.Text = "MinZ UI"
	else
		SidebarFrame.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0)
		ContentArea.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, 0)
		ContentArea.Position = UDim2.new(0, SIDEBAR_WIDTH, 0, 0)
		FooterTag.Text = "Keep Everything Organized"
	end
end

trackConn(MainHolder:GetPropertyChangedSignal("Size"):Connect(updateResponsiveLayout))
updateResponsiveLayout()

-- ============================================================================
-- PAGE REGISTRY & NAVIGATION CONTROLLER
-- ============================================================================
local PAGES = {
	{ Key = "Dashboard", Label = "Dashboard" },
	{ Key = "JobManager", Label = "Job Manager" },
	{ Key = "Notes", Label = "Notes" },
	{ Key = "JoinJobId", Label = "Join Job ID" },
	{ Key = "Timer", Label = "Timer" },
	{ Key = "Statistics", Label = "Statistics" },
	{ Key = "QuickTools", Label = "Quick Tools" },
	{ Key = "Settings", Label = "Settings" },
}

local PageFrames = {}
local NavButtons = {}
local PageRefreshCallbacks = {}
local currentPageKey = nil

for _, pInfo in ipairs(PAGES) do
	local pageFrame = Instance.new("ScrollingFrame")
	pageFrame.Name = "Page_" .. pInfo.Key
	pageFrame.Size = UDim2.new(1, 0, 1, 0)
	pageFrame.Position = UDim2.new(0, 0, 0, 0)
	pageFrame.BackgroundTransparency = 1
	pageFrame.ScrollBarThickness = 3
	pageFrame.ScrollBarImageColor3 = Theme.Primary
	pageFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	pageFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	pageFrame.Visible = false
	pageFrame.ZIndex = 14
	pageFrame.Parent = ContentArea
	addPadding(pageFrame, 12, 14, 14, 14)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = pageFrame

	PageFrames[pInfo.Key] = pageFrame

	local navBtn = Instance.new("TextButton")
	navBtn.Name = "Nav_" .. pInfo.Key
	navBtn.Size = UDim2.new(1, 0, 0, 32)
	navBtn.BackgroundColor3 = Theme.Sidebar
	navBtn.Text = "  " .. pInfo.Label
	navBtn.TextColor3 = Theme.SecondaryText
	navBtn.Font = Enum.Font.GothamMedium
	navBtn.TextSize = 12
	navBtn.TextXAlignment = Enum.TextXAlignment.Left
	navBtn.AutoButtonColor = false
	navBtn.ZIndex = 16
	navBtn.Parent = NavList
	addCorner(navBtn, 7)

	trackConn(navBtn.MouseEnter:Connect(function()
		if currentPageKey ~= pInfo.Key then
			tweenProp(navBtn, { BackgroundColor3 = Theme.Card, TextColor3 = Theme.Text }, 0.14)
		end
	end))

	trackConn(navBtn.MouseLeave:Connect(function()
		if currentPageKey ~= pInfo.Key then
			tweenProp(navBtn, { BackgroundColor3 = Theme.Sidebar, TextColor3 = Theme.SecondaryText }, 0.14)
		end
	end))

	NavButtons[pInfo.Key] = navBtn
end

local function switchPage(targetKey)
	if not PageFrames[targetKey] then
		targetKey = "Dashboard"
	end
	if currentPageKey == targetKey then
		if PageRefreshCallbacks[targetKey] then
			pcall(PageRefreshCallbacks[targetKey])
		end
		return
	end

	local prevKey = currentPageKey
	currentPageKey = targetKey

	for key, btn in pairs(NavButtons) do
		if key == targetKey then
			tweenProp(btn, { BackgroundColor3 = Theme.Primary, TextColor3 = Theme.Text }, 0.15)
			btn.Font = Enum.Font.GothamBold
		else
			tweenProp(btn, { BackgroundColor3 = Theme.Sidebar, TextColor3 = Theme.SecondaryText }, 0.15)
			btn.Font = Enum.Font.GothamMedium
		end
	end

	if prevKey and PageFrames[prevKey] then
		PageFrames[prevKey].Visible = false
	end

	local nextFrame = PageFrames[targetKey]
	nextFrame.Visible = true
	nextFrame.CanvasPosition = Vector2.zero

	if PageRefreshCallbacks[targetKey] then
		pcall(PageRefreshCallbacks[targetKey])
	end

	if DataManager.Data.Settings.EnableAnimations then
		nextFrame.Position = UDim2.new(0, 12, 0, 0)
		tweenProp(nextFrame, { Position = UDim2.new(0, 0, 0, 0) }, 0.18)
	else
		nextFrame.Position = UDim2.new(0, 0, 0, 0)
	end

	DataManager.Data.Settings.LastPage = targetKey
	DataManager:ScheduleSave(false)
end

for _, pInfo in ipairs(PAGES) do
	trackConn(NavButtons[pInfo.Key].MouseButton1Click:Connect(function()
		switchPage(pInfo.Key)
	end))
end

-- ============================================================================
-- REUSABLE UI BUILDERS FOR PAGES
-- ============================================================================
local function makeCard(parent, height, order)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, height or 90)
	card.BackgroundColor3 = Theme.Card
	card.BorderSizePixel = 0
	card.LayoutOrder = order or 1
	card.ZIndex = 15
	card.Parent = parent
	addCorner(card, 8)
	addStroke(card, Theme.Border, 1)
	return card
end

local function makeSectionHeader(parent, text, order)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Theme.Text
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.LayoutOrder = order or 1
	lbl.ZIndex = 15
	lbl.Parent = parent
	return lbl
end

local function makeInput(parent, placeholder, defaultText, widthScale, widthOffset, height, zIdx)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(widthScale or 1, widthOffset or 0, 0, height or 30)
	box.BackgroundColor3 = Theme.Background
	box.PlaceholderText = placeholder or ""
	box.PlaceholderColor3 = Theme.SecondaryText
	box.Text = tostring(defaultText or "")
	box.TextColor3 = Theme.Text
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ClearTextOnFocus = false
	box.ZIndex = zIdx or 16
	box.Parent = parent
	addCorner(box, 6)
	addStroke(box, Theme.Border, 1)
	addPadding(box, 0, 0, 8, 8)

	trackConn(box.Focused:Connect(function()
		local st = box:FindFirstChildOfClass("UIStroke")
		if st then tweenProp(st, { Color = Theme.Primary }, 0.14) end
	end))
	trackConn(box.FocusLost:Connect(function()
		local st = box:FindFirstChildOfClass("UIStroke")
		if st then tweenProp(st, { Color = Theme.Border }, 0.14) end
	end))
	return box
end

local function makeActionButton(parent, labelText, bgColor, textColor, wScale, wOffset, h, zIdx)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(wScale or 0, wOffset or 100, 0, h or 30)
	btn.BackgroundColor3 = bgColor or Theme.Primary
	btn.Text = labelText
	btn.TextColor3 = textColor or Theme.Text
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.ZIndex = zIdx or 16
	btn.Parent = parent
	addCorner(btn, 6)

	local baseCol = bgColor or Theme.Primary
	trackConn(btn.MouseEnter:Connect(function()
		tweenProp(btn, { BackgroundColor3 = Theme.PrimaryHover }, 0.14)
	end))
	trackConn(btn.MouseLeave:Connect(function()
		tweenProp(btn, { BackgroundColor3 = baseCol }, 0.14)
	end))
	return btn
end

-- ============================================================================
-- 1. DASHBOARD PAGE
-- ============================================================================
do
	local page = PageFrames.Dashboard
	makeSectionHeader(page, "Dashboard — Manage Your Jobs. Keep Everything Organized.", 1)

	-- Metric Cards Grid (6 items)
	local statsGridCard = makeCard(page, 134, 2)
	addPadding(statsGridCard, 8, 8, 8, 8)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.32, 0, 0, 52)
	grid.CellPadding = UDim2.new(0.02, 0, 0, 8)
	grid.Parent = statsGridCard

	local metricKeys = {
		{ Key = "TotalJobs", Title = "Total Jobs" },
		{ Key = "ActiveJobs", Title = "Active Jobs" },
		{ Key = "CompletedJobs", Title = "Completed Jobs" },
		{ Key = "PendingJobs", Title = "Pending Jobs" },
		{ Key = "TotalEarnings", Title = "Total Earnings" },
		{ Key = "WorkingTime", Title = "Working Time" },
	}
	local metricValueLabels = {}

	for _, m in ipairs(metricKeys) do
		local tile = Instance.new("Frame")
		tile.BackgroundColor3 = Theme.Background
		tile.BorderSizePixel = 0
		tile.ZIndex = 16
		tile.Parent = statsGridCard
		addCorner(tile, 6)
		addStroke(tile, Theme.Border, 1)

		local tLbl = Instance.new("TextLabel")
		tLbl.Size = UDim2.new(1, -10, 0, 16)
		tLbl.Position = UDim2.new(0, 6, 0, 4)
		tLbl.BackgroundTransparency = 1
		tLbl.Text = m.Title
		tLbl.TextColor3 = Theme.SecondaryText
		tLbl.Font = Enum.Font.Gotham
		tLbl.TextSize = 10
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.ZIndex = 17
		tLbl.Parent = tile

		local vLbl = Instance.new("TextLabel")
		vLbl.Size = UDim2.new(1, -10, 0, 22)
		vLbl.Position = UDim2.new(0, 6, 0, 22)
		vLbl.BackgroundTransparency = 1
		vLbl.Text = "0"
		vLbl.TextColor3 = Theme.Text
		vLbl.Font = Enum.Font.GothamBold
		vLbl.TextSize = 13
		vLbl.TextXAlignment = Enum.TextXAlignment.Left
		vLbl.ZIndex = 17
		vLbl.Parent = tile
		metricValueLabels[m.Key] = vLbl
	end

	-- Quick Actions Row
	local qaCard = makeCard(page, 46, 3)
	addPadding(qaCard, 8, 8, 8, 8)
	local qaLayout = Instance.new("UIListLayout")
	qaLayout.FillDirection = Enum.FillDirection.Horizontal
	qaLayout.Padding = UDim.new(0, 8)
	qaLayout.Parent = qaCard

	local btnCreateJob = makeActionButton(qaCard, "+ Create Job", Theme.Primary, Theme.Text, 0.235, 0, 30, 16)
	local btnAddNote = makeActionButton(qaCard, "+ Add Note", Theme.CardAlt, Theme.Text, 0.235, 0, 30, 16)
	local btnJoinJob = makeActionButton(qaCard, "Join Job ID", Theme.CardAlt, Theme.Text, 0.235, 0, 30, 16)
	local btnStartTimer = makeActionButton(qaCard, "Start Timer", Theme.CardAlt, Theme.Text, 0.235, 0, 30, 16)

	trackConn(btnCreateJob.MouseButton1Click:Connect(function() switchPage("JobManager") end))
	trackConn(btnAddNote.MouseButton1Click:Connect(function() switchPage("Notes") end))
	trackConn(btnJoinJob.MouseButton1Click:Connect(function() switchPage("JoinJobId") end))
	trackConn(btnStartTimer.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = true
		DataManager.Data.TimerData.LastTick = os.clock()
		switchPage("Timer")
	end))

	-- Recent Jobs Section
	makeSectionHeader(page, "Recent Jobs", 4)
	local recentCard = makeCard(page, 148, 5)
	addPadding(recentCard, 8, 8, 8, 8)

	local recentList = Instance.new("ScrollingFrame")
	recentList.Size = UDim2.new(1, 0, 1, 0)
	recentList.BackgroundTransparency = 1
	recentList.ScrollBarThickness = 2
	recentList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	recentList.CanvasSize = UDim2.new(0, 0, 0, 0)
	recentList.ZIndex = 16
	recentList.Parent = recentCard

	local recentLayout = Instance.new("UIListLayout")
	recentLayout.Padding = UDim.new(0, 6)
	recentLayout.Parent = recentList

	PageRefreshCallbacks.Dashboard = function()
		local s = computeStats()
		metricValueLabels.TotalJobs.Text = tostring(s.TotalJobs)
		metricValueLabels.ActiveJobs.Text = tostring(s.ActiveJobs)
		metricValueLabels.CompletedJobs.Text = tostring(s.CompletedJobs)
		metricValueLabels.PendingJobs.Text = tostring(s.PendingJobs)
		metricValueLabels.TotalEarnings.Text = formatCurrency(s.TotalEarnings, "VND")
		metricValueLabels.WorkingTime.Text = formatDuration(s.TotalWorkSeconds)

		for _, child in ipairs(recentList:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		local jobs = DataManager.Data.Jobs
		if #jobs == 0 then
			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Size = UDim2.new(1, 0, 0, 28)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.Text = "Chưa có job nào. Chuyển sang Job Manager để tạo."
			emptyLbl.TextColor3 = Theme.SecondaryText
			emptyLbl.Font = Enum.Font.Gotham
			emptyLbl.TextSize = 11
			emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
			emptyLbl.ZIndex = 17
			emptyLbl.Parent = recentList
			return
		end

		local count = math.min(5, #jobs)
		for i = 1, count do
			local job = jobs[i]
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 38)
			row.BackgroundColor3 = Theme.Background
			row.BorderSizePixel = 0
			row.ZIndex = 17
			row.Parent = recentList
			addCorner(row, 6)
			addStroke(row, Theme.Border, 1)

			local line1 = Instance.new("TextLabel")
			line1.Size = UDim2.new(1, -12, 0, 16)
			line1.Position = UDim2.new(0, 8, 0, 3)
			line1.BackgroundTransparency = 1
			line1.Text = string.format("%s (@%s) • %s • [%s]", job.CustomerName, job.RobloxUsername, job.GameName, job.Status)
			line1.TextColor3 = Theme.Text
			line1.Font = Enum.Font.GothamSemibold
			line1.TextSize = 11
			line1.TextXAlignment = Enum.TextXAlignment.Left
			line1.ZIndex = 18
			line1.Parent = row

			local line2 = Instance.new("TextLabel")
			line2.Size = UDim2.new(1, -12, 0, 14)
			line2.Position = UDim2.new(0, 8, 0, 20)
			line2.BackgroundTransparency = 1
			line2.Text = string.format("Giá: %s  |  Deadline: %s", formatCurrency(job.Price, job.Currency), job.Deadline)
			line2.TextColor3 = Theme.SecondaryText
			line2.Font = Enum.Font.Gotham
			line2.TextSize = 10
			line2.TextXAlignment = Enum.TextXAlignment.Left
			line2.ZIndex = 18
			line2.Parent = row
		end
	end
end

-- ============================================================================
-- 2. JOB MANAGER MODULE & PAGE
-- ============================================================================
local JOB_STATUSES = { "Pending", "In Progress", "Paused", "Completed", "Cancelled" }

do
	local page = PageFrames.JobManager
	makeSectionHeader(page, "Job Manager", 1)

	local editingJobIndex = nil
	local filterStatus = "All"
	local sortMode = "Newest"
	local searchQuery = ""

	-- Form Card
	local formCard = makeCard(page, 198, 2)
	addPadding(formCard, 8, 8, 8, 8)

	local fCustomer = makeInput(formCard, "Customer Name", "", 0.32, -4, 28, 16)
	fCustomer.Position = UDim2.new(0, 0, 0, 0)

	local fUsername = makeInput(formCard, "Roblox Username", "", 0.34, -4, 28, 16)
	fUsername.Position = UDim2.new(0.32, 2, 0, 0)

	local fUserId = makeInput(formCard, "User ID", "", 0.34, 0, 28, 16)
	fUserId.Position = UDim2.new(0.66, 2, 0, 0)

	local fGame = makeInput(formCard, "Game Name", "", 0.34, -4, 28, 16)
	fGame.Position = UDim2.new(0, 0, 0, 34)

	local fPrice = makeInput(formCard, "Price", "", 0.22, -4, 28, 16)
	fPrice.Position = UDim2.new(0.34, 2, 0, 34)

	local fCurrency = makeInput(formCard, "Currency", "VND", 0.16, -4, 28, 16)
	fCurrency.Position = UDim2.new(0.56, 2, 0, 34)

	local fDeadline = makeInput(formCard, "Deadline (YYYY-MM-DD)", "2026-12-15", 0.28, 0, 28, 16)
	fDeadline.Position = UDim2.new(0.72, 2, 0, 34)

	local fJobId = makeInput(formCard, "Server Job ID (optional)", "", 0.48, -4, 28, 16)
	fJobId.Position = UDim2.new(0, 0, 0, 68)

	local fDesc = makeInput(formCard, "Job Description", "", 0.52, 0, 28, 16)
	fDesc.Position = UDim2.new(0.48, 2, 0, 68)

	local fPrivateNotes = makeInput(formCard, "Private Notes", "", 0.68, -4, 28, 16)
	fPrivateNotes.Position = UDim2.new(0, 0, 0, 102)

	local statusIdx = 1
	local statusBtn = makeActionButton(formCard, "Status: Pending", Theme.CardAlt, Theme.Accent, 0.32, 0, 28, 16)
	statusBtn.Position = UDim2.new(0.68, 2, 0, 102)

	local saveJobBtn = makeActionButton(formCard, "Create Job", Theme.Primary, Theme.Text, 0.35, -4, 30, 16)
	saveJobBtn.Position = UDim2.new(0, 0, 0, 142)

	local clearFormBtn = makeActionButton(formCard, "Clear Form", Theme.CardAlt, Theme.Text, 0.25, -4, 30, 16)
	clearFormBtn.Position = UDim2.new(0.35, 2, 0, 142)

	local function resetJobForm()
		editingJobIndex = nil
		fCustomer.Text = ""
		fUsername.Text = ""
		fUserId.Text = ""
		fGame.Text = ""
		fPrice.Text = ""
		fCurrency.Text = "VND"
		fDeadline.Text = "2026-12-15"
		fJobId.Text = ""
		fDesc.Text = ""
		fPrivateNotes.Text = ""
		statusIdx = 1
		statusBtn.Text = "Status: " .. JOB_STATUSES[statusIdx]
		saveJobBtn.Text = "Create Job"
	end

	trackConn(statusBtn.MouseButton1Click:Connect(function()
		statusIdx = (statusIdx % #JOB_STATUSES) + 1
		statusBtn.Text = "Status: " .. JOB_STATUSES[statusIdx]
	end))

	trackConn(clearFormBtn.MouseButton1Click:Connect(resetJobForm))

	-- Filter / Search / Sort Bar
	local filterCard = makeCard(page, 42, 3)
	addPadding(filterCard, 6, 6, 8, 8)

	local searchBox = makeInput(filterCard, "Search customer, user, game...", "", 0.44, -4, 28, 16)
	searchBox.Position = UDim2.new(0, 0, 0, 0)

	local filterBtn = makeActionButton(filterCard, "Filter: All", Theme.CardAlt, Theme.Text, 0.28, -4, 28, 16)
	filterBtn.Position = UDim2.new(0.44, 2, 0, 0)

	local sortBtn = makeActionButton(filterCard, "Sort: Newest", Theme.CardAlt, Theme.Text, 0.28, 0, 28, 16)
	sortBtn.Position = UDim2.new(0.72, 2, 0, 0)

	local jobListHolder = Instance.new("Frame")
	jobListHolder.Size = UDim2.new(1, 0, 0, 240)
	jobListHolder.BackgroundTransparency = 1
	jobListHolder.LayoutOrder = 4
	jobListHolder.ZIndex = 15
	jobListHolder.Parent = page

	local jobListLayout = Instance.new("UIListLayout")
	jobListLayout.Padding = UDim.new(0, 8)
	jobListLayout.Parent = jobListHolder

	local renderJobsList
	renderJobsList = function()
		for _, child in ipairs(jobListHolder:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		local filtered = {}
		for idx, job in ipairs(DataManager.Data.Jobs) do
			local matchStatus = (filterStatus == "All") or (job.Status == filterStatus)
			local q = string.lower(searchQuery)
			local matchSearch = (q == "")
				or string.find(string.lower(job.CustomerName or ""), q, 1, true) ~= nil
				or string.find(string.lower(job.RobloxUsername or ""), q, 1, true) ~= nil
				or string.find(string.lower(job.GameName or ""), q, 1, true) ~= nil
				or string.find(string.lower(job.Id or ""), q, 1, true) ~= nil

			if matchStatus and matchSearch then
				table.insert(filtered, { Job = job, Index = idx })
			end
		end

		if sortMode == "PriceHigh" then
			table.sort(filtered, function(a, b) return (tonumber(a.Job.Price) or 0) > (tonumber(b.Job.Price) or 0) end)
		elseif sortMode == "Favorite" then
			table.sort(filtered, function(a, b)
				if a.Job.Favorite ~= b.Job.Favorite then
					return (a.Job.Favorite and 1 or 0) > (b.Job.Favorite and 1 or 0)
				end
				return a.Index < b.Index
			end)
		end

		if #filtered == 0 then
			local noLbl = Instance.new("TextLabel")
			noLbl.Size = UDim2.new(1, 0, 0, 32)
			noLbl.BackgroundTransparency = 1
			noLbl.Text = "Không tìm thấy job phù hợp."
			noLbl.TextColor3 = Theme.SecondaryText
			noLbl.Font = Enum.Font.Gotham
			noLbl.TextSize = 12
			noLbl.ZIndex = 16
			noLbl.Parent = jobListHolder
			jobListHolder.Size = UDim2.new(1, 0, 0, 40)
			return
		end

		local totalH = 0
		for _, entry in ipairs(filtered) do
			local job = entry.Job
			local realIdx = entry.Index

			local itemCard = Instance.new("Frame")
			itemCard.Size = UDim2.new(1, 0, 0, 74)
			itemCard.BackgroundColor3 = Theme.Card
			itemCard.BorderSizePixel = 0
			itemCard.ZIndex = 16
			itemCard.Parent = jobListHolder
			addCorner(itemCard, 8)
			addStroke(itemCard, job.Favorite and Theme.Primary or Theme.Border, 1)

			local starPrefix = job.Favorite and "★ " or ""
			local headLbl = Instance.new("TextLabel")
			headLbl.Size = UDim2.new(1, -16, 0, 18)
			headLbl.Position = UDim2.new(0, 8, 0, 6)
			headLbl.BackgroundTransparency = 1
			headLbl.Text = string.format("%s%s (@%s) — %s [%s]", starPrefix, job.CustomerName, job.RobloxUsername, job.GameName, job.Status)
			headLbl.TextColor3 = Theme.Text
			headLbl.Font = Enum.Font.GothamBold
			headLbl.TextSize = 12
			headLbl.TextXAlignment = Enum.TextXAlignment.Left
			headLbl.ZIndex = 17
			headLbl.Parent = itemCard

			local metaLbl = Instance.new("TextLabel")
			metaLbl.Size = UDim2.new(1, -16, 0, 16)
			metaLbl.Position = UDim2.new(0, 8, 0, 24)
			metaLbl.BackgroundTransparency = 1
			metaLbl.Text = string.format("ID: %s | Giá: %s | Deadline: %s | Thời gian: %s", job.Id, formatCurrency(job.Price, job.Currency), job.Deadline, formatDuration(job.TimeSpent))
			metaLbl.TextColor3 = Theme.SecondaryText
			metaLbl.Font = Enum.Font.Gotham
			metaLbl.TextSize = 10
			metaLbl.TextXAlignment = Enum.TextXAlignment.Left
			metaLbl.ZIndex = 17
			metaLbl.Parent = itemCard

			local bFav = makeActionButton(itemCard, job.Favorite and "Unfav" or "Fav", Theme.CardAlt, Theme.Accent, 0, 52, 22, 17)
			bFav.Position = UDim2.new(0, 8, 0, 44)

			local bEdit = makeActionButton(itemCard, "Edit", Theme.CardAlt, Theme.Text, 0, 48, 22, 17)
			bEdit.Position = UDim2.new(0, 66, 0, 44)

			local bCopy = makeActionButton(itemCard, "Copy Info", Theme.CardAlt, Theme.Text, 0, 74, 22, 17)
			bCopy.Position = UDim2.new(0, 120, 0, 44)

			local bView = makeActionButton(itemCard, "Details", Theme.Primary, Theme.Text, 0, 60, 22, 17)
			bView.Position = UDim2.new(0, 200, 0, 44)

			local bDel = makeActionButton(itemCard, "Delete", Theme.CardAlt, Theme.Error, 0, 56, 22, 17)
			bDel.Position = UDim2.new(0, 266, 0, 44)

			trackConn(bFav.MouseButton1Click:Connect(function()
				job.Favorite = not job.Favorite
				DataManager:ScheduleSave(false)
				renderJobsList()
			end))

			trackConn(bEdit.MouseButton1Click:Connect(function()
				editingJobIndex = realIdx
				fCustomer.Text = job.CustomerName or ""
				fUsername.Text = job.RobloxUsername or ""
				fUserId.Text = job.UserId or ""
				fGame.Text = job.GameName or ""
				fPrice.Text = tostring(job.Price or 0)
				fCurrency.Text = job.Currency or "VND"
				fDeadline.Text = job.Deadline or ""
				fJobId.Text = job.JobId or ""
				fDesc.Text = job.Description or ""
				fPrivateNotes.Text = job.PrivateNotes or ""
				for i, st in ipairs(JOB_STATUSES) do
					if st == job.Status then statusIdx = i break end
				end
				statusBtn.Text = "Status: " .. JOB_STATUSES[statusIdx]
				saveJobBtn.Text = "Update Job"
			end))

			trackConn(bCopy.MouseButton1Click:Connect(function()
				local infoStr = string.format(
					"Job: %s | Customer: %s | User: %s (%s) | Game: %s | Price: %s | Status: %s | Deadline: %s",
					job.Id, job.CustomerName, job.RobloxUsername, job.UserId, job.GameName,
					formatCurrency(job.Price, job.Currency), job.Status, job.Deadline
				)
				if safeClipboardWrite(infoStr) then
					notifyToast("Success", "Copied", "Đã sao chép thông tin job vào clipboard.")
				else
					notifyToast("Warning", "Clipboard", "Executor không hỗ trợ setclipboard.")
				end
			end))

			trackConn(bView.MouseButton1Click:Connect(function()
				local detailStr = string.format(
					"Job ID: %s\nCustomer: %s (@%s | UID: %s)\nGame: %s\nStatus: %s | Price: %s\nDeadline: %s\nDescription: %s\nPrivate Notes: %s",
					job.Id, job.CustomerName, job.RobloxUsername, job.UserId, job.GameName,
					job.Status, formatCurrency(job.Price, job.Currency), job.Deadline,
					job.Description, job.PrivateNotes
				)
				showInfoModal("Job Details — " .. job.Id, detailStr)
			end))

			trackConn(bDel.MouseButton1Click:Connect(function()
				showConfirmModal("Xóa Job", "Bạn có chắc muốn xóa job " .. job.Id .. " (" .. job.CustomerName .. ")?", "Xóa", function()
					table.remove(DataManager.Data.Jobs, realIdx)
					if editingJobIndex == realIdx then
						resetJobForm()
					end
					DataManager:ScheduleSave(false)
					renderJobsList()
					notifyToast("Info", "Deleted", "Đã xóa job.")
				end)
			end))

			totalH += 82
		end

		jobListHolder.Size = UDim2.new(1, 0, 0, math.max(40, totalH))
	end

	trackConn(saveJobBtn.MouseButton1Click:Connect(function()
		local cust = string.match(fCustomer.Text, "^%s*(.-)%s*$")
		local user = string.match(fUsername.Text, "^%s*(.-)%s*$")
		local gameName = string.match(fGame.Text, "^%s*(.-)%s*$")
		if cust == "" or user == "" or gameName == "" then
			notifyToast("Error", "Thiếu thông tin", "Vui lòng nhập Customer Name, Roblox Username và Game Name.")
			return
		end

		local priceNum = tonumber(fPrice.Text) or 0
		if editingJobIndex and DataManager.Data.Jobs[editingJobIndex] then
			local existing = DataManager.Data.Jobs[editingJobIndex]
			existing.CustomerName = cust
			existing.RobloxUsername = user
			existing.UserId = fUserId.Text
			existing.GameName = gameName
			existing.Description = fDesc.Text
			existing.Price = priceNum
			existing.Currency = fCurrency.Text ~= "" and fCurrency.Text or "VND"
			existing.Deadline = fDeadline.Text
			existing.JobId = fJobId.Text
			existing.PrivateNotes = fPrivateNotes.Text
			existing.Status = JOB_STATUSES[statusIdx]
			notifyToast("Success", "Updated", "Đã cập nhật job " .. existing.Id)
		else
			local newJob = {
				Id = "JOB-" .. tostring(math.random(1050, 9999)),
				CustomerName = cust,
				RobloxUsername = user,
				UserId = fUserId.Text,
				GameName = gameName,
				Description = fDesc.Text,
				Price = priceNum,
				Currency = fCurrency.Text ~= "" and fCurrency.Text or "VND",
				Deadline = fDeadline.Text ~= "" and fDeadline.Text or "2026-12-15",
				JobId = fJobId.Text,
				PrivateNotes = fPrivateNotes.Text,
				Status = JOB_STATUSES[statusIdx],
				Paid = (JOB_STATUSES[statusIdx] == "Completed"),
				Favorite = false,
				TimeSpent = 0,
				CreatedAt = os.time(),
			}
			table.insert(DataManager.Data.Jobs, 1, newJob)
			notifyToast("Success", "Created", "Đã tạo job " .. newJob.Id)
		end

		DataManager:ScheduleSave(false)
		resetJobForm()
		renderJobsList()
	end))

	trackConn(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchBox.Text
		renderJobsList()
	end))

	local filterCycle = { "All", "Pending", "In Progress", "Paused", "Completed", "Cancelled" }
	local filterPos = 1
	trackConn(filterBtn.MouseButton1Click:Connect(function()
		filterPos = (filterPos % #filterCycle) + 1
		filterStatus = filterCycle[filterPos]
		filterBtn.Text = "Filter: " .. filterStatus
		renderJobsList()
	end))

	local sortCycle = { "Newest", "PriceHigh", "Favorite" }
	local sortPos = 1
	trackConn(sortBtn.MouseButton1Click:Connect(function()
		sortPos = (sortPos % #sortCycle) + 1
		sortMode = sortCycle[sortPos]
		sortBtn.Text = "Sort: " .. sortMode
		renderJobsList()
	end))

	PageRefreshCallbacks.JobManager = renderJobsList
end

-- ============================================================================
-- 3. NOTE MANAGER MODULE & PAGE (DEBOUNCED AUTO SAVE + CHECKLIST + TAGS)
-- ============================================================================
do
	local page = PageFrames.Notes
	makeSectionHeader(page, "Note Manager", 1)

	local selectedNoteIndex = 1
	local noteSearch = ""
	local noteDebounceToken = 0

	local topBarCard = makeCard(page, 42, 2)
	addPadding(topBarCard, 6, 6, 8, 8)

	local nSearchBox = makeInput(topBarCard, "Search notes, tags, category...", "", 0.56, -4, 28, 16)
	nSearchBox.Position = UDim2.new(0, 0, 0, 0)

	local nCreateBtn = makeActionButton(topBarCard, "+ New Note", Theme.Primary, Theme.Text, 0.22, -4, 28, 16)
	nCreateBtn.Position = UDim2.new(0.56, 2, 0, 0)

	local nDeleteBtn = makeActionButton(topBarCard, "Delete", Theme.CardAlt, Theme.Error, 0.22, 0, 28, 16)
	nDeleteBtn.Position = UDim2.new(0.78, 2, 0, 0)

	-- Split Editor Card
	local editorCard = makeCard(page, 276, 3)
	addPadding(editorCard, 8, 8, 8, 8)

	local notesListPane = Instance.new("ScrollingFrame")
	notesListPane.Size = UDim2.new(0.35, -4, 1, 0)
	notesListPane.BackgroundColor3 = Theme.Background
	notesListPane.ScrollBarThickness = 2
	notesListPane.AutomaticCanvasSize = Enum.AutomaticSize.Y
	notesListPane.CanvasSize = UDim2.new(0, 0, 0, 0)
	notesListPane.ZIndex = 16
	notesListPane.Parent = editorCard
	addCorner(notesListPane, 6)
	addStroke(notesListPane, Theme.Border, 1)
	addPadding(notesListPane, 6, 6, 6, 6)

	local notesListLayout = Instance.new("UIListLayout")
	notesListLayout.Padding = UDim.new(0, 5)
	notesListLayout.Parent = notesListPane

	local noteFormPane = Instance.new("Frame")
	noteFormPane.Size = UDim2.new(0.65, -4, 1, 0)
	noteFormPane.Position = UDim2.new(0.35, 6, 0, 0)
	noteFormPane.BackgroundTransparency = 1
	noteFormPane.ZIndex = 16
	noteFormPane.Parent = editorCard

	local nTitleInput = makeInput(noteFormPane, "Note Title", "", 1, 0, 26, 17)
	nTitleInput.Position = UDim2.new(0, 0, 0, 0)

	local nCatInput = makeInput(noteFormPane, "Category", "", 0.49, -2, 24, 17)
	nCatInput.Position = UDim2.new(0, 0, 0, 30)

	local nTagsInput = makeInput(noteFormPane, "Tags (comma separated)", "", 0.51, -2, 24, 17)
	nTagsInput.Position = UDim2.new(0.49, 2, 0, 30)

	local nPinBtn = makeActionButton(noteFormPane, "Pin", Theme.CardAlt, Theme.Text, 0.24, -2, 24, 17)
	nPinBtn.Position = UDim2.new(0, 0, 0, 58)

	local nFavBtn = makeActionButton(noteFormPane, "Fav", Theme.CardAlt, Theme.Text, 0.24, -2, 24, 17)
	nFavBtn.Position = UDim2.new(0.24, 2, 0, 58)

	local nLastModLbl = Instance.new("TextLabel")
	nLastModLbl.Size = UDim2.new(0.52, -2, 0, 24)
	nLastModLbl.Position = UDim2.new(0.48, 2, 0, 58)
	nLastModLbl.BackgroundTransparency = 1
	nLastModLbl.Text = "Auto-Save: Ready"
	nLastModLbl.TextColor3 = Theme.SecondaryText
	nLastModLbl.Font = Enum.Font.Gotham
	nLastModLbl.TextSize = 10
	nLastModLbl.TextXAlignment = Enum.TextXAlignment.Right
	nLastModLbl.ZIndex = 17
	nLastModLbl.Parent = noteFormPane

	local nContentBox = Instance.new("TextBox")
	nContentBox.Size = UDim2.new(1, 0, 0, 96)
	nContentBox.Position = UDim2.new(0, 0, 0, 86)
	nContentBox.BackgroundColor3 = Theme.Background
	nContentBox.PlaceholderText = "Write note or quick note here..."
	nContentBox.PlaceholderColor3 = Theme.SecondaryText
	nContentBox.Text = ""
	nContentBox.TextColor3 = Theme.Text
	nContentBox.MultiLine = true
	nContentBox.TextWrapped = true
	nContentBox.TextYAlignment = Enum.TextYAlignment.Top
	nContentBox.Font = Enum.Font.Gotham
	nContentBox.TextSize = 11
	nContentBox.ClearTextOnFocus = false
	nContentBox.ZIndex = 17
	nContentBox.Parent = noteFormPane
	addCorner(nContentBox, 6)
	addStroke(nContentBox, Theme.Border, 1)
	addPadding(nContentBox, 6, 6, 8, 8)

	-- Checklist sub-area
	local chkInput = makeInput(noteFormPane, "New checklist item...", "", 0.74, -4, 24, 17)
	chkInput.Position = UDim2.new(0, 0, 0, 186)

	local chkAddBtn = makeActionButton(noteFormPane, "+ Add", Theme.Primary, Theme.Text, 0.26, 0, 24, 17)
	chkAddBtn.Position = UDim2.new(0.74, 2, 0, 186)

	local chkListFrame = Instance.new("ScrollingFrame")
	chkListFrame.Size = UDim2.new(1, 0, 0, 44)
	chkListFrame.Position = UDim2.new(0, 0, 0, 214)
	chkListFrame.BackgroundTransparency = 1
	chkListFrame.ScrollBarThickness = 2
	chkListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	chkListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	chkListFrame.ZIndex = 17
	chkListFrame.Parent = noteFormPane

	local chkLayout = Instance.new("UIListLayout")
	chkLayout.Padding = UDim.new(0, 3)
	chkLayout.Parent = chkListFrame

	local syncingNoteFields = false

	local function getActiveNote()
		if #DataManager.Data.Notes == 0 then
			return nil
		end
		if selectedNoteIndex < 1 or selectedNoteIndex > #DataManager.Data.Notes then
			selectedNoteIndex = 1
		end
		return DataManager.Data.Notes[selectedNoteIndex]
	end

	local function renderChecklist(note)
		for _, child in ipairs(chkListFrame:GetChildren()) do
			if child:IsA("TextButton") then child:Destroy() end
		end
		if not note or type(note.Checklist) ~= "table" then return end

		for idx, item in ipairs(note.Checklist) do
			local cb = Instance.new("TextButton")
			cb.Size = UDim2.new(1, -2, 0, 20)
			cb.BackgroundColor3 = Theme.Background
			cb.Text = (item.Checked and "[x] " or "[ ] ") .. tostring(item.Text)
			cb.TextColor3 = item.Checked and Theme.SecondaryText or Theme.Text
			cb.Font = Enum.Font.Gotham
			cb.TextSize = 11
			cb.TextXAlignment = Enum.TextXAlignment.Left
			cb.ZIndex = 18
			cb.Parent = chkListFrame
			addCorner(cb, 4)

			trackConn(cb.MouseButton1Click:Connect(function()
				item.Checked = not item.Checked
				note.UpdatedAt = os.time()
				renderChecklist(note)
				DataManager:ScheduleSave(false)
			end))
		end
	end

	local function loadNoteIntoEditor()
		local note = getActiveNote()
		syncingNoteFields = true
		if not note then
			nTitleInput.Text = ""
			nCatInput.Text = ""
			nTagsInput.Text = ""
			nContentBox.Text = ""
			nPinBtn.Text = "Pin"
			nFavBtn.Text = "Fav"
			nLastModLbl.Text = "No note selected"
			renderChecklist(nil)
			syncingNoteFields = false
			return
		end

		nTitleInput.Text = note.Title or ""
		nCatInput.Text = note.Category or ""
		nTagsInput.Text = note.Tags or ""
		nContentBox.Text = note.Content or ""
		nPinBtn.Text = note.Pinned and "Pinned" or "Pin"
		nFavBtn.Text = note.Favorite and "Faved" or "Fav"
		nLastModLbl.Text = os.date("%H:%M %d/%m", note.UpdatedAt or os.time())
		renderChecklist(note)
		syncingNoteFields = false
	end

	local function renderNotesSidebar()
		for _, child in ipairs(notesListPane:GetChildren()) do
			if child:IsA("TextButton") then child:Destroy() end
		end

		local ordered = {}
		for i, n in ipairs(DataManager.Data.Notes) do
			local q = string.lower(noteSearch)
			local match = (q == "")
				or string.find(string.lower(n.Title or ""), q, 1, true) ~= nil
				or string.find(string.lower(n.Content or ""), q, 1, true) ~= nil
				or string.find(string.lower(n.Tags or ""), q, 1, true) ~= nil
				or string.find(string.lower(n.Category or ""), q, 1, true) ~= nil
			if match then
				table.insert(ordered, { Note = n, Index = i })
			end
		end

		table.sort(ordered, function(a, b)
			if a.Note.Pinned ~= b.Note.Pinned then
				return (a.Note.Pinned and 1 or 0) > (b.Note.Pinned and 1 or 0)
			end
			return a.Index < b.Index
		end)

		for _, entry in ipairs(ordered) do
			local n = entry.Note
			local idx = entry.Index
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, 0, 0, 34)
			btn.BackgroundColor3 = (idx == selectedNoteIndex) and Theme.Primary or Theme.Card
			btn.Text = (n.Pinned and "📌 " or "") .. (n.Favorite and "★ " or "") .. (n.Title ~= "" and n.Title or "Untitled")
			btn.TextColor3 = Theme.Text
			btn.Font = (idx == selectedNoteIndex) and Enum.Font.GothamBold or Enum.Font.Gotham
			btn.TextSize = 11
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.TextTruncate = Enum.TextTruncate.AtEnd
			btn.ZIndex = 17
			btn.Parent = notesListPane
			addCorner(btn, 6)
			addPadding(btn, 0, 0, 6, 6)

			trackConn(btn.MouseButton1Click:Connect(function()
				selectedNoteIndex = idx
				renderNotesSidebar()
				loadNoteIntoEditor()
			end))
		end
	end

	local function triggerNoteAutoSave()
		if syncingNoteFields then return end
		local note = getActiveNote()
		if not note then return end

		note.Title = nTitleInput.Text
		note.Category = nCatInput.Text
		note.Tags = nTagsInput.Text
		note.Content = nContentBox.Text
		note.UpdatedAt = os.time()
		nLastModLbl.Text = "Saving..."

		noteDebounceToken += 1
		local tok = noteDebounceToken
		task.delay(0.4, function()
			if noteDebounceToken ~= tok then return end
			local ok = DataManager:PersistNow()
			if ok then
				nLastModLbl.Text = "Saved " .. os.date("%H:%M:%S", note.UpdatedAt)
			elseif Capabilities.HasLocalPersistence then
				nLastModLbl.Text = "Save Failed"
			else
				nLastModLbl.Text = "Session Only"
			end
			renderNotesSidebar()
		end)
	end

	trackConn(nTitleInput:GetPropertyChangedSignal("Text"):Connect(triggerNoteAutoSave))
	trackConn(nCatInput:GetPropertyChangedSignal("Text"):Connect(triggerNoteAutoSave))
	trackConn(nTagsInput:GetPropertyChangedSignal("Text"):Connect(triggerNoteAutoSave))
	trackConn(nContentBox:GetPropertyChangedSignal("Text"):Connect(triggerNoteAutoSave))

	trackConn(nPinBtn.MouseButton1Click:Connect(function()
		local note = getActiveNote()
		if not note then return end
		note.Pinned = not note.Pinned
		nPinBtn.Text = note.Pinned and "Pinned" or "Pin"
		note.UpdatedAt = os.time()
		DataManager:ScheduleSave(false)
		renderNotesSidebar()
	end))

	trackConn(nFavBtn.MouseButton1Click:Connect(function()
		local note = getActiveNote()
		if not note then return end
		note.Favorite = not note.Favorite
		nFavBtn.Text = note.Favorite and "Faved" or "Fav"
		note.UpdatedAt = os.time()
		DataManager:ScheduleSave(false)
		renderNotesSidebar()
	end))

	trackConn(chkAddBtn.MouseButton1Click:Connect(function()
		local note = getActiveNote()
		local txt = string.match(chkInput.Text, "^%s*(.-)%s*$")
		if not note or txt == "" then return end
		note.Checklist = note.Checklist or {}
		table.insert(note.Checklist, { Text = txt, Checked = false })
		chkInput.Text = ""
		note.UpdatedAt = os.time()
		renderChecklist(note)
		DataManager:ScheduleSave(false)
	end))

	trackConn(nCreateBtn.MouseButton1Click:Connect(function()
		local newNote = {
			Id = "NOTE-" .. tostring(os.time()) .. "-" .. tostring(math.random(10, 99)),
			Title = "New Note",
			Category = "General",
			Tags = "",
			Pinned = false,
			Favorite = false,
			UpdatedAt = os.time(),
			Content = "",
			Checklist = {},
		}
		table.insert(DataManager.Data.Notes, 1, newNote)
		selectedNoteIndex = 1
		DataManager:ScheduleSave(false)
		renderNotesSidebar()
		loadNoteIntoEditor()
		notifyToast("Success", "Note Created", "Đã tạo ghi chú mới.")
	end))

	trackConn(nDeleteBtn.MouseButton1Click:Connect(function()
		local note = getActiveNote()
		if not note then return end
		showConfirmModal("Xóa Note", "Xóa ghi chú '" .. (note.Title ~= "" and note.Title or "Untitled") .. "'?", "Xóa", function()
			table.remove(DataManager.Data.Notes, selectedNoteIndex)
			selectedNoteIndex = 1
			DataManager:ScheduleSave(false)
			renderNotesSidebar()
			loadNoteIntoEditor()
			notifyToast("Info", "Deleted", "Đã xóa ghi chú.")
		end)
	end))

	trackConn(nSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
		noteSearch = nSearchBox.Text
		renderNotesSidebar()
	end))

	PageRefreshCallbacks.Notes = function()
		renderNotesSidebar()
		loadNoteIntoEditor()
	end
end

-- ============================================================================
-- 4. JOIN JOB ID MODULE & PAGE
-- ============================================================================
do
	local page = PageFrames.JoinJobId
	makeSectionHeader(page, "Join Job ID", 1)

	local joinCard = makeCard(page, 132, 2)
	addPadding(joinCard, 8, 8, 8, 8)

	local placeInput = makeInput(joinCard, "Place ID (numbers only)", tostring(game.PlaceId or ""), 0.5, -4, 30, 16)
	placeInput.Position = UDim2.new(0, 0, 0, 0)

	local jobIdInput = makeInput(joinCard, "Job ID (Instance GUID)", "", 0.5, 0, 30, 16)
	jobIdInput.Position = UDim2.new(0.5, 2, 0, 0)

	local pasteBtn = makeActionButton(joinCard, "Paste", Theme.CardAlt, Theme.Text, 0.2, -4, 28, 16)
	pasteBtn.Position = UDim2.new(0, 0, 0, 38)

	local copyBtn = makeActionButton(joinCard, "Copy", Theme.CardAlt, Theme.Text, 0.2, -4, 28, 16)
	copyBtn.Position = UDim2.new(0.2, 2, 0, 38)

	local clearBtn = makeActionButton(joinCard, "Clear", Theme.CardAlt, Theme.Text, 0.2, -4, 28, 16)
	clearBtn.Position = UDim2.new(0.4, 2, 0, 38)

	local joinBtn = makeActionButton(joinCard, "Join Server", Theme.Primary, Theme.Text, 0.4, 0, 28, 16)
	joinBtn.Position = UDim2.new(0.6, 2, 0, 38)

	local errLbl = Instance.new("TextLabel")
	errLbl.Size = UDim2.new(1, 0, 0, 28)
	errLbl.Position = UDim2.new(0, 0, 0, 72)
	errLbl.BackgroundTransparency = 1
	errLbl.Text = Capabilities.HasTeleportService and "Sẵn sàng kiểm tra Place ID & Job ID." or "Executor không hỗ trợ TeleportService — có thể sao chép để dùng thủ công."
	errLbl.TextColor3 = Theme.SecondaryText
	errLbl.TextWrapped = true
	errLbl.Font = Enum.Font.Gotham
	errLbl.TextSize = 11
	errLbl.TextXAlignment = Enum.TextXAlignment.Left
	errLbl.ZIndex = 16
	errLbl.Parent = joinCard

	makeSectionHeader(page, "Recent Job ID History", 3)
	local histCard = makeCard(page, 140, 4)
	addPadding(histCard, 8, 8, 8, 8)

	local histScroll = Instance.new("ScrollingFrame")
	histScroll.Size = UDim2.new(1, 0, 1, 0)
	histScroll.BackgroundTransparency = 1
	histScroll.ScrollBarThickness = 2
	histScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	histScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	histScroll.ZIndex = 16
	histScroll.Parent = histCard

	local histLayout = Instance.new("UIListLayout")
	histLayout.Padding = UDim.new(0, 6)
	histLayout.Parent = histScroll

	local renderHistory
	renderHistory = function()
		for _, child in ipairs(histScroll:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
		end

		local list = DataManager.Data.RecentJobIDs
		if #list == 0 then
			local e = Instance.new("TextLabel")
			e.Size = UDim2.new(1, 0, 0, 24)
			e.BackgroundTransparency = 1
			e.Text = "Chưa có lịch sử Job ID."
			e.TextColor3 = Theme.SecondaryText
			e.Font = Enum.Font.Gotham
			e.TextSize = 11
			e.TextXAlignment = Enum.TextXAlignment.Left
			e.ZIndex = 17
			e.Parent = histScroll
			return
		end

		for i, entry in ipairs(list) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 36)
			row.BackgroundColor3 = Theme.Background
			row.BorderSizePixel = 0
			row.ZIndex = 17
			row.Parent = histScroll
			addCorner(row, 6)
			addStroke(row, Theme.Border, 1)

			local info = Instance.new("TextLabel")
			info.Size = UDim2.new(1, -130, 1, 0)
			info.Position = UDim2.new(0, 8, 0, 0)
			info.BackgroundTransparency = 1
			info.Text = "Place: " .. tostring(entry.PlaceId) .. " | Job: " .. tostring(entry.JobId)
			info.TextColor3 = Theme.Text
			info.Font = Enum.Font.Gotham
			info.TextSize = 11
			info.TextXAlignment = Enum.TextXAlignment.Left
			info.TextTruncate = Enum.TextTruncate.AtEnd
			info.ZIndex = 18
			info.Parent = row

			local againBtn = makeActionButton(row, "Join Again", Theme.Primary, Theme.Text, 0, 66, 24, 18)
			againBtn.Position = UDim2.new(1, -120, 0.5, -12)

			local delHistBtn = makeActionButton(row, "Del", Theme.CardAlt, Theme.Error, 0, 44, 24, 18)
			delHistBtn.Position = UDim2.new(1, -50, 0.5, -12)

			trackConn(againBtn.MouseButton1Click:Connect(function()
				placeInput.Text = tostring(entry.PlaceId)
				jobIdInput.Text = tostring(entry.JobId)
				if Capabilities.HasTeleportService then
					showConfirmModal("Join Again", "Vào lại Place " .. tostring(entry.PlaceId) .. " với Job ID " .. tostring(entry.JobId) .. "?", "Join", function()
						local ok, tErr = pcall(function()
							TeleportService:TeleportToPlaceInstance(tonumber(entry.PlaceId), tostring(entry.JobId), LocalPlayer)
						end)
						if not ok then
							errLbl.Text = "Không thể teleport: " .. tostring(tErr) .. " | Place: " .. tostring(entry.PlaceId) .. " | Job: " .. tostring(entry.JobId)
							errLbl.TextColor3 = Theme.Error
							notifyToast("Error", "Teleport Failed", tostring(tErr))
						end
					end)
				else
					safeClipboardWrite("PlaceId: " .. tostring(entry.PlaceId) .. " | JobId: " .. tostring(entry.JobId))
					notifyToast("Warning", "Manual Use", "Đã sao chép Place ID & Job ID để vào thủ công.")
				end
			end))

			trackConn(delHistBtn.MouseButton1Click:Connect(function()
				table.remove(DataManager.Data.RecentJobIDs, i)
				DataManager:ScheduleSave(false)
				renderHistory()
			end))
		end
	end

	local function validateInputs()
		local pRaw = string.match(placeInput.Text, "^%s*(.-)%s*$")
		local jRaw = string.match(jobIdInput.Text, "^%s*(.-)%s*$")
		local pNum = tonumber(pRaw)
		if not pNum or pNum <= 0 or math.floor(pNum) ~= pNum then
			return nil, nil, "Place ID không hợp lệ (phải là số nguyên dương)."
		end
		if jRaw == "" or #jRaw < 6 then
			return nil, nil, "Job ID không hợp lệ (quá ngắn hoặc rỗng)."
		end
		return math.floor(pNum), jRaw, nil
	end

	trackConn(pasteBtn.MouseButton1Click:Connect(function()
		local clip = safeClipboardRead()
		if clip and clip ~= "" then
			jobIdInput.Text = string.match(clip, "^%s*(.-)%s*$")
			notifyToast("Success", "Pasted", "Đã dán từ clipboard.")
		else
			notifyToast("Warning", "Clipboard", "Không đọc được clipboard hoặc đang trống.")
		end
	end))

	trackConn(copyBtn.MouseButton1Click:Connect(function()
		local txt = "PlaceId: " .. placeInput.Text .. " | JobId: " .. jobIdInput.Text
		if safeClipboardWrite(txt) then
			notifyToast("Success", "Copied", "Đã sao chép Place ID & Job ID.")
		else
			notifyToast("Warning", "Clipboard", "Executor không hỗ trợ setclipboard.")
		end
	end))

	trackConn(clearBtn.MouseButton1Click:Connect(function()
		placeInput.Text = ""
		jobIdInput.Text = ""
		errLbl.Text = "Đã xóa ô nhập."
		errLbl.TextColor3 = Theme.SecondaryText
	end))

	trackConn(joinBtn.MouseButton1Click:Connect(function()
		local pId, jId, vErr = validateInputs()
		if vErr then
			errLbl.Text = vErr
			errLbl.TextColor3 = Theme.Error
			notifyToast("Error", "Invalid Input", vErr)
			return
		end

		errLbl.Text = "Hợp lệ — Place: " .. tostring(pId) .. " | Job: " .. jId
		errLbl.TextColor3 = Theme.Success

		table.insert(DataManager.Data.RecentJobIDs, 1, {
			PlaceId = pId,
			JobId = jId,
			Timestamp = os.time(),
		})
		if #DataManager.Data.RecentJobIDs > 15 then
			table.remove(DataManager.Data.RecentJobIDs)
		end
		DataManager:ScheduleSave(false)
		renderHistory()

		if not Capabilities.HasTeleportService then
			local manualMsg = "Executor không hỗ trợ teleport tự động. Manual -> Place ID: " .. tostring(pId) .. " | Job ID: " .. jId
			errLbl.Text = manualMsg
			errLbl.TextColor3 = Theme.Warning
			safeClipboardWrite(manualMsg)
			notifyToast("Warning", "Manual Teleport Required", "Đã sao chép thông tin để dùng thủ công.")
			return
		end

		showConfirmModal("Xác nhận Join Server", "Chuyển sang Place ID " .. tostring(pId) .. "\nJob ID: " .. jId .. "?", "Join Now", function()
			local ok, tErr = pcall(function()
				TeleportService:TeleportToPlaceInstance(pId, jId, LocalPlayer)
			end)
			if not ok then
				local failText = "Teleport thất bại: " .. tostring(tErr) .. " | Place ID: " .. tostring(pId) .. " | Job ID: " .. jId
				errLbl.Text = failText
				errLbl.TextColor3 = Theme.Error
				notifyToast("Error", "Teleport Error", tostring(tErr))
			end
		end)
	end))

	PageRefreshCallbacks.JoinJobId = renderHistory
end

-- ============================================================================
-- 5. TIMER MODULE & PAGE (EFFICIENT HEARTBEAT / TICK WITHOUT BUSY LOOPS)
-- ============================================================================
local TimerClockLabel = nil
local refreshTimerJobSelector = nil

do
	local page = PageFrames.Timer
	makeSectionHeader(page, "Work Timer", 1)

	local timerCard = makeCard(page, 174, 2)
	addPadding(timerCard, 12, 12, 12, 12)

	TimerClockLabel = Instance.new("TextLabel")
	TimerClockLabel.Size = UDim2.new(1, 0, 0, 48)
	TimerClockLabel.Position = UDim2.new(0, 0, 0, 0)
	TimerClockLabel.BackgroundTransparency = 1
	TimerClockLabel.Text = formatDuration(DataManager.Data.TimerData.Elapsed)
	TimerClockLabel.TextColor3 = Theme.Text
	TimerClockLabel.Font = Enum.Font.GothamBold
	TimerClockLabel.TextSize = 32
	TimerClockLabel.ZIndex = 16
	TimerClockLabel.Parent = timerCard

	local jobSelIndex = 1
	local jobSelBtn = makeActionButton(timerCard, "Job: None", Theme.CardAlt, Theme.Accent, 1, 0, 28, 16)
	jobSelBtn.Position = UDim2.new(0, 0, 0, 54)

	refreshTimerJobSelector = function()
		local jobs = DataManager.Data.Jobs
		if #jobs == 0 then
			jobSelBtn.Text = "Job: None (No jobs available)"
			return
		end
		if jobSelIndex < 1 or jobSelIndex > #jobs then
			jobSelIndex = 1
		end
		local cur = jobs[jobSelIndex]
		DataManager.Data.TimerData.SelectedJobId = cur.Id
		jobSelBtn.Text = "Job: " .. cur.Id .. " — " .. cur.CustomerName .. " (" .. formatDuration(cur.TimeSpent) .. ")"
	end

	trackConn(jobSelBtn.MouseButton1Click:Connect(function()
		local jobs = DataManager.Data.Jobs
		if #jobs == 0 then return end
		jobSelIndex = (jobSelIndex % #jobs) + 1
		refreshTimerJobSelector()
		DataManager:ScheduleSave(false)
	end))

	local btnStart = makeActionButton(timerCard, "Start", Theme.Primary, Theme.Text, 0.19, -3, 30, 16)
	btnStart.Position = UDim2.new(0, 0, 0, 96)

	local btnPause = makeActionButton(timerCard, "Pause", Theme.CardAlt, Theme.Text, 0.19, -3, 30, 16)
	btnPause.Position = UDim2.new(0.2, 0, 0, 96)

	local btnResume = makeActionButton(timerCard, "Resume", Theme.CardAlt, Theme.Text, 0.2, -3, 30, 16)
	btnResume.Position = UDim2.new(0.4, 0, 0, 96)

	local btnStop = makeActionButton(timerCard, "Stop & Log", Theme.CardAlt, Theme.Success, 0.2, -3, 30, 16)
	btnStop.Position = UDim2.new(0.6, 0, 0, 96)

	local btnReset = makeActionButton(timerCard, "Reset", Theme.CardAlt, Theme.Error, 0.2, 0, 30, 16)
	btnReset.Position = UDim2.new(0.8, 0, 0, 96)

	trackConn(btnStart.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = true
		DataManager.Data.TimerData.LastTick = os.clock()
		notifyToast("Info", "Timer Started", "Đang đếm thời gian làm việc.")
	end))

	trackConn(btnPause.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = false
		DataManager:ScheduleSave(false)
		notifyToast("Info", "Timer Paused", "Đã tạm dừng timer.")
	end))

	trackConn(btnResume.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = true
		DataManager.Data.TimerData.LastTick = os.clock()
		notifyToast("Info", "Timer Resumed", "Đã tiếp tục timer.")
	end))

	trackConn(btnStop.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = false
		local added = math.floor(tonumber(DataManager.Data.TimerData.Elapsed) or 0)
		local targetId = DataManager.Data.TimerData.SelectedJobId
		if added > 0 and targetId then
			for _, job in ipairs(DataManager.Data.Jobs) do
				if job.Id == targetId then
					job.TimeSpent = (tonumber(job.TimeSpent) or 0) + added
					break
				end
			end
		end
		DataManager.Data.TimerData.Elapsed = 0
		DataManager:ScheduleSave(false)
		TimerClockLabel.Text = formatDuration(0)
		refreshTimerJobSelector()
		notifyToast("Success", "Time Logged", "Đã cộng " .. formatDuration(added) .. " vào job.")
	end))

	trackConn(btnReset.MouseButton1Click:Connect(function()
		DataManager.Data.TimerData.Running = false
		DataManager.Data.TimerData.Elapsed = 0
		TimerClockLabel.Text = formatDuration(0)
		DataManager:ScheduleSave(false)
	end))

	PageRefreshCallbacks.Timer = refreshTimerJobSelector
end

-- Single throttled updater for Timer (updates once per second only when running)
do
	local accum = 0
	trackConn(RunService.Heartbeat:Connect(function(dt)
		if not DataManager.Data.TimerData.Running then
			DataManager.Data.TimerData.LastTick = os.clock()
			return
		end
		local now = os.clock()
		local delta = math.min(dt, math.max(0, now - (DataManager.Data.TimerData.LastTick or now)))
		DataManager.Data.TimerData.LastTick = now
		DataManager.Data.TimerData.Elapsed = (tonumber(DataManager.Data.TimerData.Elapsed) or 0) + delta
		accum += delta
		if accum >= 1 then
			accum -= 1
			if TimerClockLabel and TimerClockLabel.Parent then
				TimerClockLabel.Text = formatDuration(DataManager.Data.TimerData.Elapsed)
			end
		end
	end))
end

-- ============================================================================
-- 6. STATISTICS PAGE (CARDS + SIMPLE BAR CHART)
-- ============================================================================
do
	local page = PageFrames.Statistics
	makeSectionHeader(page, "Statistics", 1)

	local statCard = makeCard(page, 148, 2)
	addPadding(statCard, 8, 8, 8, 8)
	local sGrid = Instance.new("UIGridLayout")
	sGrid.CellSize = UDim2.new(0.32, 0, 0, 38)
	sGrid.CellPadding = UDim2.new(0.02, 0, 0, 6)
	sGrid.Parent = statCard

	local statDefs = {
		"TotalJobs",
		"CompletedJobs",
		"ActiveJobs",
		"TotalEarnings",
		"UnpaidEarnings",
		"PaidEarnings",
		"TotalWorkingHours",
	}
	local statLabels = {}
	for _, k in ipairs(statDefs) do
		local box = Instance.new("Frame")
		box.BackgroundColor3 = Theme.Background
		box.BorderSizePixel = 0
		box.ZIndex = 16
		box.Parent = statCard
		addCorner(box, 6)
		addStroke(box, Theme.Border, 1)

		local nameL = Instance.new("TextLabel")
		nameL.Size = UDim2.new(1, -8, 0, 14)
		nameL.Position = UDim2.new(0, 6, 0, 2)
		nameL.BackgroundTransparency = 1
		nameL.Text = k
		nameL.TextColor3 = Theme.SecondaryText
		nameL.Font = Enum.Font.Gotham
		nameL.TextSize = 9
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.ZIndex = 17
		nameL.Parent = box

		local valL = Instance.new("TextLabel")
		valL.Size = UDim2.new(1, -8, 0, 18)
		valL.Position = UDim2.new(0, 6, 0, 17)
		valL.BackgroundTransparency = 1
		valL.Text = "0"
		valL.TextColor3 = Theme.Text
		valL.Font = Enum.Font.GothamBold
		valL.TextSize = 11
		valL.TextXAlignment = Enum.TextXAlignment.Left
		valL.ZIndex = 17
		valL.Parent = box
		statLabels[k] = valL
	end

	makeSectionHeader(page, "Earnings & Job Breakdown Chart", 3)
	local chartCard = makeCard(page, 126, 4)
	addPadding(chartCard, 10, 10, 10, 10)

	local function makeBarRow(yOffset, labelStr, fillColor)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.32, 0, 0, 24)
		lbl.Position = UDim2.new(0, 0, 0, yOffset)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelStr
		lbl.TextColor3 = Theme.Text
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 16
		lbl.Parent = chartCard

		local track = Instance.new("Frame")
		track.Size = UDim2.new(0.66, 0, 0, 16)
		track.Position = UDim2.new(0.34, 0, 0, yOffset + 4)
		track.BackgroundColor3 = Theme.Background
		track.BorderSizePixel = 0
		track.ZIndex = 16
		track.Parent = chartCard
		addCorner(track, 4)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0.1, 0, 1, 0)
		fill.BackgroundColor3 = fillColor
		fill.BorderSizePixel = 0
		fill.ZIndex = 17
		fill.Parent = track
		addCorner(fill, 4)

		return fill
	end

	local paidBar = makeBarRow(0, "Paid Earnings", Theme.Success)
	local unpaidBar = makeBarRow(34, "Unpaid Earnings", Theme.Warning)
	local compBar = makeBarRow(68, "Completed Ratio", Theme.Primary)

	PageRefreshCallbacks.Statistics = function()
		local s = computeStats()
		statLabels.TotalJobs.Text = tostring(s.TotalJobs)
		statLabels.CompletedJobs.Text = tostring(s.CompletedJobs)
		statLabels.ActiveJobs.Text = tostring(s.ActiveJobs)
		statLabels.TotalEarnings.Text = formatCurrency(s.TotalEarnings, "VND")
		statLabels.UnpaidEarnings.Text = formatCurrency(s.UnpaidEarnings, "VND")
		statLabels.PaidEarnings.Text = formatCurrency(s.PaidEarnings, "VND")
		statLabels.TotalWorkingHours.Text = string.format("%.2f hrs", s.TotalWorkSeconds / 3600)

		local maxEarn = math.max(1, s.TotalEarnings, s.PaidEarnings + s.UnpaidEarnings)
		paidBar.Size = UDim2.new(math.clamp(s.PaidEarnings / maxEarn, 0.03, 1), 0, 1, 0)
		unpaidBar.Size = UDim2.new(math.clamp(s.UnpaidEarnings / maxEarn, 0.03, 1), 0, 1, 0)
		local ratio = s.TotalJobs > 0 and (s.CompletedJobs / s.TotalJobs) or 0
		compBar.Size = UDim2.new(math.clamp(ratio, 0.03, 1), 0, 1, 0)
	end
end

-- ============================================================================
-- 7. QUICK TOOLS PAGE
-- ============================================================================
do
	local page = PageFrames.QuickTools
	makeSectionHeader(page, "Quick Tools", 1)

	-- 1. Calculator & Earnings Calculator
	local calcCard = makeCard(page, 102, 2)
	addPadding(calcCard, 8, 8, 8, 8)

	local cA = makeInput(calcCard, "A / Rate", "50000", 0.24, -4, 28, 16)
	cA.Position = UDim2.new(0, 0, 0, 0)

	local cB = makeInput(calcCard, "B / Qty", "2", 0.24, -4, 28, 16)
	cB.Position = UDim2.new(0.24, 2, 0, 0)

	local cCalcBtn = makeActionButton(calcCard, "Calc & Earn", Theme.Primary, Theme.Text, 0.24, -4, 28, 16)
	cCalcBtn.Position = UDim2.new(0.48, 2, 0, 0)

	local cResLbl = Instance.new("TextLabel")
	cResLbl.Size = UDim2.new(0.28, 0, 0, 28)
	cResLbl.Position = UDim2.new(0.72, 2, 0, 0)
	cResLbl.BackgroundTransparency = 1
	cResLbl.Text = "= 100,000"
	cResLbl.TextColor3 = Theme.Accent
	cResLbl.Font = Enum.Font.GothamBold
	cResLbl.TextSize = 12
	cResLbl.TextXAlignment = Enum.TextXAlignment.Right
	cResLbl.ZIndex = 16
	cResLbl.Parent = calcCard

	-- Time Calculator (minutes + minutes -> HH:MM:SS)
	local tMin1 = makeInput(calcCard, "Mins 1", "45", 0.24, -4, 28, 16)
	tMin1.Position = UDim2.new(0, 0, 0, 36)

	local tMin2 = makeInput(calcCard, "Mins 2", "30", 0.24, -4, 28, 16)
	tMin2.Position = UDim2.new(0.24, 2, 0, 36)

	local tCalcBtn = makeActionButton(calcCard, "Add Time", Theme.CardAlt, Theme.Text, 0.24, -4, 28, 16)
	tCalcBtn.Position = UDim2.new(0.48, 2, 0, 36)

	local tResLbl = Instance.new("TextLabel")
	tResLbl.Size = UDim2.new(0.28, 0, 0, 28)
	tResLbl.Position = UDim2.new(0.72, 2, 0, 36)
	tResLbl.BackgroundTransparency = 1
	tResLbl.Text = "01:15:00"
	tResLbl.TextColor3 = Theme.Text
	tResLbl.Font = Enum.Font.GothamBold
	tResLbl.TextSize = 12
	tResLbl.TextXAlignment = Enum.TextXAlignment.Right
	tResLbl.ZIndex = 16
	tResLbl.Parent = calcCard

	trackConn(cCalcBtn.MouseButton1Click:Connect(function()
		local a = tonumber(cA.Text) or 0
		local b = tonumber(cB.Text) or 0
		cResLbl.Text = "= " .. formatCurrency(a * b, "")
	end))

	trackConn(tCalcBtn.MouseButton1Click:Connect(function()
		local m1 = tonumber(tMin1.Text) or 0
		local m2 = tonumber(tMin2.Text) or 0
		tResLbl.Text = formatDuration((m1 + m2) * 60)
	end))

	-- 2. Quick Copy & Job Templates
	local toolsCard = makeCard(page, 114, 3)
	addPadding(toolsCard, 8, 8, 8, 8)

	local copyUserBtn = makeActionButton(toolsCard, "Copy My Username", Theme.CardAlt, Theme.Text, 0.49, -2, 28, 16)
	copyUserBtn.Position = UDim2.new(0, 0, 0, 0)

	local copyJobIdBtn = makeActionButton(toolsCard, "Copy Server JobId", Theme.CardAlt, Theme.Text, 0.49, -2, 28, 16)
	copyJobIdBtn.Position = UDim2.new(0.51, 0, 0, 0)

	local tplFarmingBtn = makeActionButton(toolsCard, "+ Template: Farming Job", Theme.Primary, Theme.Text, 0.49, -2, 28, 16)
	tplFarmingBtn.Position = UDim2.new(0, 0, 0, 36)

	local tplCarryBtn = makeActionButton(toolsCard, "+ Template: Carry / Raid", Theme.Primary, Theme.Text, 0.49, -2, 28, 16)
	tplCarryBtn.Position = UDim2.new(0.51, 0, 0, 36)

	trackConn(copyUserBtn.MouseButton1Click:Connect(function()
		if safeClipboardWrite(LocalPlayer.Name) then
			notifyToast("Success", "Username Copied", LocalPlayer.Name)
		else
			notifyToast("Warning", "Clipboard", "Username: " .. LocalPlayer.Name)
		end
	end))

	trackConn(copyJobIdBtn.MouseButton1Click:Connect(function()
		local jid = tostring(game.JobId or "")
		if safeClipboardWrite(jid) then
			notifyToast("Success", "Job ID Copied", jid ~= "" and jid or "Studio / Local")
		else
			notifyToast("Warning", "Clipboard", "Không hỗ trợ setclipboard.")
		end
	end))

	local function createFromTemplate(gameStr, descStr, priceVal)
		table.insert(DataManager.Data.Jobs, 1, {
			Id = "JOB-" .. tostring(math.random(1050, 9999)),
			CustomerName = "Template Customer",
			RobloxUsername = "PlayerTarget",
			UserId = "",
			GameName = gameStr,
			Description = descStr,
			Price = priceVal,
			Currency = "VND",
			Deadline = "2026-12-12",
			JobId = tostring(game.JobId or ""),
			PrivateNotes = "Tạo từ Quick Tools Template.",
			Status = "Pending",
			Paid = false,
			Favorite = false,
			TimeSpent = 0,
			CreatedAt = os.time(),
		})
		DataManager:ScheduleSave(false)
		notifyToast("Success", "Template Added", "Đã thêm job mẫu vào Job Manager.")
	end

	trackConn(tplFarmingBtn.MouseButton1Click:Connect(function()
		createFromTemplate("Farming Service", "Cày cấp / tài nguyên theo đơn", 40000)
	end))

	trackConn(tplCarryBtn.MouseButton1Click:Connect(function()
		createFromTemplate("Raid / Carry Service", "Hỗ trợ đánh boss / vượt ải", 30000)
	end))

	-- 3. Quick Checklist
	makeSectionHeader(page, "Quick Checklist", 4)
	local qChkCard = makeCard(page, 94, 5)
	addPadding(qChkCard, 8, 8, 8, 8)
	local qChkLayout = Instance.new("UIListLayout")
	qChkLayout.Padding = UDim.new(0, 4)
	qChkLayout.Parent = qChkCard

	local quickItems = {
		"Xác nhận yêu cầu khách trước khi bắt đầu",
		"Kiểm tra đúng server / Job ID",
		"Chụp màn hình nghiệm thu khi hoàn tất",
	}
	for _, qTxt in ipairs(quickItems) do
		local done = false
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundColor3 = Theme.Background
		row.Text = "[ ] " .. qTxt
		row.TextColor3 = Theme.Text
		row.Font = Enum.Font.Gotham
		row.TextSize = 11
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.ZIndex = 16
		row.Parent = qChkCard
		addCorner(row, 4)
		addPadding(row, 0, 0, 6, 6)

		trackConn(row.MouseButton1Click:Connect(function()
			done = not done
			row.Text = (done and "[x] " or "[ ] ") .. qTxt
			row.TextColor3 = done and Theme.SecondaryText or Theme.Text
		end))
	end
end

-- ============================================================================
-- 8. SETTINGS MODULE & PAGE (SCALE, TOGGLE, COMPACT, TRANSPARENCY, JSON)
-- ============================================================================
local applySettingsToUI = nil

do
	local page = PageFrames.Settings
	makeSectionHeader(page, "Settings (Shortcut: RightControl)", 1)

	local scaleCard = makeCard(page, 110, 2)
	addPadding(scaleCard, 8, 8, 8, 8)

	local bSmall = makeActionButton(scaleCard, "Small (85%)", Theme.CardAlt, Theme.Text, 0.24, -4, 28, 16)
	bSmall.Position = UDim2.new(0, 0, 0, 0)

	local bMed = makeActionButton(scaleCard, "Medium (100%)", Theme.Primary, Theme.Text, 0.26, -4, 28, 16)
	bMed.Position = UDim2.new(0.24, 2, 0, 0)

	local bLarge = makeActionButton(scaleCard, "Large (115%)", Theme.CardAlt, Theme.Text, 0.24, -4, 28, 16)
	bLarge.Position = UDim2.new(0.5, 2, 0, 0)

	local customScaleInput = makeInput(scaleCard, "70-130%", tostring(DataManager.Data.Settings.ScalePercent), 0.26, 0, 28, 16)
	customScaleInput.Position = UDim2.new(0.74, 2, 0, 0)

	local applyCustomBtn = makeActionButton(scaleCard, "Apply Custom Scale (70% - 130%)", Theme.CardAlt, Theme.Accent, 1, 0, 28, 16)
	applyCustomBtn.Position = UDim2.new(0, 0, 0, 36)

	local transpInput = makeInput(scaleCard, "Transparency (0 to 0.35)", tostring(DataManager.Data.Settings.Transparency), 0.65, -4, 28, 16)
	transpInput.Position = UDim2.new(0, 0, 0, 70)

	local applyTranspBtn = makeActionButton(scaleCard, "Set Transparency", Theme.CardAlt, Theme.Text, 0.35, 0, 28, 16)
	applyTranspBtn.Position = UDim2.new(0.65, 2, 0, 70)

	local togglesCard = makeCard(page, 114, 3)
	addPadding(togglesCard, 8, 8, 8, 8)

	local tCompact = makeActionButton(togglesCard, "Compact Mode: OFF", Theme.CardAlt, Theme.Text, 0.49, -2, 28, 16)
	tCompact.Position = UDim2.new(0, 0, 0, 0)

	local tAnim = makeActionButton(togglesCard, "Animations: ON", Theme.CardAlt, Theme.Text, 0.49, -2, 28, 16)
	tAnim.Position = UDim2.new(0.51, 0, 0, 0)

	local tNotif = makeActionButton(togglesCard, "Notifications: ON", Theme.CardAlt, Theme.Text, 0.49, -2, 28, 16)
	tNotif.Position = UDim2.new(0, 0, 0, 36)

	local tExport = makeActionButton(togglesCard, "Export JSON", Theme.CardAlt, Theme.Accent, 0.49, -2, 28, 16)
	tExport.Position = UDim2.new(0.51, 0, 0, 36)

	local bResetSet = makeActionButton(togglesCard, "Reset Settings", Theme.CardAlt, Theme.Warning, 0.49, -2, 28, 16)
	bResetSet.Position = UDim2.new(0, 0, 0, 72)

	local bResetAll = makeActionButton(togglesCard, "Reset All Data", Theme.CardAlt, Theme.Error, 0.49, -2, 28, 16)
	bResetAll.Position = UDim2.new(0.51, 0, 0, 72)

	applySettingsToUI = function()
		local st = DataManager.Data.Settings
		local pct = math.clamp(tonumber(st.ScalePercent) or 100, 70, 130)
		st.ScalePercent = pct
		if uiVisible then
			UIScaleObj.Scale = pct / 100
		end
		customScaleInput.Text = tostring(pct)

		local tr = math.clamp(tonumber(st.Transparency) or 0, 0, 0.35)
		st.Transparency = tr
		transpInput.Text = tostring(tr)
		MainHolder.BackgroundTransparency = tr
		SidebarFrame.BackgroundTransparency = tr
		ContentArea.BackgroundTransparency = tr

		tCompact.Text = "Compact Mode: " .. (st.CompactMode and "ON" or "OFF")
		tAnim.Text = "Animations: " .. (st.EnableAnimations and "ON" or "OFF")
		tNotif.Text = "Notifications: " .. (st.EnableNotifications and "ON" or "OFF")

		if st.CompactMode then
			MainHolder.Size = UDim2.new(0, 560, 0, 360)
		else
			MainHolder.Size = UDim2.new(0, DEFAULT_WINDOW_SIZE.X, 0, DEFAULT_WINDOW_SIZE.Y)
		end
	end

	trackConn(bSmall.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.ScaleMode = "Small"
		DataManager.Data.Settings.ScalePercent = 85
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(bMed.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.ScaleMode = "Medium"
		DataManager.Data.Settings.ScalePercent = 100
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(bLarge.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.ScaleMode = "Large"
		DataManager.Data.Settings.ScalePercent = 115
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(applyCustomBtn.MouseButton1Click:Connect(function()
		local val = tonumber(customScaleInput.Text)
		if not val then
			notifyToast("Error", "Invalid Scale", "Nhập số từ 70 đến 130.")
			return
		end
		DataManager.Data.Settings.ScaleMode = "Custom"
		DataManager.Data.Settings.ScalePercent = math.clamp(val, 70, 130)
		applySettingsToUI()
		DataManager:ScheduleSave(true)
		notifyToast("Success", "Scale Updated", tostring(DataManager.Data.Settings.ScalePercent) .. "%")
	end))

	trackConn(applyTranspBtn.MouseButton1Click:Connect(function()
		local val = tonumber(transpInput.Text)
		if val == nil then
			notifyToast("Error", "Invalid Value", "Nhập số từ 0 đến 0.35.")
			return
		end
		DataManager.Data.Settings.Transparency = math.clamp(val, 0, 0.35)
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(tCompact.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.CompactMode = not DataManager.Data.Settings.CompactMode
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(tAnim.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.EnableAnimations = not DataManager.Data.Settings.EnableAnimations
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(tNotif.MouseButton1Click:Connect(function()
		DataManager.Data.Settings.EnableNotifications = not DataManager.Data.Settings.EnableNotifications
		applySettingsToUI()
		DataManager:ScheduleSave(true)
	end))

	trackConn(tExport.MouseButton1Click:Connect(function()
		local exported = DataManager:ExportJSON()
		if exported and safeClipboardWrite(exported) then
			notifyToast("Success", "JSON Exported", "Đã sao chép JSON dữ liệu vào clipboard.")
		else
			notifyToast("Warning", "Export Info", "Không thể ghi clipboard trên executor này.")
		end
	end))

	trackConn(bResetSet.MouseButton1Click:Connect(function()
		DataManager.Data.Settings = createDefaultData().Settings
		applySettingsToUI()
		DataManager:ScheduleSave(true)
		notifyToast("Info", "Settings Reset", "Đã khôi phục cài đặt mặc định.")
	end))

	trackConn(bResetAll.MouseButton1Click:Connect(function()
		showConfirmModal("Reset All Data", "Xóa toàn bộ Jobs, Notes, Timer, History và cài đặt?", "Reset All", function()
			DataManager:ResetAllData()
			applySettingsToUI()
			if PageRefreshCallbacks[currentPageKey] then
				PageRefreshCallbacks[currentPageKey]()
			end
			notifyToast("Warning", "Data Reset", "Đã đặt lại toàn bộ dữ liệu.")
		end)
	end))

	PageRefreshCallbacks.Settings = applySettingsToUI
end

-- ============================================================================
-- KEYBOARD SHORTCUT (RightControl) & CLEAN DESTROY
-- ============================================================================
trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.RightControl then
		setUIVisibility(not uiVisible)
	end
end))

trackConn(CloseButton.MouseButton1Click:Connect(function()
	showConfirmModal("Đóng MinZ Note", "Đóng giao diện và dọn dẹp kết nối?", "Đóng", function()
		DataManager._destroyed = true
		DataManager.Data.TimerData.Running = false
		if Capabilities.HasLocalPersistence then
			DataManager:PersistNow()
		end
		for _, conn in ipairs(AllConnections) do
			if conn and conn.Connected then
				pcall(function() conn:Disconnect() end)
			end
		end
		table.clear(AllConnections)
		ScreenGui:Destroy()
	end)
end))

-- ============================================================================
-- INITIALIZE STARTUP STATE
-- ============================================================================
if applySettingsToUI then
	applySettingsToUI()
end
switchPage(DataManager.Data.Settings.LastPage or "Dashboard")
