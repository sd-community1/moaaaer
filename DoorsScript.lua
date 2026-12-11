--[[
══════════════════════════════════════════════════════════════════════
  DOORS PANEL  v3  -  LocalScript
  الإصدار 3: إعادة كتابة كاملة لنظام الكشف

  لماذا كان v2 يحدد أشياء خاطئة؟
    كان يمسح Workspace كله ويطابق أي اسم يحتوي على كلمة مثل "door" أو "book"،
    فكان يلتقط الأثاث والرفوف وحتى أجزاء الديكور.

  الآن:
    * يمسح فقط Workspace.CurrentRooms (الغرف الحقيقية للعبة، أسماؤها أرقام).
    * العناصر تُعرَّف بأسمائها الدقيقة (قاموس) أو بوجود ProximityPrompt
      باسم "ModulePrompt" (أي شيء تلتقطه فعليًا).
    * لكل غرفة باب رئيسي واحد فقط: CurrentRooms[n].Door
    * نطاق الغرف حقيقي: الغرفة الحالية من LocalPlayer:GetAttribute("CurrentRoom")
      وكل غرفة خارج النطاق يُحذف ESP الخاص بها فورًا.
    * الوحوش بأسمائها الدقيقة (RushMoving, AmbushMoving, A60 ...).
══════════════════════════════════════════════════════════════════════
--]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local CoreGui           = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ══════════════════════════════════════════════════════════
-- الإعدادات
-- ══════════════════════════════════════════════════════════
local Config = {
    WalkSpeed    = 24,
    ESPMode      = "Both",   -- "Text" | "Hitbox" | "Both"
    ESPRoomRange = 3,        -- عدد الغرف حول الغرفة الحالية

    Features = {
        Speed      = false,
        ItemESP    = true,   -- مفتاح رئيسي للعناصر
        CatKeys    = true,
        CatLevers  = true,
        CatGold    = true,
        CatBooks   = true,
        CatOther   = true,
        DoorESP    = true,
        DoorBlock  = false,  -- يعطّل الأبواب المزيفة (Dupe) فقط
        MonsterESP = true,
        MonsterWarn= true,
        Debug      = false,
    },

    Colors = {
        Key     = Color3.fromRGB(255, 214, 10),
        Lever   = Color3.fromRGB(90, 190, 255),
        Gold    = Color3.fromRGB(255, 165, 0),
        Book    = Color3.fromRGB(190, 140, 255),
        Other   = Color3.fromRGB(235, 235, 235),
        Door    = Color3.fromRGB(255, 255, 255),
        Fake    = Color3.fromRGB(255, 60, 60),
        Monster = Color3.fromRGB(255, 60, 60),
    },
}

-- ══════════════════════════════════════════════════════════
-- [6] الواجهة
-- ══════════════════════════════════════════════════════════
local GUI = {}

-- ألوان الواجهة: أبيض / أسود / رمادي فقط
local THEME = {
    bg     = Color3.fromRGB(11, 11, 11),
    panel  = Color3.fromRGB(21, 21, 21),
    row    = Color3.fromRGB(27, 27, 27),
    off    = Color3.fromRGB(62, 62, 62),
    text   = Color3.fromRGB(236, 236, 236),
    muted  = Color3.fromRGB(135, 135, 135),
    white  = Color3.fromRGB(255, 255, 255),
    black  = Color3.fromRGB(8, 8, 8),
}

local TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- ── دوال مساعدة صغيرة ──
local function make(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

local function round(inst, radius)
    return make("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local function outline(inst, transparency)
    return make("UIStroke", {
        Color = THEME.white,
        Transparency = transparency or 0.9,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, inst)
end

local function tween(inst, props)
    TweenService:Create(inst, TWEEN_INFO, props):Play()
end

-- تحديد مكان وضع الواجهة (أي بيئة تشغيل)
local function tryParent(gui, target)
    if not target then return false end
    pcall(function() gui.Parent = target end)
    return gui.Parent == target
end

-- يُستدعى من الحلقة الرئيسية لتحديث رقم الغرفة في أسفل اللوحة
function GUI:setRoom(n)
    if self.roomLabel then
        self.roomLabel.Text = "Room " .. tostring(n)
    end
end

function GUI:create()
    -- حذف أي نسخة قديمة
    local okH, hui = pcall(function() return gethui and gethui() end)
    local roots = { CoreGui, LocalPlayer:FindFirstChildOfClass("PlayerGui") }
    if okH and hui then table.insert(roots, hui) end
    for _, root in ipairs(roots) do
        pcall(function()
            local old = root:FindFirstChild("DoorsScript_GUI")
            if old then old:Destroy() end
        end)
    end

    local screenGui = make("ScreenGui", {
        Name = "DoorsScript_GUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 999,
    })
    if not (okH and hui and tryParent(screenGui, hui)) then
        if not tryParent(screenGui, CoreGui) then
            screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
    end

    -- ══════════ الإطار الرئيسي ══════════
    local W, H = 290, 392
    local main = make("Frame", {
        Name = "Main",
        Size = UDim2.fromOffset(W, H),
        Position = UDim2.new(0, 16, 0.5, -H / 2),
        BackgroundColor3 = THEME.bg,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Active = true,
    }, screenGui)
    round(main, 14)
    outline(main, 0.85)

    -- ══════════ الهيدر (للسحب) ══════════
    local header = make("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundTransparency = 1,
    }, main)

    make("TextLabel", {
        Position = UDim2.fromOffset(16, 8),
        Size = UDim2.fromOffset(160, 20),
        BackgroundTransparency = 1,
        Text = "DOORS",
        Font = Enum.Font.GothamBlack,
        TextSize = 17,
        TextColor3 = THEME.white,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    make("TextLabel", {
        Position = UDim2.fromOffset(16, 28),
        Size = UDim2.fromOffset(160, 14),
        BackgroundTransparency = 1,
        Text = "control panel",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = THEME.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local minBtn = make("TextButton", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, -40, 0.5, -14),
        BackgroundColor3 = THEME.row,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "-",
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        TextColor3 = THEME.text,
    }, header)
    round(minBtn, 8)
    outline(minBtn, 0.88)

    make("Frame", {
        Position = UDim2.fromOffset(0, 47),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = THEME.white,
        BackgroundTransparency = 0.92,
        BorderSizePixel = 0,
    }, main)

    -- ══════════ الجسم ══════════
    local body = make("Frame", {
        Name = "Body",
        Position = UDim2.fromOffset(0, 48),
        Size = UDim2.new(1, 0, 1, -48),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, main)

    -- شريط التبويبات
    local tabBar = make("Frame", {
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
    }, body)
    round(tabBar, 9)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3),
        PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3),
    }, tabBar)
    local tabInner = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, tabBar)

    -- حاوية الصفحات
    local pagesFrame = make("Frame", {
        Position = UDim2.fromOffset(0, 50),
        Size = UDim2.new(1, 0, 1, -50 - 28),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, body)

    -- الفوتر
    local footer = make("Frame", {
        Position = UDim2.new(0, 0, 1, -28),
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
    }, body)
    make("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = THEME.white,
        BackgroundTransparency = 0.94,
        BorderSizePixel = 0,
    }, footer)
    self.roomLabel = make("TextLabel", {
        Position = UDim2.fromOffset(16, 0),
        Size = UDim2.new(0.5, -16, 1, 0),
        BackgroundTransparency = 1,
        Text = "Room -",
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, footer)
    make("TextLabel", {
        Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.new(0.5, -16, 1, 0),
        BackgroundTransparency = 1,
        Text = "RightShift = hide",
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = THEME.muted,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, footer)

    -- ══════════ بناء الصفحات والعناصر ══════════
    local counters = setmetatable({}, { __mode = "k" })
    local function nextOrder(page)
        counters[page] = (counters[page] or 0) + 1
        return counters[page]
    end

    local function newPage()
        local sf = make("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = THEME.muted,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
        }, pagesFrame)
        make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, sf)
        make("UIPadding", {
            PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14),
        }, sf)
        return sf
    end

    local function section(page, text)
        make("TextLabel", {
            LayoutOrder = nextOrder(page),
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundTransparency = 1,
            Text = string.upper(text),
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = THEME.muted,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, page)
    end

    local function makeRow(page, height)
        local row = make("Frame", {
            LayoutOrder = nextOrder(page),
            Size = UDim2.new(1, 0, 0, height),
            BackgroundColor3 = THEME.row,
            BorderSizePixel = 0,
        }, page)
        round(row, 9)
        outline(row, 0.93)
        return row
    end

    local function rowTitle(row, title, desc, rightPad)
        make("TextLabel", {
            Position = UDim2.fromOffset(12, desc and 8 or 0),
            Size = UDim2.new(1, -rightPad, 0, desc and 18 or row.Size.Y.Offset),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = THEME.text,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, row)
        if desc then
            make("TextLabel", {
                Position = UDim2.fromOffset(12, 26),
                Size = UDim2.new(1, -rightPad, 0, 16),
                BackgroundTransparency = 1,
                Text = desc,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextColor3 = THEME.muted,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, row)
        end
    end

    -- زر تشغيل/إيقاف (Switch)
    local function toggle(page, title, desc, key, onChange)
        local row = makeRow(page, desc and 50 or 42)
        rowTitle(row, title, desc, 70)

        local track = make("Frame", {
            Size = UDim2.fromOffset(38, 22),
            Position = UDim2.new(1, -50, 0.5, -11),
            BorderSizePixel = 0,
        }, row)
        round(track, 11)
        local knob = make("Frame", { Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 }, track)
        round(knob, 8)

        local function render(on, animate)
            local tc = on and THEME.white or THEME.off
            local kc = on and THEME.black or THEME.muted
            local kp = on and UDim2.fromOffset(19, 3) or UDim2.fromOffset(3, 3)
            if animate then
                tween(track, { BackgroundColor3 = tc })
                tween(knob, { BackgroundColor3 = kc, Position = kp })
            else
                track.BackgroundColor3 = tc
                knob.BackgroundColor3 = kc
                knob.Position = kp
            end
        end
        render(Config.Features[key], false)

        local hit = make("TextButton", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 2,
        }, row)
        hit.MouseButton1Click:Connect(function()
            Config.Features[key] = not Config.Features[key]
            render(Config.Features[key], true)
            if onChange then onChange(Config.Features[key]) end
        end)
    end

    -- زر زيادة/نقصان قيمة
    local function stepper(page, title, minV, maxV, step, getV, setV)
        local row = makeRow(page, 42)
        rowTitle(row, title, nil, 130)

        local function smallBtn(text, xOffset)
            local b = make("TextButton", {
                Size = UDim2.fromOffset(26, 26),
                Position = UDim2.new(1, xOffset, 0.5, -13),
                BackgroundColor3 = THEME.panel,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = text,
                Font = Enum.Font.GothamBold,
                TextSize = 15,
                TextColor3 = THEME.text,
            }, row)
            round(b, 7)
            outline(b, 0.86)
            return b
        end
        local minus = smallBtn("-", -108)
        local value = make("TextLabel", {
            Size = UDim2.fromOffset(36, 26),
            Position = UDim2.new(1, -76, 0.5, -13),
            BackgroundTransparency = 1,
            Text = tostring(getV()),
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextColor3 = THEME.white,
        }, row)
        local plus = smallBtn("+", -38)

        local function change(delta)
            setV(math.clamp(getV() + delta, minV, maxV))
            value.Text = tostring(getV())
        end
        minus.MouseButton1Click:Connect(function() change(-step) end)
        plus.MouseButton1Click:Connect(function() change(step) end)
    end

    -- قائمة منسدلة (تتوسع داخل الصفحة بدون ما تنقص أو تتقطع)
    local function dropdown(page, title, options, getV, setV, onChange)
        local holder = make("Frame", {
            LayoutOrder = nextOrder(page),
            Size = UDim2.new(1, 0, 0, 42),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = THEME.row,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, page)
        round(holder, 9)
        outline(holder, 0.93)
        make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, holder)

        local head = make("TextButton", {
            LayoutOrder = 1,
            Size = UDim2.new(1, 0, 0, 42),
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            Text = "",
        }, holder)
        make("TextLabel", {
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -130, 1, 0),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = THEME.text,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, head)

        local pill = make("TextLabel", {
            Size = UDim2.fromOffset(98, 26),
            Position = UDim2.new(1, -110, 0.5, -13),
            BackgroundColor3 = THEME.panel,
            BorderSizePixel = 0,
            Text = "",
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextColor3 = THEME.white,
        }, head)
        round(pill, 7)
        outline(pill, 0.86)
        local chevron = make("TextLabel", {
            Size = UDim2.fromOffset(16, 26),
            Position = UDim2.new(1, -18, 0, 0),
            BackgroundTransparency = 1,
            Text = "v",
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = THEME.muted,
        }, pill)

        local list = make("Frame", {
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Visible = false,
        }, holder)
        make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, list)
        make("UIPadding", {
            PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        }, list)

        local dots = {}
        local function refresh()
            for _, opt in ipairs(options) do
                if opt.value == getV() then pill.Text = opt.label end
                dots[opt.value].Visible = (opt.value == getV())
            end
        end

        for i, opt in ipairs(options) do
            local ob = make("TextButton", {
                LayoutOrder = i,
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = THEME.panel,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
            }, list)
            round(ob, 7)
            make("TextLabel", {
                Position = UDim2.fromOffset(10, 0),
                Size = UDim2.new(1, -30, 1, 0),
                BackgroundTransparency = 1,
                Text = opt.label,
                Font = Enum.Font.Gotham,
                TextSize = 12,
                TextColor3 = THEME.text,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, ob)
            local dot = make("Frame", {
                Size = UDim2.fromOffset(6, 6),
                Position = UDim2.new(1, -16, 0.5, -3),
                BackgroundColor3 = THEME.white,
                BorderSizePixel = 0,
            }, ob)
            round(dot, 3)
            dots[opt.value] = dot

            ob.MouseButton1Click:Connect(function()
                setV(opt.value)
                refresh()
                list.Visible = false
                chevron.Text = "v"
                if onChange then onChange(opt.value) end
            end)
        end
        refresh()

        head.MouseButton1Click:Connect(function()
            list.Visible = not list.Visible
            chevron.Text = list.Visible and "^" or "v"
        end)
    end

    -- يُستدعى عند أي تغيير يخص ESP حتى يُعاد رسم كل شيء بالإعدادات الجديدة
    local function espChanged()
        if GUI.onESPChanged then GUI.onESPChanged() end
    end

    -- ══════════ التبويبات ══════════
    local tabDefs = { "Player", "ESP", "Alerts" }
    local tabs = {}
    local function selectTab(name)
        for n, t in pairs(tabs) do
            local active = (n == name)
            t.page.Visible = active
            tween(t.btn, {
                BackgroundTransparency = active and 0 or 1,
                TextColor3 = active and THEME.black or THEME.muted,
            })
        end
    end
    for i, name in ipairs(tabDefs) do
        local btn = make("TextButton", {
            Position = UDim2.new((i - 1) / #tabDefs, 0, 0, 0),
            Size = UDim2.new(1 / #tabDefs, 0, 1, 0),
            BackgroundColor3 = THEME.white,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = name,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextColor3 = THEME.muted,
        }, tabInner)
        round(btn, 7)
        tabs[name] = { btn = btn, page = newPage() }
        btn.MouseButton1Click:Connect(function() selectTab(name) end)
    end

    -- ── صفحة Player ──
    local pPlayer = tabs.Player.page
    section(pPlayer, "Movement")
    toggle(pPlayer, "Speed boost", "Keeps WalkSpeed locked every frame", "Speed")
    stepper(pPlayer, "Speed value", 16, 60, 2,
        function() return Config.WalkSpeed end,
        function(v) Config.WalkSpeed = v end)

    -- ── صفحة ESP ──
    local pESP = tabs.ESP.page
    section(pESP, "Display")
    dropdown(pESP, "ESP style", {
        { label = "Text",   value = "Text" },
        { label = "Hitbox", value = "Hitbox" },
        { label = "Both",   value = "Both" },
    }, function() return Config.ESPMode end,
       function(v) Config.ESPMode = v end,
       espChanged)
    dropdown(pESP, "Range", {
        { label = "1 room",  value = 1 },
        { label = "2 rooms", value = 2 },
        { label = "3 rooms", value = 3 },
        { label = "5 rooms", value = 5 },
    }, function() return Config.ESPRoomRange end,
       function(v) Config.ESPRoomRange = v end,
       espChanged)
    section(pESP, "Targets")
    toggle(pESP, "Items (master)", "Everything you can pick up", "ItemESP", espChanged)
    toggle(pESP, "Keys", "Keys and electrical keys", "CatKeys", espChanged)
    toggle(pESP, "Levers / breakers", "Levers and breaker poles", "CatLevers", espChanged)
    toggle(pESP, "Gold", "Gold piles", "CatGold", espChanged)
    toggle(pESP, "Books", "Library hint books", "CatBooks", espChanged)
    toggle(pESP, "Other items", "Lighter, vitamins, bandage...", "CatOther", espChanged)
    toggle(pESP, "Doors", "One exit door per room", "DoorESP", espChanged)
    toggle(pESP, "Block fake doors", "Disables Dupe fake doors only", "DoorBlock", espChanged)

    -- ── صفحة Alerts ──
    local pAlerts = tabs.Alerts.page
    section(pAlerts, "Monsters")
    toggle(pAlerts, "Monster ESP", "Highlights every entity", "MonsterESP", espChanged)
    toggle(pAlerts, "Warning banner", "Alerts you when one appears", "MonsterWarn")
    section(pAlerts, "Developer")
    toggle(pAlerts, "Debug log", "Prints unknown models to console", "Debug")

    selectTab("Player")

    -- ══════════ السحب ══════════
    local dragging, dragStart, startPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y
            )
        end
    end)

    -- ══════════ تصغير / إخفاء ══════════
    local collapsed = false
    minBtn.MouseButton1Click:Connect(function()
        collapsed = not collapsed
        minBtn.Text = collapsed and "+" or "-"
        tween(main, { Size = UDim2.fromOffset(W, collapsed and 48 or H) })
    end)

    UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then
            main.Visible = not main.Visible
        end
    end)

    self.ScreenGui = screenGui
    self.MainFrame = main
    return screenGui
end


-- ══════════════════════════════════════════════════════════
-- [7] قواعد البيانات (أسماء الكائنات داخل اللعبة)
-- ══════════════════════════════════════════════════════════

-- عناصر تُعرف باسمها الدقيق. { الاسم المعروض, الفئة }
local ITEM_DB = {
    KeyObtain             = { "Key",            "keys"   },
    ElectricalKeyObtain   = { "Electrical Key", "keys"   },
    SkeletonKey           = { "Skeleton Key",   "keys"   },
    LeverForGate          = { "Lever",          "levers" },
    LiveBreakerPolePickup = { "Breaker",        "levers" },
    LiveHintBook          = { "Book",           "books"  },
    GoldPile              = { "Gold",           "gold"   },
    Lighter               = { "Lighter",        "other"  },
    Flashlight            = { "Flashlight",     "other"  },
    Vitamins              = { "Vitamins",       "other"  },
    Bandage               = { "Bandage",        "other"  },
    Lockpicks             = { "Lockpicks",      "other"  },
    Crucifix              = { "Crucifix",       "other"  },
    Battery               = { "Battery",        "other"  },
    Smoothie              = { "Smoothie",       "other"  },
    Straplight            = { "Straplight",     "other"  },
    Shakelight            = { "Shakelight",     "other"  },
    Bulklight             = { "Bulklight",      "other"  },
    Glowsticks            = { "Glowsticks",     "other"  },
}

-- كلمات تُستبعد من كشف "Other" (أماكن اختباء وأثاث وأبواب)
local OTHER_IGNORE = {
    "drawer", "wardrobe", "closet", "locker", "toolshed", "bed", "door",
    "lock", "hide", "fridge", "cabinet", "shelf", "crucifixwall",
}

-- وحوش بأسمائها الدقيقة (بحروف صغيرة) -> الاسم المعروض
-- ملاحظة: بعض الأسماء من مصادر عامة وقد تتغير بين التحديثات. فعّل Debug لرؤية أي اسم ناقص.
local ENTITY_DB = {
    rushmoving          = "Rush",
    ambushmoving        = "Ambush",
    a60                 = "A-60",
    a120                = "A-120",
    backdoorrush        = "Blitz",
    backdoorlookman     = "Lookman",
    jeffthekiller       = "Jeff",
    figurerig           = "Figure",
    eyes                = "Eyes",
    eyestalk            = "Eyestalk",
    screech             = "Screech",
    halt                = "Halt",
    seekmoving          = "Seek",
    seekmovingnewclone  = "Seek",
    giggleceiling       = "Giggle",
    gloombatswarm       = "Gloombat",
    monumententity      = "Monument",
    sallymoving         = "Sally",
    snare               = "Snare",
    glitch              = "Glitch",
    dupe                = "Dupe",
    caw                 = "Caw",
    hastemoving         = "Haste",
}

local CATEGORY_FLAG = {
    keys = "CatKeys", levers = "CatLevers", gold = "CatGold",
    books = "CatBooks", other = "CatOther",
}
local CATEGORY_COLOR = {
    keys = Config.Colors.Key, levers = Config.Colors.Lever, gold = Config.Colors.Gold,
    books = Config.Colors.Book, other = Config.Colors.Other,
}

-- ══════════════════════════════════════════════════════════
-- [8] حالة الغرف + نظام ESP
-- ══════════════════════════════════════════════════════════
local scanned = {}   -- scanned[roomModel] = true  (غرف داخل النطاق تم مسحها)

local function labelFn(name)
    return function(dist)
        return string.format("%s [%dm]", name, math.floor(dist))
    end
end

local function pickAdornee(target)
    if target:IsA("BasePart") then return target end
    if target:IsA("Model") and target.PrimaryPart then return target.PrimaryPart end
    return target:FindFirstChildWhichIsA("BasePart", true)
end

local ESP = { entries = {}, folder = nil }

local function espFolder()
    if ESP.folder and ESP.folder.Parent then return ESP.folder end
    local f = Instance.new("Folder")
    f.Name = "DoorsESP"
    f.Parent = GUI.ScreenGui
    ESP.folder = f
    return f
end

function ESP.add(target, getText, color, room, tries)
    if ESP.entries[target] then return end
    tries = tries or 0
    local adornee = pickAdornee(target)
    if not adornee then
        -- الكائن قد لا تكون أجزاؤه حُمّلت بعد: نعيد المحاولة عدة مرات
        if tries < 5 then
            task.delay(0.4, function()
                if target.Parent and (room == nil or scanned[room]) then
                    ESP.add(target, getText, color, room, tries + 1)
                end
            end)
        end
        return
    end

    local entry = { target = target, adornee = adornee, getText = getText, room = room }
    local folder = espFolder()
    local mode = Config.ESPMode

    if mode == "Hitbox" or mode == "Both" then
        local box = Instance.new("SelectionBox")
        box.Adornee = target
        box.Color3 = color
        box.SurfaceColor3 = color
        box.SurfaceTransparency = 0.88
        box.LineThickness = 0.035
        box.Parent = folder
        entry.box = box
    end

    if mode == "Text" or mode == "Both" then
        local bb = Instance.new("BillboardGui")
        bb.Adornee = adornee
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(150, 22)
        bb.StudsOffset = Vector3.new(0, 2.5, 0)
        bb.MaxDistance = 400
        bb.Parent = folder

        local tl = Instance.new("TextLabel")
        tl.Size = UDim2.fromScale(1, 1)
        tl.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
        tl.BackgroundTransparency = 0.3
        tl.BorderSizePixel = 0
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 12
        tl.TextColor3 = color
        tl.Text = getText(0)
        tl.Parent = bb
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 5); c.Parent = tl
        local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = 1; s.Transparency = 0.4; s.Parent = tl
        entry.bb, entry.label = bb, tl
    end

    ESP.entries[target] = entry
end

function ESP.remove(target)
    local e = ESP.entries[target]
    if not e then return end
    if e.box then e.box:Destroy() end
    if e.bb then e.bb:Destroy() end
    ESP.entries[target] = nil
end

function ESP.clearAll()
    for t in pairs(ESP.entries) do ESP.remove(t) end
end

function ESP.clearRoom(room)
    for t, e in pairs(ESP.entries) do
        if e.room == room then ESP.remove(t) end
    end
end

-- تحديث النصوص والمسافات + حذف الكائنات التي اختفت (التقطها اللاعب مثلًا)
local function refreshEntries()
    local rooms = Workspace:FindFirstChild("CurrentRooms")
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    for target, e in pairs(ESP.entries) do
        if (not target.Parent) or (not e.adornee.Parent) then
            ESP.remove(target)
        elseif e.room and (not rooms or not target:IsDescendantOf(rooms)) then
            ESP.remove(target)
        elseif e.label and root then
            e.label.Text = e.getText((e.adornee.Position - root.Position).Magnitude)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [9] كشف العناصر داخل الغرف
-- ══════════════════════════════════════════════════════════
local function hasEntryAncestor(obj, stop)
    local p = obj.Parent
    while p and p ~= stop do
        if ESP.entries[p] then return true end
        p = p.Parent
    end
    return false
end

local function addItem(target, name, category, room)
    if not (Config.Features.ItemESP and Config.Features[CATEGORY_FLAG[category]]) then return end
    if ESP.entries[target] or hasEntryAncestor(target, room) then return end
    ESP.add(target, labelFn(name), CATEGORY_COLOR[category], room)
end

local function looksIgnorable(name)
    local l = name:lower()
    for _, w in ipairs(OTHER_IGNORE) do
        if l:find(w, 1, true) then return true end
    end
    return false
end

-- يفحص كائنًا واحدًا داخل غرفة: هل هو عنصر؟
local function considerObject(obj, room)
    local def = ITEM_DB[obj.Name]
    if def and (obj:IsA("Model") or obj:IsA("BasePart")) then
        addItem(obj, def[1], def[2], room)
        return
    end

    -- أي شيء يمكن التقاطه فعليًا يملك ProximityPrompt باسم ModulePrompt
    if obj.Name == "ModulePrompt" and obj:IsA("ProximityPrompt") then
        local cur, firstModel = obj.Parent, nil
        while cur and cur ~= room do
            if ITEM_DB[cur.Name] then return end      -- عولج بالاسم الدقيق
            if not firstModel and cur:IsA("Model") then firstModel = cur end
            cur = cur.Parent
        end
        local target = firstModel or obj.Parent
        if target and target ~= room and not looksIgnorable(target.Name) then
            local l = target.Name:lower()
            local cat = "other"
            if l:find("gold", 1, true) then cat = "gold"
            elseif l:find("key", 1, true) then cat = "keys"
            elseif l:find("book", 1, true) then cat = "books"
            elseif l:find("lever", 1, true) or l:find("breaker", 1, true) then cat = "levers" end
            addItem(target, target.Name, cat, room)
        end
    end
end

local function scanRoomItems(room)
    if not Config.Features.ItemESP then return end
    local list = room:GetDescendants()
    for i, obj in ipairs(list) do
        considerObject(obj, room)
        if i % 600 == 0 then task.wait() end   -- لا نجمّد اللعبة
    end
end

-- ══════════════════════════════════════════════════════════
-- [10] الأبواب
-- ══════════════════════════════════════════════════════════
local blockedFake = {}

local function disablePrompts(model)
    if blockedFake[model] then return end
    local list = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            d.Enabled = false
            table.insert(list, d)
        end
    end
    blockedFake[model] = list
end

local function restoreFakeDoors()
    for model, list in pairs(blockedFake) do
        for _, p in ipairs(list) do
            if p.Parent then p.Enabled = true end
        end
        blockedFake[model] = nil
    end
end

-- باب واحد رئيسي لكل غرفة (CurrentRooms[n].Door) يقود إلى الغرفة n+1
local function syncDoors(room, num, current)
    local door = room:FindFirstChild("Door")
    if door and door:IsA("Model") then
        local want = Config.Features.DoorESP and (num == nil or num >= current)
        if want then
            if not ESP.entries[door] then
                ESP.add(door, function(dist)
                    local locked = door:FindFirstChild("Lock") ~= nil
                    return string.format("Door %s%s [%dm]",
                        num and tostring(num + 1) or "?",
                        locked and " (locked)" or "",
                        math.floor(dist))
                end, Config.Colors.Door, room)
            end
        else
            ESP.remove(door)
        end
    end

    -- أبواب Dupe المزيفة
    for _, child in ipairs(room:GetChildren()) do
        if child.Name == "SideroomDupe" then
            local fake = child:FindFirstChild("DoorFake")
            local inner = fake and fake:FindFirstChild("Door")
            if inner then
                if Config.Features.DoorESP then
                    ESP.add(inner, labelFn("FAKE door"), Config.Colors.Fake, room)
                end
                if Config.Features.DoorBlock then
                    disablePrompts(fake)
                end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [11] الوحوش + تحذير الشاشة
-- ══════════════════════════════════════════════════════════
local MonsterUI = { label = nil, token = 0 }

function MonsterUI.create(parent)
    local l = Instance.new("TextLabel")
    l.Name = "MonsterWarning"
    l.Size = UDim2.fromOffset(300, 38)
    l.AnchorPoint = Vector2.new(0.5, 0)
    l.Position = UDim2.new(0.5, 0, 0, 20)
    l.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
    l.BackgroundTransparency = 0.05
    l.BorderSizePixel = 0
    l.Text = ""
    l.TextColor3 = Color3.fromRGB(255, 255, 255)
    l.TextSize = 14
    l.Font = Enum.Font.GothamBold
    l.Visible = false
    l.ZIndex = 10
    l.Parent = parent
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = l
    local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(255, 255, 255); s.Thickness = 1.5; s.Transparency = 0.2; s.Parent = l
    MonsterUI.label = l
end

function MonsterUI.show(name)
    local l = MonsterUI.label
    if not l then return end
    MonsterUI.token = MonsterUI.token + 1
    local token = MonsterUI.token
    l.Text = "WARNING  |  " .. name
    l.Visible = true
    task.delay(3, function()
        if token == MonsterUI.token and l.Parent then l.Visible = false end
    end)
end

local seenEntities = setmetatable({}, { __mode = "k" })

local function handleEntity(obj, silent)
    if not obj:IsA("Model") or seenEntities[obj] then return end
    local display = ENTITY_DB[obj.Name:lower()]
    if not display then
        if Config.Features.Debug and obj.Parent == Workspace
            and not Players:GetPlayerFromCharacter(obj) then
            print("[DoorsPanel][debug] unknown model in Workspace:", obj.Name)
        end
        return
    end
    seenEntities[obj] = true
    if Config.Features.MonsterESP then
        ESP.add(obj, labelFn(display), Config.Colors.Monster, nil)
    end
    if Config.Features.MonsterWarn and not silent then
        MonsterUI.show(display .. " detected")
    end
    if Config.Features.Debug then
        print("[DoorsPanel][debug] entity:", obj.Name, "->", display)
    end
end

local function rescanEntities()
    table.clear(seenEntities)
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and ENTITY_DB[obj.Name:lower()] then
            handleEntity(obj, true)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [12] الغرفة الحالية + الحلقة الرئيسية
-- ══════════════════════════════════════════════════════════
local function getCurrentRoomNumber()
    local n = tonumber(LocalPlayer:GetAttribute("CurrentRoom"))
    if n then return n end
    local gd = ReplicatedStorage:FindFirstChild("GameData")
    local lr = gd and gd:FindFirstChild("LatestRoom")
    return (lr and tonumber(lr.Value)) or 0
end

local function tick()
    local rooms = Workspace:FindFirstChild("CurrentRooms")
    if not rooms then return end

    local current = getCurrentRoomNumber()
    GUI:setRoom(current)
    local range = Config.ESPRoomRange

    for _, room in ipairs(rooms:GetChildren()) do
        local num = tonumber(room.Name)
        local inRange = (num == nil) or (math.abs(num - current) <= range)
        if inRange then
            if not scanned[room] then
                scanned[room] = true
                scanRoomItems(room)
            end
            syncDoors(room, num, current)
        elseif scanned[room] then
            -- ابتعد اللاعب: نحذف ESP هذه الغرفة فورًا
            scanned[room] = nil
            ESP.clearRoom(room)
        end
    end

    for room in pairs(scanned) do
        if not room.Parent then
            scanned[room] = nil
            ESP.clearRoom(room)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [13] التشغيل
-- ══════════════════════════════════════════════════════════
local function initialize()
    if not game:IsLoaded() then game.Loaded:Wait() end

    local screenGui = GUI:create()
    MonsterUI.create(screenGui)

    local conns = {}
    local function alive() return screenGui.Parent ~= nil end

    -- تغيير أي إعداد يخص ESP: نمسح الرسم القديم ونعيد المسح بالإعدادات الجديدة
    GUI.onESPChanged = function()
        ESP.clearAll()
        table.clear(scanned)
        if not Config.Features.DoorBlock then restoreFakeDoors() end
        rescanEntities()
    end

    -- السرعة: تُعاد كل إطار حتى لو حاولت اللعبة خفضها
    table.insert(conns, RunService.Heartbeat:Connect(function()
        if not Config.Features.Speed then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed ~= Config.WalkSpeed then
            hum.WalkSpeed = Config.WalkSpeed
        end
    end))

    -- وحوش: أي نموذج جديد في Workspace
    table.insert(conns, Workspace.DescendantAdded:Connect(function(obj)
        if obj:IsA("Model") then
            task.defer(handleEntity, obj, false)
        end
    end))
    rescanEntities()

    -- عناصر: أي كائن جديد داخل غرفة ممسوحة (مثل ما يخرج من درج)
    task.spawn(function()
        local rooms = Workspace:WaitForChild("CurrentRooms", 120)
        if not rooms or not alive() then return end
        table.insert(conns, rooms.DescendantAdded:Connect(function(obj)
            local n = obj.Name
            if not (ITEM_DB[n] or n == "ModulePrompt") then return end
            local room = obj
            while room and room.Parent ~= rooms do room = room.Parent end
            if room and scanned[room] then
                task.defer(considerObject, obj, room)
            end
        end))
    end)

    -- الحلقة الرئيسية للغرف والأبواب
    task.spawn(function()
        while alive() do
            local ok, err = pcall(tick)
            if not ok and Config.Features.Debug then warn("[DoorsPanel] tick:", err) end
            task.wait(0.4)
        end
    end)

    -- تحديث النصوص والمسافات
    task.spawn(function()
        while alive() do
            pcall(refreshEntries)
            task.wait(0.25)
        end
    end)

    screenGui.Destroying:Connect(function()
        for _, c in ipairs(conns) do c:Disconnect() end
        ESP.clearAll()
        restoreFakeDoors()
    end)

    print("[DoorsPanel] v3 loaded")
end

local ok, err = pcall(initialize)
if not ok then warn("[DoorsPanel] init error:", err) end
