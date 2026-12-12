--[[
══════════════════════════════════════════════════════════════════════
  DOORS LITE  v6  -  LocalScript
  واجهة بتصميم Pulse (مكتوبة داخل السكربت) + عالمان (Mines / Outdoors) + أداء خفيف

  أسماء الكائنات من مشروع VNDXS HUB (MIT):
  This project was built upon VNDXS HUB by VNDXS.
  (MIT License, Copyright (c) 2026 FireBacon)

  الأداء:
    * الفحص الثقيل (مسح الغرف + الترتيب) يعمل كل 7 ثوانٍ (قابل للتعديل 1-15).
      ويُستدعى فورًا فقط عند: تغيّر الغرفة، أو ظهور وحش/عنصر جديد، أو
      مشي اللاعب أكثر من 25 studs.
    * تحديث نص المسافة مرة كل ثانية للعناصر المرسومة فقط.
    * رسم الأقرب فقط (سقف عدد + مسافة)، والـ Outline (Highlight) لأقرب 20 فقط.
    * نص ESP بلا خلفية.
══════════════════════════════════════════════════════════════════════
--]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local Workspace         = game:GetService("Workspace")
local CoreGui           = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G

-- إغلاق أي نسخة سابقة قبل التشغيل (لا تتكدس النسخ عند إعادة التنفيذ)
if genv.DoorsLiteUnload then pcall(genv.DoorsLiteUnload) end

-- ══════════════════════════════════════════════════════════
-- [1] اكتشاف العالم
-- ══════════════════════════════════════════════════════════
local FloorName = "Hotel"
pcall(function()
    local gd = ReplicatedStorage:WaitForChild("GameData", 5)
    local f = gd and gd:FindFirstChild("Floor")
    if f then FloorName = tostring(f.Value) end
end)

local WORLD = "Hotel"                         -- Hotel | Mines | Outdoors
if FloorName == "Mines" then WORLD = "Mines"
elseif FloorName == "Garden" then WORLD = "Outdoors" end

local WORLD_TITLE = (WORLD == "Mines" and "The Mines")
    or (WORLD == "Outdoors" and "The Outdoors")
    or ("General (" .. FloorName .. ")")

-- ══════════════════════════════════════════════════════════
-- [2] الإعدادات
-- ══════════════════════════════════════════════════════════
local Config = {
    WalkSpeed       = 24,
    ESPMode         = "Text",    -- Text | Outline | Both
    ESPRoomRange    = 3,
    RenderDist      = 150,
    MaxShown        = 40,
    MaxOutlines     = 20,        -- حد Highlight في Roblox 31، نبقى بعيدين عنه
    RefreshInterval = 7,         -- الفحص الثقيل كل كم ثانية
    ShowDistance    = true,

    Features = {
        Speed        = false,
        ObjectiveESP = true,
        ItemESP      = true,
        CurrencyESP  = true,
        DoorESP      = true,
        HidingESP    = false,
        ChestESP     = false,
        EntityESP    = true,
        MonsterWarn  = true,
        DoorBlock    = false,
        Debug        = false,
    },

    Groups = {},                 -- تفعيل مجموعات العالم (تُملأ لاحقًا)

    Colors = {
        Objective = Color3.fromRGB(80, 255, 120),
        Item      = Color3.fromRGB(190, 130, 255),
        Currency  = Color3.fromRGB(255, 200, 40),
        Door      = Color3.fromRGB(255, 255, 255),
        Hiding    = Color3.fromRGB(255, 170, 0),
        Chest     = Color3.fromRGB(255, 255, 0),
        Entity    = Color3.fromRGB(255, 70, 70),
    },
}

-- ضبط تلقائي حسب العالم (الكهف أخف)
if WORLD == "Mines" then
    Config.RenderDist, Config.MaxShown, Config.MaxOutlines = 120, 28, 12
elseif WORLD == "Outdoors" then
    Config.RenderDist, Config.MaxShown, Config.MaxOutlines = 150, 30, 15
end


-- ══════════════════════════════════════════════════════════
-- [3] قواعد البيانات (أسماء حقيقية من اللعبة، عبر VNDXS HUB)
-- ══════════════════════════════════════════════════════════
local OBJECTIVE_LABELS = {
    KeyObtain = "Door Key", ElectricalKeyObtain = "Electrical Key",
    LiveHintBook = "Hint Book", LiveBreakerPolePickup = "Fuse Breaker",
    LibraryHintPaper = "Hint Paper", PickupItem = "Hint Paper",
    CringlePresent = "Present", LeverForGate = "Gate Lever", TimerLever = "Time Lever",
    -- خاصة بالعوالم (تُفلتر بالمجموعات أدناه)
    MinesGenerator = "Generator", FuseObtain = "Generator Fuse",
    MinesGateButton = "Gate Button", MinesAnchor = "Anchor",
    GardenGateButton = "Gate Button", WaterPump = "Water Pump", VineGuillotine = "Vine Lever",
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
    Green_Herb = "Green Herb",
}

-- كيانات ثابتة داخل الغرف
local STATIC_ENTITY_LABELS = {
    GiggleCeiling = "Giggle", Snare = "Snare", GrumbleRig = "Grumble",
    Groundskeeper = "Groundskeeper", LiveEntityBramble = "Bramble",
    FigureRig = "Figure", FigureRagdoll = "Figure", GloomPile = "Gloombat Eggs",
}

-- كيانات متحركة في Workspace (الاسم بحروف صغيرة)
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
-- [4] مجموعات العوالم: كل عالم يعرض مكوناته فقط
-- ══════════════════════════════════════════════════════════
local WORLD_GROUPS = {
    Mines = {
        { key = "MinesGen",      title = "Generator and fuses", desc = "Generators and generator fuses",
          names = { "MinesGenerator", "FuseObtain" } },
        { key = "MinesGate",     title = "Gate button",         desc = "The button that opens the gate",
          names = { "MinesGateButton" } },
        { key = "MinesAnchor",   title = "Anchors",             desc = "Anchors with their number",
          names = { "MinesAnchor" } },
        { key = "MinesEntities", title = "Cave entities",       desc = "Gloombats, eggs, Grumble",
          names = { "GloombatSwarm", "gloombatswarm", "GloomPile", "GrumbleRig" } },
    },
    Outdoors = {
        { key = "GardenGate",     title = "Gate button",        desc = "The button that opens the gate",
          names = { "GardenGateButton" } },
        { key = "GardenWater",    title = "Pump and vines",     desc = "Water pump and vine lever",
          names = { "WaterPump", "VineGuillotine" } },
        { key = "GardenLotus",    title = "Lotus",              desc = "Lotus petals and holders",
          names = { "LotusPetal", "LotusPetalPickup", "LotusHolder", "Lotus" } },
        { key = "GardenEntities", title = "Outdoor entities",   desc = "Groundskeeper, Bramble, Mandrake",
          names = { "Groundskeeper", "groundskeeper", "LiveEntityBramble", "MandrakeLive" } },
    },
}

-- اسم -> { world, key }  (الأسماء الخاصة بعالم آخر تُتجاهل تمامًا)
local NAME_GATE = {}
for world, groups in pairs(WORLD_GROUPS) do
    for _, g in ipairs(groups) do
        for _, n in ipairs(g.names) do NAME_GATE[n] = { world = world, key = g.key } end
    end
end
for _, g in ipairs(WORLD_GROUPS[WORLD] or {}) do Config.Groups[g.key] = true end

local function gateOK(name)
    local g = NAME_GATE[name]
    if not g then return true end
    if g.world ~= WORLD then return false end
    return Config.Groups[g.key] ~= false
end


-- ══════════════════════════════════════════════════════════
-- [UI] مكتبة واجهة بنفس مظهر Pulse (مكتوبة من الصفر، بلا أي مكتبة خارجية)
--   * نافذة داكنة بحواف دائرية، هيدر، شريط جانبي بأيقونات، عمودان من الأقسام
--   * مفاتيح تشغيل، أشرطة، قوائم منسدلة، منتقي ألوان، Keybind، أزرار
--   * ثيمات قابلة للتغيير + ألوان مخصصة، حفظ/تحميل إعدادات، تصغير إلى شريط
--   * أخف من أي مكتبة جاهزة: لا Tween مستمر ولا حلقات
-- ══════════════════════════════════════════════════════════
local PulseUI = {}

do
    local TweenService = game:GetService("TweenService")
    local UIS          = game:GetService("UserInputService")
    local HttpService  = game:GetService("HttpService")
    local Workspace_   = game:GetService("Workspace")
    local CoreGui_     = game:GetService("CoreGui")
    local Players_     = game:GetService("Players")

    local function hex(s) return Color3.fromHex("#" .. s) end
    local function toHex(c)
        return string.format("%02x%02x%02x",
            math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
    end
    local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

    -- ثيمات جاهزة: 5 ألوان أساسية فقط، والباقي يُشتق
    local PRESETS = {
        Obsidian = { Window = "0c0c0c", Card = "121212", Text = "f2f2f2", Dim = "8a8a8a", Accent = "ffffff" },
        Graphite = { Window = "1f1f1f", Card = "262626", Text = "f0f0f0", Dim = "9b9b9b", Accent = "ffffff" },
        Magenta  = { Window = "1c1c1c", Card = "232323", Text = "f0f0f0", Dim = "9b9b9b", Accent = "c026d3" },
        Paper    = { Window = "efefef", Card = "ffffff", Text = "111111", Dim = "707070", Accent = "111111" },
    }
    PulseUI.PresetNames = { "Obsidian", "Graphite", "Magenta", "Paper" }

    local function lum(c) return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B end

    local function derive(t)
        local dark = lum(t.Window) < 0.5
        if dark then
            t.Content = t.Window:Lerp(BLACK, 0.4)
            t.Control = t.Card:Lerp(WHITE, 0.07)
            t.Stroke  = t.Card:Lerp(WHITE, 0.13)
            t.Off     = t.Card:Lerp(WHITE, 0.05)
            t.On      = t.Card:Lerp(WHITE, 0.2)
        else
            t.Content = t.Window:Lerp(WHITE, 0.6)
            t.Control = t.Card:Lerp(BLACK, 0.06)
            t.Stroke  = t.Card:Lerp(BLACK, 0.14)
            t.Off     = t.Card:Lerp(BLACK, 0.1)
            t.On      = t.Card:Lerp(BLACK, 0.28)
        end
    end

    local function new(class, props, parent)
        local inst = Instance.new(class)
        if props then for k, v in pairs(props) do inst[k] = v end end
        if parent then inst.Parent = parent end
        return inst
    end
    local function corner(inst, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, inst) end

    local function tryParent(gui, target)
        if not target then return false end
        pcall(function() gui.Parent = target end)
        return gui.Parent == target
    end

    function PulseUI.CreateWindow(opts)
        opts = opts or {}
        local W = { Flags = {}, Tabs = {}, _conns = {}, _reg = {}, _refresh = {} }
        local theme = {}
        W.Theme = theme

        local function setPreset(name)
            local p = PRESETS[name] or PRESETS.Obsidian
            for k, v in pairs(p) do theme[k] = hex(v) end
            derive(theme)
        end
        setPreset(opts.Theme or "Obsidian")

        -- تسجيل خاصية مرتبطة بلون في الثيم
        local function bind(inst, prop, key)
            inst[prop] = theme[key]
            table.insert(W._reg, { inst, prop, key })
        end
        local function prune()
            local alive = {}
            for _, r in ipairs(W._reg) do
                if r[1].Parent then alive[#alive + 1] = r end
            end
            W._reg = alive
        end
        local function applyTheme()
            prune()
            for _, r in ipairs(W._reg) do r[1][r[2]] = theme[r[3]] end
            for _, fn in ipairs(W._refresh) do fn() end
        end
        local function stroke(inst, key, thick)
            local s = new("UIStroke", { Thickness = thick or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
            bind(s, "Color", key or "Stroke")
            return s
        end

        -- ───── الحاوية الرئيسية ─────
        local sg = new("ScreenGui", { Name = "DoorsLiteUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100 })
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        local okH, hui = pcall(function() return gethui and gethui() end)
        if not (okH and hui and tryParent(sg, hui)) then
            if not tryParent(sg, CoreGui_) then sg.Parent = Players_.LocalPlayer:WaitForChild("PlayerGui") end
        end
        W.Gui = sg

        local DW, DH = 600, 424
        local PILL_W = 236

        local function autoScale()
            local cam = Workspace_.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            local s = math.min((vp.Y * 0.62) / DH, (vp.X * 0.86) / DW)
            return math.clamp(s, 0.45, 1.3)
        end
        W.baseScale = autoScale()
        W.userScale = 1

        local main = new("Frame", {
            Name = "Main", Size = UDim2.fromOffset(DW, DH), AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, ClipsDescendants = true, Active = true,
        }, sg)
        bind(main, "BackgroundColor3", "Window")
        corner(main, 12); stroke(main, "Stroke")
        local uiscale = new("UIScale", { Scale = W.baseScale }, main)
        W.Main = main

        function W:SetScale(v)
            W.userScale = v
            uiscale.Scale = W.baseScale * v
        end

        -- ───── أيقونات مرسومة (بدون أي صور) ─────
        local function iconBox(parent, x, y)
            local box = new("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(x or 0, y or 0), BackgroundTransparency = 1 }, parent)
            local parts = {}
            local function add(inst, prop) table.insert(parts, { inst, prop }) end
            local function fill(x1, y1, w, h, r, rot)
                local f = new("Frame", { Position = UDim2.fromOffset(x1, y1), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }, box)
                if r then corner(f, r) end
                if rot then f.AnchorPoint = Vector2.new(0.5, 0.5); f.Rotation = rot end
                add(f, "BackgroundColor3")
                return f
            end
            local function ring(x1, y1, w, h, r, th)
                local f = new("Frame", { Position = UDim2.fromOffset(x1, y1), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, BorderSizePixel = 0 }, box)
                corner(f, r)
                local s = new("UIStroke", { Thickness = th or 2 }, f)
                add(s, "Color")
                return f
            end
            return box, add, fill, ring
        end

        local ICONS = {}
        ICONS.info = function(box, add, fill, ring)
            ring(2, 2, 18, 18, 9, 2)
            local t = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "i", Font = Enum.Font.GothamBold, TextSize = 13 }, box)
            add(t, "TextColor3")
        end
        ICONS.person = function(box, add, fill, ring)
            fill(7.5, 1, 7, 7, 4)
            fill(4, 10, 14, 10, 5)
        end
        ICONS.eye = function(box, add, fill, ring)
            ring(0, 5, 22, 12, 6, 2)
            fill(8, 8, 6, 6, 3)
        end
        ICONS.globe = function(box, add, fill, ring)
            ring(2, 2, 18, 18, 9, 2)
            fill(2, 10, 18, 2)
            ring(7, 2, 8, 18, 4, 2)
        end
        ICONS.bell = function(box, add, fill, ring)
            fill(5, 2, 12, 12, 6)
            fill(3, 9, 16, 7, 2)
            fill(8, 18, 6, 3, 2)
        end
        ICONS.gear = function(box, add, fill, ring)
            for _, r in ipairs({ 0, 45, 90, 135 }) do fill(11, 11, 4, 20, 1, r) end
            local hole = new("Frame", { Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0 }, box)
            corner(hole, 6); bind(hole, "BackgroundColor3", "Window"); hole:SetAttribute("bg", true)
            ring(7, 7, 8, 8, 4, 2)
        end
        ICONS.door = function(box, add, fill, ring)
            fill(3, 1, 16, 20, 3)
            local k = new("Frame", { Position = UDim2.fromOffset(13, 10), Size = UDim2.fromOffset(3, 3), BorderSizePixel = 0 }, box)
            corner(k, 2); bind(k, "BackgroundColor3", "Window"); k:SetAttribute("bg", true)
        end

        local function makeIcon(kind, parent, x, y)
            local box, add, fill, ring = iconBox(parent, x, y)
            local fn = ICONS[kind] or ICONS.info
            fn(box, add, fill, ring)
            local ic = { Box = box }
            function ic.SetColor(c)
                for _, p in ipairs(box:GetDescendants()) do
                    if p:IsA("UIStroke") then p.Color = c
                    elseif p:IsA("TextLabel") then p.TextColor3 = c end
                end
                -- العناصر المملوءة (ما عدا ثقوب الخلفية)
                for _, p in ipairs(box:GetChildren()) do
                    if p:IsA("Frame") and p.BackgroundTransparency < 1 and not p:GetAttribute("bg") then p.BackgroundColor3 = c end
                end
            end
            return ic
        end

        -- ───── الهيدر ─────
        local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 54), BackgroundTransparency = 1, Active = true }, main)

        local logo = makeIcon("door", header, 16, 16)
        local function logoColor() logo.SetColor(theme.Accent) end
        logoColor()
        table.insert(W._refresh, logoColor)

        local titleBox = new("Frame", { Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -150, 1, 0), BackgroundTransparency = 1 }, header)
        new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, titleBox)
        local titleLbl = new("TextLabel", { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22),
            BackgroundTransparency = 1, Text = opts.Title or "Doors", Font = Enum.Font.GothamBold, TextSize = 17,
            TextXAlignment = Enum.TextXAlignment.Left }, titleBox)
        bind(titleLbl, "TextColor3", "Text")
        local divider = new("Frame", { LayoutOrder = 2, Size = UDim2.fromOffset(1, 18), BorderSizePixel = 0 }, titleBox)
        bind(divider, "BackgroundColor3", "Dim")
        local tabLbl = new("TextLabel", { LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22),
            BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold, TextSize = 17,
            TextXAlignment = Enum.TextXAlignment.Left }, titleBox)
        bind(tabLbl, "TextColor3", "Dim")

        -- أزرار الهيدر: تصغير + إغلاق (مرسومة)
        local function headerButton(xOff)
            local b = new("TextButton", { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, xOff, 0.5, -14),
                BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, header)
            return b
        end
        local closeBtn = headerButton(-42)
        local xbars = {}
        for _, r in ipairs({ 45, -45 }) do
            local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(16, 2), Rotation = r, BorderSizePixel = 0 }, closeBtn)
            bind(bar, "BackgroundColor3", "Dim"); table.insert(xbars, bar)
        end
        local minBtn = headerButton(-76)
        local minBar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(14, 2), BorderSizePixel = 0 }, minBtn)
        bind(minBar, "BackgroundColor3", "Dim")
        local minBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Visible = false }, minBtn)
        corner(minBox, 3)
        bind(new("UIStroke", { Thickness = 2 }, minBox), "Color", "Dim")

        -- ───── الجسم: شريط جانبي + محتوى ─────
        local body = new("Frame", { Name = "Body", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundTransparency = 1 }, main)

        local sidebar = new("Frame", { Size = UDim2.new(0, 56, 1, 0), BackgroundTransparency = 1 }, body)
        local topList = new("Frame", { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -70), BackgroundTransparency = 1 }, sidebar)
        new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, topList)
        local bottomList = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, sidebar)
        new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom }, bottomList)

        local content = new("Frame", { Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -56 + 14, 1, 14), BorderSizePixel = 0 }, body)
        bind(content, "BackgroundColor3", "Content")
        corner(content, 12)
        local pagesHost = new("Frame", { Size = UDim2.new(1, -14, 1, -14), BackgroundTransparency = 1 }, content)

        -- ───── طبقة القوائم المنبثقة ─────
        local popLayer = new("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 50 }, main)
        local blocker = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 50 }, popLayer)
        local currentPopup = nil
        local function closePopup()
            if currentPopup then currentPopup:Destroy(); currentPopup = nil; prune() end
            popLayer.Visible = false
            if W._onPopupClose then W._onPopupClose(); W._onPopupClose = nil end
        end
        blocker.MouseButton1Click:Connect(closePopup)

        local function openPopup(anchor, w, h, onClose)
            closePopup()
            local rel = (anchor.AbsolutePosition - main.AbsolutePosition) / uiscale.Scale
            local ah = anchor.AbsoluteSize.Y / uiscale.Scale
            local x = math.clamp(rel.X, 8, DW - w - 8)
            local y = rel.Y + ah + 4
            if y + h > DH - 6 then y = math.max(8, rel.Y - h - 4) end
            local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BorderSizePixel = 0, ZIndex = 51 }, popLayer)
            bind(f, "BackgroundColor3", "Card"); corner(f, 8); stroke(f, "Stroke")
            currentPopup = f
            popLayer.Visible = true
            W._onPopupClose = onClose
            return f
        end

        -- ───── تبويبات ─────
        local activeTab = nil
        local function selectTab(t)
            closePopup()
            for _, o in ipairs(W.Tabs) do
                local on = (o == t)
                o.page.Visible = on
                o.indicator.Visible = on
                o.btn.BackgroundTransparency = on and 0 or 1
                o.icon.SetColor(on and theme.Text or theme.Dim)
            end
            activeTab = t
            tabLbl.Text = t.name
        end
        table.insert(W._refresh, function()
            if activeTab then selectTab(activeTab) end
        end)

        function W:AddTab(name, iconKind, bottom)
            local T = { name = name, sections = {}, cols = {} }
            local holder = bottom and bottomList or topList
            local btn = new("TextButton", { Size = UDim2.fromOffset(42, 42), Text = "", AutoButtonColor = false,
                BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = #W.Tabs }, holder)
            corner(btn, 10); bind(btn, "BackgroundColor3", "Content")
            local ic = makeIcon(iconKind, btn, 10, 10)
            ic.SetColor(theme.Dim)
            local ind = new("Frame", { Size = UDim2.fromOffset(3, 22), Position = UDim2.new(0, -7, 0.5, -11), BorderSizePixel = 0, Visible = false }, btn)
            corner(ind, 2); bind(ind, "BackgroundColor3", "Accent")
            T.btn, T.icon, T.indicator = btn, ic, ind

            local page = new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
                ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
                ScrollingDirection = Enum.ScrollingDirection.Y }, pagesHost)
            bind(page, "ScrollBarImageColor3", "Dim")
            new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 18),
                PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 22) }, page)
            T.page = page
            for i = 1, 2 do
                local col = new("Frame", { Size = UDim2.new(0.5, -9, 0, 0), Position = UDim2.new(i == 1 and 0 or 0.5, i == 1 and 0 or 9, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, page)
                new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, col)
                T.cols[i] = col
            end

            btn.MouseButton1Click:Connect(function() selectTab(T) end)

            -- ───── قسم (عنوان + بطاقة) ─────
            function T:Section(title, side)
                local S = { rows = 0, tab = T }
                local col = T.cols[(side == "Right") and 2 or 1]
                local holderF = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1, LayoutOrder = #T.sections + 1 }, col)
                new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holderF)
                local lbl = new("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1,
                    Text = string.upper(title), Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left }, holderF)
                bind(lbl, "TextColor3", "Dim")
                new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, lbl)
                local card = new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 }, holderF)
                bind(card, "BackgroundColor3", "Card"); corner(card, 9); stroke(card, "Stroke")
                new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
                table.insert(T.sections, S)

                local function mkRow(height, auto)
                    S.rows = S.rows + 1
                    local row = new("Frame", { LayoutOrder = S.rows, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 }, card)
                    if auto then row.AutomaticSize = Enum.AutomaticSize.Y end
                    if S.rows > 1 then
                        local d = new("Frame", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 1), BorderSizePixel = 0 }, row)
                        bind(d, "BackgroundColor3", "Stroke")
                    end
                    return row
                end
                local function rowLabel(row, text, width)
                    local l = new("TextLabel", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(width or 1, -22, 1, 0),
                        BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13,
                        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
                    bind(l, "TextColor3", "Text")
                    return l
                end
                local function register(flag, get, set) if flag then W.Flags[flag] = { get = get, set = set } end end

                -- ── Toggle ──
                function S:Toggle(text, default, cb, flag)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.75)
                    local track = new("Frame", { Size = UDim2.fromOffset(28, 10), Position = UDim2.new(1, -42, 0.5, -5), BorderSizePixel = 0 }, row)
                    corner(track, 5)
                    local knob = new("Frame", { Size = UDim2.fromOffset(15, 15), BorderSizePixel = 0 }, track)
                    corner(knob, 8)
                    local state = default and true or false
                    local function render(anim)
                        local kp = UDim2.new(0, state and 15 or -2, 0.5, -7)
                        track.BackgroundColor3 = state and theme.On or theme.Off
                        knob.BackgroundColor3 = state and theme.Accent or theme.Dim
                        if anim then pcall(function() TweenService:Create(knob, TweenInfo.new(0.12), { Position = kp }):Play() end)
                        else knob.Position = kp end
                    end
                    render(false)
                    table.insert(W._refresh, function() render(false) end)
                    local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 2 }, row)
                    local obj = {}
                    function obj.Set(v, silent)
                        state = v and true or false
                        render(true)
                        if cb and not silent then cb(state) end
                    end
                    function obj.Get() return state end
                    hit.MouseButton1Click:Connect(function() obj.Set(not state) end)
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── Slider ──
                function S:Slider(text, min, max, default, cb, o, flag)
                    o = o or {}
                    local step = o.step or 1
                    local suffix = o.suffix or ""
                    local row = mkRow(34)
                    rowLabel(row, text, 0.46)
                    local area = new("TextButton", { Position = UDim2.new(0.46, 4, 0.5, -10), Size = UDim2.new(0.54, -58, 0, 20),
                        BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
                    local line = new("Frame", { Position = UDim2.new(0, 0, 0.5, -2), Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0 }, area)
                    corner(line, 2); bind(line, "BackgroundColor3", "Control")
                    local fillF = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, line)
                    corner(fillF, 2); bind(fillF, "BackgroundColor3", "Accent")
                    local knob = new("Frame", { Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), BorderSizePixel = 0 }, line)
                    corner(knob, 5); bind(knob, "BackgroundColor3", "Accent")
                    local box = new("Frame", { Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -50, 0.5, -10), BorderSizePixel = 0 }, row)
                    corner(box, 5); bind(box, "BackgroundColor3", "Control")
                    local val = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11 }, box)
                    bind(val, "TextColor3", "Dim")

                    local value = default or min
                    local function fmt(v)
                        if step < 1 then return string.format("%.2f", v) .. suffix end
                        return tostring(math.floor(v + 0.5)) .. suffix
                    end
                    local function render()
                        local a = (value - min) / (max - min)
                        fillF.Size = UDim2.fromScale(a, 1)
                        knob.Position = UDim2.fromScale(a, 0.5)
                        val.Text = fmt(value)
                    end
                    render()
                    local obj = {}
                    function obj.Set(v, silent)
                        v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
                        if v == value and not silent then return end
                        value = v; render()
                        if cb and not silent then cb(value) end
                    end
                    function obj.Get() return value end
                    local dragging = false
                    local function fromInput(pos)
                        local rel = math.clamp((pos.X - area.AbsolutePosition.X) / math.max(area.AbsoluteSize.X, 1), 0, 1)
                        obj.Set(min + rel * (max - min))
                    end
                    area.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                            dragging = true; fromInput(input.Position)
                        end
                    end)
                    table.insert(W._conns, UIS.InputChanged:Connect(function(input)
                        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                            fromInput(input.Position)
                        end
                    end))
                    table.insert(W._conns, UIS.InputEnded:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
                    end))
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── Dropdown ──
                function S:Dropdown(text, values, default, cb, flag)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.5)
                    local box = new("TextButton", { Size = UDim2.fromOffset(112, 22), Position = UDim2.new(1, -124, 0.5, -11),
                        Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
                    corner(box, 6); bind(box, "BackgroundColor3", "Control")
                    local boxStroke = new("UIStroke", { Thickness = 1, Transparency = 1 }, box)
                    bind(boxStroke, "Color", "Dim")
                    local cur = new("TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -26, 1, 0), BackgroundTransparency = 1,
                        Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, box)
                    bind(cur, "TextColor3", "Dim")
                    local chev = new("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.new(1, -18, 0.5, -6), BackgroundTransparency = 1 }, box)
                    for _, r in ipairs({ 42, -42 }) do
                        local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 2), Rotation = r,
                            Position = UDim2.fromOffset(r > 0 and 3.6 or 8.4, 6), BorderSizePixel = 0 }, chev)
                        bind(bar, "BackgroundColor3", "Text")
                    end
                    local value = default or values[1]
                    cur.Text = tostring(value)
                    local obj = {}
                    function obj.Set(v, silent)
                        value = v; cur.Text = tostring(v)
                        if cb and not silent then cb(v) end
                    end
                    function obj.Get() return value end
                    function obj.SetValues(list) values = list end
                    box.MouseButton1Click:Connect(function()
                        if currentPopup then closePopup(); return end
                        local itemH = 24
                        local pop = openPopup(box, 112, #values * itemH + 8, function()
                            boxStroke.Transparency = 1; chev.Rotation = 0
                        end)
                        boxStroke.Transparency = 0; chev.Rotation = 180
                        new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, pop)
                        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, pop)
                        for i, v in ipairs(values) do
                            local it = new("TextButton", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, itemH), AutoButtonColor = false,
                                Text = "", BorderSizePixel = 0, ZIndex = 52, BackgroundTransparency = (v == value) and 0 or 1 }, pop)
                            corner(it, 6); bind(it, "BackgroundColor3", "Control")
                            local tl = new("TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -8, 1, 0), BackgroundTransparency = 1,
                                Text = tostring(v), Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 }, it)
                            bind(tl, "TextColor3", "Text")
                            it.MouseButton1Click:Connect(function()
                                obj.Set(v); closePopup()
                            end)
                        end
                    end)
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── Button(s) ──
                function S:Buttons(list)
                    local row = mkRow(40)
                    local n = #list
                    local holderB = new("Frame", { Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -16, 0, 26), BackgroundTransparency = 1 }, row)
                    for i, b in ipairs(list) do
                        local bw = 1 / n
                        local btn = new("TextButton", { Size = UDim2.new(bw, -6, 1, 0), Position = UDim2.new(bw * (i - 1), 3, 0, 0),
                            AutoButtonColor = false, Text = b[1], Font = Enum.Font.Gotham, TextSize = 12, BorderSizePixel = 0 }, holderB)
                        corner(btn, 6); bind(btn, "BackgroundColor3", "Control"); bind(btn, "TextColor3", "Text")
                        btn.MouseButton1Click:Connect(function() if b[2] then b[2]() end end)
                    end
                end
                function S:Button(text, cb) self:Buttons({ { text, cb } }) end

                -- ── Info (نص + قيمة قابلة للتحديث) ──
                function S:Info(text, value)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.5)
                    local v = new("TextLabel", { Position = UDim2.new(0.4, 0, 0, 0), Size = UDim2.new(0.6, -12, 1, 0), BackgroundTransparency = 1,
                        Text = tostring(value or ""), Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right }, row)
                    bind(v, "TextColor3", "Dim")
                    return { Set = function(x) v.Text = tostring(x) end }
                end

                -- ── Paragraph ──
                function S:Paragraph(text)
                    local row = mkRow(10, true)
                    local l = new("TextLabel", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                        BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
                        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, row)
                    bind(l, "TextColor3", "Dim")
                    new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, l)
                end

                -- ── TextBox ──
                function S:TextBox(text, placeholder, cb)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.45)
                    local box = new("TextBox", { Size = UDim2.fromOffset(112, 22), Position = UDim2.new(1, -124, 0.5, -11), BorderSizePixel = 0,
                        Text = "", PlaceholderText = placeholder or "...", Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false }, row)
                    corner(box, 6); bind(box, "BackgroundColor3", "Control"); bind(box, "TextColor3", "Text"); bind(box, "PlaceholderColor3", "Dim")
                    box.FocusLost:Connect(function() if cb then cb(box.Text) end end)
                    return { Get = function() return box.Text end, Set = function(v) box.Text = v end }
                end

                -- ── Keybind ──
                function S:Keybind(text, default, cb, flag)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.6)
                    local box = new("TextButton", { Size = UDim2.fromOffset(78, 22), Position = UDim2.new(1, -90, 0.5, -11), AutoButtonColor = false,
                        Text = "", Font = Enum.Font.Gotham, TextSize = 12, BorderSizePixel = 0 }, row)
                    corner(box, 6); bind(box, "BackgroundColor3", "Control"); bind(box, "TextColor3", "Dim")
                    local key = default
                    box.Text = key and key.Name or "None"
                    local waiting = false
                    local obj = {}
                    function obj.Get() return key and key.Name or "None" end
                    function obj.Set(name, silent)
                        local ok, kc = pcall(function() return Enum.KeyCode[name] end)
                        if ok and kc then key = kc; box.Text = name; if cb and not silent then cb(kc) end end
                    end
                    box.MouseButton1Click:Connect(function()
                        waiting = true; box.Text = "..."
                    end)
                    table.insert(W._conns, UIS.InputBegan:Connect(function(input, processed)
                        if waiting and input.KeyCode ~= Enum.KeyCode.Unknown then
                            waiting = false
                            if input.KeyCode ~= Enum.KeyCode.Escape then
                                key = input.KeyCode
                                if cb then cb(key) end
                            end
                            box.Text = key and key.Name or "None"
                        end
                    end))
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── ColorPicker ──
                function S:ColorPicker(text, default, cb, flag)
                    local row = mkRow(34)
                    rowLabel(row, text, 0.7)
                    local sw = new("TextButton", { Size = UDim2.fromOffset(24, 16), Position = UDim2.new(1, -38, 0.5, -8), AutoButtonColor = false,
                        Text = "", BorderSizePixel = 0 }, row)
                    corner(sw, 4); stroke(sw, "Stroke")
                    local color = default
                    sw.BackgroundColor3 = color
                    local obj = {}
                    function obj.Set(c, silent)
                        if type(c) == "string" then c = hex(c) end
                        color = c; sw.BackgroundColor3 = c
                        if cb and not silent then cb(c) end
                    end
                    function obj.Get() return toHex(color) end
                    sw.MouseButton1Click:Connect(function()
                        if currentPopup then closePopup(); return end
                        local pop = openPopup(sw, 184, 160)
                        local h, s, v = color:ToHSV()
                        local sv = new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(160, 100), BorderSizePixel = 0, ZIndex = 52 }, pop)
                        corner(sv, 6)
                        local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 52 }, sv)
                        corner(white, 6)
                        new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, white)
                        local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, ZIndex = 53 }, sv)
                        corner(black, 6)
                        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) }, black)
                        local svKnob = new("Frame", { Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 55 }, sv)
                        corner(svKnob, 5); new("UIStroke", { Color = WHITE, Thickness = 2 }, svKnob)
                        local hue = new("Frame", { Position = UDim2.fromOffset(12, 124), Size = UDim2.fromOffset(160, 14), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 52 }, pop)
                        corner(hue, 7)
                        local seq = {}
                        for i = 0, 6 do table.insert(seq, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))) end
                        new("UIGradient", { Color = ColorSequence.new(seq) }, hue)
                        local hKnob = new("Frame", { Size = UDim2.fromOffset(6, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(h, 0.5),
                            BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 55 }, hue)
                        corner(hKnob, 3)

                        local function refreshPicker()
                            sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                            svKnob.Position = UDim2.fromScale(s, 1 - v)
                            hKnob.Position = UDim2.fromScale(h, 0.5)
                            local c = Color3.fromHSV(h, s, v)
                            color = c; sw.BackgroundColor3 = c
                            if cb then cb(c) end
                        end
                        refreshPicker()
                        local mode = nil
                        local function track(pos)
                            if mode == "sv" then
                                s = math.clamp((pos.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
                                v = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
                                refreshPicker()
                            elseif mode == "hue" then
                                h = math.clamp((pos.X - hue.AbsolutePosition.X) / math.max(hue.AbsoluteSize.X, 1), 0, 1)
                                refreshPicker()
                            end
                        end
                        local function begin(which)
                            return function(input)
                                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                                    mode = which; track(input.Position)
                                end
                            end
                        end
                        sv.InputBegan:Connect(begin("sv"))
                        hue.InputBegan:Connect(begin("hue"))
                        local c1 = UIS.InputChanged:Connect(function(input)
                            if mode and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                                track(input.Position)
                            end
                        end)
                        local c2 = UIS.InputEnded:Connect(function(input)
                            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then mode = nil end
                        end)
                        W._onPopupClose = function() c1:Disconnect(); c2:Disconnect() end
                    end)
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                return S
            end

            table.insert(W.Tabs, T)
            if #W.Tabs == 1 then selectTab(T) end
            return T
        end

        -- ───── سحب النافذة ─────
        local dragging, dragStart, startPos = false, nil, nil
        header.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = main.Position
            end
        end)
        table.insert(W._conns, UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        table.insert(W._conns, UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end))

        -- ───── تصغير (شريط صغير) / إغلاق (زر عائم) ─────
        local minimized = false
        function W:SetMinimized(v)
            minimized = v
            closePopup()
            body.Visible = not v
            divider.Visible = not v
            tabLbl.Visible = not v
            minBar.Visible = not v
            minBox.Visible = v
            pcall(function()
                TweenService:Create(main, TweenInfo.new(0.18), { Size = UDim2.fromOffset(v and PILL_W or DW, v and 54 or DH) }):Play()
            end)
        end
        minBtn.MouseButton1Click:Connect(function() W:SetMinimized(not minimized) end)

        local fab = new("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 16, 0.5, -22), Text = "", AutoButtonColor = false,
            BorderSizePixel = 0, Visible = false, Active = true }, sg)
        corner(fab, 22); bind(fab, "BackgroundColor3", "Window"); stroke(fab, "Stroke")
        local fabIcon = makeIcon("door", fab, 11, 11)
        local function fabColor() fabIcon.SetColor(theme.Accent) end
        fabColor(); table.insert(W._refresh, fabColor)

        function W:SetVisible(v)
            main.Visible = v
            fab.Visible = not v
            if not v then closePopup() end
        end
        function W:Toggle() W:SetVisible(not main.Visible) end
        closeBtn.MouseButton1Click:Connect(function() W:SetVisible(false) end)
        fab.MouseButton1Click:Connect(function() W:SetVisible(true) end)

        W.ToggleKey = opts.ToggleKey
        table.insert(W._conns, UIS.InputBegan:Connect(function(input, processed)
            if not processed and W.ToggleKey and input.KeyCode == W.ToggleKey then W:Toggle() end
        end))

        -- ───── إشعار نصي سريع ─────
        function W:Notify(text, dur)
            local t = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -36), AutomaticSize = Enum.AutomaticSize.XY,
                Size = UDim2.fromOffset(0, 0), BorderSizePixel = 0, Text = text, Font = Enum.Font.GothamMedium, TextSize = 14, ZIndex = 80 }, sg)
            bind(t, "BackgroundColor3", "Window"); bind(t, "TextColor3", "Text")
            corner(t, 10); stroke(t, "Stroke")
            new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9) }, t)
            task.delay(dur or 2.5, function() if t.Parent then t:Destroy() end end)
        end

        -- ───── ثيمات وألوان مخصصة ─────
        function W:SetPreset(name)
            setPreset(name); applyTheme()
        end
        function W:SetColor(key, c)
            theme[key] = c; derive(theme); applyTheme()
        end

        -- ───── حفظ وتحميل الإعدادات ─────
        local FOLDER = opts.Folder or "DoorsLite"
        local fsOK = (type(writefile) == "function") and (type(readfile) == "function")
        local function path(name) return FOLDER .. "/" .. name .. ".json" end
        function W:ListConfigs()
            local out = {}
            if not fsOK or type(listfiles) ~= "function" then return out end
            pcall(function()
                if type(isfolder) == "function" and not isfolder(FOLDER) then return end
                for _, f in ipairs(listfiles(FOLDER)) do
                    local n = tostring(f):match("([^/\\]+)%.json$")
                    if n then table.insert(out, n) end
                end
            end)
            table.sort(out)
            return out
        end
        function W:SaveConfig(name)
            if not fsOK then return false, "file functions unavailable" end
            if not name or name == "" then return false, "enter a config name" end
            local data = {}
            for k, f in pairs(W.Flags) do data[k] = f.get() end
            local ok, err = pcall(function()
                if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(FOLDER) then makefolder(FOLDER) end
                writefile(path(name), HttpService:JSONEncode(data))
            end)
            return ok, err
        end
        function W:LoadConfig(name)
            if not fsOK then return false, "file functions unavailable" end
            local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path(name))) end)
            if not ok or type(data) ~= "table" then return false, "cannot read config" end
            for k, v in pairs(data) do
                local f = W.Flags[k]
                if f then pcall(f.set, v) end
            end
            return true
        end
        function W:DeleteConfig(name)
            if not fsOK or type(delfile) ~= "function" then return false, "delete unavailable" end
            return pcall(function() delfile(path(name)) end)
        end

        function W:Destroy()
            for _, c in ipairs(W._conns) do pcall(function() c:Disconnect() end) end
            if sg then sg:Destroy() end
        end

        return W
    end
end


-- ══════════════════════════════════════════════════════════
-- [5] أدوات عامة
-- ══════════════════════════════════════════════════════════
local running = true
local conns = {}
local scanned = {}          -- scanned[room] = true
local roomsFolder = nil
local overlay, espFolder = nil, nil

local function getRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getRoomOf(obj)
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
    if FloorName == "Mines" then n = n + 100 end
    if FloorName == "Backdoor" then n = n - 50 end
    return tostring(n)
end

local function pickAdornee(target)
    if target:IsA("BasePart") then return target end
    if target:IsA("Model") and target.PrimaryPart then return target.PrimaryPart end
    return target:FindFirstChildWhichIsA("BasePart", true)
end

local function tryParent(gui, target)
    if not target then return false end
    pcall(function() gui.Parent = target end)
    return gui.Parent == target
end

-- طبقة العرض الخاصة بنا (ESP + تحذير الشاشة). WindUI يملك واجهته الخاصة.
local function makeOverlay()
    local sg = Instance.new("ScreenGui")
    sg.Name = "DoorsLiteOverlay"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 50
    local okH, hui = pcall(function() return gethui and gethui() end)
    if not (okH and hui and tryParent(sg, hui)) then
        if not tryParent(sg, CoreGui) then
            sg.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
    end
    return sg
end

local function getFolder()
    if espFolder and espFolder.Parent then return espFolder end
    espFolder = Instance.new("Folder")
    espFolder.Name = "ESP"
    espFolder.Parent = overlay
    return espFolder
end

-- ══════════════════════════════════════════════════════════
-- [6] نظام ESP: سجلّ + رسم للأقرب فقط
-- ══════════════════════════════════════════════════════════
-- entries[target] = { kind, flag, label, colorKey, color, room, adornee, bias, hl, bb, text }
local entries, entryCount = {}, 0
local visible, visibleCount = {}, 0
local lastPos = nil

local function destroyVisual(e)
    if e.hl then e.hl:Destroy(); e.hl = nil end
    if e.bb then e.bb:Destroy(); e.bb = nil; e.text = nil end
end

local function ensureVisual(e, wantText, wantOutline)
    local folder = getFolder()

    if wantOutline then
        if not e.hl then
            -- Highlight يتبع شكل الكائن الفعلي (وليس مربعًا)
            local hl = Instance.new("Highlight")
            hl.Adornee = e.target
            hl.FillColor = e.color
            hl.OutlineColor = e.color
            hl.FillTransparency = 0.85
            hl.OutlineTransparency = 0.1
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = folder
            e.hl = hl
        end
    elseif e.hl then
        e.hl:Destroy(); e.hl = nil
    end

    if wantText then
        if not e.bb then
            -- نص فقط بدون أي خلفية
            local bb = Instance.new("BillboardGui")
            bb.Adornee = e.adornee
            bb.AlwaysOnTop = true
            bb.Size = UDim2.fromOffset(170, 18)
            bb.StudsOffset = Vector3.new(0, 2.2, 0)
            bb.MaxDistance = (e.kind == "entity") and 100000 or (Config.RenderDist + 30)
            bb.Parent = folder
            local tl = Instance.new("TextLabel")
            tl.Size = UDim2.fromScale(1, 1)
            tl.BackgroundTransparency = 1
            tl.BorderSizePixel = 0
            tl.Font = Enum.Font.GothamBold
            tl.TextSize = 13
            tl.TextColor3 = e.color
            tl.TextStrokeColor3 = Color3.new(0, 0, 0)
            tl.TextStrokeTransparency = 0.3
            tl.Text = e.label
            tl.Parent = bb
            e.bb, e.text = bb, tl
        end
    elseif e.bb then
        e.bb:Destroy(); e.bb = nil; e.text = nil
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
    visible, visibleCount = {}, 0
end

local function clearRoom(room)
    for t, e in pairs(entries) do
        if e.room == room then removeEntry(t) end
    end
end

local manageRequested = false

local function register(target, kind, flag, label, colorKey, room, bias, adorneeOverride)
    if entries[target] then return end
    if not Config.Features[flag] then return end
    local adornee = adorneeOverride or pickAdornee(target)
    if not adornee then return end
    entries[target] = {
        target = target, kind = kind, flag = flag, label = label,
        colorKey = colorKey, color = Config.Colors[colorKey],
        room = room, adornee = adornee, bias = bias or 0,
    }
    entryCount = entryCount + 1
    manageRequested = true       -- يظهر خلال نصف ثانية بدل انتظار الفحص الدوري
end

local function applyColor(colorKey, color)
    Config.Colors[colorKey] = color
    for _, e in pairs(entries) do
        if e.colorKey == colorKey then
            e.color = color
            if e.hl then e.hl.FillColor = color; e.hl.OutlineColor = color end
            if e.text then e.text.TextColor3 = color end
        end
    end
end

-- يقرر ما يُرسم: الأقرب فقط، والباقي بلا أي كائنات
local function manage()
    local root = getRoot()
    if not root then return end
    local pos = root.Position
    lastPos = pos

    local list, n = {}, 0
    for target, e in pairs(entries) do
        if (not target.Parent) or (not e.adornee.Parent) then
            removeEntry(target)
        elseif e.room and (not roomsFolder or not target:IsDescendantOf(roomsFolder)) then
            removeEntry(target)       -- التقطه اللاعب أو اختفى
        else
            local d = (e.adornee.Position - pos).Magnitude
            e.dist = d
            if Config.Features[e.flag] and (e.kind == "entity" or d <= Config.RenderDist) then
                n = n + 1
                list[n] = e
                e.score = d - e.bias
            elseif e.hl or e.bb then
                destroyVisual(e)
            end
        end
    end

    table.sort(list, function(a, b) return a.score < b.score end)

    local mode = Config.ESPMode
    local showText, showOutline = (mode ~= "Outline"), (mode ~= "Text")
    local maxShown = Config.MaxShown
    local maxOut = math.min(Config.MaxOutlines, 30)

    for i = 1, n do
        local e = list[i]
        local wText = showText and i <= maxShown
        local wOut = showOutline and i <= maxShown and i <= maxOut
        if wText or wOut then
            ensureVisual(e, wText, wOut)
            if e.text then
                e.text.Text = Config.ShowDistance
                    and string.format("%s [%dm]", e.label, math.floor(e.dist)) or e.label
            end
        else
            destroyVisual(e)
        end
    end
    visible, visibleCount = list, n
end

-- نص المسافة: مرة كل ثانية، للمرسوم فقط
local function refreshLabels()
    if not Config.ShowDistance then return end
    local root = getRoot()
    if not root then return end
    local pos = root.Position
    for i = 1, #visible do
        local e = visible[i]
        if e.text and e.adornee.Parent then
            e.text.Text = string.format("%s [%dm]", e.label, math.floor((e.adornee.Position - pos).Magnitude))
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- [7] تصنيف الكائنات (بحث في جداول فقط، بلا حلقات)
-- ══════════════════════════════════════════════════════════
local function hasEntryAncestor(obj, stop)
    local p = obj.Parent
    while p and p ~= stop do
        if entries[p] then return true end
        p = p.Parent
    end
    return false
end

local retries = {}

local function classify(obj, room)
    local name = obj.Name
    if not gateOK(name) then return true end      -- اسم خاص بعالم آخر أو مجموعة مطفأة

    local label = OBJECTIVE_LABELS[name]
    if label then
        local target = obj
        if name == "TimerLever" then
            local ok, txt = pcall(function() return obj.TakeTimer.TextLabel.Text end)
            label = ok and ("Time Lever [+" .. (txt == "01:00" and 60 or 30) .. "s]") or "Time Lever"
        elseif name == "MinesAnchor" then
            local ok, txt = pcall(function() return obj.Sign.TextLabel.Text end)
            label = "Anchor" .. (ok and (" [" .. tostring(txt) .. "]") or "")
        elseif name == "WaterPump" then
            target = obj:FindFirstChild("Wheel") or obj
        elseif name == "VineGuillotine" then
            target = obj:FindFirstChild("Lever") or obj
        end
        register(target, "objective", "ObjectiveESP", label, "Objective", room, 60)
        return true
    end

    local item = ITEM_NAMES[name]
    if item and (obj:IsA("Model") or obj:IsA("BasePart")) then
        if obj:FindFirstChild("ModulePrompt") then
            if not hasEntryAncestor(obj, room) then
                register(obj, "item", "ItemESP", item, "Item", room, 20)
            end
        else
            local n = (retries[obj] or 0) + 1       -- ModulePrompt قد يصل متأخرًا
            if n <= 6 then
                retries[obj] = n
                task.delay(0.4, function()
                    if running and obj.Parent and room.Parent and scanned[room] then classify(obj, room) end
                end)
            else
                retries[obj] = nil
            end
        end
        return true
    end

    if name == "GoldPile" then
        local v = obj:GetAttribute("GoldValue")
        if v then register(obj, "currency", "CurrencyESP", "Gold [" .. tostring(v) .. "]", "Currency", room, 20) end
        return true
    elseif name == "StardustPickup" then
        register(obj, "currency", "CurrencyESP", "Stardust", "Currency", room, 20)
        return true
    end

    local hide = HIDING_LABELS[name]
    if hide then
        register(obj, "hiding", "HidingESP", hide, "Hiding", room, 0)
        return true
    end

    local chest = CHEST_LABELS[name]
    if chest then
        if obj:GetAttribute("Locked") and not chest:find("Locked", 1, true) then chest = "Locked " .. chest end
        register(obj, "chest", "ChestESP", chest, "Chest", room, 0)
        return true
    end

    if name == "MandrakeLive" then
        local hole = obj:FindFirstChild("Hole")
        if hole then register(hole, "entity", "EntityESP", "Mandrake Hole", "Entity", room, 300) end
        return true
    end

    local ent = STATIC_ENTITY_LABELS[name]
    if ent then
        register(obj, "entity", "EntityESP", ent, "Entity", room, 300)
        return true
    end

    if name == "DoorFake" or name == "FakeDoor" then
        if obj:FindFirstChild("Hidden") then
            register(obj, "entity", "EntityESP", "Dupe (fake door)", "Entity", room, 300)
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

-- أسماء مهمة فقط (تصفية فورية قبل أي عمل)
local INTERESTING = { GoldPile = true, StardustPickup = true, DoorFake = true, FakeDoor = true, MandrakeLive = true }
for _, t in ipairs({ OBJECTIVE_LABELS, ITEM_NAMES, HIDING_LABELS, CHEST_LABELS, STATIC_ENTITY_LABELS }) do
    for k in pairs(t) do INTERESTING[k] = true end
end

-- طابور بميزانية زمنية
local queue, qHead, qTail = {}, 1, 0
local function enqueue(obj, room)
    qTail = qTail + 1
    queue[qTail] = { obj, room }
end

local function drainQueue(budget)
    local t0 = os.clock()
    while qHead <= qTail do
        local job = queue[qHead]
        queue[qHead] = nil
        qHead = qHead + 1
        local obj, room = job[1], job[2]
        if obj.Parent and room.Parent and scanned[room] then pcall(classify, obj, room) end
        if os.clock() - t0 > budget then break end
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
-- [8] الأبواب (باب واحد لكل غرفة)
-- ══════════════════════════════════════════════════════════
local function syncDoor(room, num, current)
    local door = room:FindFirstChild("Door")
    if not (door and door:IsA("Model")) then return end
    local want = Config.Features.DoorESP and ((num == nil) or (num >= current))
    if want then
        if not entries[door] then
            local part = door:FindFirstChild("Door")
            register(door, "door", "DoorESP", "Door " .. doorNumberFor(room), "Door", room, 80,
                (part and part:IsA("BasePart")) and part or nil)
        end
    else
        removeEntry(door)
    end
end

-- ══════════════════════════════════════════════════════════
-- [9] الوحوش + تحذير الشاشة (نص فقط)
-- ══════════════════════════════════════════════════════════
local MonsterUI = { label = nil, token = 0 }

function MonsterUI.create(parent)
    local l = Instance.new("TextLabel")
    l.Name = "MonsterWarning"
    l.Size = UDim2.fromOffset(360, 30)
    l.AnchorPoint = Vector2.new(0.5, 0)
    l.Position = UDim2.new(0.5, 0, 0, 18)
    l.BackgroundTransparency = 1
    l.BorderSizePixel = 0
    l.Text = ""
    l.TextColor3 = Color3.fromRGB(255, 255, 255)
    l.TextStrokeColor3 = Color3.new(0, 0, 0)
    l.TextStrokeTransparency = 0.2
    l.TextSize = 18
    l.Font = Enum.Font.GothamBold
    l.Visible = false
    l.ZIndex = 10
    l.Parent = parent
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
    local lname = obj.Name:lower()
    local display = MOVING_ENTITIES[lname]
    if not display then
        if Config.Features.Debug and not Players:GetPlayerFromCharacter(obj) then
            print("[DoorsLite][debug] unknown model in Workspace:", obj.Name)
        end
        return
    end
    if not gateOK(lname) then return end
    seenMoving[obj] = true
    task.delay(0.15, function()
        if running and obj.Parent then
            register(obj, "entity", "EntityESP", display, "Entity", nil, 300)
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
        if not (running and room.Parent) then return end
        local raw = room:GetAttribute("RawName")
        if (type(raw) == "string" and raw:find("Halt", 1, true)) or room:GetAttribute("Shade") == true then
            if Config.Features.MonsterWarn then MonsterUI.show("WARNING  |  Halt in the next room") end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [10] الفحص الثقيل (يعمل كل RefreshInterval ثانية)
-- ══════════════════════════════════════════════════════════
local statusInfo = nil      -- { room, tracked, shown } كائنات Info في الواجهة

local function updateStatus(current)
    if statusInfo then
        statusInfo.room.Set(current)
        statusInfo.tracked.Set(entryCount)
        statusInfo.shown.Set(visibleCount)
    end
end

local function tick()
    if not roomsFolder then return end
    local current = getCurrentRoomNumber()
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
            clearRoom(room)            -- ابتعد اللاعب: حذف ESP هذه الغرفة فورًا
        end
    end
    for room in pairs(scanned) do
        if not room.Parent then scanned[room] = nil; clearRoom(room) end
    end

    manage()
    updateStatus(current)
end

local lastFull, lastLabels = -1e9, -1e9

local function forceRefresh()
    lastFull = -1e9        -- الحلقة تنفذ الفحص الكامل خلال نصف ثانية
end

local function rescanAll()
    clearAllEntries()
    table.clear(scanned)
    table.clear(retries)
    table.clear(seenMoving)
    if Workspace then
        for _, obj in ipairs(Workspace:GetChildren()) do handleMoving(obj, true) end
    end
    forceRefresh()
end


-- ══════════════════════════════════════════════════════════
-- [11] الإغلاق الكامل
-- ══════════════════════════════════════════════════════════
local uiWindow = nil

local function unload()
    if not running then return end
    running = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    clearAllEntries()
    if overlay then pcall(function() overlay:Destroy() end) end
    if uiWindow then pcall(function() uiWindow:Destroy() end) end
    if genv.DoorsLiteUnload == unload then genv.DoorsLiteUnload = nil end
end
genv.DoorsLiteUnload = unload
genv.DoorsLiteConfig = Config      -- للتحكم الطارئ إذا فشلت الواجهة

-- ══════════════════════════════════════════════════════════
-- [12] الواجهة
-- ══════════════════════════════════════════════════════════
local function buildUI()
    local ok, W = pcall(PulseUI.CreateWindow, {
        Title = "Doors", Theme = "Obsidian", Folder = "DoorsLite",
        ToggleKey = Enum.KeyCode.RightShift,
    })
    if not ok or not W then warn("[DoorsLite] UI failed:", tostring(W)); return end
    uiWindow = W

    local function feature(sec, key, title, flag, rescan)
        return sec:Toggle(title, Config.Features[key], function(v)
            Config.Features[key] = v
            if rescan then rescanAll() else forceRefresh() end
        end, flag)
    end

    -- ───── Overview ─────
    local tOv = W:AddTab("Overview", "info")
    local sWorld = tOv:Section("Detected world", "Left")
    sWorld:Info("World", WORLD_TITLE)
    sWorld:Info("Floor", FloorName)
    statusInfo = {
        room = sWorld:Info("Room", "-"),
        tracked = sWorld:Info("Tracked", "0"),
        shown = sWorld:Info("Shown", "0"),
    }
    local sAct = tOv:Section("Actions", "Right")
    sAct:Buttons({ { "Refresh now", forceRefresh }, { "Clear ESP", rescanAll } })
    sAct:Paragraph("The heavy scan runs on a timer. It also runs at once when the room changes or something new appears.")

    -- ───── Player ─────
    local tPl = W:AddTab("Player", "person")
    local sSpeed = tPl:Section("Speed", "Left")
    feature(sSpeed, "Speed", "Speed boost", "speed")
    sSpeed:Slider("Walk speed", 16, 100, Config.WalkSpeed, function(v) Config.WalkSpeed = v end, {}, "walkspeed")
    local sNote = tPl:Section("Note", "Right")
    sNote:Paragraph("High values can be flagged by the game's own checks. Moderate values are safer.")

    -- ───── ESP ─────
    local tEsp = W:AddTab("ESP", "eye")
    local sDisp = tEsp:Section("Display", "Left")
    sDisp:Dropdown("Style", { "Text", "Outline", "Both" }, Config.ESPMode, function(v)
        Config.ESPMode = v; forceRefresh()
    end, "esp_style")
    sDisp:Dropdown("Room range", { "1", "2", "3", "5" }, tostring(Config.ESPRoomRange), function(v)
        Config.ESPRoomRange = tonumber(v) or 3; forceRefresh()
    end, "esp_range")
    sDisp:Slider("Render distance", 50, 400, Config.RenderDist, function(v) Config.RenderDist = v; forceRefresh() end, { step = 10 }, "esp_dist")
    sDisp:Slider("Max shown", 10, 80, Config.MaxShown, function(v) Config.MaxShown = v; forceRefresh() end, {}, "esp_max")
    sDisp:Slider("Max outlines", 0, 30, Config.MaxOutlines, function(v) Config.MaxOutlines = v; forceRefresh() end, {}, "esp_outlines")
    sDisp:Slider("Scan every", 1, 15, Config.RefreshInterval, function(v) Config.RefreshInterval = v end, { suffix = "s" }, "esp_interval")
    sDisp:Toggle("Show distance", Config.ShowDistance, function(v) Config.ShowDistance = v; forceRefresh() end, "esp_showdist")

    local sTar = tEsp:Section("Targets", "Right")
    feature(sTar, "ObjectiveESP", "Objectives", "t_obj", true)
    feature(sTar, "ItemESP", "Items", "t_item", true)
    feature(sTar, "CurrencyESP", "Gold", "t_gold", true)
    feature(sTar, "DoorESP", "Doors", "t_door", true)
    feature(sTar, "HidingESP", "Hiding spots", "t_hide", true)
    feature(sTar, "ChestESP", "Chests", "t_chest", true)
    feature(sTar, "EntityESP", "Entities", "t_ent", true)
    feature(sTar, "DoorBlock", "Disable Dupe doors", "t_dupe", true)

    local sCol = tEsp:Section("Colors", "Right")
    for _, c in ipairs({ { "Objectives", "Objective" }, { "Items", "Item" }, { "Gold", "Currency" }, { "Doors", "Door" },
        { "Hiding spots", "Hiding" }, { "Chests", "Chest" }, { "Entities", "Entity" } }) do
        sCol:ColorPicker(c[1], Config.Colors[c[2]], function(col) applyColor(c[2], col) end, "c_" .. c[2])
    end

    -- ───── World (حسب العالم المكتشف) ─────
    local tWorld = W:AddTab("World", "globe")
    local groups = WORLD_GROUPS[WORLD]
    if groups then
        local sComp = tWorld:Section(WORLD_TITLE, "Left")
        for _, g in ipairs(groups) do
            sComp:Toggle(g.title, Config.Groups[g.key], function(v)
                Config.Groups[g.key] = v; rescanAll()
            end, "g_" .. g.key)
        end
        local sInfo = tWorld:Section("About", "Right")
        for _, g in ipairs(groups) do sInfo:Info(g.title, "") end
        sInfo:Paragraph("Only components that exist in this world are listed. Other worlds hide theirs.")
    else
        local sGen = tWorld:Section("General", "Left")
        sGen:Info("Floor", FloorName)
        sGen:Paragraph("No world-specific components for this floor. Use the ESP tab.")
    end

    -- ───── Alerts ─────
    local tAl = W:AddTab("Alerts", "bell")
    local sMon = tAl:Section("Monsters", "Left")
    feature(sMon, "MonsterWarn", "Warning text", "a_warn")
    sMon:Button("Test warning", function() MonsterUI.show("WARNING  |  Test") end)
    local sDev = tAl:Section("Developer", "Right")
    feature(sDev, "Debug", "Debug log", "a_debug")

    -- ───── Settings ─────
    local tSet = W:AddTab("Settings", "gear", true)
    local sTheme = tSet:Section("Themes", "Left")
    local pickers = {}
    local function syncPickers()
        local t = W.Theme
        pickers.Accent.Set(t.Accent, true); pickers.Window.Set(t.Window, true)
        pickers.Card.Set(t.Card, true); pickers.Text.Set(t.Text, true); pickers.Dim.Set(t.Dim, true)
    end
    sTheme:Dropdown("Theme preset", PulseUI.PresetNames, "Obsidian", function(v)
        W:SetPreset(v); syncPickers()
    end, "theme")
    for _, c in ipairs({ { "Accent Color", "Accent" }, { "Background Color", "Window" }, { "Section & Bar Color", "Card" },
        { "Text Color", "Text" }, { "Dim Text Color", "Dim" } }) do
        pickers[c[2]] = sTheme:ColorPicker(c[1], W.Theme[c[2]], function(col) W:SetColor(c[2], col) end, "th_" .. c[2])
    end

    local sMenu = tSet:Section("Menu", "Left")
    sMenu:Keybind("Menu keybind", Enum.KeyCode.RightShift, function(kc) W.ToggleKey = kc end, "menu_key")
    sMenu:Slider("UI scale", 0.6, 1.5, 1, function(v) W:SetScale(v) end, { step = 0.05 }, "ui_scale")

    local sCfg = tSet:Section("Configurations", "Right")
    local cfgName = ""
    local cfgDrop = sCfg:Dropdown("Configs", { "-" }, "-", function(v) if v ~= "-" then cfgName = v end end)
    local nameBox = sCfg:TextBox("Config name", "...", function(t) cfgName = t end)
    local function refreshConfigs()
        local list = W:ListConfigs()
        if #list == 0 then list = { "-" } end
        cfgDrop.SetValues(list)
    end
    sCfg:Buttons({
        { "Save", function()
            local ok, err = W:SaveConfig(cfgName)
            W:Notify(ok and ("Saved: " .. cfgName) or ("Save failed: " .. tostring(err))); refreshConfigs()
        end },
        { "Load", function()
            local ok, err = W:LoadConfig(cfgName)
            if ok then rescanAll(); syncPickers() end
            W:Notify(ok and ("Loaded: " .. cfgName) or ("Load failed: " .. tostring(err)))
        end },
    })
    sCfg:Buttons({
        { "Delete", function()
            local ok = W:DeleteConfig(cfgName)
            W:Notify(ok and ("Deleted: " .. cfgName) or "Delete failed"); refreshConfigs()
        end },
        { "Refresh", refreshConfigs },
    })
    refreshConfigs()

    local sScript = tSet:Section("Script", "Right")
    sScript:Button("Unload script", unload)

    W:Notify("World: " .. WORLD_TITLE, 3)
end

-- ══════════════════════════════════════════════════════════
-- [13] التشغيل
-- ══════════════════════════════════════════════════════════
local function initialize()
    if not game:IsLoaded() then game.Loaded:Wait() end

    overlay = makeOverlay()
    MonsterUI.create(overlay)

    -- سرعة + تفريغ الطابور (اتصال Heartbeat واحد)
    table.insert(conns, RunService.Heartbeat:Connect(function()
        if Config.Features.Speed then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.WalkSpeed ~= Config.WalkSpeed then hum.WalkSpeed = Config.WalkSpeed end
        end
        if qHead <= qTail then drainQueue(0.0015) end
    end))

    -- الوحوش المتحركة: أبناء Workspace المباشرون فقط
    table.insert(conns, Workspace.ChildAdded:Connect(function(obj)
        task.defer(handleMoving, obj, false)
    end))
    for _, obj in ipairs(Workspace:GetChildren()) do handleMoving(obj, true) end

    -- تغيّر الغرفة => فحص فوري
    table.insert(conns, LocalPlayer:GetAttributeChangedSignal("CurrentRoom"):Connect(forceRefresh))

    -- الغرف
    task.spawn(function()
        roomsFolder = Workspace:WaitForChild("CurrentRooms", 120)
        if not roomsFolder or not running then return end
        table.insert(conns, roomsFolder.DescendantAdded:Connect(function(obj)
            if not INTERESTING[obj.Name] then return end
            local room = getRoomOf(obj)
            if room and scanned[room] then enqueue(obj, room) end
        end))
        table.insert(conns, roomsFolder.ChildAdded:Connect(checkRoomOmens))
        forceRefresh()
    end)

    -- الحلقة الرئيسية: نصف ثانية للتحقق، والفحص الثقيل كل RefreshInterval
    task.spawn(function()
        while running do
            local now = os.clock()
            local ok, err = pcall(function()
                if now - lastFull >= Config.RefreshInterval then
                    lastFull = now
                    manageRequested = false
                    tick()
                elseif manageRequested then
                    manageRequested = false
                    manage()
                else
                    local root = getRoot()
                    if root and lastPos and (root.Position - lastPos).Magnitude > 25 then manage() end
                end
                if now - lastLabels >= 1 then
                    lastLabels = now
                    refreshLabels()
                end
            end)
            if not ok and Config.Features.Debug then warn("[DoorsLite] loop:", err) end
            task.wait(0.5)
        end
    end)

    -- الواجهة آخر شيء: لو فشلت يبقى المحرك يعمل
    local okUI, errUI = pcall(buildUI)
    if not okUI then warn("[DoorsLite] UI error:", tostring(errUI)) end

    print("[DoorsLite] v6 loaded | world:", WORLD_TITLE)
end

local ok, err = pcall(initialize)
if not ok then warn("[DoorsLite] init error:", tostring(err)) end
