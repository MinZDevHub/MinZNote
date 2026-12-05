--[[
  MINZ NOTE v1.0.0 — By MinZ  (bản cho Delta / executor)
  Dán toàn bộ script vào Delta rồi Execute. Chạy lại script sẽ thay UI cũ.
  - UI đặt trong gethui()/CoreGui (nếu có), không thì PlayerGui.
  - Lưu dữ liệu bằng file: workspace/MinZNote/data_<UserId>.json (writefile/readfile).
  - Copy dùng setclipboard nếu Delta hỗ trợ, không thì hiện hộp chọn sẵn để tự copy.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local function pickParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok and cg then
		local t = Instance.new("ScreenGui")
		local ok2 = pcall(function() t.Parent = cg end)
		t:Destroy()
		if ok2 then return cg end
	end
	return PlayerGui
end
local GUI_PARENT = pickParent()
for _, root in ipairs({ GUI_PARENT, PlayerGui }) do
	pcall(function() local o = root:FindFirstChild("MinZNote"); if o then o:Destroy() end end)
end

local CFG = { Version = "1.0.0", W = 680, H = 430, CW = 620, CH = 400, SB = 132, SBC = 44 }

local C = {
	bg = Color3.fromRGB(13, 11, 20), side = Color3.fromRGB(20, 17, 31), card = Color3.fromRGB(29, 24, 42),
	sec = Color3.fromRGB(37, 31, 52), primary = Color3.fromRGB(135, 85, 232), accent = Color3.fromRGB(167, 139, 250),
	text = Color3.fromRGB(245, 243, 250), muted = Color3.fromRGB(169, 162, 184), border = Color3.fromRGB(48, 40, 63),
	ok = Color3.fromRGB(94, 196, 138), warn = Color3.fromRGB(224, 175, 90), err = Color3.fromRGB(224, 98, 108),
}
local F = { Reg = Enum.Font.SourceSans, Semi = Enum.Font.SourceSansSemibold, Bold = Enum.Font.SourceSansBold }

local STATUS = {
	pending = { "Chờ xử lý", C.warn }, active = { "Đang làm", C.accent }, paused = { "Tạm dừng", C.muted },
	done = { "Hoàn thành", C.ok }, cancelled = { "Đã hủy", C.err },
}
local STATUS_ORDER = { "pending", "active", "paused", "done", "cancelled" }
local CURRENCIES = { "VND", "USD", "Robux" }
local CATEGORIES = { "Chung", "Công việc", "Khách hàng", "Ý tưởng", "Khác" }
local PAGES = {
	{ "home", "Trang chủ", "🏠" }, { "jobs", "Đơn hàng", "📋" }, { "notes", "Ghi chú", "📝" }, { "join", "Join Job ID", "🔗" },
	{ "timer", "Timer", "⏱" }, { "stats", "Thống kê", "📊" }, { "tools", "Tiện ích", "🧰" }, { "settings", "Cài đặt", "⚙" },
}

--========================== STATE ==========================
local D = {
	jobs = {}, notes = {}, history = {}, quick = { note = "", checklist = {} }, totalSeconds = 0,
	settings = { scale = 1, compact = false, sidebar = false, anim = true, notif = true, transp = 0 },
}
local S = D.settings
local DEFAULT_SETTINGS = { scale = 1, compact = false, sidebar = false, anim = true, notif = true, transp = 0 }

local notify, setStatus, invalidate, showPage, updateTimerUI, gui, win
local conns = {}

local function fmtTime(s) s = math.max(0, math.floor(s)); return string.format("%02d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60) end
local function fmtDate(t) return os.date("%d/%m/%Y %H:%M", t or os.time()) end
local function fmtNum(n)
	n = tonumber(n) or 0
	local i = math.floor(n); local frac = n - i
	local s = tostring(i):reverse()
	s = s:gsub("(%d%d%d)", "%1,")
	s = s:reverse():gsub("^,", "")
	if frac > 0.004 then s ..= string.format(".%02d", math.min(99, math.floor(frac * 100 + 0.5))) end
	return s
end
local function esc(s) s = tostring(s or ""); s = s:gsub("&", "&amp;"); s = s:gsub("<", "&lt;"); s = s:gsub(">", "&gt;"); return s end
local function uid() return HttpService:GenerateGUID(false) end
local function findJob(id) for _, j in ipairs(D.jobs) do if j.id == id then return j end end end
local function findNote(id) for _, n in ipairs(D.notes) do if n.id == id then return n end end end

--========================== PERSISTENCE ==========================
local hasFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local DIR = "MinZNote"
local FILE = DIR .. "/data_" .. LocalPlayer.UserId .. ".json"
local persistent = hasFS
local loadMsg
if hasFS and type(makefolder) == "function" then
	pcall(function() if not (type(isfolder) == "function" and isfolder(DIR)) then makefolder(DIR) end end)
end

local function mergeLoaded(r)
	if type(r) ~= "table" then return end
	for _, k in ipairs({ "jobs", "notes", "history" }) do if type(r[k]) == "table" then D[k] = r[k] end end
	if type(r.quick) == "table" then
		D.quick.note = type(r.quick.note) == "string" and r.quick.note or ""
		if type(r.quick.checklist) == "table" then D.quick.checklist = r.quick.checklist end
	end
	if type(r.totalSeconds) == "number" then D.totalSeconds = r.totalSeconds end
	if type(r.settings) == "table" then
		for k, v in pairs(DEFAULT_SETTINGS) do if type(r.settings[k]) == type(v) then S[k] = r.settings[k] end end
	end
	S.scale = math.clamp(S.scale, 0.7, 1.3); S.transp = math.clamp(S.transp, 0, 0.4)
end

if hasFS then
	local ok, raw = pcall(function() if isfile(FILE) then return readfile(FILE) end end)
	if ok and raw and raw ~= "" then
		local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
		if ok2 and type(data) == "table" then
			mergeLoaded(data); loadMsg = "Đã tải dữ liệu đã lưu"
		else
			persistent = false -- file lỗi: không ghi đè
			loadMsg = "File dữ liệu bị lỗi — tạm tắt lưu file để tránh mất dữ liệu"
		end
	end
end

local dirty, token, lastSent = false, 0, 0
local function flush()
	if not dirty then return end
	dirty = false; lastSent = os.clock()
	if persistent then
		setStatus("● Đang lưu...", C.warn)
		local ok = pcall(function() writefile(FILE, HttpService:JSONEncode(D)) end)
		if ok then setStatus("● Đã lưu", C.ok) else setStatus("● Lưu thất bại", C.err); notify("error", "Không ghi được file dữ liệu") end
	else
		setStatus("● Chỉ lưu trong phiên", C.muted)
	end
end
local function markDirty()
	dirty = true; token += 1
	local my = token
	setStatus(persistent and "● Chưa lưu..." or "● Chỉ lưu trong phiên", persistent and C.warn or C.muted)
	task.delay(math.max(1.2, 3 - (os.clock() - lastSent)), function() if my == token then flush() end end)
end

--========================== REFRESH INFRA ==========================
local pageRefresh, stale, currentPage, resetHooks = {}, {}, nil, {}
local function runRefresh(n) if stale[n] and pageRefresh[n] then stale[n] = false; pageRefresh[n]() end end
invalidate = function()
	for n in pairs(pageRefresh) do stale[n] = true end
	if currentPage then runRefresh(currentPage) end
end

--========================== UI BUILDERS ==========================
local function tw(o, props, t)
	if not S.anim then for k, v in pairs(props) do o[k] = v end return end
	TweenService:Create(o, TweenInfo.new(t or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local function New(class, props, kids)
	local o = Instance.new(class); local parent
	for k, v in pairs(props or {}) do if k == "Parent" then parent = v else o[k] = v end end
	for _, c in ipairs(kids or {}) do c.Parent = o end
	o.Parent = parent
	return o
end
local function Corner(r) return New("UICorner", { CornerRadius = UDim.new(0, r or 8) }) end
local function Stroke(c, t) return New("UIStroke", { Color = c or C.border, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
local function Pad(t, r, b, l)
	return New("UIPadding", { PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r or t), PaddingBottom = UDim.new(0, b or t), PaddingLeft = UDim.new(0, l or r or t) })
end
local function VList(parent, gap) return New("UIListLayout", { Parent = parent, Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder }) end
local function HList(parent, gap)
	return New("UIListLayout", { Parent = parent, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, gap or 6), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder })
end
local function Frame(parent, size, color)
	local f = New("Frame", { Parent = parent, Size = size, BorderSizePixel = 0 })
	if color then f.BackgroundColor3 = color else f.BackgroundTransparency = 1 end
	return f
end
local function Card(parent, size) local f = Frame(parent, size, C.card); Corner(10).Parent = f; Stroke().Parent = f; return f end
local function Text(parent, text, size, color, font, props)
	local l = New("TextLabel", { Parent = parent, BackgroundTransparency = 1, Text = text, TextSize = size or 14, TextColor3 = color or C.text, Font = font or F.Reg,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, (size or 14) + 6), BorderSizePixel = 0 })
	if props then for k, v in pairs(props) do l[k] = v end end
	return l
end
local function Scroll(parent, size)
	local s = New("ScrollingFrame", { Parent = parent, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.primary, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y })
	local l = VList(s, 6)
	New("UIPadding", { Parent = s, PaddingRight = UDim.new(0, 6) })
	return s, l
end
local function clear(f) for _, c in ipairs(f:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end end
local function Btn(parent, text, kind, w, h, cb)
	local base = kind == "primary" and C.primary or kind == "danger" and C.err or kind == "ghost" and C.card or C.sec
	local hov = base:Lerp(Color3.new(1, 1, 1), 0.1)
	local b = New("TextButton", { Parent = parent, AutoButtonColor = false, BackgroundColor3 = base, Size = UDim2.fromOffset(w, h), Text = text,
		TextColor3 = C.text, TextSize = 14, Font = F.Semi, BorderSizePixel = 0 }, { Corner(8) })
	if kind == "ghost" then Stroke(C.primary).Parent = b end
	b.MouseEnter:Connect(function() tw(b, { BackgroundColor3 = hov }, 0.12) end)
	b.MouseLeave:Connect(function() tw(b, { BackgroundColor3 = base }, 0.12) end)
	if cb then b.Activated:Connect(cb) end
	return b
end
local function Input(parent, ph, size, multi)
	local box = New("TextBox", { Parent = parent, Size = size, BackgroundColor3 = C.sec, BorderSizePixel = 0, PlaceholderText = ph, PlaceholderColor3 = C.muted,
		Text = "", TextColor3 = C.text, TextSize = 14, Font = F.Reg, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center, MultiLine = multi == true, TextWrapped = multi == true },
		{ Corner(8), Pad(multi and 6 or 0, 8) })
	local st = Stroke(C.border); st.Parent = box
	box.Focused:Connect(function() st.Color = C.primary end)
	box.FocusLost:Connect(function() st.Color = C.border end)
	return box
end
local function Chip(parent, text, color)
	return New("TextLabel", { Parent = parent, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), BackgroundColor3 = color, BackgroundTransparency = 0.82,
		Text = text, TextColor3 = color, TextSize = 12, Font = F.Semi, BorderSizePixel = 0 }, { Corner(9), Pad(0, 8) })
end
local function Toggle(parent, value, cb)
	local v = value
	local t = New("TextButton", { Parent = parent, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, 22), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0), BackgroundColor3 = v and C.primary or C.sec, BorderSizePixel = 0 }, { Corner(11) })
	local k = New("Frame", { Parent = t, Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, v and 21 or 3, 0.5, 0), BackgroundColor3 = C.text, BorderSizePixel = 0 }, { Corner(8) })
	local function set(x) v = x; tw(t, { BackgroundColor3 = v and C.primary or C.sec }, 0.12); tw(k, { Position = UDim2.new(0, v and 21 or 3, 0.5, 0) }, 0.12) end
	t.Activated:Connect(function() set(not v); cb(v) end)
	return set
end
local function Slider(parent, min, max, value, cb)
	local track = New("Frame", { Parent = parent, Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = C.sec, BorderSizePixel = 0 }, { Corner(4) })
	local fill = New("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.primary, BorderSizePixel = 0 }, { Corner(4) })
	local knob = New("Frame", { Parent = track, Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, { Corner(8) })
	local obj = {}
	function obj.set(v, fire)
		v = math.clamp(v, min, max)
		local a = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1); knob.Position = UDim2.fromScale(a, 0.5)
		if fire then cb(v) end
	end
	local function upd(x) obj.set(min + math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1) * (max - min), true) end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			upd(i.Position.X)
			local mv = UIS.InputChanged:Connect(function(m)
				if m.UserInputType == Enum.UserInputType.MouseMovement or m.UserInputType == Enum.UserInputType.Touch then upd(m.Position.X) end
			end)
			local ec; ec = i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then mv:Disconnect(); ec:Disconnect() end
			end)
		end
	end)
	obj.set(value, false)
	return obj
end

--========================== ROOT GUI / WINDOW ==========================
gui = New("ScreenGui", { Name = "MinZNote", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100, Parent = GUI_PARENT })
local curSize = S.compact and Vector2.new(CFG.CW, CFG.CH) or Vector2.new(CFG.W, CFG.H)
win = New("CanvasGroup", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(curSize.X, curSize.Y),
	BackgroundColor3 = C.bg, GroupTransparency = 1, Visible = false, BorderSizePixel = 0, Parent = gui }, { Corner(14), Stroke(C.border) })
local uiScale = New("UIScale", { Parent = win })

-- Title bar
local titlebar = Frame(win, UDim2.new(1, 0, 0, 40), C.side)
Frame(titlebar, UDim2.new(1, 0, 0, 1), C.border).Position = UDim2.new(0, 0, 1, -1)
local menuBtn = Btn(titlebar, "☰", "sec", 28, 28, nil); menuBtn.Position = UDim2.fromOffset(8, 6); menuBtn.BackgroundTransparency = 1
local logo = New("TextLabel", { Parent = titlebar, Position = UDim2.fromOffset(42, 7), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.primary, Text = "M",
	TextColor3 = C.text, TextSize = 18, Font = F.Bold, BorderSizePixel = 0 }, { Corner(7) })
Text(titlebar, "MinZ Note", 19, C.text, F.Semi, { Position = UDim2.fromOffset(76, 0), Size = UDim2.new(0, 120, 1, 0) })
local statusLabel = Text(titlebar, "", 13, C.muted, F.Reg, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -78, 0.5, 0), Size = UDim2.fromOffset(220, 18), TextXAlignment = Enum.TextXAlignment.Right })
local minBtn = Btn(titlebar, "–", "sec", 28, 28, nil); minBtn.Position = UDim2.new(1, -70, 0, 6); minBtn.BackgroundTransparency = 1
local closeBtn = Btn(titlebar, "✕", "sec", 28, 28, nil); closeBtn.Position = UDim2.new(1, -36, 0, 6); closeBtn.BackgroundTransparency = 1
setStatus = function(t, col) statusLabel.Text = t; statusLabel.TextColor3 = col or C.muted end

-- Body
local body = Frame(win, UDim2.new(1, 0, 1, -40)); body.Position = UDim2.fromOffset(0, 40)
local sidebar = Frame(body, UDim2.new(0, CFG.SB, 1, -26), C.side)
local sbList = Frame(sidebar, UDim2.fromScale(1, 1)); VList(sbList, 4); Pad(8, 4).Parent = sbList
local content = Frame(body, UDim2.new(1, -CFG.SB, 1, -26)); content.Position = UDim2.fromOffset(CFG.SB, 0); content.ClipsDescendants = true
local footer = Frame(body, UDim2.new(1, 0, 0, 26), C.side); footer.AnchorPoint = Vector2.new(0, 1); footer.Position = UDim2.fromScale(0, 1)
Frame(footer, UDim2.new(1, 0, 0, 1), C.border)
Text(footer, "MinZ Note v" .. CFG.Version .. "  ·  By MinZ", 13, C.accent, F.Reg, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 220, 1, 0) })
Text(footer, "Manage Your Jobs. Keep Everything Organized.", 13, C.muted, F.Reg, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 0), Size = UDim2.new(0, 300, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })

-- Pages + nav
local pages, nav = {}, {}
for _, pg in ipairs(PAGES) do
	local p = Frame(content, UDim2.fromScale(1, 1)); p.Visible = false; Pad(10).Parent = p; pages[pg[1]] = p
end
local function navStyle()
	for name, n in pairs(nav) do
		local sel = name == currentPage
		n.b.BackgroundColor3 = sel and C.primary or C.sec
		n.b.BackgroundTransparency = sel and 0 or 1
		n.ic.TextColor3 = sel and C.text or C.muted; n.lb.TextColor3 = sel and C.text or C.muted
	end
end
showPage = function(name)
	if currentPage == name or not pages[name] then return end
	if currentPage then pages[currentPage].Visible = false end
	currentPage = name
	local p = pages[name]
	p.Visible = true; p.Position = UDim2.fromOffset(0, 10)
	tw(p, { Position = UDim2.fromOffset(0, 0) }, 0.18)
	navStyle(); runRefresh(name)
end
for i, pg in ipairs(PAGES) do
	local name = pg[1]
	local b = New("TextButton", { Parent = sbList, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.sec, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", LayoutOrder = i, BorderSizePixel = 0 }, { Corner(8) })
	local ic = Text(b, pg[3], 16, C.muted, F.Reg, { Size = UDim2.new(0, 36, 1, 0), TextXAlignment = Enum.TextXAlignment.Center })
	local lb = Text(b, pg[2], 15, C.muted, F.Semi, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -40, 1, 0) })
	nav[name] = { b = b, ic = ic, lb = lb }
	b.MouseEnter:Connect(function() if currentPage ~= name then b.BackgroundColor3 = C.sec; tw(b, { BackgroundTransparency = 0 }, 0.1) end end)
	b.MouseLeave:Connect(function() if currentPage ~= name then tw(b, { BackgroundTransparency = 1 }, 0.1) end end)
	b.Activated:Connect(function() showPage(name) end)
end

-- Overlay layers
local modalLayer = New("Frame", { Parent = win, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, Active = true, ZIndex = 50, BorderSizePixel = 0 })
local modalBox
local notifHolder = New("Frame", { Parent = win, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 48), Size = UDim2.fromOffset(250, 200), BackgroundTransparency = 1, ZIndex = 60 })
VList(notifHolder, 6)

notify = function(kind, text)
	if not S.notif and kind ~= "error" then return end
	local col = ({ success = C.ok, error = C.err, warn = C.warn, info = C.accent })[kind] or C.accent
	local ic = ({ success = "✔", error = "✖", warn = "⚠", info = "ℹ" })[kind] or "ℹ"
	local kids = notifHolder:GetChildren()
	local count = 0
	for _, k in ipairs(kids) do if k:IsA("CanvasGroup") then count += 1 end end
	if count >= 4 then for _, k in ipairs(kids) do if k:IsA("CanvasGroup") then k:Destroy(); break end end end
	local n = New("CanvasGroup", { Parent = notifHolder, Size = UDim2.fromOffset(250, 34), BackgroundColor3 = C.card, GroupTransparency = 1, ZIndex = 60, BorderSizePixel = 0 }, { Corner(8), Stroke(col) })
	Text(n, ic, 15, col, F.Bold, { Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 22, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 61 })
	Text(n, text, 14, C.text, F.Reg, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -38, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 61 })
	tw(n, { GroupTransparency = 0 }, 0.15)
	task.delay(3, function()
		if n.Parent then tw(n, { GroupTransparency = 1 }, 0.2); task.delay(0.25, function() n:Destroy() end) end
	end)
end

--========================== MODALS ==========================
local function closeModal()
	if modalBox then modalBox:Destroy(); modalBox = nil end
	modalLayer.Visible = false
end
local function openModal(w, h)
	if modalBox then modalBox:Destroy() end
	modalLayer.Visible = true; modalLayer.BackgroundTransparency = 1
	tw(modalLayer, { BackgroundTransparency = 0.45 }, 0.15)
	modalBox = New("Frame", { Parent = modalLayer, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 8), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.card, ZIndex = 51, BorderSizePixel = 0 }, { Corner(12), Stroke(C.border) })
	tw(modalBox, { Position = UDim2.fromScale(0.5, 0.5) }, 0.18)
	return modalBox
end
local function confirm(title, msg, yes, cb, danger)
	local b = openModal(340, 150)
	Text(b, title, 17, C.text, F.Semi, { Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 22) })
	Text(b, msg, 14, C.muted, F.Reg, { Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 60), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	Btn(b, "Hủy", "sec", 90, 30, closeModal).Position = UDim2.new(1, -196, 1, -42)
	Btn(b, yes, danger and "danger" or "primary", 90, 30, function() closeModal(); cb() end).Position = UDim2.new(1, -104, 1, -42)
end
-- Roblox không cho script ghi clipboard -> hiện hộp chọn sẵn nội dung để người dùng Ctrl+C / chạm giữ.
local function copyText(text, title)
	text = tostring(text or "")
	if text == "" then notify("warn", "Không có nội dung để sao chép"); return end
	local clip = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard) or nil
	if clip and pcall(clip, text) then notify("success", "Đã sao chép vào clipboard"); return end
	local b = openModal(380, 210)
	Text(b, title or "Sao chép", 17, C.text, F.Semi, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 22) })
	Text(b, "Executor không hỗ trợ clipboard. Nội dung đã chọn sẵn — chạm giữ → Sao chép.", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 32), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local box = Input(b, "", UDim2.new(1, -28, 0, 90), true); box.Position = UDim2.fromOffset(14, 70); box.Text = text
	Btn(b, "Đóng", "primary", 90, 30, closeModal).Position = UDim2.new(1, -104, 1, -42)
	task.defer(function() box:CaptureFocus(); box.CursorPosition = #text + 1; box.SelectionStart = 1 end)
end

local function Form(title, fields, init, validate, onSave)
	local b = openModal(470, 372)
	Text(b, title, 17, C.text, F.Semi, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 22) })
	local sc, lay = Scroll(b, UDim2.new(1, -20, 1, -92)); sc.Position = UDim2.fromOffset(10, 38)
	lay.FillDirection = Enum.FillDirection.Horizontal; lay.Wraps = true; lay.Padding = UDim.new(0, 6)
	local vals, inputs = {}, {}
	for _, f in ipairs(fields) do
		local multi = f.kind == "multi"
		local cell = Frame(sc, UDim2.new(f.half and 0.5 or 1, f.half and -4 or 0, 0, multi and 80 or 52))
		Text(cell, f.label, 13, C.muted, F.Reg, { Size = UDim2.new(1, 0, 0, 16) })
		if f.kind == "cycle" then
			local idx = 1
			for i, o in ipairs(f.opts) do if o == init[f.key] then idx = i end end
			vals[f.key] = f.opts[idx]
			local fmt = f.fmt or tostring
			local btn = Btn(cell, fmt(vals[f.key]), "sec", 10, 30, nil)
			btn.Size = UDim2.new(1, 0, 0, 30); btn.Position = UDim2.fromOffset(0, 18)
			btn.Activated:Connect(function() idx = idx % #f.opts + 1; vals[f.key] = f.opts[idx]; btn.Text = fmt(vals[f.key]) end)
		else
			local box = Input(cell, "", UDim2.new(1, 0, 0, multi and 58 or 30), multi)
			box.Position = UDim2.fromOffset(0, 18)
			local v = init[f.key]
			box.Text = v == nil and "" or (type(v) == "number" and string.format("%.14g", v) or tostring(v))
			inputs[f.key] = box
		end
	end
	local err = Text(b, "", 13, C.err, F.Reg, { Position = UDim2.new(0, 14, 1, -50), Size = UDim2.new(1, -28, 0, 16) })
	Btn(b, "Hủy", "sec", 90, 30, closeModal).Position = UDim2.new(1, -196, 1, -34)
	Btn(b, "Lưu", "primary", 90, 30, function()
		local out = {}
		for _, f in ipairs(fields) do
			if f.kind == "cycle" then out[f.key] = vals[f.key]
			else
				local t = inputs[f.key].Text
				if f.kind == "num" then out[f.key] = t == "" and 0 or tonumber((t:gsub(",", ""))) else out[f.key] = t end
			end
		end
		local e = validate and validate(out)
		if e then err.Text = e; return end
		if onSave(out) ~= false then closeModal() end
	end).Position = UDim2.new(1, -104, 1, -34)
end

local function Checklist(parent, onChange)
	local root = Frame(parent, UDim2.new(1, 0, 0, 0)); root.AutomaticSize = Enum.AutomaticSize.Y; VList(root, 4)
	local rows = Frame(root, UDim2.new(1, 0, 0, 0)); rows.AutomaticSize = Enum.AutomaticSize.Y; VList(rows, 4)
	local add = Input(root, "+ Thêm mục (Enter)", UDim2.new(1, 0, 0, 28))
	local items
	local obj = {}
	local function render()
		clear(rows)
		for _, it in ipairs(items or {}) do
			local r = Frame(rows, UDim2.new(1, 0, 0, 26))
			local cb = New("TextButton", { Parent = r, Size = UDim2.fromOffset(26, 26), BackgroundColor3 = it.d and C.primary or C.sec, Text = it.d and "✔" or "", TextColor3 = C.text, TextSize = 14, AutoButtonColor = false, BorderSizePixel = 0 }, { Corner(6) })
			local tb = Input(r, "", UDim2.new(1, -62, 0, 26)); tb.Position = UDim2.fromOffset(32, 0); tb.Text = tostring(it.t or "")
			if it.d then tb.TextColor3 = C.muted end
			local del = Btn(r, "✕", "sec", 26, 26, nil); del.Position = UDim2.new(1, -26, 0, 0)
			cb.Activated:Connect(function() it.d = not it.d; onChange(); render() end)
			tb.FocusLost:Connect(function() it.t = tb.Text:sub(1, 200); onChange() end)
			del.Activated:Connect(function() local i = table.find(items, it); if i then table.remove(items, i) end; onChange(); render() end)
		end
	end
	add.FocusLost:Connect(function(enter)
		if enter and add.Text ~= "" and items then
			if #items >= 50 then notify("warn", "Tối đa 50 mục"); return end
			table.insert(items, { t = add.Text:sub(1, 200), d = false }); add.Text = ""; onChange(); render()
		end
	end)
	function obj.set(it) items = it; render() end
	return obj
end

--========================== DOMAIN LOGIC ==========================
local selJobId
local function counts()
	local c = { total = 0, pending = 0, active = 0, paused = 0, done = 0, cancelled = 0, paid = 0, unpaid = 0 }
	for _, j in ipairs(D.jobs) do
		c.total += 1; c[j.status] = (c[j.status] or 0) + 1
		if j.status ~= "cancelled" then if j.paid then c.paid += 1 else c.unpaid += 1 end end
	end
	return c
end
local function sumBy(pred)
	local t = {}
	for _, j in ipairs(D.jobs) do if pred(j) then t[j.currency or "VND"] = (t[j.currency or "VND"] or 0) + (tonumber(j.price) or 0) end end
	local parts = {}
	for cur, v in pairs(t) do table.insert(parts, fmtNum(v) .. " " .. cur) end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, " · ") or "0"
end

-- Timer
local Timer = { state = "idle", acc = 0, startedAt = 0, jobId = nil }
local timerLoop = false
local function seg() return Timer.state == "running" and (os.time() - Timer.startedAt) or 0 end
local function timerElapsed() return Timer.acc + seg() end
local function commitSeg()
	local s = seg()
	if s > 0 then
		D.totalSeconds += s
		local j = Timer.jobId and findJob(Timer.jobId)
		if j then j.seconds = (j.seconds or 0) + s end
		Timer.acc += s; markDirty(); invalidate()
	end
	Timer.startedAt = os.time()
end
local function startLoop()
	if timerLoop then return end
	timerLoop = true
	task.spawn(function()
		local n = 0
		while Timer.state == "running" and gui.Parent do
			updateTimerUI(); task.wait(0.5); n += 1
			if n >= 60 then n = 0; commitSeg() end
		end
		timerLoop = false
	end)
end
local function timerStart()
	if Timer.state == "running" then return end
	Timer.state = "running"; Timer.startedAt = os.time()
	local j = Timer.jobId and findJob(Timer.jobId)
	if j and (j.status == "pending" or j.status == "paused") then j.status = "active"; markDirty(); invalidate()
	elseif not j then notify("info", "Chưa chọn đơn — chỉ tính tổng thời gian") end
	startLoop(); updateTimerUI()
end
local function timerPause() if Timer.state == "running" then commitSeg(); Timer.state = "paused"; updateTimerUI() end end
local function timerStop()
	if Timer.state == "idle" then return end
	if Timer.state == "running" then commitSeg() end
	Timer.state = "idle"; Timer.acc = 0; updateTimerUI(); notify("success", "Đã dừng và lưu thời gian")
end
local function timerReset()
	Timer.state = "idle"; Timer.acc = 0; updateTimerUI()
	notify("warn", "Đã đặt lại bộ đếm (thời gian đã lưu trước đó vẫn giữ)")
end

-- Jobs
local JOB_FIELDS = {
	{ key = "customer", label = "Khách hàng *", half = true }, { key = "username", label = "Roblox Username", half = true },
	{ key = "userid", label = "Roblox User ID", half = true }, { key = "game", label = "Tên game", half = true },
	{ key = "desc", label = "Mô tả công việc", kind = "multi" },
	{ key = "price", label = "Giá", kind = "num", half = true }, { key = "currency", label = "Tiền tệ", kind = "cycle", opts = CURRENCIES, half = true },
	{ key = "deadline", label = "Hạn chót (dd/mm/yyyy)", half = true }, { key = "jobid", label = "Job ID", half = true },
	{ key = "status", label = "Trạng thái", kind = "cycle", opts = STATUS_ORDER, fmt = function(v) return STATUS[v][1] end, half = true },
	{ key = "progress", label = "Tiến độ (0-100)", kind = "num", half = true },
	{ key = "paid", label = "Thanh toán", kind = "cycle", opts = { false, true }, fmt = function(v) return v and "Đã thanh toán" or "Chưa thanh toán" end, half = true },
	{ key = "notes", label = "Ghi chú thêm", kind = "multi" },
}
local function validateJob(v)
	if (v.customer:gsub("%s", "")) == "" then return "Vui lòng nhập tên khách hàng" end
	if v.price == nil or v.price < 0 then return "Giá phải là số ≥ 0" end
	if v.progress == nil or v.progress < 0 or v.progress > 100 then return "Tiến độ phải từ 0 đến 100" end
	if v.userid ~= "" and not v.userid:match("^%d+$") then return "User ID chỉ gồm chữ số" end
	if v.deadline ~= "" and not v.deadline:match("^%d%d?[/%-]%d%d?[/%-]%d%d%d%d$") then return "Hạn chót theo dạng dd/mm/yyyy" end
	if #v.jobid > 60 or #v.customer > 80 then return "Nội dung quá dài" end
end
local function openJobForm(job, tpl)
	local init = {}
	if job then for k, v in pairs(job) do init[k] = v end
	else init = { currency = "VND", status = "pending", progress = 0, price = 0, paid = false }; for k, v in pairs(tpl or {}) do init[k] = v end end
	Form(job and "Sửa đơn" or "Thêm đơn mới", JOB_FIELDS, init, validateJob, function(v)
		local j = job
		if not j then
			if #D.jobs >= 300 then notify("error", "Đã đạt giới hạn 300 đơn"); return false end
			j = { id = uid(), created = os.time(), seconds = 0, important = (tpl and tpl.important) == true }
			table.insert(D.jobs, 1, j); selJobId = j.id
		end
		for _, f in ipairs(JOB_FIELDS) do j[f.key] = v[f.key] end
		if j.status == "done" and j.progress < 100 then j.progress = 100 end
		markDirty(); invalidate(); notify("success", job and "Đã cập nhật đơn" or "Đã thêm đơn mới")
	end)
end
local function deleteJob(j)
	confirm("Xóa đơn?", "Đơn của \"" .. tostring(j.customer) .. "\" sẽ bị xóa vĩnh viễn.", "Xóa", function()
		local i = table.find(D.jobs, j); if i then table.remove(D.jobs, i) end
		if selJobId == j.id then selJobId = nil end
		if Timer.jobId == j.id then Timer.jobId = nil end
		markDirty(); invalidate(); notify("success", "Đã xóa đơn")
	end, true)
end
local function jobInfoText(j)
	return table.concat({
		"Khách hàng: " .. tostring(j.customer), "Roblox: @" .. tostring(j.username or "") .. " (ID " .. tostring(j.userid or "") .. ")",
		"Game: " .. tostring(j.game or ""), "Trạng thái: " .. STATUS[j.status][1] .. " (" .. tostring(j.progress or 0) .. "%)",
		"Giá: " .. fmtNum(j.price) .. " " .. tostring(j.currency) .. (j.paid and " (đã thanh toán)" or " (chưa thanh toán)"),
		"Hạn chót: " .. tostring(j.deadline or ""), "Job ID: " .. tostring(j.jobid or ""),
		"Mô tả: " .. tostring(j.desc or ""), "Ghi chú: " .. tostring(j.notes or ""),
	}, "\n")
end

-- Notes
local selNoteId
local function newNote()
	if #D.notes >= 300 then notify("error", "Đã đạt giới hạn 300 ghi chú"); return end
	local n = { id = uid(), title = "Ghi chú mới", content = "", category = "Chung", tags = "", fav = false, pin = false, checklist = {}, created = os.time(), modified = os.time() }
	table.insert(D.notes, 1, n); selNoteId = n.id; markDirty(); invalidate()
	return n
end

--========================== PAGES ==========================
local HomeUI, TimerUI = {}, {}

local function buildHome(p)
	local left = Scroll(p, UDim2.new(1, -170, 1, 0))
	local banner = New("TextButton", { Parent = left, Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card, AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, { Corner(10), Stroke() })
	Text(banner, "📌", 22, C.accent, F.Reg, { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 30, 1, 0), TextXAlignment = Enum.TextXAlignment.Center })
	HomeUI.bTitle = Text(banner, "", 16, C.text, F.Semi, { Position = UDim2.fromOffset(44, 8), Size = UDim2.new(1, -100, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
	HomeUI.bSub = Text(banner, "", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(44, 30), Size = UDim2.new(1, -100, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
	local eb = Btn(banner, "✎", "primary", 34, 34, function() showPage("notes") end); eb.Position = UDim2.new(1, -44, 0.5, -17)
	banner.Activated:Connect(function() showPage("notes") end)

	local grid = Frame(left, UDim2.new(1, 0, 0, 98))
	New("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.3333, -4, 0, 46), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	HomeUI.stat = {}
	for i, s in ipairs({ { "total", "Tổng đơn" }, { "active", "Đang làm" }, { "done", "Hoàn thành" }, { "pending", "Chờ xử lý" }, { "earn", "Thu nhập" }, { "time", "Thời gian làm" } }) do
		local c = Card(grid, UDim2.new()); c.LayoutOrder = i
		Text(c, s[2], 12, C.muted, F.Reg, { Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -12, 0, 14) })
		HomeUI.stat[s[1]] = Text(c, "0", 15, C.text, F.Semi, { Position = UDim2.fromOffset(8, 20), Size = UDim2.new(1, -12, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd })
	end

	Text(left, "Thao tác nhanh", 15, C.text, F.Semi, {})
	local qa = Frame(left, UDim2.new(1, 0, 0, 32)); HList(qa, 6)
	Btn(qa, "Tạo đơn", "primary", 84, 32, function() openJobForm(nil) end)
	Btn(qa, "Thêm ghi chú", "sec", 84, 32, function() newNote(); showPage("notes") end)
	Btn(qa, "Join Job ID", "sec", 84, 32, function() showPage("join") end)
	Btn(qa, "Chạy timer", "sec", 84, 32, function() showPage("timer"); timerStart() end)

	Text(left, "Đơn gần đây", 15, C.text, F.Semi, {})
	HomeUI.recent = Frame(left, UDim2.new(1, 0, 0, 0)); HomeUI.recent.AutomaticSize = Enum.AutomaticSize.Y; VList(HomeUI.recent, 6)

	-- right panel
	local right = Frame(p, UDim2.new(0, 160, 1, 0)); right.Position = UDim2.new(1, -160, 0, 0)
	local c1 = Card(right, UDim2.new(1, 0, 0, 150))
	local badge = New("Frame", { Parent = c1, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.primary, Rotation = 12, BorderSizePixel = 0 }, { Corner(7) })
	New("Frame", { Parent = badge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = C.bg, BorderSizePixel = 0 }, { Corner(2) })
	Text(c1, "Roblox", 18, C.text, F.Semi, { Position = UDim2.fromOffset(52, 12), Size = UDim2.new(1, -60, 0, 24) })
	HomeUI.status = Text(c1, "● Sẵn sàng!", 14, C.ok, F.Semi, { Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -20, 0, 18) })
	Btn(c1, "▶ Bắt đầu cày đơn", "primary", 136, 32, timerStart).Position = UDim2.fromOffset(12, 76)
	Btn(c1, "■ Dừng ngay", "ghost", 136, 30, timerStop).Position = UDim2.fromOffset(12, 114)
	local c2 = Card(right, UDim2.new(1, 0, 0, 112)); c2.Position = UDim2.fromOffset(0, 158)
	Text(c2, "Thống kê nhanh", 14, C.text, F.Semi, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -20, 0, 18) })
	HomeUI.q = {}
	for i, s in ipairs({ { "done", "Đơn hoàn thành" }, { "time", "Thời gian" }, { "earn", "Thu nhập" } }) do
		Text(c2, s[2], 12, C.muted, F.Reg, { Position = UDim2.fromOffset(12, 14 + i * 24), Size = UDim2.new(1, -20, 0, 16) })
		HomeUI.q[s[1]] = Text(c2, "0", 13, C.text, F.Semi, { Position = UDim2.fromOffset(12, 14 + i * 24), Size = UDim2.new(1, -24, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd })
	end

	pageRefresh.home = function()
		local c = counts()
		local earn = sumBy(function(j) return j.status == "done" end)
		local total = D.totalSeconds + seg()
		HomeUI.stat.total.Text = tostring(c.total); HomeUI.stat.active.Text = tostring(c.active); HomeUI.stat.done.Text = tostring(c.done)
		HomeUI.stat.pending.Text = tostring(c.pending); HomeUI.stat.earn.Text = earn; HomeUI.stat.time.Text = fmtTime(total)
		HomeUI.q.done.Text = tostring(c.done); HomeUI.q.time.Text = fmtTime(total); HomeUI.q.earn.Text = earn
		local pinned
		for _, n in ipairs(D.notes) do if n.pin then pinned = n; break end end
		if pinned then
			HomeUI.bTitle.Text = pinned.title ~= "" and pinned.title or "(Không tiêu đề)"
			HomeUI.bSub.Text = (pinned.content:gsub("%s+", " ")):sub(1, 60)
		else
			HomeUI.bTitle.Text = "Ghi chú của bạn ở đây..."; HomeUI.bSub.Text = "Nhấn để chỉnh sửa hoặc thêm ghi chú mới!"
		end
		clear(HomeUI.recent)
		if #D.jobs == 0 then Text(HomeUI.recent, "Chưa có đơn nào. Nhấn \"Tạo đơn\" để bắt đầu.", 13, C.muted, F.Reg, {}) end
		for i = 1, math.min(5, #D.jobs) do
			local j = D.jobs[i]
			local r = New("TextButton", { Parent = HomeUI.recent, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.card, AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, { Corner(10), Stroke() })
			Text(r, (j.important and "★ " or "") .. j.customer .. (j.username ~= "" and ("  ·  @" .. j.username) or ""), 14, C.text, F.Semi, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -110, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			Text(r, (j.game ~= "" and j.game or "—") .. "  ·  Hạn: " .. (j.deadline ~= "" and j.deadline or "—"), 12, C.muted, F.Reg, { Position = UDim2.fromOffset(10, 27), Size = UDim2.new(1, -110, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
			local ch = Chip(r, STATUS[j.status][1], STATUS[j.status][2]); ch.AnchorPoint = Vector2.new(1, 0); ch.Position = UDim2.new(1, -8, 0, 6)
			Text(r, fmtNum(j.price) .. " " .. j.currency, 12, C.text, F.Reg, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 28), Size = UDim2.fromOffset(96, 16), TextXAlignment = Enum.TextXAlignment.Right })
			r.Activated:Connect(function() selJobId = j.id; showPage("jobs"); invalidate() end)
		end
	end
end

local function buildJobs(p)
	local top = Frame(p, UDim2.new(1, 0, 0, 30)); HList(top, 6)
	local search = Input(top, "Tìm đơn...", UDim2.fromOffset(170, 30))
	local filter, sortMode = "all", "date"
	local fBtn = Btn(top, "Lọc: Tất cả", "sec", 120, 30, nil)
	local sBtn = Btn(top, "Sắp xếp: Mới", "sec", 110, 30, nil)
	Btn(top, "+ Thêm đơn", "primary", 90, 30, function() openJobForm(nil) end)
	local listS = Scroll(p, UDim2.new(0, 290, 1, -38)); listS.Position = UDim2.fromOffset(0, 38)
	local dcard = Card(p, UDim2.new(1, -298, 1, -38)); dcard.Position = UDim2.fromOffset(298, 38)
	local det = Scroll(dcard, UDim2.new(1, -12, 1, -12)); det.Position = UDim2.fromOffset(6, 6)

	local function visible()
		local q, res = search.Text:lower(), {}
		for _, j in ipairs(D.jobs) do
			if filter == "all" or j.status == filter then
				local hay = ((j.customer or "") .. " " .. (j.username or "") .. " " .. (j.game or "") .. " " .. (j.jobid or "") .. " " .. (j.desc or "")):lower()
				if q == "" or hay:find(q, 1, true) then table.insert(res, j) end
			end
		end
		table.sort(res, function(a, b)
			if sortMode == "status" then
				local ia, ib = table.find(STATUS_ORDER, a.status) or 9, table.find(STATUS_ORDER, b.status) or 9
				if ia ~= ib then return ia < ib end
			end
			return (a.created or 0) > (b.created or 0)
		end)
		return res
	end
	local function renderDetail()
		clear(det)
		local j = selJobId and findJob(selJobId)
		if not j then Text(det, "Chọn một đơn để xem chi tiết.", 14, C.muted, F.Reg, { Size = UDim2.new(1, 0, 0, 40), TextWrapped = true }); return end
		Text(det, (j.important and "★ " or "") .. j.customer, 17, C.text, F.Semi, { TextTruncate = Enum.TextTruncate.AtEnd })
		local cr = Frame(det, UDim2.new(1, 0, 0, 20)); HList(cr, 4)
		Chip(cr, STATUS[j.status][1], STATUS[j.status][2]); Chip(cr, j.paid and "Đã thanh toán" or "Chưa thanh toán", j.paid and C.ok or C.warn)
		local bar = Frame(det, UDim2.new(1, 0, 0, 8), C.sec); Corner(4).Parent = bar
		New("Frame", { Parent = bar, Size = UDim2.fromScale(math.clamp((j.progress or 0) / 100, 0, 1), 1), BackgroundColor3 = C.primary, BorderSizePixel = 0 }, { Corner(4) })
		local function kv(k, v) return string.format('<font color="#%s">%s</font>  %s', C.muted:ToHex(), k, esc((v == nil or v == "") and "—" or v)) end
		local lines = {
			kv("Tiến độ:", tostring(j.progress or 0) .. "%"), kv("Roblox:", "@" .. tostring(j.username or "") .. " (ID " .. tostring(j.userid or "") .. ")"),
			kv("Game:", j.game), kv("Giá:", fmtNum(j.price) .. " " .. tostring(j.currency)), kv("Hạn chót:", j.deadline),
			kv("Thời gian làm:", fmtTime(j.seconds or 0)), kv("Job ID:", j.jobid), kv("Mô tả:", j.desc), kv("Ghi chú:", j.notes), kv("Tạo lúc:", fmtDate(j.created)),
		}
		New("TextLabel", { Parent = det, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, RichText = true, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14, Font = F.Reg, TextColor3 = C.text, Text = table.concat(lines, "\n") })
		local br = Frame(det, UDim2.new(1, 0, 0, 0)); br.AutomaticSize = Enum.AutomaticSize.Y
		New("UIListLayout", { Parent = br, FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 4) })
		Btn(br, "Sửa", "primary", 62, 26, function() openJobForm(j) end)
		Btn(br, "Xóa", "danger", 62, 26, function() deleteJob(j) end)
		Btn(br, j.important and "★ Bỏ" or "☆ Yêu thích", "sec", 84, 26, function() j.important = not j.important; markDirty(); invalidate() end)
		Btn(br, "Copy", "sec", 62, 26, function() copyText(jobInfoText(j), "Sao chép thông tin đơn") end)
		Btn(br, "Join ID", "sec", 62, 26, function()
			if j.jobid == "" then notify("warn", "Đơn chưa có Job ID"); return end
			showPage("join"); if HomeUI.fillJoin then HomeUI.fillJoin(j.jobid, j.game) end
		end)
	end
	pageRefresh.jobs = function()
		clear(listS)
		local list = visible()
		if #list == 0 then Text(listS, "Không có đơn phù hợp.", 14, C.muted, F.Reg, {}) end
		for k = 1, math.min(100, #list) do
			local j = list[k]
			local row = New("TextButton", { Parent = listS, Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.card, AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, { Corner(10), Stroke(selJobId == j.id and C.primary or C.border) })
			Text(row, (j.important and "★ " or "") .. j.customer, 15, C.text, F.Semi, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -100, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			Text(row, (j.game ~= "" and j.game or "—") .. " · " .. fmtNum(j.price) .. " " .. j.currency, 13, C.muted, F.Reg, { Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -20, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			local ch = Chip(row, STATUS[j.status][1], STATUS[j.status][2]); ch.AnchorPoint = Vector2.new(1, 0); ch.Position = UDim2.new(1, -8, 0, 8)
			row.Activated:Connect(function() selJobId = j.id; invalidate() end)
		end
		renderDetail()
	end
	search:GetPropertyChangedSignal("Text"):Connect(function() stale.jobs = true; runRefresh("jobs") end)
	fBtn.Activated:Connect(function()
		local order = { "all", table.unpack(STATUS_ORDER) }
		filter = order[(table.find(order, filter) or 1) % #order + 1]
		fBtn.Text = "Lọc: " .. (filter == "all" and "Tất cả" or STATUS[filter][1]); stale.jobs = true; runRefresh("jobs")
	end)
	sBtn.Activated:Connect(function()
		sortMode = sortMode == "date" and "status" or "date"
		sBtn.Text = "Sắp xếp: " .. (sortMode == "date" and "Mới" or "Trạng thái"); stale.jobs = true; runRefresh("jobs")
	end)
	table.insert(resetHooks, function() selJobId = nil end)
end

local function buildNotes(p)
	local search = Input(p, "Tìm ghi chú...", UDim2.new(0, 154, 0, 28))
	Btn(p, "+", "primary", 28, 28, function() newNote() end).Position = UDim2.fromOffset(162, 0)
	local favOnly = false
	local favBtn = Btn(p, "☆ Yêu thích", "sec", 190, 24, nil); favBtn.Position = UDim2.fromOffset(0, 34)
	local listS = Scroll(p, UDim2.new(0, 190, 1, -64)); listS.Position = UDim2.fromOffset(0, 64)
	local ecard = Card(p, UDim2.new(1, -198, 1, 0)); ecard.Position = UDim2.fromOffset(198, 0)
	local empty = Text(ecard, "Chọn hoặc tạo một ghi chú.", 14, C.muted, F.Reg, { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 20) })
	local ed, edLay = Scroll(ecard, UDim2.new(1, -12, 1, -12)); ed.Position = UDim2.fromOffset(6, 6)
	local title = Input(ed, "Tiêu đề", UDim2.new(1, 0, 0, 30)); title.Font = F.Semi; title.TextSize = 16
	local row = Frame(ed, UDim2.new(1, 0, 0, 26)); HList(row, 4)
	local pinB = Btn(row, "📌 Ghim", "sec", 60, 26, nil)
	local favB = Btn(row, "⭐", "sec", 30, 26, nil)
	local catB = Btn(row, "Chung", "sec", 72, 26, nil)
	local copyB = Btn(row, "Copy", "sec", 46, 26, nil)
	local delB = Btn(row, "Xóa", "danger", 44, 26, nil)
	local tags = Input(ed, "Tags (cách nhau bằng dấu phẩy)", UDim2.new(1, 0, 0, 28))
	local content = Input(ed, "Nội dung ghi chú...", UDim2.new(1, 0, 0, 120), true)
	Text(ed, "Checklist", 13, C.muted, F.Semi, {})
	local cur, loading
	local cl = Checklist(ed, function() if cur then cur.modified = os.time(); markDirty() end end)
	local meta = Text(ed, "", 12, C.muted, F.Reg, {})

	local function touch() if cur and not loading then cur.modified = os.time(); markDirty() end end
	local function load(n)
		cur = nil; loading = true
		ed.Visible = n ~= nil; empty.Visible = n == nil
		if n then
			n.checklist = n.checklist or {}
			title.Text = n.title or ""; content.Text = n.content or ""; tags.Text = n.tags or ""
			catB.Text = n.category or "Chung"; pinB.BackgroundColor3 = n.pin and C.primary or C.sec; favB.BackgroundColor3 = n.fav and C.primary or C.sec
			cl.set(n.checklist); meta.Text = "Tạo: " .. fmtDate(n.created) .. "  ·  Sửa: " .. fmtDate(n.modified)
		end
		loading = false; cur = n
	end
	title:GetPropertyChangedSignal("Text"):Connect(function()
		if loading or not cur then return end
		if #title.Text > 100 then title.Text = title.Text:sub(1, 100); return end
		cur.title = title.Text; touch()
	end)
	content:GetPropertyChangedSignal("Text"):Connect(function()
		if loading or not cur then return end
		if #content.Text > 5000 then content.Text = content.Text:sub(1, 5000); return end
		cur.content = content.Text; touch()
	end)
	tags:GetPropertyChangedSignal("Text"):Connect(function() if loading or not cur then return end; cur.tags = tags.Text:sub(1, 100); touch() end)
	for _, b in ipairs({ title, content, tags }) do b.FocusLost:Connect(function() invalidate() end) end
	pinB.Activated:Connect(function() if cur then cur.pin = not cur.pin; touch(); invalidate() end end)
	favB.Activated:Connect(function() if cur then cur.fav = not cur.fav; touch(); invalidate() end end)
	catB.Activated:Connect(function() if cur then cur.category = CATEGORIES[((table.find(CATEGORIES, cur.category) or 0) % #CATEGORIES) + 1]; touch(); invalidate() end end)
	copyB.Activated:Connect(function() if cur then copyText((cur.title or "") .. "\n\n" .. (cur.content or ""), "Sao chép ghi chú") end end)
	delB.Activated:Connect(function()
		local n = cur; if not n then return end
		confirm("Xóa ghi chú?", "\"" .. tostring(n.title) .. "\" sẽ bị xóa vĩnh viễn.", "Xóa", function()
			local i = table.find(D.notes, n); if i then table.remove(D.notes, i) end
			selNoteId = nil; markDirty(); invalidate(); notify("success", "Đã xóa ghi chú")
		end, true)
	end)
	favBtn.Activated:Connect(function() favOnly = not favOnly; favBtn.Text = favOnly and "⭐ Chỉ yêu thích" or "☆ Yêu thích"; stale.notes = true; runRefresh("notes") end)
	search:GetPropertyChangedSignal("Text"):Connect(function() stale.notes = true; runRefresh("notes") end)

	pageRefresh.notes = function()
		clear(listS)
		local q, res = search.Text:lower(), {}
		for _, n in ipairs(D.notes) do
			local hay = ((n.title or "") .. " " .. (n.content or "") .. " " .. (n.tags or "") .. " " .. (n.category or "")):lower()
			if (not favOnly or n.fav) and (q == "" or hay:find(q, 1, true)) then table.insert(res, n) end
		end
		table.sort(res, function(a, b)
			if (a.pin == true) ~= (b.pin == true) then return a.pin == true end
			return (a.modified or 0) > (b.modified or 0)
		end)
		for k = 1, math.min(100, #res) do
			local n = res[k]
			local r = New("TextButton", { Parent = listS, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.card, AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, { Corner(10), Stroke(selNoteId == n.id and C.primary or C.border) })
			Text(r, (n.pin and "📌 " or "") .. (n.fav and "⭐ " or "") .. ((n.title or "") ~= "" and n.title or "(Không tiêu đề)"), 14, C.text, F.Semi, { Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -14, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			Text(r, (n.category or "Chung") .. " · " .. ((n.content or ""):gsub("%s+", " ")):sub(1, 30), 12, C.muted, F.Reg, { Position = UDim2.fromOffset(8, 27), Size = UDim2.new(1, -14, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
			r.Activated:Connect(function() selNoteId = n.id; invalidate() end)
		end
		local n = selNoteId and findNote(selNoteId)
		if n ~= cur then load(n) else
			if n then pinB.BackgroundColor3 = n.pin and C.primary or C.sec; favB.BackgroundColor3 = n.fav and C.primary or C.sec; catB.Text = n.category or "Chung" end
		end
	end
	load(nil)
	table.insert(resetHooks, function() selNoteId = nil; load(nil) end)
end

local function buildJoin(p)
	local card = Card(p, UDim2.new(1, 0, 0, 166))
	local badge = New("Frame", { Parent = card, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = C.primary, Rotation = 12, BorderSizePixel = 0 }, { Corner(7) })
	New("Frame", { Parent = badge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C.card, BorderSizePixel = 0 }, { Corner(2) })
	Text(card, "Tham gia server theo Job ID", 16, C.text, F.Semi, { Position = UDim2.fromOffset(52, 8), Size = UDim2.new(1, -60, 0, 20) })
	Text(card, "Chỉ vào được server mà Roblox cho phép. Không vượt qua hạn chế nào.", 12, C.muted, F.Reg, { Position = UDim2.fromOffset(52, 28), Size = UDim2.new(1, -60, 0, 16) })
	local gameIn = Input(card, "Tên game (tuỳ chọn)", UDim2.fromOffset(130, 30)); gameIn.Position = UDim2.fromOffset(12, 56)
	local placeIn = Input(card, "Place ID", UDim2.fromOffset(110, 30)); placeIn.Position = UDim2.fromOffset(148, 56)
	local jobIn = Input(card, "Job ID (GUID)", UDim2.new(1, -276, 0, 30)); jobIn.Position = UDim2.fromOffset(264, 56)
	local stat = Text(card, "", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(12, 130), Size = UDim2.new(1, -24, 0, 32), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local function setS(t, col) stat.Text = t; stat.TextColor3 = col or C.muted end
	setS("Nhập Place ID và Job ID rồi nhấn Join Server.")

	local function parse()
		local pid, jid = placeIn.Text:gsub("%s", ""), jobIn.Text:gsub("%s", "")
		pid = (placeIn.Text:gsub("%s", "")); jid = (jobIn.Text:gsub("%s", ""))
		if pid == "" and jid == "" then return nil, "Vui lòng nhập Place ID và Job ID." end
		if pid == "" then return nil, "Place ID đang trống." end
		if jid == "" then return nil, "Job ID đang trống." end
		if not pid:match("^%d+$") or #pid > 19 or tonumber(pid) <= 0 then return nil, "Place ID không hợp lệ (chỉ gồm chữ số, > 0)." end
		if not jid:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") then return nil, "Job ID không hợp lệ (cần dạng GUID xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx)." end
		return tonumber(pid), jid
	end
	local histS
	local function addHistory(pid, jid, name)
		for i, h in ipairs(D.history) do
			if h.placeId == tostring(pid) and h.jobId == jid then table.remove(D.history, i); break end
		end
		table.insert(D.history, 1, { game = name ~= "" and name or "", placeId = tostring(pid), jobId = jid, last = os.time() })
		while #D.history > 30 do table.remove(D.history) end
		markDirty(); invalidate()
	end
	local lastTry
	local function attempt(pid, jid, name)
		confirm("Xác nhận tham gia", "Place ID: " .. pid .. "\nJob ID: " .. jid:sub(1, 13) .. "…\nBạn sẽ rời server hiện tại.", "Tham gia", function()
			setS("Đang gửi yêu cầu tới Roblox… (chưa được xác nhận thành công)", C.warn)
			addHistory(pid, jid, name)
			lastTry = { pid = pid, jid = jid }
			local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(pid, jid, LocalPlayer) end)
			if not ok then
				setS("Teleport thất bại: " .. tostring(err) .. ". Hãy kiểm tra server còn tồn tại / bạn có quyền vào.", C.err)
				notify("error", "Teleport thất bại")
				copyText("Place ID: " .. pid .. "\nJob ID: " .. jid, "Teleport thất bại — dùng thủ công")
			end
		end)
	end
	local function join()
		local pid, jid = parse()
		if not pid then setS(jid, C.err); notify("error", "Dữ liệu chưa hợp lệ"); return end
		attempt(pid, jid, gameIn.Text:sub(1, 60))
	end
	Btn(card, "Join Server", "primary", 120, 30, join).Position = UDim2.fromOffset(12, 94)
	Btn(card, "Dán", "sec", 60, 30, function() jobIn:CaptureFocus(); notify("info", "Roblox không cho script đọc clipboard — nhấn Ctrl+V / chạm giữ để dán") end).Position = UDim2.fromOffset(138, 94)
	Btn(card, "Xóa", "sec", 60, 30, function() gameIn.Text = ""; placeIn.Text = ""; jobIn.Text = ""; setS("Đã xóa các ô nhập.") end).Position = UDim2.fromOffset(204, 94)
	Btn(card, "Copy", "sec", 60, 30, function() copyText(jobIn.Text, "Sao chép Job ID") end).Position = UDim2.fromOffset(270, 94)
	conns[#conns + 1] = TeleportService.TeleportInitFailed:Connect(function(plr, result, msg)
		if plr == LocalPlayer then setS("Teleport thất bại: " .. tostring(msg) .. " (" .. tostring(result) .. ")" .. (lastTry and (" · Place " .. lastTry.pid .. " / Job " .. lastTry.jid:sub(1, 8) .. "…") or ""), C.err); notify("error", "Teleport thất bại") end
	end)
	HomeUI.fillJoin = function(jid, name) jobIn.Text = jid or ""; if name and name ~= "" then gameIn.Text = name end end

	Text(p, "Lịch sử gần đây", 15, C.text, F.Semi, { Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 20) })
	histS = Scroll(p, UDim2.new(1, 0, 1, -196)); histS.Position = UDim2.fromOffset(0, 196)
	pageRefresh.join = function()
		clear(histS)
		if #D.history == 0 then Text(histS, "Chưa có lịch sử.", 13, C.muted, F.Reg, {}) end
		for _, h in ipairs(D.history) do
			local r = Card(histS, UDim2.new(1, 0, 0, 54))
			Text(r, (h.game ~= "" and h.game or "Place " .. h.placeId), 14, C.text, F.Semi, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -190, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
			Text(r, "Place " .. h.placeId .. " · Job " .. h.jobId:sub(1, 8) .. "… · " .. fmtDate(h.last), 12, C.muted, F.Reg, { Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -190, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
			local b1 = Btn(r, "Vào lại", "primary", 62, 26, function() attempt(tonumber(h.placeId), h.jobId, h.game) end); b1.AnchorPoint = Vector2.new(1, 0.5); b1.Position = UDim2.new(1, -86, 0.5, 0)
			local b2 = Btn(r, "Copy", "sec", 46, 26, function() copyText(h.jobId, "Sao chép Job ID") end); b2.AnchorPoint = Vector2.new(1, 0.5); b2.Position = UDim2.new(1, -38, 0.5, 0)
			local b3 = Btn(r, "✕", "sec", 28, 26, function() local i = table.find(D.history, h); if i then table.remove(D.history, i) end; markDirty(); invalidate() end); b3.AnchorPoint = Vector2.new(1, 0.5); b3.Position = UDim2.new(1, -6, 0.5, 0)
		end
	end
end

local function buildTimer(p)
	local card = Card(p, UDim2.new(1, 0, 0, 236))
	Text(card, "Đơn đang làm", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 16) })
	TimerUI.job = Btn(card, "", "sec", 10, 30, function()
		local c = {}
		for _, j in ipairs(D.jobs) do if j.status == "pending" or j.status == "active" or j.status == "paused" then c[#c + 1] = j end end
		local idx = 0
		for i, j in ipairs(c) do if j.id == Timer.jobId then idx = i end end
		idx += 1
		if Timer.state == "running" then commitSeg() end
		Timer.jobId = c[idx] and c[idx].id or nil
		updateTimerUI()
	end)
	TimerUI.job.Size = UDim2.new(1, -28, 0, 30); TimerUI.job.Position = UDim2.fromOffset(14, 28)
	TimerUI.time = Text(card, "00:00:00", 46, C.text, F.Bold, { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 58), TextXAlignment = Enum.TextXAlignment.Center })
	TimerUI.state = Text(card, "Sẵn sàng", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center })
	local row = Frame(card, UDim2.new(1, 0, 0, 34)); row.Position = UDim2.fromOffset(0, 156)
	New("UIListLayout", { Parent = row, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center })
	TimerUI.main = Btn(row, "Bắt đầu", "primary", 110, 34, function()
		if Timer.state == "running" then timerPause() else timerStart() end
	end)
	Btn(row, "Dừng & lưu", "sec", 110, 34, timerStop)
	Btn(row, "Đặt lại", "sec", 90, 34, timerReset)
	TimerUI.info = Text(card, "", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(0, 202), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center })
	pageRefresh.timer = function() updateTimerUI() end
end

updateTimerUI = function()
	local j = Timer.jobId and findJob(Timer.jobId)
	local el = timerElapsed()
	if TimerUI.time then
		TimerUI.time.Text = fmtTime(el)
		TimerUI.job.Text = j and ("Đơn: " .. j.customer .. (j.game ~= "" and (" — " .. j.game) or "")) or "Không chọn đơn (nhấn để chọn)"
		TimerUI.main.Text = Timer.state == "running" and "Tạm dừng" or (Timer.state == "paused" and "Tiếp tục" or "Bắt đầu")
		TimerUI.state.Text = Timer.state == "running" and "Đang chạy" or (Timer.state == "paused" and "Đã tạm dừng" or "Sẵn sàng")
		TimerUI.info.Text = (j and ("Tổng thời gian đơn: " .. fmtTime((j.seconds or 0) + seg()) .. "   ·   ") or "") .. "Tổng cộng: " .. fmtTime(D.totalSeconds + seg())
	end
	if HomeUI.status then
		HomeUI.status.Text = Timer.state == "running" and "● Đang làm đơn" or (Timer.state == "paused" and "● Tạm dừng" or "● Sẵn sàng!")
		HomeUI.status.TextColor3 = Timer.state == "running" and C.accent or (Timer.state == "paused" and C.warn or C.ok)
		if HomeUI.q then HomeUI.q.time.Text = fmtTime(D.totalSeconds + seg()); HomeUI.stat.time.Text = fmtTime(D.totalSeconds + seg()) end
	end
end

local function buildStats(p)
	local s = Scroll(p, UDim2.fromScale(1, 1))
	local grid = Frame(s, UDim2.new(1, 0, 0, 116))
	New("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.25, -6, 0, 54), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	local vals = {}
	for i, k in ipairs({ { "total", "Tổng đơn" }, { "done", "Hoàn thành" }, { "cancelled", "Đã hủy" }, { "active", "Đang làm" }, { "earn", "Tổng thu nhập" }, { "unpaid", "Chưa thanh toán" }, { "paid", "Đã thanh toán" }, { "hours", "Tổng giờ làm" } }) do
		local c = Card(grid, UDim2.new()); c.LayoutOrder = i
		Text(c, k[2], 12, C.muted, F.Reg, { Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -12, 0, 14) })
		vals[k[1]] = Text(c, "0", 15, C.text, F.Semi, { Position = UDim2.fromOffset(8, 24), Size = UDim2.new(1, -12, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local function chart(title, rows)
		local c = Card(s, UDim2.new(1, 0, 0, 34 + #rows * 24))
		Text(c, title, 14, C.text, F.Semi, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 18) })
		local out = {}
		for i, r in ipairs(rows) do
			local y = 32 + (i - 1) * 24
			Text(c, r[2], 13, C.muted, F.Reg, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(84, 16) })
			local track = New("Frame", { Parent = c, Position = UDim2.fromOffset(100, y + 2), Size = UDim2.new(1, -150, 0, 12), BackgroundColor3 = C.sec, BorderSizePixel = 0 }, { Corner(6) })
			local fill = New("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = r[3], BorderSizePixel = 0 }, { Corner(6) })
			local cnt = Text(c, "0", 13, C.text, F.Semi, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, y), Size = UDim2.fromOffset(34, 16), TextXAlignment = Enum.TextXAlignment.Right })
			out[r[1]] = { fill = fill, cnt = cnt }
		end
		return out
	end
	local rows = {}
	for _, k in ipairs(STATUS_ORDER) do rows[#rows + 1] = { k, STATUS[k][1], STATUS[k][2] } end
	local ch1 = chart("Đơn theo trạng thái", rows)
	local ch2 = chart("Thanh toán", { { "paid", "Đã thanh toán", C.ok }, { "unpaid", "Chưa thanh toán", C.warn } })
	pageRefresh.stats = function()
		local c = counts()
		vals.total.Text = tostring(c.total); vals.done.Text = tostring(c.done); vals.cancelled.Text = tostring(c.cancelled); vals.active.Text = tostring(c.active)
		vals.earn.Text = sumBy(function(j) return j.status ~= "cancelled" end)
		vals.unpaid.Text = sumBy(function(j) return j.status ~= "cancelled" and not j.paid end)
		vals.paid.Text = sumBy(function(j) return j.status ~= "cancelled" and j.paid end)
		vals.hours.Text = string.format("%.2f giờ", (D.totalSeconds + seg()) / 3600)
		local m = math.max(1, c.total)
		for k, o in pairs(ch1) do o.fill.Size = UDim2.fromScale((c[k] or 0) / m, 1); o.cnt.Text = tostring(c[k] or 0) end
		local m2 = math.max(1, c.paid + c.unpaid)
		for k, o in pairs(ch2) do o.fill.Size = UDim2.fromScale(c[k] / m2, 1); o.cnt.Text = tostring(c[k]) end
	end
end

local function evalExpr(s)
	s = s:gsub("%s+", "")
	local pos = 1
	local expr
	local function peek() return s:sub(pos, pos) end
	local function factor()
		local c = peek()
		if c == "(" then
			pos += 1; local v = expr()
			if peek() ~= ")" then error("thiếu )") end
			pos += 1; return v
		end
		if c == "-" then pos += 1; return -factor() end
		local num = s:match("^%d+%.?%d*", pos) or s:match("^%.%d+", pos)
		if not num then error("sai cú pháp") end
		pos += #num; return tonumber(num)
	end
	local function term()
		local v = factor()
		while peek() == "*" or peek() == "/" or peek() == "%" do
			local o = peek(); pos += 1
			local r = factor()
			if o == "*" then v *= r elseif o == "/" then if r == 0 then error("chia cho 0") end; v /= r else v %= r end
		end
		return v
	end
	expr = function()
		local v = term()
		while peek() == "+" or peek() == "-" do
			local o = peek(); pos += 1
			local r = term()
			if o == "+" then v += r else v -= r end
		end
		return v
	end
	local v = expr()
	if pos <= #s then error("sai cú pháp") end
	return v
end

local function buildTools(p)
	local s = Scroll(p, UDim2.fromScale(1, 1))
	local function ToolCard(title)
		local c = Card(s, UDim2.new(1, 0, 0, 0)); c.AutomaticSize = Enum.AutomaticSize.Y
		VList(c, 6); Pad(10).Parent = c
		Text(c, title, 15, C.text, F.Semi, {})
		return c
	end
	-- Calculator
	local cc = ToolCard("🧮 Máy tính")
	local disp = Input(cc, "Nhập biểu thức, ví dụ (12+8)*2", UDim2.new(1, 0, 0, 30)); disp.TextXAlignment = Enum.TextXAlignment.Right
	local grid = Frame(cc, UDim2.new(1, 0, 0, 166))
	New("UIGridLayout", { Parent = grid, CellSize = UDim2.new(0.25, -3, 0, 30), CellPadding = UDim2.fromOffset(4, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	local keys = { "C", "(", ")", "⌫", "7", "8", "9", "÷", "4", "5", "6", "×", "1", "2", "3", "−", "0", ".", "=", "+" }
	local map = { ["÷"] = "/", ["×"] = "*", ["−"] = "-" }
	for i, k in ipairs(keys) do
		local b = Btn(grid, k, (k == "=" and "primary") or "sec", 10, 30, function()
			if k == "C" then disp.Text = ""
			elseif k == "⌫" then disp.Text = disp.Text:sub(1, -2)
			elseif k == "=" then
				local ok, r = pcall(evalExpr, disp.Text)
				if ok then disp.Text = string.format("%.10g", r) else notify("error", "Biểu thức không hợp lệ") end
			else disp.Text = disp.Text .. (map[k] or k) end
		end)
		b.LayoutOrder = i; b.Size = UDim2.new()
	end
	-- Quick note
	local qn = ToolCard("🗒 Ghi chú nhanh")
	local qbox = Input(qn, "Ghi nhanh ở đây (tự động lưu)...", UDim2.new(1, 0, 0, 70), true); qbox.Text = D.quick.note
	qbox:GetPropertyChangedSignal("Text"):Connect(function() D.quick.note = qbox.Text:sub(1, 2000); markDirty() end)
	-- Checklist
	local ck = ToolCard("✅ Checklist")
	local qcl = Checklist(ck, markDirty); qcl.set(D.quick.checklist)
	-- Time calc
	local tc = ToolCard("⏳ Tính thời gian (HH:MM)")
	local tr = Frame(tc, UDim2.new(1, 0, 0, 30)); HList(tr, 6)
	local t1 = Input(tr, "Bắt đầu 08:30", UDim2.fromOffset(110, 30)); local t2 = Input(tr, "Kết thúc 11:45", UDim2.fromOffset(110, 30))
	local tres = Text(tr, "", 13, C.accent, F.Semi, { Size = UDim2.new(0, 200, 0, 30) })
	local function calcTime()
		local h1, m1 = t1.Text:match("^%s*(%d+):(%d+)%s*$"); local h2, m2 = t2.Text:match("^%s*(%d+):(%d+)%s*$")
		if not (h1 and h2) then tres.Text = "Nhập đúng dạng HH:MM"; return end
		h1, m1, h2, m2 = tonumber(h1), tonumber(m1), tonumber(h2), tonumber(m2)
		if h1 > 23 or h2 > 23 or m1 > 59 or m2 > 59 then tres.Text = "Giờ/phút không hợp lệ"; return end
		local d = ((h2 * 60 + m2) - (h1 * 60 + m1)) % 1440
		tres.Text = string.format("%dh %02dp (%.2f giờ)", d // 60, d % 60, d / 60)
	end
	t1:GetPropertyChangedSignal("Text"):Connect(calcTime); t2:GetPropertyChangedSignal("Text"):Connect(calcTime)
	-- Earnings calc
	local ec = ToolCard("💰 Tính thu nhập")
	local er = Frame(ec, UDim2.new(1, 0, 0, 30)); HList(er, 6)
	local e1 = Input(er, "Số giờ", UDim2.fromOffset(80, 30)); local e2 = Input(er, "Giá / giờ", UDim2.fromOffset(100, 30)); local e3 = Input(er, "Phí %", UDim2.fromOffset(70, 30))
	local eres = Text(er, "", 13, C.accent, F.Semi, { Size = UDim2.new(0, 230, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd })
	local function calcEarn()
		local h, r, f = tonumber(e1.Text), tonumber(e2.Text), tonumber(e3.Text) or 0
		if not h or not r or h < 0 or r < 0 or f < 0 or f > 100 then eres.Text = "Nhập số hợp lệ"; return end
		local total = h * r
		eres.Text = "Tổng " .. fmtNum(total) .. " · Thực nhận " .. fmtNum(total * (1 - f / 100))
	end
	for _, b in ipairs({ e1, e2, e3 }) do b:GetPropertyChangedSignal("Text"):Connect(calcEarn) end
	-- Copy tools
	local cp = ToolCard("📎 Sao chép Username / Job ID")
	local cr = Frame(cp, UDim2.new(1, 0, 0, 30)); HList(cr, 6)
	local uIn = Input(cr, "Username", UDim2.fromOffset(150, 30))
	Btn(cr, "Copy", "sec", 50, 30, function() copyText(uIn.Text, "Sao chép Username") end)
	local jIn = Input(cr, "Job ID", UDim2.fromOffset(190, 30))
	Btn(cr, "Copy", "sec", 50, 30, function() copyText(jIn.Text, "Sao chép Job ID") end)
	Btn(cp, "Lấy từ đơn đang chọn", "sec", 160, 28, function()
		local j = selJobId and findJob(selJobId)
		if not j then notify("warn", "Chưa chọn đơn nào ở trang Đơn hàng"); return end
		uIn.Text = j.username or ""; jIn.Text = j.jobid or ""
	end)
	-- Template
	local tp = ToolCard("⚡ Mẫu đơn nhanh")
	local tpr = Frame(tp, UDim2.new(1, 0, 0, 30)); HList(tpr, 6)
	Btn(tpr, "Đơn tiêu chuẩn", "sec", 120, 30, function() openJobForm(nil, { description = "", deadline = os.date("%d/%m/%Y", os.time() + 3 * 86400) }) end)
	Btn(tpr, "Đơn gấp (quan trọng)", "primary", 150, 30, function() openJobForm(nil, { important = true, deadline = os.date("%d/%m/%Y", os.time() + 86400), status = "active" }) end)
	table.insert(resetHooks, function() qbox.Text = D.quick.note; qcl.set(D.quick.checklist) end)
end

--========================== WINDOW BEHAVIOR / SETTINGS ==========================
local visible, minimized = false, false
local userSize = Vector2.new(CFG.W, CFG.H)
local navCollapsed = false
local function targetScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.max(0.4, math.min(S.scale, (vp.X - 16) / curSize.X, (vp.Y - 16) / curSize.Y))
end
local function applyUI()
	curSize = S.compact and Vector2.new(CFG.CW, CFG.CH) or userSize
	tw(win, { Size = UDim2.fromOffset(curSize.X, minimized and 40 or curSize.Y) }, 0.2)
	tw(uiScale, { Scale = targetScale() }, 0.15)
	if visible then tw(win, { GroupTransparency = S.transp }, 0.15) end
	local col = S.sidebar or S.compact
	local w = col and CFG.SBC or CFG.SB
	tw(sidebar, { Size = UDim2.new(0, w, 1, -26) }, 0.18)
	tw(content, { Position = UDim2.fromOffset(w, 0), Size = UDim2.new(1, -w, 1, -26) }, 0.18)
	for _, n in pairs(nav) do n.lb.Visible = not col end
end
local function setVisible(v)
	if v == visible then return end
	visible = v
	if v then
		win.Visible = true; uiScale.Scale = targetScale() * 0.94
		tw(uiScale, { Scale = targetScale() }, 0.2); tw(win, { GroupTransparency = S.transp }, 0.2)
	else
		tw(win, { GroupTransparency = 1 }, 0.15)
		task.delay(0.17, function() if not visible then win.Visible = false end end)
	end
end

local function SRow(parent, title, h)
	local r = Card(parent, UDim2.new(1, 0, 0, h or 40))
	Text(r, title, 14, C.text, F.Semi, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -120, 0, h or 40), TextYAlignment = Enum.TextYAlignment.Center })
	if h and h > 40 then r:FindFirstChildOfClass("TextLabel").Size = UDim2.new(1, -24, 0, 30) end
	return r
end

local function sanitizeData(d)
	local function s(v, n) return tostring(v or ""):sub(1, n) end
	local function cl(t)
		local out = {}
		for i, it in ipairs(type(t) == "table" and t or {}) do
			if i > 50 then break end
			if type(it) == "table" then out[#out + 1] = { t = s(it.t, 200), d = it.d == true } end
		end
		return out
	end
	local r = { jobs = {}, notes = {}, history = {}, quick = {}, totalSeconds = math.max(0, tonumber(d.totalSeconds) or 0) }
	for i, j in ipairs(type(d.jobs) == "table" and d.jobs or {}) do
		if i > 300 then break end
		if type(j) == "table" then
			r.jobs[#r.jobs + 1] = { id = type(j.id) == "string" and j.id or uid(), customer = s(j.customer, 80), username = s(j.username, 40), userid = s(j.userid, 20):match("^%d*$") or "",
				game = s(j.game, 60), desc = s(j.desc, 1000), price = math.max(0, tonumber(j.price) or 0), currency = table.find(CURRENCIES, j.currency) and j.currency or "VND",
				deadline = s(j.deadline, 20), jobid = s(j.jobid, 60), notes = s(j.notes, 1000), status = STATUS[j.status] and j.status or "pending",
				progress = math.clamp(tonumber(j.progress) or 0, 0, 100), paid = j.paid == true, important = j.important == true,
				created = tonumber(j.created) or os.time(), seconds = math.max(0, tonumber(j.seconds) or 0) }
		end
	end
	for i, n in ipairs(type(d.notes) == "table" and d.notes or {}) do
		if i > 300 then break end
		if type(n) == "table" then
			r.notes[#r.notes + 1] = { id = type(n.id) == "string" and n.id or uid(), title = s(n.title, 100), content = s(n.content, 5000), category = s(n.category, 30) ~= "" and s(n.category, 30) or "Chung",
				tags = s(n.tags, 100), fav = n.fav == true, pin = n.pin == true, checklist = cl(n.checklist), created = tonumber(n.created) or os.time(), modified = tonumber(n.modified) or os.time() }
		end
	end
	for i, h in ipairs(type(d.history) == "table" and d.history or {}) do
		if i > 30 then break end
		if type(h) == "table" and tostring(h.placeId or ""):match("^%d+$") and type(h.jobId) == "string" then
			r.history[#r.history + 1] = { game = s(h.game, 60), placeId = tostring(h.placeId), jobId = s(h.jobId, 60), last = tonumber(h.last) or os.time() }
		end
	end
	local q = type(d.quick) == "table" and d.quick or {}
	r.quick = { note = s(q.note, 2000), checklist = cl(q.checklist) }
	return r
end
local function importDialog()
	local b = openModal(420, 250)
	Text(b, "Nhập dữ liệu JSON", 17, C.text, F.Semi, { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 22) })
	Text(b, "Dán JSON đã xuất. Đơn, ghi chú, lịch sử sẽ bị THAY THẾ (cài đặt giữ nguyên).", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 32), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local box = Input(b, "Dán JSON ở đây...", UDim2.new(1, -28, 0, 110), true); box.Position = UDim2.fromOffset(14, 70)
	local err = Text(b, "", 13, C.err, F.Reg, { Position = UDim2.new(0, 14, 1, -50), Size = UDim2.new(1, -28, 0, 16) })
	Btn(b, "Hủy", "sec", 90, 30, closeModal).Position = UDim2.new(1, -196, 1, -34)
	Btn(b, "Nhập", "primary", 90, 30, function()
		local ok, data = pcall(function() return HttpService:JSONDecode(box.Text) end)
		if not ok or type(data) ~= "table" or (data.jobs == nil and data.notes == nil and data.quick == nil) then err.Text = "JSON không hợp lệ hoặc không phải dữ liệu MinZ Note"; return end
		local keep = {}
		for k, v in pairs(S) do keep[k] = v end
		mergeLoaded(sanitizeData(data))
		for k, v in pairs(keep) do S[k] = v end
		for _, h in ipairs(resetHooks) do h() end
		markDirty(); flush(); invalidate(); closeModal(); notify("success", "Đã nhập dữ liệu")
	end).Position = UDim2.new(1, -104, 1, -34)
end

local function buildSettings(p)
	local s = Scroll(p, UDim2.fromScale(1, 1))
	local setT = {}
	-- scale
	local r1 = SRow(s, "Kích thước giao diện", 82)
	local scaleLbl = Text(r1, "", 13, C.accent, F.Semi, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 52), Size = UDim2.fromOffset(44, 18), TextXAlignment = Enum.TextXAlignment.Right })
	local sl
	local function setScale(v, fromSlider)
		S.scale = math.floor(v * 100 + 0.5) / 100; scaleLbl.Text = math.floor(S.scale * 100 + 0.5) .. "%"
		if not fromSlider then sl.set(S.scale, false) end
		applyUI(); markDirty()
		if not fromSlider then flush() end
	end
	local presets = Frame(r1, UDim2.new(0, 190, 0, 26)); presets.AnchorPoint = Vector2.new(1, 0); presets.Position = UDim2.new(1, -10, 0, 8); HList(presets, 4)
	for _, pr in ipairs({ { "Nhỏ", 0.85 }, { "Vừa", 1 }, { "Lớn", 1.15 } }) do Btn(presets, pr[1], "sec", 60, 26, function() setScale(pr[2], false) end) end
	local slHold = Frame(r1, UDim2.new(1, -80, 0, 16)); slHold.Position = UDim2.fromOffset(12, 56)
	sl = Slider(slHold, 0.7, 1.3, S.scale, function(v) setScale(v, true) end)
	slHold:FindFirstChildOfClass("Frame").Position = UDim2.fromOffset(0, 4)
	scaleLbl.Text = math.floor(S.scale * 100 + 0.5) .. "%"
	-- transparency
	local r2 = SRow(s, "Độ trong suốt giao diện", 56)
	local trLbl = Text(r2, "", 13, C.accent, F.Semi, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 30), Size = UDim2.fromOffset(44, 18), TextXAlignment = Enum.TextXAlignment.Right })
	local trHold = Frame(r2, UDim2.new(1, -80, 0, 16)); trHold.Position = UDim2.fromOffset(12, 34)
	local tsl = Slider(trHold, 0, 0.4, S.transp, function(v) S.transp = math.floor(v * 100 + 0.5) / 100; trLbl.Text = math.floor(S.transp * 100 + 0.5) .. "%"; applyUI(); markDirty() end)
	trHold:FindFirstChildOfClass("Frame").Position = UDim2.fromOffset(0, 4)
	trLbl.Text = math.floor(S.transp * 100 + 0.5) .. "%"
	-- toggles
	local function T(key, title, after)
		local r = SRow(s, title)
		setT[key] = Toggle(r, S[key], function(v) S[key] = v; applyUI(); markDirty(); flush(); if after then after() end end)
	end
	T("compact", "Chế độ gọn"); T("sidebar", "Thu gọn thanh bên"); T("anim", "Bật hiệu ứng chuyển động"); T("notif", "Bật thông báo")
	-- reset
	local r3 = Frame(s, UDim2.new(1, 0, 0, 32)); HList(r3, 6)
	Btn(r3, "Đặt lại cài đặt", "sec", 130, 32, function()
		for k, v in pairs(DEFAULT_SETTINGS) do S[k] = v end
		sl.set(S.scale, false); tsl.set(S.transp, false); scaleLbl.Text = "100%"; trLbl.Text = "0%"
		for k, set in pairs(setT) do set(S[k]) end
		applyUI(); markDirty(); flush(); notify("success", "Đã đặt lại cài đặt")
	end)
	Btn(r3, "Xóa toàn bộ dữ liệu", "danger", 150, 32, function()
		confirm("Xóa toàn bộ dữ liệu?", "Tất cả đơn, ghi chú, lịch sử Job ID và thời gian làm sẽ bị xóa. Không thể hoàn tác.", "Xóa hết", function()
			D.jobs, D.notes, D.history, D.totalSeconds = {}, {}, {}, 0
			D.quick = { note = "", checklist = {} }
			Timer.state, Timer.acc, Timer.jobId = "idle", 0, nil
			for _, h in ipairs(resetHooks) do h() end
			markDirty(); invalidate(); updateTimerUI(); notify("success", "Đã xóa toàn bộ dữ liệu")
		end, true)
	end)
	local r4 = Frame(s, UDim2.new(1, 0, 0, 32)); HList(r4, 6)
	Btn(r4, "Xuất JSON", "sec", 110, 32, function()
		copyText(HttpService:JSONEncode({ jobs = D.jobs, notes = D.notes, history = D.history, quick = D.quick, totalSeconds = D.totalSeconds }), "Xuất dữ liệu (JSON)")
	end)
	Btn(r4, "Nhập JSON", "sec", 110, 32, importDialog)
	local about = Card(s, UDim2.new(1, 0, 0, 92))
	Text(about, "MINZ NOTE  ·  v" .. CFG.Version .. "  ·  By MinZ", 14, C.accent, F.Semi, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 20) })
	Text(about, "Manage Your Jobs. Keep Everything Organized.\nPhím tắt ẩn/hiện: RightControl  ·  Nút M nổi ở mép trái màn hình.", 13, C.muted, F.Reg, { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 36), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local function yn(b) return b and "✔" or "✘" end
	Text(about, "Executor: lưu file " .. yn(hasFS) .. "  ·  clipboard " .. yn(type(setclipboard) == "function" or type(toclipboard) == "function") .. "  ·  gethui " .. yn(type(gethui) == "function"), 12, C.muted, F.Reg, { Position = UDim2.fromOffset(12, 68), Size = UDim2.new(1, -24, 0, 18) })
	HomeUI.syncSidebarToggle = function() if setT.sidebar then setT.sidebar(S.sidebar) end end
end

--========================== BUILD ==========================
local builders = { home = buildHome, jobs = buildJobs, notes = buildNotes, join = buildJoin, timer = buildTimer, stats = buildStats, tools = buildTools, settings = buildSettings }
for name, fn in pairs(builders) do
	local ok, e = pcall(fn, pages[name])
	if not ok then warn("[MinZ Note] Lỗi dựng trang " .. name .. ": " .. tostring(e)); notify("error", "Lỗi dựng trang " .. name) end
end

-- Title bar actions
menuBtn.Activated:Connect(function() S.sidebar = not S.sidebar; applyUI(); markDirty(); flush(); if HomeUI.syncSidebarToggle then HomeUI.syncSidebarToggle() end end)
closeBtn.Activated:Connect(function() setVisible(false) end)
minBtn.Activated:Connect(function()
	minimized = not minimized
	if minimized then
		tw(win, { Size = UDim2.fromOffset(curSize.X, 40) }, 0.18); task.delay(0.19, function() if minimized then body.Visible = false end end)
	else
		body.Visible = true; tw(win, { Size = UDim2.fromOffset(curSize.X, curSize.Y) }, 0.18)
	end
end)

-- Resize (kéo góc phải dưới; chỉ phóng to từ 680×430, tắt khi Compact/thu nhỏ)
local grip = New("TextButton", { Parent = win, Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	Text = "⇲", TextColor3 = C.muted, TextSize = 15, Font = F.Reg, AutoButtonColor = false, ZIndex = 5, BorderSizePixel = 0 })
grip.InputBegan:Connect(function(i)
	if S.compact or minimized then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		local st, si, sp, sc = curSize, i.Position, win.Position, uiScale.Scale
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local maxW, maxH = math.max(CFG.W, math.min(960, (vp.X - 16) / sc)), math.max(CFG.H, math.min(640, (vp.Y - 16) / sc))
		local mv = UIS.InputChanged:Connect(function(m)
			if m.UserInputType == Enum.UserInputType.MouseMovement or m.UserInputType == Enum.UserInputType.Touch then
				local d = (m.Position - si) / sc
				local nw, nh = math.clamp(st.X + d.X, CFG.W, maxW), math.clamp(st.Y + d.Y, CFG.H, maxH)
				userSize = Vector2.new(nw, nh); curSize = userSize
				win.Size = UDim2.fromOffset(nw, nh)
				win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + (nw - st.X) * sc / 2, sp.Y.Scale, sp.Y.Offset + (nh - st.Y) * sc / 2)
			end
		end)
		local ec; ec = i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then mv:Disconnect(); ec:Disconnect() end
		end)
	end
end)

-- Drag window (kết nối InputChanged chỉ tồn tại trong lúc kéo)
titlebar.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		local sp, si = win.Position, i.Position
		local mv = UIS.InputChanged:Connect(function(m)
			if m.UserInputType == Enum.UserInputType.MouseMovement or m.UserInputType == Enum.UserInputType.Touch then
				local d = m.Position - si
				local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
				local nx = math.clamp(sp.X.Offset + d.X, -vp.X * sp.X.Scale, vp.X * (1 - sp.X.Scale))
				local ny = math.clamp(sp.Y.Offset + d.Y, -vp.Y * sp.Y.Scale, vp.Y * (1 - sp.Y.Scale))
				win.Position = UDim2.new(sp.X.Scale, nx, sp.Y.Scale, ny)
			end
		end)
		local ec; ec = i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then mv:Disconnect(); ec:Disconnect() end
		end)
	end
end)

-- Toggle UI: RightControl + nút nổi (ẩn/hiện, không hủy GUI, giữ nguyên trang/trạng thái)
conns[#conns + 1] = UIS.InputBegan:Connect(function(i, gp)
	if not gp and i.KeyCode == Enum.KeyCode.RightControl then setVisible(not visible) end
end)
local floatBtn = New("TextButton", { Parent = gui, Size = UDim2.fromOffset(38, 38), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), BackgroundColor3 = C.primary,
	Text = "M", TextColor3 = C.text, TextSize = 20, Font = F.Bold, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 5 }, { Corner(19), Stroke(C.border) })
floatBtn.Activated:Connect(function() setVisible(not visible) end)

-- Scale theo kích thước màn hình
local function hookCamera()
	local cam = workspace.CurrentCamera
	if cam then conns[#conns + 1] = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() tw(uiScale, { Scale = targetScale() }, 0.1) end) end
end
hookCamera()
conns[#conns + 1] = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)

gui.Destroying:Connect(function() for _, c in ipairs(conns) do c:Disconnect() end; Timer.state = "idle" end)

--========================== START ==========================
applyUI()
invalidate()
showPage("home")
updateTimerUI()
setStatus(persistent and "● Đã lưu" or "● Chỉ lưu trong phiên", persistent and C.ok or C.muted)
setVisible(true)
if loadMsg then notify(persistent and "success" or "warn", loadMsg)
elseif not persistent then notify("warn", "Executor không hỗ trợ lưu file — dữ liệu chỉ lưu trong phiên") end
