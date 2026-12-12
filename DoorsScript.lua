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

    -- فلاتر دقيقة لكل فئة: [الاسم] = false يخفيه (غير موجود = ظاهر)
    Filters = { Objective = {}, Item = {}, Hiding = {}, Chest = {}, Entity = {} },
    -- الإشعارات المهمة عند دخول غرفة تحتوي العنصر
    Alerts = { Enabled = true, SkipVisible = true, Critical = {}, Notable = {} },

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

local function worldHas(name)
    local g = NAME_GATE[name]
    return (not g) or g.world == WORLD
end
local function labelList(tbls, extra)
    local seen, out = {}, {}
    for _, t in ipairs(tbls) do
        for name, label in pairs(t) do
            if worldHas(name) and not seen[label] then seen[label] = true; out[#out + 1] = label end
        end
    end
    for _, l in ipairs(extra or {}) do if not seen[l] then seen[l] = true; out[#out + 1] = l end end
    table.sort(out)
    return out
end
local function showLabel(cat, label) return Config.Filters[cat][label] ~= false end

local CAT_LISTS = {
    Objective = labelList({ OBJECTIVE_LABELS }),
    Item      = labelList({ ITEM_NAMES }),
    Hiding    = labelList({ HIDING_LABELS }),
    Chest     = labelList({ CHEST_LABELS }),
    Entity    = labelList({ MOVING_ENTITIES, STATIC_ENTITY_LABELS },
                    worldHas("MandrakeLive") and { "Dupe (fake door)", "Mandrake Hole" } or { "Dupe (fake door)" }),
}

-- مستويات أهمية العناصر للإشعارات
local ALERT_CRITICAL = { "Crucifix", "Golden Gun", "Holy Hand Grenade", "Rift Jar", "Skeleton Key" }
local ALERT_NOTABLE = { "Alarm Clock", "Big Shield Potion", "Compass", "Iron Key", "Knockbomb", "Lantern", "Laser Pointer",
    "Lockpicks", "Moonlight Candle", "Multitool", "Starlight Barrel", "Starlight Bottle", "Starlight Vial", "Vitamins" }
local NOTABLE_ON = { ["Lockpicks"] = true, ["Iron Key"] = true, ["Starlight Vial"] = true, ["Starlight Bottle"] = true,
    ["Starlight Barrel"] = true, ["Moonlight Candle"] = true, ["Compass"] = true, ["Multitool"] = true,
    ["Knockbomb"] = true, ["Big Shield Potion"] = true }
local CRIT_SET, NOTE_SET = {}, {}
for _, l in ipairs(ALERT_CRITICAL) do CRIT_SET[l] = true; Config.Alerts.Critical[l] = true end
for _, l in ipairs(ALERT_NOTABLE) do NOTE_SET[l] = true; Config.Alerts.Notable[l] = NOTABLE_ON[l] and true or false end


-- ══════════════════════════════════════════════════════════
-- [UI] PulseUI v2  (مكتوبة داخل السكربت)
--   * أيقونات Lucide الاحترافية (مكتبة lucide-roblox-direct) بدل الأيقونات المرسومة
--   * واجهة أكبر: نصوص وأزرار وصفوف أكبر، وبلا أي تداخل (كل صف له تخطيط ثابت)
--   * تكبير/تصغير من المنتصف دائمًا، والنافذة لا تخرج أبدًا من حدود الشاشة
--   * أنميشن سلس: مفاتيح، سلايدرات، تبويبات، قوائم، نوافذ، إشعارات
--   * زر X يعرض تحذيرًا، وعند الموافقة يُغلق السكربت بالكامل دون أي أثر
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
    local DANGER = Color3.fromRGB(236, 80, 80)
    local FONT, FONT_B = Enum.Font.GothamMedium, Enum.Font.GothamBold
    local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

    local function tween(inst, props, t, style, dir)
        local ok, tw = pcall(function()
            return TweenService:Create(inst, TweenInfo.new(t or 0.22, style or Enum.EasingStyle.Quint,
                dir or Enum.EasingDirection.Out), props)
        end)
        if ok and tw then
            tw:Play()
            return tw
        end
        for k, v in pairs(props) do pcall(function() inst[k] = v end) end
    end

    -- ───── مكتبة الأيقونات Lucide (اختيارية: لو فشل التحميل تظهر رموز نصية بديلة) ─────
    local Lucide = nil
    pcall(function()
        local src = game:HttpGet("https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua")
        local lib = loadstring(src)()
        if type(lib) == "table" and type(lib.GetAsset) == "function" then Lucide = lib end
    end)
    local FALLBACK = { x = "X", minus = "-", ["maximize-2"] = "+", ["chevron-down"] = "v", check = "*", ["triangle-alert"] = "!" }
    local function iconData(name)
        if not Lucide then return nil end
        local ok, d = pcall(Lucide.GetAsset, name)
        if ok and d and d.Url then return d end
        return nil
    end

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
        local W = { Flags = {}, Tabs = {}, _conns = {}, _reg = {}, _refresh = {}, userScale = 1 }
        local theme = {}
        W.Theme = theme
        local destroyed = false

        local function setPreset(name)
            local p = PRESETS[name] or PRESETS.Obsidian
            for k, v in pairs(p) do theme[k] = hex(v) end
            derive(theme)
        end
        setPreset(opts.Theme or "Obsidian")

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
            for _, fn in ipairs(W._refresh) do pcall(fn) end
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

        -- ───── الأبعاد المنطقية + التحجيم الآمن ─────
        local DW, DH = 760, 520
        local HEADER_H = 62
        local PILL_W = 290

        local function screenSize()
            local a = sg.AbsoluteSize
            if a.X < 100 or a.Y < 100 then
                local cam = Workspace_.CurrentCamera
                a = cam and cam.ViewportSize or Vector2.new(1280, 720)
            end
            return a
        end
        -- الحجم الفعلي = الحجم المناسب للشاشة × مقياس المستخدم، لكن لا يتجاوز الشاشة أبدًا
        local function targetScale()
            local a = screenSize()
            local base = math.clamp(math.min(a.Y * 0.8 / DH, a.X * 0.9 / DW), 0.4, 1.6)
            local maxFit = math.max(math.min((a.X - 16) / DW, (a.Y - 16) / DH), 0.35)
            return math.clamp(base * W.userScale, 0.35, maxFit)
        end
        local function clampCenter(w, h, x, y)
            local a = screenSize()
            local mx = math.max((a.X - w) / 2 - 6, 0)
            local my = math.max((a.Y - h) / 2 - 6, 0)
            return math.clamp(x, -mx, mx), math.clamp(y, -my, my)
        end

        -- outer = إطار بالبكسل الحقيقي (مثبّت من المنتصف)، main = المحتوى المنطقي مع UIScale
        local outer = new("Frame", { Name = "Outer", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(DW, DH), BackgroundTransparency = 1, BorderSizePixel = 0 }, sg)
        local main = new("Frame", { Name = "Main", Size = UDim2.fromOffset(DW, DH), BorderSizePixel = 0,
            ClipsDescendants = true, Active = true }, outer)
        bind(main, "BackgroundColor3", "Window")
        corner(main, 16); stroke(main, "Stroke")
        local uiscale = new("UIScale", { Scale = 1 }, main)
        W.Main = main

        local cx, cy = 0, 0                 -- إزاحة مركز النافذة عن مركز الشاشة
        local curW, curH, curS = DW, DH, 1  -- الحجم المنطقي والمقياس الحالي
        local pxW, pxH = DW, DH             -- الحجم الفعلي بالبكسل
        local toastScale = nil

        -- mode "center": يبقى المركز ثابتًا (تكبير/تصغير) | "topleft": تبقى الزاوية العلوية ثابتة (تصغير إلى شريط)
        local function apply(w, h, s, mode, dur)
            local nw, nh = w * s, h * s
            if toastScale then toastScale.Scale = math.clamp(s, 0.85, 1.3) end
            if mode == "topleft" then
                cx = cx + (nw - pxW) / 2
                cy = cy + (nh - pxH) / 2
            end
            cx, cy = clampCenter(nw, nh, cx, cy)
            curW, curH, curS, pxW, pxH = w, h, s, nw, nh
            local sizeU = UDim2.fromOffset(nw, nh)
            local posU = UDim2.new(0.5, cx, 0.5, cy)
            if not dur or dur <= 0 then
                outer.Size, outer.Position = sizeU, posU
                main.Size = UDim2.fromOffset(w, h)
                uiscale.Scale = s
            else
                tween(outer, { Size = sizeU, Position = posU }, dur)
                tween(main, { Size = UDim2.fromOffset(w, h) }, dur)
                tween(uiscale, { Scale = s }, dur)
            end
        end
        apply(DW, DH, targetScale(), "center", 0)

        function W:SetScale(v)
            W.userScale = v
            apply(curW, curH, targetScale(), "center", 0.2)
        end
        sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if not destroyed then apply(curW, curH, targetScale(), "center", 0.2) end
        end)

        -- ───── أيقونة Lucide (مع بديل نصي) ─────
        local function makeIcon(parent, name, size)
            local box = new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 }, parent)
            local img = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                ScaleType = Enum.ScaleType.Fit, ImageColor3 = theme.Text }, box)
            local txt = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT_B,
                TextSize = math.floor(size * 0.8), TextColor3 = theme.Text, Visible = false }, box)
            local ic = { Box = box, Img = img, Txt = txt }
            function ic.Set(n)
                local d = iconData(n)
                if d then
                    img.Image = d.Url
                    img.ImageRectSize = d.ImageRectSize
                    img.ImageRectOffset = d.ImageRectOffset
                    img.Visible, txt.Visible = true, false
                else
                    img.Visible, txt.Visible = false, true
                    txt.Text = FALLBACK[n] or string.upper(string.sub(n, 1, 1))
                end
            end
            function ic.SetColor(c, anim)
                if anim then
                    tween(img, { ImageColor3 = c }, 0.16)
                    tween(txt, { TextColor3 = c }, 0.16)
                else
                    img.ImageColor3, txt.TextColor3 = c, c
                end
            end
            ic.Set(name)
            return ic
        end

        -- ───── الهيدر ─────
        local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1 }, main)
        local dragArea = new("Frame", { Size = UDim2.new(1, -112, 1, 0), BackgroundTransparency = 1, Active = true }, header)

        local logo = makeIcon(header, "door-open", 28)
        logo.Box.Position = UDim2.fromOffset(20, (HEADER_H - 28) / 2)
        logo.SetColor(theme.Accent)
        table.insert(W._refresh, function() logo.SetColor(theme.Accent) end)

        local titleBox = new("Frame", { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -176, 1, 0), BackgroundTransparency = 1 }, header)
        new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, titleBox)
        local titleLbl = new("TextLabel", { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26),
            BackgroundTransparency = 1, Text = opts.Title or "Doors", Font = FONT_B, TextSize = 21, TextXAlignment = LEFT }, titleBox)
        bind(titleLbl, "TextColor3", "Text")
        local divider = new("Frame", { LayoutOrder = 2, Size = UDim2.fromOffset(2, 22), BorderSizePixel = 0 }, titleBox)
        bind(divider, "BackgroundColor3", "Stroke")
        local tabLbl = new("TextLabel", { LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26),
            BackgroundTransparency = 1, Text = "", Font = FONT_B, TextSize = 19, TextXAlignment = LEFT }, titleBox)
        bind(tabLbl, "TextColor3", "Dim")

        local function headerButton(xOff, iconName, danger)
            local b = new("TextButton", { Size = UDim2.fromOffset(42, 42), AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, xOff, 0.5, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
                BorderSizePixel = 0 }, header)
            corner(b, 12)
            b.BackgroundColor3 = danger and DANGER or theme.Control
            if not danger then bind(b, "BackgroundColor3", "Control") end
            local ic = makeIcon(b, iconName, 22)
            ic.Box.AnchorPoint = Vector2.new(0.5, 0.5)
            ic.Box.Position = UDim2.fromScale(0.5, 0.5)
            ic.SetColor(theme.Dim)
            table.insert(W._refresh, function() ic.SetColor(theme.Dim) end)
            b.MouseEnter:Connect(function()
                tween(b, { BackgroundTransparency = 0 }, 0.12)
                ic.SetColor(danger and WHITE or theme.Text, true)
            end)
            b.MouseLeave:Connect(function()
                tween(b, { BackgroundTransparency = 1 }, 0.12)
                ic.SetColor(theme.Dim, true)
            end)
            return b, ic
        end
        local closeBtn = headerButton(-14, "x", true)
        local minBtn, minIcon = headerButton(-62, "minus", false)

        -- ───── الجسم: شريط جانبي + محتوى ─────
        local SIDE_W = 74
        local body = new("Frame", { Name = "Body", Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(1, 0, 1, -HEADER_H),
            BackgroundTransparency = 1 }, main)

        local sidebar = new("Frame", { Size = UDim2.new(0, SIDE_W, 1, 0), BackgroundTransparency = 1 }, body)
        local topList = new("Frame", { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 1, -84), BackgroundTransparency = 1 }, sidebar)
        new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center }, topList)
        local bottomList = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -14),
            Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 }, sidebar)
        new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 10) }, bottomList)

        local content = new("Frame", { Position = UDim2.fromOffset(SIDE_W, 0), Size = UDim2.new(1, -SIDE_W + 16, 1, 16), BorderSizePixel = 0 }, body)
        bind(content, "BackgroundColor3", "Content")
        corner(content, 16)
        local pagesHost = new("Frame", { Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1, ClipsDescendants = true }, content)

        -- ───── طبقة القوائم المنبثقة ─────
        local popLayer = new("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50 }, main)
        local blocker = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
            AutoButtonColor = false, ZIndex = 50, Visible = false }, popLayer)
        local currentPopup = nil

        local function closePopup()
            blocker.Visible = false
            if currentPopup then
                local f = currentPopup
                currentPopup = nil
                tween(f, { Size = UDim2.fromOffset(f.Size.X.Offset, 0) }, 0.14)
                task.delay(0.16, function()
                    if f.Parent then f:Destroy() end
                    prune()
                end)
            end
            if W._onPopupClose then
                local fn = W._onPopupClose
                W._onPopupClose = nil
                pcall(fn)
            end
        end
        blocker.MouseButton1Click:Connect(closePopup)

        local function openPopup(anchor, w, h, onClose, alignRight)
            closePopup()
            local rel = (anchor.AbsolutePosition - main.AbsolutePosition) / curS
            local ah, aw = anchor.AbsoluteSize.Y / curS, anchor.AbsoluteSize.X / curS
            local x = alignRight and (rel.X + aw - w) or rel.X
            x = math.clamp(x, 10, math.max(curW - w - 10, 10))
            local f = new("Frame", { Size = UDim2.fromOffset(w, 0), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 51 }, popLayer)
            local y = rel.Y + ah + 6
            if y + h > curH - 8 then
                f.AnchorPoint = Vector2.new(0, 1)
                f.Position = UDim2.fromOffset(x, math.max(rel.Y - 6, h + 10))
            else
                f.Position = UDim2.fromOffset(x, y)
            end
            bind(f, "BackgroundColor3", "Card"); corner(f, 12); stroke(f, "Stroke")
            currentPopup = f
            blocker.Visible = true
            W._onPopupClose = onClose
            tween(f, { Size = UDim2.fromOffset(w, h) }, 0.2)
            return f
        end

        -- ───── تبويبات ─────
        local activeTab = nil
        local function recolorTabs(anim)
            for _, o in ipairs(W.Tabs) do
                o.icon.SetColor(o == activeTab and theme.Text or theme.Dim, anim)
            end
        end
        local function selectTab(t, instant)
            if activeTab == t then return end
            closePopup()
            activeTab = t
            for _, o in ipairs(W.Tabs) do
                local on = (o == t)
                if on then
                    o.page.Visible = true
                    if not instant then
                        o.page.Position = UDim2.fromOffset(0, 18)
                        tween(o.page, { Position = UDim2.fromOffset(0, 0) }, 0.32)
                    end
                else
                    o.page.Visible = false
                end
                tween(o.btn, { BackgroundTransparency = on and 0 or 1 }, 0.18)
                tween(o.ind, { Size = UDim2.fromOffset(4, on and 28 or 0), BackgroundTransparency = on and 0 or 1 }, 0.26)
            end
            recolorTabs(true)
            tabLbl.Text = t.name
        end
        table.insert(W._refresh, function() recolorTabs(false) end)

        function W:AddTab(name, iconName, bottom)
            local T = { name = name, sections = {}, cols = {} }
            local holder = bottom and bottomList or topList
            local btn = new("TextButton", { Size = UDim2.fromOffset(54, 54), Text = "", AutoButtonColor = false,
                BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = #W.Tabs + 1 }, holder)
            corner(btn, 15); bind(btn, "BackgroundColor3", "Content")
            local ic = makeIcon(btn, iconName, 26)
            ic.Box.AnchorPoint = Vector2.new(0.5, 0.5)
            ic.Box.Position = UDim2.fromScale(0.5, 0.5)
            ic.SetColor(theme.Dim)
            local ind = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -8, 0.5, 0),
                Size = UDim2.fromOffset(4, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }, btn)
            corner(ind, 2); bind(ind, "BackgroundColor3", "Accent")
            T.btn, T.icon, T.ind = btn, ic, ind

            btn.MouseEnter:Connect(function()
                if activeTab ~= T then tween(btn, { BackgroundTransparency = 0.5 }, 0.12) end
                if activeTab ~= T then ic.SetColor(theme.Text, true) end
            end)
            btn.MouseLeave:Connect(function()
                if activeTab ~= T then
                    tween(btn, { BackgroundTransparency = 1 }, 0.12)
                    ic.SetColor(theme.Dim, true)
                end
            end)

            local page = new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
                ScrollBarThickness = 3, ScrollBarImageTransparency = 0.35, CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
                ScrollingDirection = Enum.ScrollingDirection.Y }, pagesHost)
            bind(page, "ScrollBarImageColor3", "Dim")
            T.page = page
            new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, page)
            new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1 }, page)
            local wrap = new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, -44, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1 }, page)
            new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 22),
                SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Top }, wrap)
            new("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, page)
            for i = 1, 2 do
                -- عمودان متساويان مع فراغ ثابت بينهما (22) فلا يمكن أن يتداخلا
                local col = new("Frame", { LayoutOrder = i, Size = UDim2.new(0.5, -11, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, wrap)
                new("UIListLayout", { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder }, col)
                T.cols[i] = col
            end

            btn.MouseButton1Click:Connect(function() selectTab(T) end)

            -- ───── قسم (عنوان + بطاقة) ─────
            function T:Section(title, side)
                local S = { rows = 0, tab = T }
                local col = T.cols[(side == "Right") and 2 or 1]
                local holderF = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1, LayoutOrder = #T.sections + 1 }, col)
                new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, holderF)
                local lbl = new("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
                    Text = string.upper(title), Font = FONT_B, TextSize = 13, TextXAlignment = LEFT }, holderF)
                bind(lbl, "TextColor3", "Dim")
                new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, lbl)
                local card = new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 }, holderF)
                bind(card, "BackgroundColor3", "Card"); corner(card, 13); stroke(card, "Stroke")
                new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
                table.insert(T.sections, S)

                local function mkRow(height, auto)
                    S.rows = S.rows + 1
                    local row = new("Frame", { LayoutOrder = S.rows, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 }, card)
                    S.lastRow = row
                    if auto then row.AutomaticSize = Enum.AutomaticSize.Y end
                    if S.rows > 1 then
                        local d = new("Frame", { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 1), BorderSizePixel = 0 }, row)
                        bind(d, "BackgroundColor3", "Stroke")
                    end
                    return row
                end
                -- reserve = عرض بكسلات التحكم على اليمين (حتى لا يتداخل النص معه أبدًا)
                local function rowLabel(row, text, reserve)
                    local l = new("TextLabel", { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -(16 + (reserve or 0) + 8), 1, 0),
                        BackgroundTransparency = 1, Text = text, Font = FONT, TextSize = 16,
                        TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }, row)
                    bind(l, "TextColor3", "Text")
                    return l
                end
                local function register(flag, get, set) if flag then W.Flags[flag] = { get = get, set = set } end end

                -- ── Toggle ──
                function S:Toggle(text, default, cb, flag)
                    local row = mkRow(52)
                    rowLabel(row, text, 66)
                    local track = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0),
                        Size = UDim2.fromOffset(50, 28), BorderSizePixel = 0 }, row)
                    corner(track, 14)
                    local knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(22, 22), BorderSizePixel = 0 }, track)
                    corner(knob, 11)
                    local state = default and true or false
                    local function render(anim)
                        local pos = UDim2.new(0, state and 25 or 3, 0.5, 0)
                        local tc = state and theme.Accent or theme.Stroke
                        local kc = state and ((lum(theme.Accent) < 0.5) and WHITE or theme.Window) or theme.Dim
                        if anim then
                            tween(track, { BackgroundColor3 = tc }, 0.22)
                            tween(knob, { Position = pos, BackgroundColor3 = kc }, 0.28, Enum.EasingStyle.Back)
                        else
                            track.BackgroundColor3, knob.Position, knob.BackgroundColor3 = tc, pos, kc
                        end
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

                -- ── Slider (سطر للنص والقيمة + سطر مستقل للشريط => لا تداخل) ──
                function S:Slider(text, min, max, default, cb, o, flag)
                    o = o or {}
                    local step = o.step or 1
                    local suffix = o.suffix or ""
                    local row = mkRow(70)
                    local lbl = rowLabel(row, text, 92)
                    lbl.Position = UDim2.fromOffset(16, 10)
                    lbl.Size = UDim2.new(1, -124, 0, 24)
                    local val = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 10),
                        Size = UDim2.fromOffset(100, 24), BackgroundTransparency = 1, Font = FONT_B, TextSize = 15,
                        TextXAlignment = RIGHT }, row)
                    bind(val, "TextColor3", "Dim")
                    local area = new("TextButton", { Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 0, 28),
                        BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
                    local line = new("Frame", { Position = UDim2.new(0, 0, 0.5, -4), Size = UDim2.new(1, 0, 0, 8), BorderSizePixel = 0 }, area)
                    corner(line, 4); bind(line, "BackgroundColor3", "Control")
                    local fillF = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, line)
                    corner(fillF, 4); bind(fillF, "BackgroundColor3", "Accent")
                    local knob = new("Frame", { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0, 0.5), BorderSizePixel = 0, ZIndex = 2 }, line)
                    corner(knob, 11); bind(knob, "BackgroundColor3", "Accent")
                    stroke(knob, "Card", 3)

                    local value = default or min
                    local function fmt(v)
                        if step < 1 then return string.format("%.2f", v) .. suffix end
                        return tostring(math.floor(v + 0.5)) .. suffix
                    end
                    local function render(anim)
                        local a = (value - min) / (max - min)
                        if anim then
                            tween(fillF, { Size = UDim2.fromScale(a, 1) }, 0.12, Enum.EasingStyle.Quad)
                            tween(knob, { Position = UDim2.fromScale(a, 0.5) }, 0.12, Enum.EasingStyle.Quad)
                        else
                            fillF.Size = UDim2.fromScale(a, 1)
                            knob.Position = UDim2.fromScale(a, 0.5)
                        end
                        val.Text = fmt(value)
                    end
                    render(false)
                    local obj = {}
                    function obj.Set(v, silent)
                        v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
                        if v == value and not silent then return end
                        value = v; render(true)
                        if cb and not silent then cb(value) end
                    end
                    function obj.Get() return value end
                    local dragging = false
                    local function setDrag(on)
                        dragging = on
                        pcall(function() T.page.ScrollingEnabled = not on end)
                        tween(knob, { Size = UDim2.fromOffset(on and 28 or 22, on and 28 or 22) }, 0.14, Enum.EasingStyle.Back)
                    end
                    local function fromInput(pos)
                        local rel = math.clamp((pos.X - area.AbsolutePosition.X) / math.max(area.AbsoluteSize.X, 1), 0, 1)
                        obj.Set(min + rel * (max - min))
                    end
                    area.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                            setDrag(true); fromInput(input.Position)
                        end
                    end)
                    table.insert(W._conns, UIS.InputChanged:Connect(function(input)
                        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                            fromInput(input.Position)
                        end
                    end))
                    table.insert(W._conns, UIS.InputEnded:Connect(function(input)
                        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                            setDrag(false)
                        end
                    end))
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── Dropdown ──
                function S:Dropdown(text, values, default, cb, flag)
                    local BW = 142
                    local row = mkRow(54)
                    rowLabel(row, text, BW)
                    local box = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0),
                        Size = UDim2.fromOffset(BW, 38), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
                    corner(box, 10); bind(box, "BackgroundColor3", "Control"); stroke(box, "Stroke")
                    local cur = new("TextLabel", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1,
                        Font = FONT, TextSize = 15, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }, box)
                    bind(cur, "TextColor3", "Text")
                    local chev = makeIcon(box, "chevron-down", 18)
                    chev.Box.AnchorPoint = Vector2.new(0.5, 0.5)
                    chev.Box.Position = UDim2.new(1, -19, 0.5, 0)
                    chev.SetColor(theme.Dim)
                    table.insert(W._refresh, function() chev.SetColor(theme.Dim) end)
                    local value = default or values[1]
                    cur.Text = tostring(value)
                    local obj = {}
                    function obj.Set(v, silent)
                        value = v; cur.Text = tostring(v)
                        if cb and not silent then cb(v) end
                    end
                    function obj.Get() return value end
                    function obj.SetValues(list) values = list end
                    box.MouseEnter:Connect(function() tween(box, { BackgroundColor3 = theme.Stroke }, 0.12) end)
                    box.MouseLeave:Connect(function() tween(box, { BackgroundColor3 = theme.Control }, 0.12) end)
                    box.MouseButton1Click:Connect(function()
                        if currentPopup then closePopup(); return end
                        local itemH, maxItems = 40, 6
                        local h = math.min(#values, maxItems) * itemH + 12
                        local pop = openPopup(box, BW + 20, h, function() tween(chev.Box, { Rotation = 0 }, 0.2) end, true)
                        tween(chev.Box, { Rotation = 180 }, 0.2)
                        local list = new("ScrollingFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12),
                            BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
                            AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 52 }, pop)
                        new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, list)
                        for i, v in ipairs(values) do
                            local selected = (v == value)
                            local it = new("TextButton", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, itemH), AutoButtonColor = false,
                                Text = "", BorderSizePixel = 0, ZIndex = 52, BackgroundTransparency = selected and 0 or 1 }, list)
                            corner(it, 8); bind(it, "BackgroundColor3", "Control")
                            local tl = new("TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1,
                                Text = tostring(v), Font = FONT, TextSize = 15, TextXAlignment = LEFT,
                                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 53 }, it)
                            bind(tl, "TextColor3", "Text")
                            if selected then
                                local ck = makeIcon(it, "check", 18)
                                ck.Box.AnchorPoint = Vector2.new(1, 0.5)
                                ck.Box.Position = UDim2.new(1, -10, 0.5, 0)
                                ck.Box.ZIndex = 53
                                ck.SetColor(theme.Accent)
                            end
                            it.MouseEnter:Connect(function() if not selected then tween(it, { BackgroundTransparency = 0.5 }, 0.1) end end)
                            it.MouseLeave:Connect(function() if not selected then tween(it, { BackgroundTransparency = 1 }, 0.1) end end)
                            it.MouseButton1Click:Connect(function()
                                obj.Set(v); closePopup()
                            end)
                        end
                    end)
                    register(flag, obj.Get, obj.Set)
                    return obj
                end

                -- ── Button(s): عرض متساوٍ بدون أي تداخل ──
                -- list = { { "نص", callback, "اسم-أيقونة", danger } , ... }
                function S:Buttons(list)
                    local row = mkRow(62)
                    local n = #list
                    local gap = 10
                    local holderB = new("Frame", { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 1, -20), BackgroundTransparency = 1 }, row)
                    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, gap),
                        SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }, holderB)
                    for i, b in ipairs(list) do
                        local danger = b[4]
                        local btn = new("TextButton", { LayoutOrder = i, Size = UDim2.new(1 / n, -gap * (n - 1) / n, 1, 0),
                            AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, holderB)
                        corner(btn, 10)
                        local base = danger and DANGER or theme.Control
                        if danger then btn.BackgroundColor3 = DANGER else bind(btn, "BackgroundColor3", "Control") end
                        local inner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, btn)
                        new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
                            HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
                            SortOrder = Enum.SortOrder.LayoutOrder }, inner)
                        if b[3] then
                            local ic = makeIcon(inner, b[3], 20)
                            ic.Box.LayoutOrder = 1
                            ic.SetColor(danger and WHITE or theme.Text)
                            table.insert(W._refresh, function() ic.SetColor(danger and WHITE or theme.Text) end)
                        end
                        local tl = new("TextLabel", { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24),
                            BackgroundTransparency = 1, Text = b[1], Font = FONT_B, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd }, inner)
                        if danger then tl.TextColor3 = WHITE else bind(tl, "TextColor3", "Text") end
                        btn.MouseEnter:Connect(function()
                            tween(btn, { BackgroundColor3 = danger and DANGER:Lerp(WHITE, 0.15) or theme.Stroke }, 0.12)
                        end)
                        btn.MouseLeave:Connect(function()
                            tween(btn, { BackgroundColor3 = danger and DANGER or theme.Control }, 0.14)
                        end)
                        btn.MouseButton1Down:Connect(function()
                            tween(btn, { BackgroundColor3 = danger and DANGER:Lerp(BLACK, 0.15) or theme.On }, 0.08)
                        end)
                        btn.MouseButton1Up:Connect(function()
                            tween(btn, { BackgroundColor3 = danger and DANGER or theme.Control }, 0.14)
                        end)
                        btn.MouseButton1Click:Connect(function() if b[2] then b[2]() end end)
                    end
                end
                function S:Button(text, cb, icon, danger) self:Buttons({ { text, cb, icon, danger } }) end

                -- ── MultiSelect: قائمة منسدلة بخيارات متعددة (كل خيار مفتاح مستقل) ──
                -- state[label] ~= false => مفعّل ؛ cb(label, value) عند كل تغيير
                function S:MultiSelect(text, items, state, cb, flag)
                    local header = mkRow(54)
                    rowLabel(header, text, 110)
                    local cnt = new("TextLabel", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -44, 0.5, 0),
                        Size = UDim2.fromOffset(64, 24), BackgroundTransparency = 1, Font = FONT_B, TextSize = 14,
                        TextXAlignment = RIGHT }, header)
                    bind(cnt, "TextColor3", "Dim")
                    local chev = makeIcon(header, "chevron-down", 18)
                    chev.Box.AnchorPoint = Vector2.new(1, 0.5)
                    chev.Box.Position = UDim2.new(1, -16, 0.5, 0)
                    chev.SetColor(theme.Dim)
                    table.insert(W._refresh, function() chev.SetColor(theme.Dim) end)
                    local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 2 }, header)

                    local objs, kids, open = {}, {}, false
                    local function upd()
                        local n = 0
                        for _, l in ipairs(items) do if state[l] ~= false then n = n + 1 end end
                        cnt.Text = n .. "/" .. #items
                    end
                    self:Buttons({
                        { "All", function() for _, l in ipairs(items) do objs[l].Set(true) end end, "check" },
                        { "None", function() for _, l in ipairs(items) do objs[l].Set(false) end end, "x" },
                    })
                    kids[1] = S.lastRow
                    for _, l in ipairs(items) do
                        objs[l] = self:Toggle(l, state[l] ~= false, function(v)
                            state[l] = v; upd()
                            if cb then cb(l, v) end
                        end, flag and (flag .. "_" .. l) or nil)
                        kids[#kids + 1] = S.lastRow
                    end
                    for _, k in ipairs(kids) do k.Visible = false end
                    upd()
                    hit.MouseButton1Click:Connect(function()
                        open = not open
                        for _, k in ipairs(kids) do k.Visible = open end
                        tween(chev.Box, { Rotation = open and 180 or 0 }, 0.2)
                    end)
                end

                -- ── Info (نص + قيمة قابلة للتحديث) ──
                function S:Info(text, value)
                    local row = mkRow(48)
                    local l = rowLabel(row, text, 0)
                    l.Size = UDim2.new(0.42, -16, 1, 0)
                    local v = new("TextLabel", { Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.new(0.58, -16, 1, 0), BackgroundTransparency = 1,
                        Text = tostring(value or ""), Font = FONT, TextSize = 15, TextXAlignment = RIGHT,
                        TextTruncate = Enum.TextTruncate.AtEnd }, row)
                    bind(v, "TextColor3", "Dim")
                    return { Set = function(x) v.Text = tostring(x) end }
                end

                -- ── Paragraph ──
                function S:Paragraph(text)
                    local row = mkRow(10, true)
                    local l = new("TextLabel", { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                        BackgroundTransparency = 1, Text = text, Font = FONT, TextSize = 14, TextWrapped = true,
                        TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top }, row)
                    bind(l, "TextColor3", "Dim")
                    new("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }, l)
                end

                -- ── TextBox ──
                function S:TextBox(text, placeholder, cb)
                    local BW = 150
                    local row = mkRow(54)
                    rowLabel(row, text, BW)
                    local box = new("TextBox", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(BW, 38),
                        BorderSizePixel = 0, Text = "", PlaceholderText = placeholder or "...", Font = FONT, TextSize = 15,
                        ClearTextOnFocus = false, TextTruncate = Enum.TextTruncate.AtEnd }, row)
                    corner(box, 10); bind(box, "BackgroundColor3", "Control"); bind(box, "TextColor3", "Text"); bind(box, "PlaceholderColor3", "Dim")
                    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
                    box.FocusLost:Connect(function() if cb then cb(box.Text) end end)
                    return { Get = function() return box.Text end, Set = function(v) box.Text = v end }
                end

                -- ── Keybind ──
                function S:Keybind(text, default, cb, flag)
                    local BW = 116
                    local row = mkRow(54)
                    rowLabel(row, text, BW)
                    local box = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(BW, 38),
                        AutoButtonColor = false, Text = "", Font = FONT_B, TextSize = 15, BorderSizePixel = 0 }, row)
                    corner(box, 10); bind(box, "BackgroundColor3", "Control"); bind(box, "TextColor3", "Dim")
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
                    table.insert(W._conns, UIS.InputBegan:Connect(function(input)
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
                    local row = mkRow(52)
                    rowLabel(row, text, 56)
                    local sw = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(42, 26),
                        AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, row)
                    corner(sw, 8); stroke(sw, "Stroke", 2)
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
                        local pop = openPopup(sw, 236, 184, nil, true)
                        local h, s, v = color:ToHSV()
                        local sv = new("Frame", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(208, 120), BorderSizePixel = 0, ZIndex = 52 }, pop)
                        corner(sv, 8)
                        local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 52 }, sv)
                        corner(white, 8)
                        new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, white)
                        local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, ZIndex = 53 }, sv)
                        corner(black, 8)
                        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) }, black)
                        local svKnob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 55 }, sv)
                        corner(svKnob, 7); new("UIStroke", { Color = WHITE, Thickness = 2 }, svKnob)
                        local hue = new("Frame", { Position = UDim2.fromOffset(14, 148), Size = UDim2.fromOffset(208, 18), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 52 }, pop)
                        corner(hue, 9)
                        local seq = {}
                        for i = 0, 6 do table.insert(seq, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))) end
                        new("UIGradient", { Color = ColorSequence.new(seq) }, hue)
                        local hKnob = new("Frame", { Size = UDim2.fromOffset(8, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(h, 0.5),
                            BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 55 }, hue)
                        corner(hKnob, 4); new("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.5 }, hKnob)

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
            if #W.Tabs == 1 then selectTab(T, true) end
            return T
        end

        -- ───── سحب النافذة (داخل حدود الشاشة دائمًا) ─────
        local dragging, dragStart, startCx, startCy = false, nil, 0, 0
        dragArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startCx, startCy = cx, cy
                closePopup()
            end
        end)
        table.insert(W._conns, UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                cx, cy = clampCenter(pxW, pxH, startCx + d.X, startCy + d.Y)
                outer.Position = UDim2.new(0.5, cx, 0.5, cy)
            end
        end))
        table.insert(W._conns, UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
        end))

        -- ───── تصغير إلى شريط (تبقى الزاوية العلوية ثابتة) ─────
        local minimized = false
        function W:SetMinimized(v)
            if destroyed or v == minimized then return end
            minimized = v
            closePopup()
            minIcon.Set(v and "maximize-2" or "minus")
            if v then
                tabLbl.Visible, divider.Visible = false, false
                apply(PILL_W, HEADER_H, curS, "topleft", 0.3)
                task.delay(0.32, function() if minimized and not destroyed then body.Visible = false end end)
            else
                body.Visible, tabLbl.Visible, divider.Visible = true, true, true
                apply(DW, DH, curS, "topleft", 0.32)
            end
        end
        minBtn.MouseButton1Click:Connect(function() W:SetMinimized(not minimized) end)

        -- ───── إظهار/إخفاء بالاختصار (حركة تكبير ناعمة) ─────
        local visible = true
        function W:SetVisible(v)
            if destroyed or v == visible then return end
            visible = v
            closePopup()
            if v then
                outer.Visible = true
                uiscale.Scale = curS * 0.9
                outer.Size = UDim2.fromOffset(pxW * 0.9, pxH * 0.9)
                tween(uiscale, { Scale = curS }, 0.3, Enum.EasingStyle.Back)
                tween(outer, { Size = UDim2.fromOffset(pxW, pxH) }, 0.3, Enum.EasingStyle.Back)
            else
                tween(uiscale, { Scale = curS * 0.9 }, 0.16)
                tween(outer, { Size = UDim2.fromOffset(pxW * 0.9, pxH * 0.9) }, 0.16)
                task.delay(0.17, function()
                    if destroyed or visible then return end
                    outer.Visible = false
                    uiscale.Scale = curS
                    outer.Size = UDim2.fromOffset(pxW, pxH)
                end)
            end
        end
        function W:Toggle() W:SetVisible(not visible) end

        W.ToggleKey = opts.ToggleKey
        table.insert(W._conns, UIS.InputBegan:Connect(function(input, processed)
            if not processed and W.ToggleKey and input.KeyCode == W.ToggleKey then W:Toggle() end
        end))

        -- ───── نافذة التأكيد ─────
        local dialogOpen = false
        local function confirmDialog(cfg)
            if dialogOpen or destroyed then return end
            dialogOpen = true
            closePopup()
            local DLW, DLH = 440, 244
            local a = screenSize()
            local fit = math.clamp(math.min(curS, (a.X - 24) / DLW, (a.Y - 24) / DLH), 0.5, 1.5)

            local overlay = new("TextButton", { Name = "Dialog", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
                BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 200 }, sg)
            local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(DLW, DLH), BorderSizePixel = 0, Active = true }, overlay)
            bind(card, "BackgroundColor3", "Card"); corner(card, 18); stroke(card, "Stroke")
            local cs = new("UIScale", { Scale = fit * 0.88 }, card)

            local badge = new("Frame", { Position = UDim2.fromOffset(24, 24), Size = UDim2.fromOffset(48, 48), BorderSizePixel = 0 }, card)
            badge.BackgroundColor3 = DANGER
            badge.BackgroundTransparency = 0.8
            corner(badge, 14)
            local bi = makeIcon(badge, "triangle-alert", 26)
            bi.Box.AnchorPoint = Vector2.new(0.5, 0.5)
            bi.Box.Position = UDim2.fromScale(0.5, 0.5)
            bi.SetColor(DANGER)
            local tl = new("TextLabel", { Position = UDim2.fromOffset(86, 24), Size = UDim2.new(1, -110, 0, 48), BackgroundTransparency = 1,
                Text = cfg.title, Font = FONT_B, TextSize = 22, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }, card)
            bind(tl, "TextColor3", "Text")
            local bl = new("TextLabel", { Position = UDim2.fromOffset(24, 88), Size = UDim2.new(1, -48, 0, 76), BackgroundTransparency = 1,
                Text = cfg.body, Font = FONT, TextSize = 16, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top }, card)
            bind(bl, "TextColor3", "Dim")

            local row = new("Frame", { Position = UDim2.fromOffset(24, DLH - 24 - 48), Size = UDim2.new(1, -48, 0, 48), BackgroundTransparency = 1 }, card)
            new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, row)

            local closing = false
            local function close(after)
                if closing then return end
                closing = true
                tween(overlay, { BackgroundTransparency = 1 }, 0.18)
                tween(cs, { Scale = fit * 0.9 }, 0.18)
                task.delay(0.2, function()
                    dialogOpen = false
                    if overlay.Parent then overlay:Destroy() end
                    prune()
                    if after then after() end
                end)
            end
            local function dlgBtn(order, text, danger, cb)
                local b = new("TextButton", { LayoutOrder = order, Size = UDim2.new(0.5, -6, 1, 0), AutoButtonColor = false, Text = text,
                    Font = FONT_B, TextSize = 17, BorderSizePixel = 0 }, row)
                corner(b, 12)
                if danger then
                    b.BackgroundColor3, b.TextColor3 = DANGER, WHITE
                else
                    bind(b, "BackgroundColor3", "Control"); bind(b, "TextColor3", "Text")
                end
                b.MouseEnter:Connect(function()
                    tween(b, { BackgroundColor3 = danger and DANGER:Lerp(WHITE, 0.15) or theme.Stroke }, 0.12)
                end)
                b.MouseLeave:Connect(function()
                    tween(b, { BackgroundColor3 = danger and DANGER or theme.Control }, 0.14)
                end)
                b.MouseButton1Click:Connect(cb)
            end
            dlgBtn(1, cfg.cancel or "Cancel", false, function() close() end)
            dlgBtn(2, cfg.ok or "OK", true, function() close(cfg.onOk) end)
            overlay.MouseButton1Click:Connect(function() close() end)

            tween(overlay, { BackgroundTransparency = 0.45 }, 0.22)
            tween(cs, { Scale = fit }, 0.32, Enum.EasingStyle.Back)
        end

        -- ───── الإغلاق: تحذير ثم إخفاء كامل وإنهاء السكربت ─────
        function W:Close()
            if destroyed then return end
            closePopup()
            tween(uiscale, { Scale = curS * 0.85 }, 0.2)
            tween(outer, { Size = UDim2.fromOffset(pxW * 0.85, pxH * 0.85) }, 0.2)
            task.delay(0.22, function()
                if destroyed then return end
                if opts.OnClose then pcall(opts.OnClose) end
                W:Destroy()
            end)
        end
        function W:RequestClose()
            confirmDialog({
                title = "Close Doors?",
                body = "The interface will be hidden and every script feature (ESP, alerts, speed) will be stopped. Do you want to continue?",
                cancel = "Cancel", ok = "Hide & stop",
                onOk = function() W:Close() end,
            })
        end
        closeBtn.MouseButton1Click:Connect(function() W:RequestClose() end)

        -- ───── إشعارات مكدّسة (كل إشعار له مؤقته الخاص وشريط تقدّم) ─────
        local toastHost = new("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 20),
            Size = UDim2.fromOffset(344, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 150 }, sg)
        toastScale = new("UIScale", { Scale = math.clamp(curS, 0.85, 1.3) }, toastHost)
        new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Right }, toastHost)
        local toastN, toastList = 0, {}
        local WARN = Color3.fromRGB(255, 170, 40)

        -- kind: "info" (افتراضي) | "warning" ؛ title اختياري (سطر صغير فوق الرسالة)
        function W:Notify(text, dur, kind, title)
            if destroyed then return end
            dur = dur or 3
            local warn = (kind == "warning")
            local col = warn and WARN or theme.Accent
            local H = title and 66 or 56
            toastN = toastN + 1
            if #toastList >= 6 then table.remove(toastList, 1).dismiss() end

            local slot = new("Frame", { LayoutOrder = toastN, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 }, toastHost)
            local card = new("TextButton", { Size = UDim2.new(1, 0, 0, H), Position = UDim2.fromOffset(380, 0),
                AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, slot)
            bind(card, "BackgroundColor3", "Card"); corner(card, 14)
            local st = stroke(card, "Stroke")
            local fades = {}
            local function reg(inst, prop, base) fades[#fades + 1] = { inst, prop, base } end
            reg(card, "BackgroundTransparency", 0); reg(st, "Transparency", 0)

            local badge = new("Frame", { Position = UDim2.fromOffset(12, (H - 38) / 2), Size = UDim2.fromOffset(38, 38),
                BorderSizePixel = 0, BackgroundColor3 = col, BackgroundTransparency = 0.8 }, card)
            corner(badge, 11); reg(badge, "BackgroundTransparency", 0.8)
            local ic = makeIcon(badge, warn and "triangle-alert" or "bell", 22)
            ic.Box.AnchorPoint = Vector2.new(0.5, 0.5)
            ic.Box.Position = UDim2.fromScale(0.5, 0.5)
            ic.SetColor(col)
            reg(ic.Img, "ImageTransparency", 0); reg(ic.Txt, "TextTransparency", 0)

            if title then
                local tl = new("TextLabel", { Position = UDim2.fromOffset(62, 9), Size = UDim2.new(1, -76, 0, 18), BackgroundTransparency = 1,
                    Text = string.upper(title), Font = FONT_B, TextSize = 12, TextColor3 = col, TextXAlignment = LEFT,
                    TextTruncate = Enum.TextTruncate.AtEnd }, card)
                reg(tl, "TextTransparency", 0)
            end
            local ml = new("TextLabel", { Position = UDim2.fromOffset(62, title and 27 or 0), Size = UDim2.new(1, -76, 0, title and 26 or H),
                BackgroundTransparency = 1, Text = text, Font = FONT_B, TextSize = 16, TextXAlignment = LEFT,
                TextTruncate = Enum.TextTruncate.AtEnd }, card)
            bind(ml, "TextColor3", "Text"); reg(ml, "TextTransparency", 0)

            local barBg = new("Frame", { Position = UDim2.new(0, 14, 1, -6), Size = UDim2.new(1, -28, 0, 3), BorderSizePixel = 0 }, card)
            bind(barBg, "BackgroundColor3", "Control"); corner(barBg, 2); reg(barBg, "BackgroundTransparency", 0)
            local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = col }, barBg)
            corner(fill, 2); reg(fill, "BackgroundTransparency", 0)

            local entry, gone = {}, false
            function entry.dismiss()
                if gone then return end
                gone = true
                for i, e in ipairs(toastList) do
                    if e == entry then table.remove(toastList, i) break end
                end
                for _, f in ipairs(fades) do tween(f[1], { [f[2]] = 1 }, 0.22) end
                tween(card, { Position = UDim2.fromOffset(380, 0) }, 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                tween(slot, { Size = UDim2.new(1, 0, 0, 0) }, 0.3)
                task.delay(0.34, function() if slot.Parent then slot:Destroy() end end)
            end
            toastList[#toastList + 1] = entry
            card.MouseButton1Click:Connect(entry.dismiss)

            for _, f in ipairs(fades) do f[1][f[2]] = 1 end
            tween(slot, { Size = UDim2.new(1, 0, 0, H) }, 0.3)
            tween(card, { Position = UDim2.fromOffset(0, 0) }, 0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            for _, f in ipairs(fades) do tween(f[1], { [f[2]] = f[3] }, 0.28) end
            tween(fill, { Size = UDim2.new(0, 0, 1, 0) }, dur, Enum.EasingStyle.Linear)
            task.delay(dur, entry.dismiss)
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
            if destroyed then return end
            destroyed = true
            for _, c in ipairs(W._conns) do pcall(function() c:Disconnect() end) end
            if W._onPopupClose then pcall(W._onPopupClose); W._onPopupClose = nil end
            pcall(function() sg:Destroy() end)
        end

        -- حركة ظهور ناعمة عند التشغيل
        uiscale.Scale = curS * 0.9
        outer.Size = UDim2.fromOffset(pxW * 0.9, pxH * 0.9)
        tween(uiscale, { Scale = curS }, 0.4, Enum.EasingStyle.Back)
        tween(outer, { Size = UDim2.fromOffset(pxW, pxH) }, 0.4, Enum.EasingStyle.Back)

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
            bb.Size = UDim2.fromOffset(240, 18)
            bb.StudsOffset = Vector3.new(0, 2.2, 0)
            bb.MaxDistance = (e.kind == "entity") and 100000 or (Config.RenderDist + 30)
            bb.Parent = folder
            local tl = Instance.new("TextLabel")
            tl.Size = UDim2.fromScale(1, 1)
            tl.BackgroundTransparency = 1
            tl.BorderSizePixel = 0
            tl.Font = Enum.Font.RobotoMono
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

-- ───── الإشعارات المهمة: عنصر مهم داخل الغرفة الحالية ─────
local AlertUI = { notify = nil }
local alertCand = {}                                   -- obj -> { label, room }
local alerted = setmetatable({}, { __mode = "k" })     -- لا يتكرر الإشعار لنفس العنصر

local function processAlerts()
    if not Config.Alerts.Enabled or not roomsFolder then return end
    local current = getCurrentRoomNumber()
    local root, cam = getRoot(), Workspace.CurrentCamera
    for obj, c in pairs(alertCand) do
        local label, room = c[1], c[2]
        if not (obj.Parent and room.Parent and obj:IsDescendantOf(roomsFolder)) then
            alertCand[obj] = nil                       -- التُقط أو اختفى
        elseif not alerted[obj] then
            local crit = CRIT_SET[label]
            local on = crit and Config.Alerts.Critical[label] or (NOTE_SET[label] and Config.Alerts.Notable[label])
            local num = tonumber(room.Name)
            if on and (num == nil or num == current) then
                alerted[obj] = true
                local seen = false
                if Config.Alerts.SkipVisible and root and cam then
                    local ok, pos = pcall(function() return obj:IsA("Model") and obj:GetPivot().Position or obj.Position end)
                    if ok then
                        local v, onScr = cam:WorldToViewportPoint(pos)
                        seen = onScr and v.Z > 0 and (pos - root.Position).Magnitude < 40
                    end
                end
                if not seen and AlertUI.notify then
                    AlertUI.notify(label .. " is in room " .. room.Name,
                        crit and "VERY IMPORTANT" or "IMPORTANT", crit and "warning" or "info")
                end
            end
        end
    end
end

local function classify(obj, room)
    local name = obj.Name
    if not gateOK(name) then return true end      -- اسم خاص بعالم آخر أو مجموعة مطفأة

    local label = OBJECTIVE_LABELS[name]
    if label then
        if not showLabel("Objective", label) then return true end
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
            if CRIT_SET[item] or NOTE_SET[item] then alertCand[obj] = { item, room } end
            if showLabel("Item", item) and not hasEntryAncestor(obj, room) then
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
        if not showLabel("Hiding", hide) then return true end
        register(obj, "hiding", "HidingESP", hide, "Hiding", room, 0)
        return true
    end

    local chest = CHEST_LABELS[name]
    if chest then
        if not showLabel("Chest", chest) then return true end
        if obj:GetAttribute("Locked") and not chest:find("Locked", 1, true) then chest = "Locked " .. chest end
        register(obj, "chest", "ChestESP", chest, "Chest", room, 0)
        return true
    end

    if name == "MandrakeLive" then
        local hole = obj:FindFirstChild("Hole")
        if hole and showLabel("Entity", "Mandrake Hole") then register(hole, "entity", "EntityESP", "Mandrake Hole", "Entity", room, 300) end
        return true
    end

    local ent = STATIC_ENTITY_LABELS[name]
    if ent then
        if not showLabel("Entity", ent) then return true end
        register(obj, "entity", "EntityESP", ent, "Entity", room, 300)
        return true
    end

    if name == "DoorFake" or name == "FakeDoor" then
        if obj:FindFirstChild("Hidden") and showLabel("Entity", "Dupe (fake door)") then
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
    if MonsterUI.notify then
        local title, msg = text:match("^(.-)%s+|%s+(.+)$")
        MonsterUI.notify(msg or text, title)
        return
    end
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
        if running and obj.Parent and showLabel("Entity", display) then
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

local function resetSpeed()
    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end)
end

local function unload()
    if not running then return end
    running = false
    if Config.Features.Speed then resetSpeed() end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    clearAllEntries()
    if overlay then pcall(function() overlay:Destroy() end) end
    if uiWindow then pcall(function() uiWindow:Destroy() end) end
    if genv.DoorsLiteUnload == unload then genv.DoorsLiteUnload = nil end
    genv.DoorsLiteConfig = nil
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
        OnClose = unload,
    })
    if not ok or not W then warn("[DoorsLite] UI failed:", tostring(W)); return end
    uiWindow = W
    MonsterUI.notify = function(msg, title) W:Notify(msg, 4, "warning", title) end
    AlertUI.notify = function(msg, title, kind) W:Notify(msg, 7, kind or "warning", title) end

    local function feature(sec, key, title, flag, rescan)
        return sec:Toggle(title, Config.Features[key], function(v)
            Config.Features[key] = v
            if rescan then rescanAll() else forceRefresh() end
        end, flag)
    end

    -- ───── Overview ─────
    local tOv = W:AddTab("Overview", "layout-dashboard")
    local sWorld = tOv:Section("Detected world", "Left")
    sWorld:Info("World", WORLD_TITLE)
    sWorld:Info("Floor", FloorName)
    statusInfo = {
        room = sWorld:Info("Room", "-"),
        tracked = sWorld:Info("Tracked", "0"),
        shown = sWorld:Info("Shown", "0"),
    }
    local sAct = tOv:Section("Actions", "Right")
    sAct:Buttons({ { "Refresh now", forceRefresh, "refresh-cw" }, { "Clear ESP", rescanAll, "eraser" } })
    sAct:Paragraph("The heavy scan runs on a timer. It also runs at once when the room changes or something new appears.")

    -- ───── Player ─────
    local tPl = W:AddTab("Player", "user")
    local sSpeed = tPl:Section("Speed", "Left")
    sSpeed:Toggle("Speed boost", Config.Features.Speed, function(v)
        Config.Features.Speed = v
        if not v then resetSpeed() end
    end, "speed")
    sSpeed:Slider("Walk speed", 16, 100, Config.WalkSpeed, function(v) Config.WalkSpeed = v end, {}, "walkspeed")
    local sNote = tPl:Section("Note", "Right")
    sNote:Paragraph("High values can be flagged by the game's own checks. Moderate values are safer.")

    -- ───── ESP ─────
    local tEsp = W:AddTab("ESP", "scan-eye")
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

    local lazyRescan = false
    local function rescanLater()
        if lazyRescan then return end
        lazyRescan = true
        task.delay(0.4, function() lazyRescan = false; if running then rescanAll() end end)
    end
    local sFil = tEsp:Section("Filters", "Left")
    for _, f in ipairs({ { "Objective", "Objectives (keys, levers)", "f_obj" }, { "Item", "Items", "f_item" },
        { "Entity", "Entities", "f_ent" }, { "Hiding", "Hiding spots", "f_hide" }, { "Chest", "Chests", "f_chest" } }) do
        sFil:MultiSelect(f[2], CAT_LISTS[f[1]], Config.Filters[f[1]], function() rescanLater() end, f[3])
    end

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
    local tAl = W:AddTab("Alerts", "bell-ring")
    local sMon = tAl:Section("Monsters", "Left")
    feature(sMon, "MonsterWarn", "Warning text", "a_warn")
    sMon:Button("Test warning", function() MonsterUI.show("WARNING  |  Test") end, "siren")
    local sImp = tAl:Section("Important alerts", "Left")
    sImp:Toggle("Alert on entering room", Config.Alerts.Enabled, function(v) Config.Alerts.Enabled = v end, "ia_on")
    sImp:Toggle("Skip if already in view", Config.Alerts.SkipVisible, function(v) Config.Alerts.SkipVisible = v end, "ia_skip")
    sImp:MultiSelect("Very important items", ALERT_CRITICAL, Config.Alerts.Critical, nil, "ia_crit")
    sImp:MultiSelect("Notable items", ALERT_NOTABLE, Config.Alerts.Notable, nil, "ia_note")
    sImp:Buttons({
        { "Test very important", function() AlertUI.notify("Crucifix is in room 12", "VERY IMPORTANT", "warning") end, "siren" },
        { "Test notable", function() AlertUI.notify("Lockpicks is in room 12", "IMPORTANT", "info") end, "bell" },
    })
    local sDev = tAl:Section("Developer", "Right")
    feature(sDev, "Debug", "Debug log", "a_debug")

    -- ───── Settings ─────
    local tSet = W:AddTab("Settings", "settings", true)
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
    sMenu:Slider("UI scale", 0.7, 1.4, 1, function(v) W:SetScale(v) end, { step = 0.05 }, "ui_scale")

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
        end, "save" },
        { "Load", function()
            local ok, err = W:LoadConfig(cfgName)
            if ok then rescanAll(); syncPickers() end
            W:Notify(ok and ("Loaded: " .. cfgName) or ("Load failed: " .. tostring(err)))
        end, "folder-open" },
    })
    sCfg:Buttons({
        { "Delete", function()
            local ok = W:DeleteConfig(cfgName)
            W:Notify(ok and ("Deleted: " .. cfgName) or "Delete failed"); refreshConfigs()
        end, "trash" },
        { "Refresh", refreshConfigs, "refresh-cw" },
    })
    refreshConfigs()

    local sScript = tSet:Section("Script", "Right")
    sScript:Button("Unload script", function() W:RequestClose() end, "power", true)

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
                    processAlerts()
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
