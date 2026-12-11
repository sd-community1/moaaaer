--[[
══════════════════════════════════════════════════════════════════════
  DOORS LITE  v4  -  LocalScript (خفيف، مصمم لـ The Mines)

  أسماء الكائنات (العناصر، الأهداف، الوحوش، أماكن الاختباء...) مأخوذة من
  مشروع VNDXS HUB (MIT) لأنها دقيقة.
  This project was built upon VNDXS HUB by VNDXS.
  (MIT License, Copyright (c) 2026 FireBacon)

  لماذا كان المشروع الأصلي ثقيلًا في الـ Mines؟
    1) كل كائن ESP يملك اتصال Heartbeat خاص به يعمل حتى 240 مرة/ثانية،
       ومع مئات الكائنات في الكهف يصبح الحمل هائلًا.
    2) كل كائن يُنشئ Highlight + Frame + Label + خط Tracer، ويُعاد إنشاء
       الـ Highlight كلما خرج من الشاشة ودخل.
    3) لكل كائن جديد حلقة على كل الغرف مع task.wait() لمعرفة غرفته.
    4) مكتبة واجهة كبيرة + مسح كامل لـ Workspace.

  الحل هنا:
    * حلقة واحدة فقط (5 مرات/ثانية) تدير كل شيء.
    * لا يُرسم إلا الأقرب (سقف أقصى + مسافة عرض) والباقي بلا أي كائنات.
    * مسح الغرف داخل النطاق فقط، ومعالجة الكائنات الجديدة بميزانية زمنية.
    * أحداث على CurrentRooms و Workspace.ChildAdded فقط (لا DescendantAdded على كل شيء).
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
    ESPMode      = "Text",   -- "Text" | "Hitbox" | "Both"  (Text هو الأخف)
    ESPRoomRange = 3,        -- الغرف حول الغرفة الحالية
    RenderDist   = 150,      -- أقصى مسافة رسم (studs)
    MaxShown     = 40,       -- أقصى عدد ESP مرسوم في نفس اللحظة

    Features = {
        Speed        = false,
        ObjectiveESP = true,    -- مفاتيح، رافعات، مولد، كتب...
        ItemESP      = true,
        CurrencyESP  = true,
        DoorESP      = true,
        HidingESP    = false,   -- خزائن واختباء (كثيرة، مطفأة افتراضيًا)
        ChestESP     = false,
        EntityESP    = true,
        MonsterWarn  = true,
        DoorBlock    = false,   -- يعطّل أبواب Dupe المزيفة فقط
        Debug        = false,
    },

    Colors = {
        Objective = Color3.fromRGB(80, 255, 120),
        Item      = Color3.fromRGB(190, 130, 255),
        Currency  = Color3.fromRGB(255, 200, 40),
        Door      = Color3.fromRGB(255, 255, 255),
        Hiding    = Color3.fromRGB(255, 170, 0),
        Chest     = Color3.fromRGB(255, 255, 0),
        Entity    = Color3.fromRGB(255, 60, 60),
    },
}

-- ══════════════════════════════════════════════════════════
-- [6] الواجهة (خفيفة)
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
function GUI:setRoom(n, floorName)
    if self.roomLabel then
        self.roomLabel.Text = "Room " .. tostring(n) .. (floorName and ("  |  " .. floorName) or "")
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
    stepper(pESP, "Render distance", 50, 400, 25,
        function() return Config.RenderDist end,
        function(v) Config.RenderDist = v end)
    stepper(pESP, "Max shown", 10, 80, 5,
        function() return Config.MaxShown end,
        function(v) Config.MaxShown = v end)
    section(pESP, "Targets")
    toggle(pESP, "Objectives", "Keys, levers, generator, books", "ObjectiveESP", espChanged)
    toggle(pESP, "Items", "Everything you can pick up", "ItemESP", espChanged)
    toggle(pESP, "Gold", "Gold and stardust piles", "CurrencyESP", espChanged)
    toggle(pESP, "Doors", "Exit door of each room", "DoorESP", espChanged)
    toggle(pESP, "Hiding spots", "Closets, lockers, beds", "HidingESP", espChanged)
    toggle(pESP, "Chests", "Chests, toolboxes, lockers", "ChestESP", espChanged)
    toggle(pESP, "Entities", "Monsters and traps", "EntityESP", espChanged)
    toggle(pESP, "Disable Dupe doors", "Fake doors only", "DoorBlock", espChanged)

    -- ── صفحة Alerts ──
    local pAlerts = tabs.Alerts.page
    section(pAlerts, "Monsters")
    toggle(pAlerts, "Warning banner", "Alert when an entity spawns", "MonsterWarn")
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
-- [7] قواعد البيانات (أسماء حقيقية من اللعبة، عبر VNDXS HUB)
-- ══════════════════════════════════════════════════════════

-- الأهداف: اسم الكائن -> النص
local OBJECTIVE_LABELS = {
    KeyObtain             = "Door Key",
    ElectricalKeyObtain   = "Electrical Key",
    MinesGenerator        = "Generator",
    FuseObtain            = "Generator Fuse",
    LiveHintBook          = "Hint Book",
    LiveBreakerPolePickup = "Fuse Breaker",
    LibraryHintPaper      = "Hint Paper",
    PickupItem            = "Hint Paper",
    CringlePresent        = "Present",
    LeverForGate          = "Gate Lever",
    MinesGateButton       = "Gate Button",
    GardenGateButton      = "Gate Button",
    TimerLever            = "Time Lever",
    MinesAnchor           = "Anchor",
    WaterPump             = "Water Pump",
    VineGuillotine        = "Vine Lever",
}

local HIDING_LABELS = {
    Wardrobe = "Closet", Backdoor_Wardrobe = "Closet", Toolshed = "Closet",
    RetroWardrobe = "Closet", ["Wardrobe-FOOLS26"] = "Closet",
    Locker_Large = "Locker", Rooms_Locker = "Locker", Rooms_Locker_Fridge = "Locker",
    Bed = "Bed", Double_Bed = "Double Bed", CircularVent = "Vent", Dumpster = "Dumpster",
}

local CHEST_LABELS = {
    ChestBox = "Chest", ChestBoxLocked = "Locked Chest",
    Toolbox = "Toolbox", Toolbox_Locked = "Locked Toolbox",
    Chest_Vine = "Vine Chest", Toolshed_Small = "Toolshed",
    Locker_Small_Locked = "Locked Item Locker", MouseHole = "Mouse",
}

-- عناصر تُلتقط (يجب أن يكون لها ModulePrompt كابن)
local ITEM_NAMES = {
    Lighter = "Lighter", Flashlight = "Flashlight", Lockpick = "Lockpicks",
    Vitamins = "Vitamins", Bandage = "Bandage", StarVial = "Starlight Vial",
    StarBottle = "Starlight Bottle", StarJug = "Starlight Barrel",
    Shakelight = "Gummy Flashlight", Straplight = "Straplight", Bulklight = "Spotlight",
    Battery = "Battery", Candle = "Candle", Crucifix = "Crucifix",
    CrucifixWall = "Crucifix", Glowsticks = "Glowstick", SkeletonKey = "Skeleton Key",
    Candy = "Candy", ShieldMini = "Mini Shield Potion", ShieldBig = "Big Shield Potion",
    BandagePack = "Bandage Pack", BatteryPack = "Battery Pack", RiftCandle = "Moonlight Candle",
    LaserPointer = "Laser Pointer", HolyGrenade = "Holy Hand Grenade", Shears = "Shears",
    Smoothie = "Smoothie", Cheese = "Cheese", Bread = "Bread", AlarmClock = "Alarm Clock",
    RiftSmoothie = "Moonlight Smoothie", GweenSoda = "Gween Soda", GlitchCube = "Glitch Fragment",
    Scanner = "Tablet", Bomb = "Bomb", Knockbomb = "Knockbomb", Nanner = "Nanner",
    BigBomb = "Big Bomb", SnakeBox = "Hiding Box", GoldGun = "Golden Gun",
    StopSign = "Stop Sign", TipJar = "Tip Jar", Lantern = "Lantern", IronKey = "Iron Key",
    LotusPetal = "Lotus Petal", Compass = "Compass", LotusPetalPickup = "Lotus Petal",
    LanternLitItem = "Lantern", KeyIron = "Iron Key", IronKeyForCrypt = "Iron Key",
    LotusHolder = "Lotus Petal", Multitool = "Multitool", RiftJar = "Rift Jar",
    AloeVera = "Aloe Vera", Donut = "Donut", Lotus = "Lotus", BoxingGloves = "Boxing Gloves",
}

-- كيانات ثابتة داخل الغرف
local STATIC_ENTITY_LABELS = {
    GiggleCeiling = "Giggle", Snare = "Snare", GrumbleRig = "Grumble",
    Groundskeeper = "Groundskeeper", LiveEntityBramble = "Bramble",
    FigureRig = "Figure", FigureRagdoll = "Figure",
}

-- كيانات متحركة تظهر في Workspace (الاسم بحروف صغيرة)
local MOVING_ENTITIES = {
    rushmoving = "Rush", ambushmoving = "Ambush", eyes = "Eyes", lookman = "Eyes",
    backdoorrush = "Blitz", backdoorlookman = "Lookman", groundskeeper = "Groundskeeper",
    a60 = "A-60", a120 = "A-120", gloombatswarm = "Gloombat Swarm",
    glitchrush = "RNIUSHCG==", glitchambush = "AR0xMBUSH", monumententity = "Monument",
    jeffthekiller = "Jeff the Killer", frozenambush = "Frozen Ambush", sallymoving = "Sally",
    seekmoving = "Seek", seekmovingnewclone = "Seek", figurerig = "Figure",
    screech = "Screech", halt = "Halt",
}

-- ══════════════════════════════════════════════════════════
-- [8] أدوات عامة
-- ══════════════════════════════════════════════════════════
local Floor = "Hotel"
pcall(function()
    local gd = ReplicatedStorage:WaitForChild("GameData", 5)
    local f = gd and gd:FindFirstChild("Floor")
    if f then Floor = tostring(f.Value) end
end)

-- ضبط تلقائي للكهف: أقل رسمًا وأقل تحديثًا
local TICK_INTERVAL = 0.25
if Floor == "Mines" then
    Config.RenderDist = 120
    Config.MaxShown   = 28
    TICK_INTERVAL     = 0.35
end

local scanned = {}      -- scanned[room] = true  (غرف داخل النطاق تم مسحها)
local roomsFolder = nil

local function getRoomOf(obj)
    -- يصعد من الكائن إلى الغرفة (ابن CurrentRooms) بدون حلقة على كل الغرف
    local cur = obj
    while cur and cur.Parent ~= roomsFolder do
        cur = cur.Parent
        if cur == nil or cur == Workspace then return nil end
    end
    return cur
end

local function getCurrentRoomNumber()
    local n = tonumber(LocalPlayer:GetAttribute("CurrentRoom"))
    if n then return n end
    local gd = ReplicatedStorage:FindFirstChild("GameData")
    local lr = gd and gd:FindFirstChild("LatestRoom")
    return (lr and tonumber(lr.Value)) or 0
end

local function doorNumberFor(room)
    local n = tonumber(room.Name)
    if not n then return "?" end
    n = n + 1
    if Floor == "Mines" then n = n + 100 end
    if Floor == "Backdoor" then n = n - 50 end
    return tostring(n)
end

local function pickAdornee(target)
    if target:IsA("BasePart") then return target end
    if target:IsA("Model") and target.PrimaryPart then return target.PrimaryPart end
    return target:FindFirstChildWhichIsA("BasePart", true)
end

-- ══════════════════════════════════════════════════════════
-- [9] نظام ESP خفيف: سجلّ + حلقة واحدة
-- ══════════════════════════════════════════════════════════
-- entries[target] = { kind, flag, label, color, room, adornee, bias, box, bb, text }
local entries = {}
local entryCount = 0
local espFolder = nil

local function getFolder()
    if espFolder and espFolder.Parent then return espFolder end
    espFolder = Instance.new("Folder")
    espFolder.Name = "DoorsLiteESP"
    espFolder.Parent = GUI.ScreenGui
    return espFolder
end

local function destroyVisual(e)
    if e.box then e.box:Destroy(); e.box = nil end
    if e.bb  then e.bb:Destroy();  e.bb = nil; e.text = nil end
end

local function createVisual(e)
    local folder = getFolder()
    local mode = Config.ESPMode
    if (mode == "Hitbox" or mode == "Both") and not e.box then
        local box = Instance.new("SelectionBox")
        box.Adornee = e.target
        box.Color3 = e.color
        box.SurfaceColor3 = e.color
        box.SurfaceTransparency = 0.9
        box.LineThickness = 0.03
        box.Parent = folder
        e.box = box
    end
    if (mode == "Text" or mode == "Both") and not e.bb then
        local bb = Instance.new("BillboardGui")
        bb.Adornee = e.adornee
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(150, 20)
        bb.StudsOffset = Vector3.new(0, 2.2, 0)
        bb.Parent = folder
        local tl = Instance.new("TextLabel")
        tl.Size = UDim2.fromScale(1, 1)
        tl.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
        tl.BackgroundTransparency = 0.35
        tl.BorderSizePixel = 0
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 12
        tl.TextColor3 = e.color
        tl.Text = e.label
        tl.Parent = bb
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 5); c.Parent = tl
        e.bb, e.text = bb, tl
    end
end

local function removeEntry(target)
    local e = entries[target]
    if not e then return end
    destroyVisual(e)
    entries[target] = nil
    entryCount = entryCount - 1
end

local function clearAllEntries()
    for t in pairs(entries) do removeEntry(t) end
end

local function clearRoom(room)
    for t, e in pairs(entries) do
        if e.room == room then removeEntry(t) end
    end
end

-- يسجّل كائنًا في السجل (بدون أي رسم! الرسم يقرره المدير)
local function register(target, kind, flag, label, color, room, bias, adorneeOverride)
    if entries[target] then return end
    if not Config.Features[flag] then return end
    local adornee = adorneeOverride or pickAdornee(target)
    if not adornee then return end
    entries[target] = {
        target = target, kind = kind, flag = flag, label = label, color = color,
        room = room, adornee = adornee, bias = bias or 0,
    }
    entryCount = entryCount + 1
end

-- ══════════════════════════════════════════════════════════
-- [10] تصنيف الكائنات (بحث في جداول، بدون حلقات)
-- ══════════════════════════════════════════════════════════
local function hasEntryAncestor(obj, stop)
    local p = obj.Parent
    while p and p ~= stop do
        if entries[p] then return true end
        p = p.Parent
    end
    return false
end

local retries = {}   -- retries[obj] = عدد المحاولات

local function classify(obj, room)
    local name = obj.Name

    local obj_label = OBJECTIVE_LABELS[name]
    if obj_label then
        local target, adornee = obj, nil
        if name == "TimerLever" then
            local ok, txt = pcall(function() return obj.TakeTimer.TextLabel.Text end)
            obj_label = ok and ("Time Lever [+" .. (txt == "01:00" and 60 or 30) .. "s]") or "Time Lever"
        elseif name == "MinesAnchor" then
            local ok, txt = pcall(function() return obj.Sign.TextLabel.Text end)
            obj_label = "Anchor" .. (ok and (" [" .. tostring(txt) .. "]") or "")
        elseif name == "WaterPump" then
            target = obj:FindFirstChild("Wheel") or obj
        elseif name == "VineGuillotine" then
            target = obj:FindFirstChild("Lever") or obj
        end
        register(target, "objective", "ObjectiveESP", obj_label, Config.Colors.Objective, room, 60)
        return true
    end

    local item = ITEM_NAMES[name]
    if item and (obj:IsA("Model") or obj:IsA("BasePart")) then
        if obj:FindFirstChild("ModulePrompt") then
            if not hasEntryAncestor(obj, room) then
                register(obj, "item", "ItemESP", item, Config.Colors.Item, room, 20)
            end
        else
            -- ModulePrompt قد يصل متأخرًا: نعيد المحاولة قليلًا
            local n = (retries[obj] or 0) + 1
            if n <= 6 then
                retries[obj] = n
                task.delay(0.4, function()
                    if obj.Parent and room.Parent and scanned[room] then classify(obj, room) end
                end)
            else
                retries[obj] = nil
            end
        end
        return true
    end

    if name == "GoldPile" then
        local v = obj:GetAttribute("GoldValue")
        if v then register(obj, "currency", "CurrencyESP", "Gold [" .. tostring(v) .. "]", Config.Colors.Currency, room, 20) end
        return true
    elseif name == "StardustPickup" then
        register(obj, "currency", "CurrencyESP", "Stardust", Config.Colors.Currency, room, 20)
        return true
    end

    local hide = HIDING_LABELS[name]
    if hide then
        register(obj, "hiding", "HidingESP", hide, Config.Colors.Hiding, room, 0)
        return true
    end

    local chest = CHEST_LABELS[name]
    if chest then
        if obj:GetAttribute("Locked") and not chest:find("Locked", 1, true) then chest = "Locked " .. chest end
        register(obj, "chest", "ChestESP", chest, Config.Colors.Chest, room, 0)
        return true
    end

    local ent = STATIC_ENTITY_LABELS[name]
    if ent then
        register(obj, "entity", "EntityESP", ent, Config.Colors.Entity, room, 300)
        return true
    end

    if name == "DoorFake" or name == "FakeDoor" then
        if obj:FindFirstChild("Hidden") then
            register(obj, "entity", "EntityESP", "Dupe (fake door)", Config.Colors.Entity, room, 300)
            if Config.Features.DoorBlock then
                local lock = obj:FindFirstChild("Lock")
                local up = lock and lock:FindFirstChild("UnlockPrompt")
                if up then up.Enabled = false end
            end
        end
        return true
    end

    return false
end

-- قائمة الأسماء المهمة (لتصفية الأحداث بسرعة قبل أي عمل)
local INTERESTING = {}
for k in pairs(OBJECTIVE_LABELS)     do INTERESTING[k] = true end
for k in pairs(ITEM_NAMES)           do INTERESTING[k] = true end
for k in pairs(HIDING_LABELS)        do INTERESTING[k] = true end
for k in pairs(CHEST_LABELS)         do INTERESTING[k] = true end
for k in pairs(STATIC_ENTITY_LABELS) do INTERESTING[k] = true end
INTERESTING.GoldPile = true
INTERESTING.StardustPickup = true
INTERESTING.DoorFake = true
INTERESTING.FakeDoor = true

-- طابور بميزانية زمنية (لا يجمّد الإطار حتى لو انفجر عدد الكائنات)
local queue, qHead, qTail = {}, 1, 0
local function enqueue(obj, room)
    qTail = qTail + 1
    queue[qTail] = { obj, room }
end

local function drainQueue(budgetSeconds)
    local t0 = os.clock()
    while qHead <= qTail do
        local job = queue[qHead]
        queue[qHead] = nil
        qHead = qHead + 1
        local obj, room = job[1], job[2]
        if obj.Parent and room.Parent and scanned[room] then
            pcall(classify, obj, room)
        end
        if os.clock() - t0 > budgetSeconds then break end
    end
    if qHead > qTail then qHead, qTail = 1, 0 end
end

local function scanRoom(room)
    local list = room:GetDescendants()
    for i, obj in ipairs(list) do
        if INTERESTING[obj.Name] then enqueue(obj, room) end
        if i % 500 == 0 then task.wait() end
    end
end

-- ══════════════════════════════════════════════════════════
-- [11] الأبواب (باب واحد لكل غرفة)
-- ══════════════════════════════════════════════════════════
local function syncDoor(room, num, current)
    local door = room:FindFirstChild("Door")
    if not (door and door:IsA("Model")) then return end
    local want = (num == nil) or (num >= current)
    if want then
        if not entries[door] then
            local part = door:FindFirstChild("Door")
            register(door, "door", "DoorESP", "Door " .. doorNumberFor(room),
                Config.Colors.Door, room, 80, (part and part:IsA("BasePart")) and part or nil)
        end
    else
        removeEntry(door)
    end
end

-- ══════════════════════════════════════════════════════════
-- [12] مدير الرسم: حلقة واحدة تقرر ما يُرسم
-- ══════════════════════════════════════════════════════════
local lastCurrent = nil

local function manage()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos = root.Position

    -- 1) احسب المسافة والأولوية
    local list, n = {}, 0
    for target, e in pairs(entries) do
        if (not target.Parent) or (not e.adornee.Parent) then
            removeEntry(target)
        elseif e.room and (not roomsFolder or not target:IsDescendantOf(roomsFolder)) then
            removeEntry(target)   -- التقطه اللاعب أو اختفى
        else
            local d = (e.adornee.Position - pos).Magnitude
            e.dist = d
            local on = Config.Features[e.flag]
            local within = (e.kind == "entity") or (d <= Config.RenderDist)
            if on and within then
                n = n + 1
                list[n] = e
                e.score = d - e.bias
            else
                if e.box or e.bb then destroyVisual(e) end
            end
        end
    end

    -- 2) رتّب واحتفظ بالأقرب فقط
    table.sort(list, function(a, b) return a.score < b.score end)
    local maxShown = Config.MaxShown
    for i = 1, n do
        local e = list[i]
        if i <= maxShown then
            if not (e.box or e.bb) then createVisual(e) end
            if e.text then
                e.text.Text = string.format("%s [%dm]", e.label, math.floor(e.dist))
            end
        elseif e.box or e.bb then
            destroyVisual(e)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [13] الوحوش + تحذير الشاشة
-- ══════════════════════════════════════════════════════════
local MonsterUI = { label = nil, token = 0 }

function MonsterUI.create(parent)
    local l = Instance.new("TextLabel")
    l.Name = "MonsterWarning"
    l.Size = UDim2.fromOffset(320, 38)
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

function MonsterUI.show(text)
    local l = MonsterUI.label
    if not l then return end
    MonsterUI.token = MonsterUI.token + 1
    local token = MonsterUI.token
    l.Text = text
    l.Visible = true
    task.delay(3.5, function()
        if token == MonsterUI.token and l.Parent then l.Visible = false end
    end)
end

local seenMoving = setmetatable({}, { __mode = "k" })

local function handleMoving(obj, silent)
    if seenMoving[obj] or not obj:IsA("Model") then return end
    local display = MOVING_ENTITIES[obj.Name:lower()]
    if not display then
        if Config.Features.Debug and not Players:GetPlayerFromCharacter(obj) then
            print("[DoorsLite][debug] unknown model in Workspace:", obj.Name)
        end
        return
    end
    seenMoving[obj] = true
    task.delay(0.15, function()
        if obj.Parent then
            register(obj, "entity", "EntityESP", display, Config.Colors.Entity, nil, 300)
        end
    end)
    if Config.Features.MonsterWarn and not silent then
        MonsterUI.show("WARNING  |  " .. display .. " spawned")
    end
    if Config.Features.Debug then print("[DoorsLite][debug] entity:", obj.Name, "->", display) end
end

-- Halt لا يظهر كنموذج مسبقًا: الغرفة التالية تحمل علامة تدل عليه
local function checkRoomOmens(room)
    task.delay(0.6, function()
        if not room.Parent then return end
        local raw = room:GetAttribute("RawName")
        if (type(raw) == "string" and raw:find("Halt", 1, true)) or room:GetAttribute("Shade") == true then
            if Config.Features.MonsterWarn then
                MonsterUI.show("WARNING  |  Halt in the next room")
            end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [14] الحلقة الرئيسية
-- ══════════════════════════════════════════════════════════
local function tick()
    if not roomsFolder then return end
    local current = getCurrentRoomNumber()
    GUI:setRoom(current, Floor)
    local range = Config.ESPRoomRange

    for _, room in ipairs(roomsFolder:GetChildren()) do
        local num = tonumber(room.Name)
        local inRange = (num == nil) or (math.abs(num - current) <= range)
        if inRange then
            if not scanned[room] then
                scanned[room] = true
                task.spawn(scanRoom, room)
            end
            syncDoor(room, num, current)
        elseif scanned[room] then
            scanned[room] = nil
            clearRoom(room)
        end
    end
    for room in pairs(scanned) do
        if not room.Parent then scanned[room] = nil; clearRoom(room) end
    end

    manage()
end

-- ══════════════════════════════════════════════════════════
-- [15] التشغيل
-- ══════════════════════════════════════════════════════════
local function initialize()
    if not game:IsLoaded() then game.Loaded:Wait() end

    local screenGui = GUI:create()
    MonsterUI.create(screenGui)

    local conns = {}
    local function alive() return screenGui.Parent ~= nil end

    GUI.onESPChanged = function()
        clearAllEntries()
        table.clear(scanned)     -- يُعاد مسح الغرف بالإعدادات الجديدة
        table.clear(retries)
        table.clear(seenMoving)
        for _, obj in ipairs(Workspace:GetChildren()) do handleMoving(obj, true) end
    end

    -- السرعة
    table.insert(conns, RunService.Heartbeat:Connect(function()
        if not Config.Features.Speed then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed ~= Config.WalkSpeed then hum.WalkSpeed = Config.WalkSpeed end
    end))

    -- الوحوش المتحركة: أبناء Workspace المباشرون فقط (أخف بكثير من DescendantAdded)
    table.insert(conns, Workspace.ChildAdded:Connect(function(obj)
        task.defer(handleMoving, obj, false)
    end))
    for _, obj in ipairs(Workspace:GetChildren()) do handleMoving(obj, true) end

    -- الغرف
    task.spawn(function()
        roomsFolder = Workspace:WaitForChild("CurrentRooms", 120)
        if not roomsFolder or not alive() then return end

        table.insert(conns, roomsFolder.DescendantAdded:Connect(function(obj)
            if not INTERESTING[obj.Name] then return end   -- تصفية فورية بلا أي عمل
            local room = getRoomOf(obj)
            if room and scanned[room] then enqueue(obj, room) end
        end))
        table.insert(conns, roomsFolder.ChildAdded:Connect(checkRoomOmens))
    end)

    -- معالجة الطابور بميزانية 1.5ms في الإطار
    table.insert(conns, RunService.Heartbeat:Connect(function()
        if qHead <= qTail then drainQueue(0.0015) end
    end))

    -- الحلقة الرئيسية (حلقة واحدة لكل شيء)
    task.spawn(function()
        while alive() do
            local ok, err = pcall(tick)
            if not ok and Config.Features.Debug then warn("[DoorsLite] tick:", err) end
            task.wait(TICK_INTERVAL)
        end
    end)

    screenGui.Destroying:Connect(function()
        for _, c in ipairs(conns) do c:Disconnect() end
        clearAllEntries()
    end)

    print("[DoorsLite] v4 loaded | floor:", Floor)
end

local ok, err = pcall(initialize)
if not ok then warn("[DoorsLite] init error:", err) end
