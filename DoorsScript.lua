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
--   * أيقونات PulseUI المصممة خصيصًا (Sprite Sheet مدمجة)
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

    -- ───── أيقونات PulseUI (Sprite Sheet مدمجة، بلا رفع ولا إنترنت) ─────
    -- تُكتب الصورة في مجلد العمل ثم تُحمّل بـ getcustomasset. لو الدوال غير متاحة تظهر رموز نصية.
    local SHEET_B64 = table.concat({
        "iVBORw0KGgoAAAANSUhEUgAAAnAAAAIICAYAAADuYtMPAACNi0lEQVR42u2dd7gdVdWH35UEkpCE3nvoTUDp0nvvVYEAioBSBFSKqCAiEorSOyggvfcqvRel",
        "995rAukh5ff9MTt+l+u998zMmZkzM2e9z3MeNHdml7Vn7/nNLmuB4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO4ziO",
        "4ziO4ziOUyTW6gJI6gfsDfwYWBIY0OIijQZeBC4DzjGz8f6YOI7jOI7jAu7/xdvcwK3A0iW1z3PAZmb2oT8qjuM4juO0vYALM29PlFi8dRRxK/lMnOM4juM4",
        "ZaFXC/PeuwLiDWAZYC9/VBzHcRynWkiaStIMnX596lC3Vs7APQGsGOPSycA3Da6ZLoYY7ZhOr3BPXB43s1Uq/hDPAmwLbAYsBsxO6/cbFsU4YDjwFfAU8DBw",
        "rZl9g+M4dXhJG7AysAawKrAgMEP49Ys5RrwH3Az8xcyGFVz+mYHDwvg8X4IyDw+/N4FHgIfC+0pt+AzMHjTFCsBSwJzAPOFd11nrCPg8/D4kWml7BnjazN71",
        "HtXY2CPVmDskTRsjrWkl3dnF/RMlnSrp+5J6d7qnn6S1JN0QoxwjKmzn/pKOjGnvduIbSceFpXzHKVu/XUbSwZKukvScpGGSvg2/YZKeDX87SNLSbWynXpKG",
        "SHo+w7HhDUkzFliHmSS9mWH5n5W0q6ReNW/7vpI2lnSOpPcytN8nks6VtLmk/j4adW38OGybIL3tO907SdJWMe89plFBKmrjOSQ96VqtR54Jh2nK0F5TS9pR",
        "0mWSXpU0qoD6jwp5XSZpB0lTZ1SXJSX9TdKLMesxKlz7V0lLtOmYOCiItpdTtONLQcwNbCN7zRQ+8vPg+ALrcWJOdbitSCFa1EyrpHXDePVNAePj6JDX6q7a",
        "kgu4jRKkt2+ney9N+BX3ap0EXBBv77g+i8XTrZ6Jk7StpLdKYIs3JW3dpAg9Lcx+p2WipFMkTdUmY2GfIL6+yqD9vpT0y7rs8Slw1qozLxdYl1dzrMcbdRBx",
        "kqaTdICkV1o4Nj4v6eeSpimLXVq5By6OKNrYzO7ocM+mQFfGm5do/8DMHf5tSzO7qcO9MwCrEe0t+Aa438y+7fD3o4Hfd2soM6vQw94feIBoL4ATj+PM7PAW",
        "tFVvYCjwq5LZ4wTgMDObnES8EbkFWi+jMtwNbGpmE2osRBYFLge+n3HS/wZ2MrM3amizXsAtwMY5ZjPOzPoXVJ9xQN8cs7gH2MjMJlWwracB9g/v9+lLUqwv",
        "gJOAk9vWO0WaGThJ7yZQywt2mnZ9o9PfL++U9k51mYGTdJRPqiVmhKTpWtBWJ5bYJkMT1uW0HMpwco3HwM3Dc5fnM71pDe02pIBnf0yB9RlbQH12qeCs9M8l",
        "fVzi8fFtSTu30k5V2+T4PvA20WnCRl8THQ8eTA8s1OnvnU/AflOTwW2WEs7mVIFBwNYFt9W2JW+rQxLsI10S+HkOZdhX0uI1FCG7ANeF5y7PZ/oGST+ukd0M",
        "+HUBWb1bYLXeKyCPX1WojZcgOlF7JjBHiYs6GPinpPslLewCrgFmtoaZLWhmMxO5AdkIuL2756DD/+7dxd9793B9ldkOaJuNzBmzWoGD1NRES6dl568xDzb8",
        "rJt+1ix9gD1rJt42B/4e6pY3fYB/SNqkJuZbGfheAfncVGCdbi4gj2UlrVTyftFH0mFEy/8rVuiZXBP4t6T9wweGC7gYYm60md1pZpsAv3Pt8V82dROkZvkC",
        "89qayFdV2RkMbBnjuvVzLMMGNRJvCwP/LEi8TWEq4Mqw367qrFFAHq8X/HH1FyI/bnWwXdp+MQPRZMxfyHc/YF4MBE4FbixyK07ZBdwCMcXcn4E7XX8AsISb",
        "IDWzFJjXVhWySxwBN2+O+c9XE/HWB7gSmLYF2Q8ELu3sD7OCrJpTumOBV4DjgZXNbHiBkxHDgJWIDg69GspSJds12y8WIwqruV5RWeaY9ubAI5IWKqIiZT9q",
        "flRw7/BBJ+N/CDzZ6YTcycCGrkGaEiGjiU53XQ3cZmZj62AQScsC/4lx6QwFFmu5Cpkwzsxknsv2g2rSN/cn+9OmSZ+5XwCnVdiGcWetPw72vr/oqApNiLhD",
        "wi/uuDYjsFZozzlj3LJQ2eod/KvdRLEnTMcBvyWa9Jk3jG/LB4GbxUf8ksCTkjY2sydqqTIyOAFyR8f1ZkkDg/PeKczc4W8zd3H/u53Ks1EdTqFmeQpL0s3h",
        "xNfAdnneCixPlSJjjCzwuauNI+1O9hkg6YsStOWXVe7PCU4lbtMuX+yStolpk49KVu5VWzwOXiJpQIfy9Ja0mqShkj7MIP1vJP0wTxtWOdTGhkTxzqZ8wYwi",
        "ignnZEN/orh8FwGf10nMlYSBXta2Ym++66eyVcxEtQ+FxJ0lv7+Nnq24dS2NQ19JqwC3ZTS2vBHeU0n93O0CPCRprqAhJpnZw2Z2KDA/sA2RL8q0TAvckWcU",
        "h6rHSuu8l+Rbf0+4mHOcErJHicpSZQEXK2JKFZZNsyJBXUsR91nSIkG8ZbUX9Cwz2x1YBrgx4b3fB54I22w62nSimV1vZhsAqxA5Q07DIOCmvA4QVVnADQNe",
        "6PBQ9Or0ddbxYR3Rhbj7oguR4riYc9IxMse0R1TZMJKWocNqQQlYMvjtc5yi+8Ig4Hqy2/M2NryLMLOXzGwron2BryZIYy7gge6WO83scTNbH9iCdD77pg8i",
        "LvM91mUXcOOAh4P6nfK7G7gAWM/MOg7sS3QSbXN1aIBvgSFE/nbuAa4h2uDakbm9e7mYc1LzfkXTLoL1vEyOizdZeFdk6Snh6s4zkGb2ALAscDTxV+WmBe6U",
        "1K2rFTO7meiAwlkpyrkIcEUNToH/tzEbbV6cLGm5BOkd2+n+IxKW54aeQtJUyK5loHQHIEp4iKFSxKjPX3PM/oSKj3VXlbBJr6ioLdvi0Esd7RKC0WfNBg3y",
        "/J6kVxKkN0rSyjHqsm04pJCUQ+rywD3RoKKfJ0hryWD4jnzS8SRqg/uXlzSxh7I85gIuNaNCjMz+PsDVWsAt0aAPpWVC8BNV5bHu+RI26X8qaksXcBW0i6T5",
        "cjhxOjxOlBhJ/SWdl/Ck9mIx0l1K0nsJyzwuy+0LrVxCvbTB32eQNHsDA/aStB3RKZwBnf48e5gSXaxBGusR+aHp3URZne4ZAOwHnO6mqC9m9jJwRg5Jn2Zm",
        "r1bcPHOWsEy+ZcQpSrwZcB7JTpy+S+TctyduDtujGo1NY83sZ0Q+EOOcVJ0JuE3SrA3SfZEo/GKSKBp9gQuyWkq1FjZq39BAy/Rw2evAtfxvoPnpgXmC8Rp5",
        "aZ9MFBj3GeArYALR3q1ZiRz3Ld3g/meBleI8KGX5Eitp0Yab2Yxlt4uZWZu3U2q7SJoKuJXswmrdBWxmZhMq/gIbD0xdsmKNN7N+FbRly/txOEW5JpFj5MWI",
        "nMFOH34K76uvifZuvkIU2/N+M3ujXca3TmXbBbgkwS0fBvs+TM/B7Lc3s2sSlmUL4HJgmhiX3wdsYGYTG6Q5H/AAySLG7GNm51RWwIWKz03k+X+Zko4Xz4YX",
        "yEdUhDILg1YMHi7gim27IOJOAPYlfaSXiUTe5Q+tunhzAVePfhxE2xBgJ9LHMH4TuAK4OGsxV1YBF5Y4XyPyqxaH0cDKRAcYe7KRgNnN7PMUZVolfGjGORU6",
        "1MwOi5Hm4sDjxHeN8jGwsJmNqfrg1lfS/pIeK4l3+pGSHpW0X5z19TIOcFXdR1UGu3g7ZWOXsCfuJEkvxOzXI8O1J4bBsDaEPTVl44uK2rLQfixplXAga3KG",
        "tp8s6cY4m+WrOr51KNcvEtplx3Dfzg2ufa3Jcq0kaUTMMq0fM80tOkWDasShOI4LOBdwHsqq1H3SDzFkZ8uxcU7BZ5DPYElX59wGk8MJ5fmrYpeEZeqfIPSZ",
        "JJ3Z4d5jG1x7QQblWyem3d6XNF3MNE9JUN9hkppyZtzLh1fHcZxceaWEZarqwZA4jlTfbeKlbpL2JXISv13OdTFge+AFST9Xh9jeZbNLSnan5z1sHfkA6Dgj",
        "1chX3LNNG9/sXmBXouXYnpgH+GvMZA+n56XfjsxAtCzvAs5xHKekPFHCMj1WUVveHOOam1KKtwFETt5P53+9GuTJQOBM4OqOwdXLYpcm+EWCa39uZh2juTQK",
        "PZXJHsJwCOL4GJfuEfbONUpvDPDLJDZqRrg3vaExHLXdE1gnqOYZKEnMtRYwDhgOvATcC5xvZoXuNfFDDM3ZxQ8xlK/tqo6kpYHnSlasJYPrl6rZcsYgiBfq",
        "5pLXgZXNbHjCdOcliqO5bIur+B9gSzP7oAx2aaKd1iRy7xWHh8xsjU73j6RntyMLmdlbGZW1F1Fs1g0bXPpvYAUzmxwjzTtipDeFdcNsYOGdaa/gdd/pPiLB",
        "T4sWKr6PKr1dvJ18D1xO7f1CiZrzxYrbckZJxwcP+2PC72VJQ5Ui3qSklSV9WqL2+UTSSq22S5NtdHmC+v6w072DGlw/UVKfjMs7R9iT1oghDdJZXNKfJX2Q",
        "oP6XFT4DJ2lv4GwfmmPxMzM732fgfAbOZ+DaVsAdRPx9NHlzoJmd4q0CkpYl8vc1fcmKNiLMzDxdQZv2B74knq+1u81sg073L0TPS6S5+BSVtAdwYYPL3gQW",
        "7+gbTtJsRO5ldgGWT9nWs6TxNWspKzor0YbI/j4ExGIMMH8Ry6ku4FzAuYAr5UttQBgzZ25xUb4KY9EobxMtSeSAdaaUSbxPtOx6a2jbD8O/z03k92xTYCui",
        "TfBp+BJYs2pL3ZI2J/5+uy1CkPiO9zfacvCumQ3OodwG3EljR+S7A1cDWwbRtgHpfV5OYWMzuyPpTWkPMezp4i0R0wA/dTM4TntiZqOBY0pQlCNdvP13z9tt",
        "KcXbh8DewAJmdoCZ3Wlmr5nZ6PB7LfzbAUHI7UC6E6AzA3dLGlwx824R87p3Qxt0ptEe+m9y6qMiOoDQKNzWScCnwGXAJhmIN4IYTExaAbeuD8mJWcdN4LTT",
        "7Iakv0l6UdKoGPtARoVr/yppiZqa5QyijdCt4il82wvBp9e/iEJgJeU6YDEzO9fMGsbVNLPJZnY18D3ghhT5zUkU03u6itjWgM1iXn5VNzbs2+C+iTl+aL0C",
        "XNTgspmAQRlnvWGam9IKuMVxkrKkm8Bpg5fj1JJOI1oCOTA893FcIwwI1x4EPB8cYk5VJ9uEfTM7Eu15KZqRwK5xREfNn08j2ue0UIrb/wZsF2ZTk7b9KGBb",
        "4OQU+S4MXFAREw8GZo957dXd/HujvWB5e7n4AzC2aLuFvXSFCLgZcdxm2QyoC0s6R9K7kr4NJ7CulrRqEfc72Yo3ov1A+wG9m0iqN3AAcGsNRdybwI/znEXo",
        "ggnADmb2mj+lHAhsk+K+64Ffh2W2tG0/GTi4B+HSE9tKOqAC9v1BzOs+B57p5m+NIkbksn0rRI7YCTgHaMW4s3whucR1ORDcjHTkqxAD7leSVsz6KHAJXmAt",
        "d8VQJVcUId7duB5uObZBXWPf725E8ncjIum0HLI+mRoi6cfhgyNvvg0vJf/AiNyFpLH5+0042O2qHAMlfZiiHOMlrVhyGx8Xsy5X95DGQg3u/TTD8vaStJak",
        "CyV9k0P/eyP84vDHsgm4I2Lse3k4NPp64fixC7g2EHCS1g3+fBpxUDf1THS/C7h8BVzY8zYxh6wn1C24fQebbZLTS2MKX0vayKXbf0XTuyntuEeDtKeTNCTs",
        "3/xr+N/TNbjnpynL8naWYjIHO98esx4HNbBnT0yS1LfJci4R4q2+l0O/GybprCn+7SQdFfO+a6om4LoarJ8Ogm5zSdO7gKufgAvxBl+MedtISTN3qmPi+13A",
        "5S7gTs4x+5NqLCwWDmNe1jwpaUGXbv+184kp7fiepN49pLuDpC+7uO8LSdv1cF/vhM5eO3J8ie38fMw6bNQgnREN7l84RdlmDKuCD+fQ3yZKujuI92k65bt1",
        "zDQeK8XLpwkB15VRXgp7nLbv/CJ3AVdZAbdswlt/0qmOie8voYAboeowIkZ9Xsox/xdqLi56S9o/vPSb5XNJ+/YkOtpQvC0TJgfScGoD8Ta5h3snNxBxpzcx",
        "K710SW39ecw6LNAgnVcb3L9+zPL0l7STpFubeAZ64rXQd2fuoQxLxUzrw6T2Lnsw+95E8VX3Aq4CvpD0VhB0QyTN58NTJVmiyeuXyDm/IvikQu31UYxr5s0x",
        "/1r3czObZGanEfkMOwhIE+rqBaIN+oPN7Ix2P23a4eXZi8h1Str91rd1k+50RAHoe3JwbcBZkqbt5u+3pixTH+DsULcy2Xoq4vvVa7SPrVGw+iV7anNJa0u6",
        "MORzOdn5a+vMM2Z2mpl92cM1H8dMa/ak5wKqeIhggSDo9gqN9QnwMHAP8IiZveTDVvnH1SavV875FcHTwCIVaa+nYlwzMMf8B7VDpwjuKU4GTlYUJWA94Ifh",
        "OZm3g41HAh8ArwGPAvdUMTB9QewFrNzE/W938+9bxRQrMxM5ab0kQdpxWCXUrUx+/aYj3qTQODNrdNL0eXr2J7dyF8JtCWBXYGfSR79Iyhox+vUwSRNofLK1",
        "N9EJ25F1FnCdmQPYPvyQ9BFReJR7gEs6xixzSsMrCa9/OeP7y8CNRO4kqsBN/sgWLuZeAl4CPGZpcxzS5P3dzZ4kWcJcphsB91GTZTusZAIu7ofymBjXNJqF",
        "Xim872cDfhSE2w8yrs9E4F6iUFndMZekBc3srQZpfUs81ySJZlV71bDDzhVejBcShfxyysdzxF8mGtmFgGj2/jJwPVFg5LLztgs4x0ktVgAm5/T+Ldsy+eSY",
        "18URMo1m/eeXdCdRWLO/ZSze/k20lWFuM9uQxmHQVogpBjPXZL1q3snm9nGmlLMLInLUGueh/r2ZfZXl/SWxwYQMZgeKeEkdZGbf+lPrVJRmT2zO2c2/P58g",
        "je6unaPJsp1QUVE7dYzx8U0a7x3LIoj8FD4AjgOWNLPlzOxkM/ss/O2JBvcuFSP9aVzAOXUScfcBuwHjehgM/mxmp+Rxf0lscH0JB+GODDUzn31zqsy5wONN",
        "3N/dackbgS9j3P8F3c9gN+Pm5bFQtzIxmnizcH1jugh7IOfyjgD+ThSnfH4zO7ybvaRPNkjnez2qWmkg8WYdJwPfJKlAH+/fTgsFzGWSngB+TRTMdy7gK+Ah",
        "4GQzeyzP+0vCYUFslmk2TmHm4gh/SgsyuDQXsGx4GcwTfnMCM4QfHf47vMN/hxPtpfowzCI8DzxrZh+7VaPwVZL2JgrblOZ9twlwRxfpfiPp50TeEayHfvRz",
        "MxvRQ9ppmADsHUJzlcnWEyR9RryZxTmBr7vpCzMT7WtbLodiTgTuItqTeKOZxYl52uhgZCOfdHFjw35eyJ79jP3AvSZp1TjHZyX1kbSapNdj+lU5puBB2P3A",
        "lcDHWjN2aWH5tkoQciVPXpe0ZdmeuxoKtvkl7S3pugS+s5LwmaRrg+PStne3JOmElHZ8v4Ej3+268d/3uaRtG7zL0jryPa7Edn4iZh226HRf3+C8/ypFIcOy",
        "5iVJh0qaPUWdFmuQ9jcN7t8sZhn/XSqhElPArZoi/9VcwLmAq5OAC2WcKjis/qekV0IUibwZKellSZeEl9FUZXzuaiIiZpN0sKTnWtD9npN0kKRZ21TADQhh",
        "qNLwkwZpTytpF0knhd8uPfh+m3LPz1KW5a3Onv5LZudrY9bjyHD9D0PYqWE5PPPvKQqXtUSTderXwGGzwjJpd/f/JmZ5b66igOuTIv8+LuBcwNVNwFX8BekC",
        "rnvb/EDSNSomeH0jvpV0taTvt+EzumLK2Z0PenpBpyjHIEkfpSjHOEnLl9zGf4pZlyRB3pPwjaLA9Gtl6eg4xiz54B7uvT4vvdLyQwxp1nzdt5vjOBUQDMtJ",
        "uoXIafO2xNvInDdTAdsBz0i6WdIP2qU9zOxJ0u01nRu4JAtBENL4J92fbu2JX5vZ0yU385Mxr1so/LJgIlFUix8Bs5vZT8zs/oz3CI5u8PdpumlvA1aLmccz",
        "lRNwBQ6mC4W9Cmc1E1NVUSD1nSW9K+l3/ppyHKfTGDGdpFOI3A9sSs/hllqmZ4g83T8l6WJJM7aJiDsFuDbFrVsBJzUj4sK9fwW2SHH71WZ2egVM/EQL8pwI",
        "/MLMroh5KCEN4xv8vX83/74yUTSOOCQW5+3kRmTvYMh9gNclHZB0v4+kFYBHwhfUfMCBHjTacZwOY8TmwKtEfgqrMDb0IvJi/6KkTdukmX5K41ibXXEgcG2a",
        "5VRJg4icd/8yRb6vUxGn9Gb2OfBewdn2A/6Qcx6NhGF3vu22iZn+x2b2gQu47lm9w/+egShEzbOSNojR+WaX9Hcif0KrdPjTTJQzULrjOMUKt96SjgJuIL7b",
        "gDIxB3CzpFPSHmSpCmb2DbAu8H6K27cCXg2ne+N4TuglaUgQ9Wlm3j4CNurBFUkZuTPj9EYSuYfqid0kLZZjnRq19fiuxgRgh5jppzrA0E4CrqspziWAOyXd",
        "KGmhLhqgr6RDwhfQ7t3Yq5+/vhynrcXb9ESxl4+s+JhqRDOHd8Z0tFplEfcBsBHxnPF2Zi7gHOBtSadL2ji4mhgYfouFfzudaDbqItLtefsCWM/M3qmYeW/I",
        "II2JwG1EYTFnJ/L12UhgnZxjnaZt8PeuZug2A+aNmX5xDtOzPIWaVxk6n+qQdG6Da8dL+kOH61eIcUpmRMfpdD+F6qdQ21jEtOUpVEmzSvqP6scLkuZsg+d2",
        "mZxcWGRxmnK5itq0byh/Gp6S9MsQpL5jmn0kvRnj/t1zqtPXDfKdr4t77k7gyinVRFA7zcD9hZ7DVExNFJppCuvQ+JTMMWY2yl/fjtOWonVuoqgfy9aweksB",
        "94YIEWWz+8ySTpT0qqSx4fdqcNab6DCGmT0XZuI+KVEVPwbWNbNnWmWXJmc3xxOdCo3Lh8CxwBJmtoKZndIhDumUNCcCcdxsnJTGWW8Du04FDGpw2Wed7lkV",
        "WC/ujKWZjavkDFyRfuCCH6APelDBK3f6inigm2snSToqHBFObBefgfMZuC7Kt6Skv0l6UdKoFjTPqJD3X9M4vmy3Gbjgy6uOM29dzcRNVyK7z9RgJuaNNGJF",
        "0tySnimBvZ9OI5rzsksT7bROgjr/K2aavSQ9GSe9LA8XSlqkQX5fdXHPfQnq/8NSvQwTCrjVUuS/elrHeJKml/RnSZ90uO6RrhxbSppG0qmSxnRYZr1R0orN",
        "2MUFnAu4DuWaWtJpkiaWqKkmJt3M3k4CLhxYuEntw+1pPrRzsv2JMcp7fMq0pwlOjlvFVUoZZSFPu6QsjymK8BKXjWKmu6oaR0WQpL9kWJdNG+T1Yqfrt0xQ",
        "7+dK9zJMKOBeVxQaK24s1NX13Vior0u6PKydx/ZsHNT8XHF8wikKpTFYUv8s7OICzgVcB/F2d4mb7K64Iq7NBNyf1X78qSS2fzVGWV9uUnjsE/Y3F7nfba/O",
        "KzplskvKMu2fwAavxxWvkv4eI73J6iEWbcJ6HNggr2s7XDutksW4/XnVBVwznNRxqlTSbp3UuYfScgFXZgF3WgVe3Ce7gPtOPVcp2WxpUUyQtFIJ7D82RlnH",
        "ZJDPvJKuiDnbk5bJki6TNE9V7JKwTNNJGp7AHqfGTHf6mCJprKS1M6jHRQ3yObrDtWcnqO9HjSaFGlHlQwxvAIeY2aQp/2BmFwHX4TglR9KSwM8rUNR9JS3u",
        "LRbNxBO5hGhH5919gIsk9W1xOeKc1uvfbCZm9r6Z7UTkSf8GIMuwTJPDe2olM/txGgeurbJLQht+AwxNcMt+kraKke7XRM6YFcMmN2bw4bFqg7+/FMaHHxEF",
        "DIjLMc1GjqiygHumo3jrwGP+qnEqwM8qIgT6UBEv8AXwC2DhNq7/oglfUJXHzJ40s62BRYA/kS6CwxReB44GFjKzbc3sqTYw4anEP+FrwMXh47ZRu9wFnBAj",
        "zUHAbZJWSfnRNgewYIPLnpS0NHBegqTfBs5v1rhVFnDdDaSL+HvGqQDrV6isG7R7Yyny93ioP7b8TlFYqLbCzN4ysz+Y2SLh3bMncBZwH/AWMByYFH7Dw7/d",
        "B5xJNFu0kJktamZHVtAxbzN2GxNEa1wGAbdLmj/GtUcEGzdiRuAeSWkiYaze4O8fBx11GzAgST8yswlZfF1XleUk7RaWTacMsivwXV9ujlNW5q1QWefz5mJf",
        "YFY3A7MQxZM+oV0NYGZvAm8CF/jjEIvziCIZxV3KnAf4l6S1zez9HtphoqSdiEJcDm6Q5jTAdZL2N7OzEpR9ywZ//wD4F1F0jrjcYWaXZ2HYMszAvQ6sBkxl",
        "DQCmCop4yjT238Ox719JOofIqWZf7y9OBRhYobIOaueGCqcDfRn5/9mzmROTTtsJ3klBwCXZ77UA8LikHzRI+3Oi1YzPY6TZGzhT0iXqEEGph37flygcVk+s",
        "lPADdzTRVoxMKIOA+4mZPRI8LTd6ECaa2cPAT6b8E7AdcCKwl4s3x3FyYC0aR2VpJxYJH92OE1fEvQoclfC2OYD7Je3QIO23iGbKRsdMdxfgKUnfa3DdOjSO",
        "gZqUQ7NcQi+DgHsixT2Pe5dwHKcgdnYTuE2cpjkJuCvhPYOAKyWd09OsmZk9DmwCxA1tuRjwtKQ/9nCy+scZ1/9qoj2RmdFyARdn5i2LexzHcVKyrpvgf1jP",
        "TeAkfG9PAnYEXktx+17AS5K27CH9B4ENgREx05wa+APwnKS1Ov5B0kxEq3tZ8QKwh5ll6tOylz9WjuM4XSNpQWB+t8T/sKCkwW4GJ6GI+5poufPrFLfPC9wg",
        "6Z7u3IKY2aPAmsCHCdJdFLgvhMlcKvzbbsTzrReHYcDWZjY6a3u6gHMcx+me1d0EpbLNuJjCe8Z2aYQEdR1bhvKa2WvA5sDIlEmsCzwawhBu3TkMp5k9S+SA",
        "+T8J092CaDbuH0QnrbPgG2CjsE8vc1zAOUUx3E3gVJDF3ATdsmiJx5G12qgd1srYdkWIuIeBjYi/3NkV6xFFtHhX0gkhpnrvkP5H4QPjkhSaaDeycdg9Ioi3",
        "3Bw2u4BzisJDnDlVxB2Dl8s2cUXIaZK2qfNMnKQZJW0DnFbFj+iw3LlBBuWaC/g1kRuxTyTdIOl3wBrAccBBFD/7OBzYJByuyI0+OE6+jAYuxL3Yd2Yk1fGv",
        "NqLF9RnRwrov6I9qt7TCtcqbwBIxrpsTuDYInTjpjgPeA24G/mJmwwoWYzMDhxH5HZuP7PZfdeSNsj1AZvaEpBWB64GlMkhyFqI9dp0PO6jAar0KbGlmr+ed",
        "Uctn4DqvX+d1j1MoY4FbiKaiZzezA5oN2ltD3q9ZWd+vqa1m8Ee1VLZ5JKd0+xEtCf8aeKLImbtw4vFx4FehDP0qZrtmRdybwCrANXlmU1B17gRWKUK8lULA",
        "EW02TMoqOGUWbbOa2eZmdrGZjXLTdMldFSrrHS2uzx0trPtAf1RLZZuHCshjIaLZsKI4nGJmeh8q64MU3hM7APsT35db2d5/vwY2DSdtC6EMAu7CsPmw4aya",
        "pD6SVsdj0Lloqz7nEwW+LjsTY/a3vOozscX93QVc97RiC8DjwHMF5LNZgXUqIq//mNkTZX6YzExmdjrRLOSNFeoHjwM/MLOTgq+7wiiDgFs4fBlMUAOACcCD",
        "ZHNCxHHR1srB6mXgjAoU9bQQBqdV9YmVf46M9Ke1W0a1oN+IyKN/3sxfYLXmKyCPEys0Nn5sZlsRRft4p8RF/QjYG1itVWNU3U+hfkj7MS6HNOsg2uLYZUzB",
        "Zfo1cHeJbXYXyQ6fZF2fpPnnwf2u00pnm0uB23LOQzVqp1uBKyr4kXsZ0Wzc3sDHJSracKIl9oXN7NyiZ93qLuA+BC4D9gDOa8NB9b2M0hkNXEkUTmSmGsy0",
        "vVeg7eIOUBOATYFTiJYKy8JE4G/AZqGMRdcnVf45sT+RC5xhOFMYFmyyf4te7JOBXYlOpJZ9HG11Xq8DuwabVQ4zm2Bm5xLtS/wFUUiqVvEKsB8wv5kNrezB",
        "vBhLnVOuO0L587GkqyTtJWnJKtgl5zKcEMNm33Tz76MkXSFpW0n96/TGiWmX41pYviUknSTpBUkjVTwjQ94nSlq8BfXJNH+n/gQ/aLfl1B+OK9nYlIZbJM1Q",
        "w3ZfTdI/w/sqb76RdJmkdSRZXQzYSgH3lqRzJA2RNF8V7VLAoPZGD8V4TdL8ku6VNEnSl3UVbSns4i4jHKda/bqXpF0k/SfDd0yhY0GMsSkp/5b049oIju7t",
        "1k/SpkEPfJSxxjhL0oaSpi71DGVaodJg2tOmCDjgmCbKNwl4lsh/zcPAvWb2VZmFbRy7FDEgEK3Rb060QXYy8C5wEzDUzL6Z0gHMbBxtQhd2IdjlZuA4M/Nw",
        "X45T3f69MlH4pFWJltxmCL84H6ZjWzkWdDE2xS3z8PB7M7wjHyr7adMcbTgfsFz4LQ3MA8wGzMr/bhebBHxK5GPyY+BF4CngSTP7ou6G+qoH9fplh+uSzsBN",
        "kPS0pOMkbS5p+jraxXEcx3GcQt7LfSTN0OnXuw51SxvR4HW6d8D7WoJ0RhLNrj1E5B7kKTMbX2F7ZmUXx3Ecx3GaxMwmUrI4sK1WtDv3MNP0ow7XDen0ty8k",
        "XS/pQEnL1UUFJ7WL4ziO4zhOK8XKo2HZ8CtJj3QWKWHq8ufhhOgSdd9UGdcujuM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4",
        "juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4juM4",
        "juM4juM4juM4juM4juM4Tr2wKhVW0sLA94GFwm9BYHagPzAQGBQuHRl+44BPgTfD7y3g32b2pje94zglHef6AXsDPwaWBAZ0c+lo4EXgMuAcMxvv1nMcF3Bl",
        "GcjmALYC1gTWAObIKOmPgQeBB4AbzOzTNnkx9AF+BmwR/ukG4AIzm1jT+vYG9gA2D/90E/APM5vkXd8p6TM7N3ArsHTCW58DNjOzD92KjuO0agAbJGk3SXdJ",
        "mqj8mSjpTklDJA2qsV1nkvRIF/V/WNJMNa3vQ13U98E61jeBXQZIWk/SHyRdKulxSR9IGiZpQvgNk/R++Nul4dp1JQ3wESrXtukn6bkmxrJnJfV1SzqOU/Tg",
        "NYuko8LLo1WMkHRKmPmrk20HSnqyh3o/HGbn6lLfPt2I1Sk8IWlgG34U3R0EWlq+bYePnRa20y8zGMP2d0s6TnvQ8iVUSbMAvwf2JNrLVgbGAOcDR5vZVxV/",
        "KUwN3AKs3+DSfczsnIzzngdYBJgPmAXoF/40DvgCeBd4w8w+yDjfnwNnNrjsTmBzM5tQY0EwM7Af8Etg+oyTHwVcCBxnZp/4UJpJez0BrNhkMo+b2SpuTcdx",
        "8hysLHzJf67yMix8FfeqsJ1PiVnX27IQi5K2kXSJpA8T2PkDSRdL2joIzmbLcXvMfP9a077VR9KvJY0qoI+MkvSrOs3gtrDdRmbQHiPdko7j5DlQLRn211SF",
        "RyUtXkE7by1pct4CTtKMko6R9GUGtv5S0tGSZihAwE2WtEXN+tZikv7Tgj7yjKRFfXRrqu0ywS3pOE5eg9SuBc0MZM0YSXtWyM4zJRRUP0uRR29JB0n6Jgd7",
        "f5129lPS3gny+ULSjDXpW5sHu7VyD+m2Psq5gHMcp16DU78Ey3ll5mJJ01TA3uckqNNDweVGkvTnk/RYAfZ+RNK8CcvWJxzMiMtZNehf+yeYbc2TyZL28xHP",
        "BZzjOPUYmGZocCqwajwZNoiX1d7LSJoUsy6vJK2LpNUL3rv4qaRVE5Zx5lC3OEyStHSF+9fBJRFvHUXcwT7yuYBzHKfag9Kckp4v4KUxXtLGwV/V2ALyezmc",
        "siyjzS+LWYePU8xurV+Qfbtawl4vYVnnDXWMw2UV7V9DSvyhs6ePgC7gHMep5oC0qKT3CnhRfCtp8w75bhH+LW/eK9vGbUmDY/r6mihp7YRprxGEVKsYLWmN",
        "hGVeS/EcQk+QNLhi/Wt1SeNKLODGSVrNR0IXcI7jZE9u7jHC7NTdwLwpk5gMXA+80+C6ScDOZnbzlH8ws5uAXcPfeuIdonBSk1OWcV7gLkXhb8rC7kAclw6n",
        "mdl9CdpzAeA6Wuurbxrg2iRCy8zuB06OcWmfYLuqvOynBy4Fyux5vy9wZV0OieTYlgMkDckwvSFV2KfrOE45B6SZwhJjWq6TtLikn8a49lc9lOM3Me7/iaQl",
        "JN3QRHlfUknCM0l6LeaesmkTpNm3oGXwuDybxF+cokgEn8RI9/UK9bHLK7Rn9FIfFbtsw8UknRdO72bNN5LOddcujtOy/r2SpIskvRjen+eUfq+1pGmU3sfb",
        "W5I2mTLjE2Ng+0eM8lwcw/XB4HDtZpLeTln2xyT1b7Htl45Z1sMTpntcCUXBnxPW4dcx012mAgPDOhU8+LN+jQbm6RWFJvubpJMl7aUookzc+xcIA3tRsZ7/",
        "nmTWWlFYw72C14C/hhm96fyV7Dix+k/vMDZM7qY//lllDQ4g6cKUA80l6hCfUtIdMQRT3xjl6aco9mVP3Nbh+oGKAnin4fwW237/GGUcqwROciUtVdCLJikT",
        "JC2RcBZudIx0Dyj54NBLkdPcqvGsKhzRpIP9f66u/R6OCR86g3q4t4+kQ1t4COg36sFdUOgjx3Wzz/UbSfv469lxehwf+ki6KkZ/vEIJXXcVUfjdUm503rNT",
        "OtvEWB6YP0G5BseYzduq0z17hZOtSRnSQvtfGaN81yZM85YSi4LrE9blihhpXlXyAWIHVZftKj44/y7mye7dO4tVSYtIeqoEbfCkpIW6+CjYPeaJ7d/6a9px",
        "uv24/meCvvjXMhV+SSWPsDBC0rqd0ukf4+Tq7inK95MGab4rqV+ne9ZX8viEo5LMDGXcBnH2v/0kQXo/qIAoWCZBfXaJkd6bJR8kHq6wgHuwwoPzyglnop+U",
        "tEq4dwNFcZXLwjBJG4SyrRLKmmRJdmV/XTvOd8YHC3tOkzCpFH0pKM+k+96+kLRCF2n9qtEBhybK2eigwoFd3LOCksf4fKzo5aKw7h5nxnDRBGmeVwFRcE6C",
        "+swXc2l2qpIOEkur+nyvol/WT6So62RJd5V0C8LEULY0DqCfqMNyuONkOEb8Ne3WsTIUfu+Ehf5G0vJdpDNQ0mc93DdS0pxNlHOuBrOEn3fch9fhvmUkDU9Y",
        "xz0LboM44mRs3IFX0WGUKsSsHakEh0cUL27rgiUdJI6pgYA7uoKD8+5yOrObv7YdByQd3UQ/eqWZvHtlUPhZgGMT3DIe2MzMnu7ib/sBs/Zw73Fm9nHasprZ",
        "R8DQHi6ZBdini/ueA7YKZY/LcSo23FYcNybvmllcn3frAQMq0H8GAuskuP7tGNfMUtK6blOD8W7rig3OA4E/43RmqBK4ImpR2y2v6LTvy+H3D0k/qLBQWDYs",
        "0z0XfueoAqfmay7eDgR+30QS37a6AqcmVJw/7SadPpI+6OG+d5SBm46wx+7dBnvhendz788S1vXkAtth1RjleSRBeudWaDbgzAT1uidGeuuWcKCYs0azN7NX",
        "aID+i0+2dcuxJW2z3pJOUNfxoCdJGlqlJeCwhH9cN0vxEyUd60vaLWmXX2TQh85qZQVmVbLQSuf2kNb2WW2+j1HuRg6Ct+nh3vMT1He0pFkLaov1YpTnrgTp",
        "PVehF8m/E9TrxhjpbVHCwWLrGr34t6zIAD2fWuPyoyqMlTRfCcVOnNP4V5d1r2un+kwVytqIK1zEFdouu6fcP9p5v3VTe4KbbfADiR9a6W3g4B7+/vMe/vYR",
        "8M8M7f9PoKel2F80qPM7MfOZBvhlQc/UuBjXDI/5cE4DLFGh/rRUgtnZb2JcM6aEdVy+RuPfChUp5wFAP39ddUs/YP+SlWkosEOM67YjCvNWWhEXynZlKGsj",
        "dgT+4o9kIe2yPXA+YM0+q2b2QksEnCKHlb9IcMtPzWxUN2nNBazZw71/M7PM1orNbDxwSg+XrN3dYYlQhyQHFPZVD849M+RlGsd+fTZmWgsSL55qWZgKWCDm",
        "tY06zOQY17SChWs0Bi5UkXJu6K+rhmxQohfr8g0mCTqzdVlFXAfxlmTP6K8kLeePZK7tsilRDOpmnfBeB/yh2fI0MwO3DRA3vMq1Iah4d+zUQ1nGAOfl0Bbn",
        "0v2sVa/wRdOdALwXiOtEdjoK2HxuZsPoeZbya+AfMZObr4J9K26ZLwm26I6rzOyzCtevTm3VambHacRsJSrLfineaaUTcSnFG0FU7OuPZG7tsg5wTZgwaIZ7",
        "gJ0THCjMRcDtHPO6icBhDa7paYr4RjMbkYPg+Rq4OWWZAA6l8YzXFH5c4AB2cRflegXYxMw+qfGLa/aY7f4psAnwaqc/TQribq+S1m9O6sNcFSnnMH9tVcpG",
        "K6W8b2vgesUIzVhi8dasDZye22Vl4Eaa31LxKLCVmY3Loly9UlZmDuK7brjGzN7sIa0Z6HlPzKU5tktPaa+kHmKGmtkbQNywVOsWcfLOzEaZ2W5EbjBWB9YF",
        "FjGzJczssQRJTVPBPjYggZ0eM7PFgUWI3KWsDsxiZkPMbGRJ6zewRuPhgIqU84EW5/8a0Z6u9YDFwzMwMPzv9YHjgddbXMaHavJMbgpc20oRl4F4A5DLrczb",
        "ZRng1gzG4P8Am5rZ6FZX6OcJTlqs0CCt7Xq496s8p7YlTd3AQe82De5fKYEd9q7QA3tYBU/EHVrzQWR8nU4vVsTmS4eTYkXzdBJXNuEE+jMtKOcESUuVqL3+",
        "nkGdrmvFcmo4bXpdBuW/wCVXpu2yiKRPM2iX5yXNlHX50i6hrhnzuhfN7KkG16zdw9/uM7MJOc5YfQvcn7JsmNkTRMuTWdqsDPSuYF/rU/OxZOoa1aUSJzvN",
        "7HngdwVmOZHoVOcKZvavBOW8h+iU8i9DGkXxWzN7sURNdjrxt7V0R+F74jKaeSPU/QyXXZm1y4LAfTS/z/MNYEMz+6osAm71mNddFuOank7N3FdAO92XsmxJ",
        "6giwhncJx6kWZjaUKDpL3sseX4dB/nQzU4pyysxOBTam50M6WTAa2NvMTihZWz0DnJRBUoWJuAzFG8AJZvZv77WZtMvcwN00v/f4A2D9BPvP8xVwkhZOUKmb",
        "Yzy8PYUCubfFAm4ZSY1mdm6Jmc9cZY2x6ThOj8LgHKL9kucSuZnJmonAduF0e7NlvQfYnnxm4gRcDSxpZueWtLkOJzopWHoRl7F4uwY4wntrJu0yK3AXMLjJ",
        "pD4L4u29vMqaZgbu+zGv+xR4qcE1i9L9csoo/vekYB68RPeOW6ehsf+t54DPY+b1A+8ejlNJEfexme0NrAo8mXHyByVZMo0p4n6dcRmfBH5oZjvk+ULKoO6T",
        "iU79X59BcrmdTs1YvN0K7JKFWwoXb5oeuIPooFAzfAmsY2av5VneNAIurhPOR2IsBfSkcF9Ns5SQssP3JBQXaHC/iI4GZ2k7x3HKKRAeB1Ym8vafhZB5Fjgz",
        "h6KeCjyTQTofA3sDq4S6V6GNJhD58cxCxGV+OjUH8bZtcE7vNNcu0xLNvH2/yaS+ATYys5fzLnOeAi6ON/seBVyBbfdqyjJO4bmY+Szg3cRxKi/iZGZXA+dk",
        "kNyv85g5CR+Wh2eQ1Olmdm7VZnfKKuJcvJVWvE0D3ETzYf7GAJuH/Zi5k+bkXlwBt0QM1w4b9fC3uQp0DTFHD3/bRlIjv1Vxp1sX9q7iOLVhsSbvfyPLpdMu",
        "RMzdkl4n2r+XlkWq2jhmNkHSjhkJpikiLrVganfxJmlZovCbU5wNPw6caWbPtbhcfYPQb9ZTxLgg3h4qcyO8KictL1Wkox1RQdvWegNv3TpCTdrk8SbN8JcC",
        "ynh8k2V8tAbtlJWPNUm6Jc1MXBnK0EL795J0nKSJXdRloqRjJfVqUdn6SLohgzYZH+KkFkoao9XJI3zRuO0cpz7M0eT9/yqgjHe3uI6lmImjhcup7TzzFoTZ",
        "ZUShJ7vyL9qbaKm/8Hi0oWwXA1s2mdQkotimt1ZBwA3AcQHnOE6z/bmI05zvN3n/oDo0VKtEnO95Y2iweyO2K1LESTKiPaw/ajKpycBPzeyaVhjXBZwLOMdx",
        "WtOfPymgjB+5gGuNiPM9b1oeODjBLUVGwfgbsGezVQT2N7OLWmXjXjiO4zgt0RQ+xtdTxPnMGwD7pXj+inCgfAxR2LlmOczMzmylgdN07tE+DKRmlJvAcbw/",
        "B4rYX9ZsKKCRLuKSiTgXb/9lpZT35elA+SCyiVhxtJkd32oDpxFwLkJcwDmO03x/nreAMjabx8g6NlxeIs7FW2bk4UB5X+CvGSR1qpkdWQYj+QycC7iuWKqC",
        "tl2qrg+NpFW9TqWk2T1s6xdQxg1aXMd2EnGXAVdkJN6uB7auuHh7PAObXp7FcqqkPYDTMqjTucCBpXmGUxjiAWCNGJdeBfy7wTUbAWt187f7gDsLssOGwNpN",
        "lOMHRKF1GnG/ma1d8hfr4sCLVG/vzGRgGTN7sYZi566CXvZFcpeZbVjxdrkIGNJEEm+a2cI5l/F1mnMg/g8z26POX9UZz5plQS1m3iQtBzxB1+5DkorZHYPg",
        "TlOOHYFLMyjHpcCQSseclXRhTMd2R8ZI64Ae7r+kwDpd2kM59otx/x9j2uS8CrTvZRX2D3tpDV8uq9TYsfVqFW+bwzOwwXo5lm+DDMp3OG1Axo5228ZJbwy7",
        "Ds3ILtelmYmTtLmkbzPKv0/Z7JtmluXNmNctHeOad3r42+IF2mHxlGVMUleAtyow+7ZjhceLnSTVbSn1qBq/N39X0ZeSSdoe2CeD5E7Mwwt9SDOLSA/7Sdqr",
        "VZ7yiyLj5dS2nnnrxOFAFj7SEp9OlbQu0Upgs0uwdwI/MrOJdVDUO8RUrJ8EZ3k9pbVkD/ePbHR/VgOdpNE9lGPxGIP55zFtsr3PvvksXIL2WLkNwsutVsE2",
        "eSJjGxyQQzkPyriMT0ha2WfifOatxTaNZafQT0dmkN8jMWKhV6oxFk5Q+aUapNVH0pge7l+igPos3UP+oxtNm0paNoE9Fijz7JukSTUQBJPqMgsn6Y42EHC3",
        "V6Qt5pR0Tk59ZKKkjTMs63qSJuRQzsmSrpI0n4s4F29lFXGSlpE0LIN8/i1p+jLbNfG0uJm9AXwc8/LNG6Q1EXi+h0uK2PC/Vg9/ey7GtOlmMfP50MzeLvGz",
        "8Hvq4fSzV5i2r/zsG9HhmrqzUdlPpEraB3gd2CunPtIbuCyL/XCS1geuBvLYr2PA9sBLkvau6wNZ8HJqW7gKKdCB8qJES54zNJnHC8D6ZvZ1rQRc4MGY1+0c",
        "45qne/jbOgXYYJ2UZUtSxyQ2a8nsG9Xe+9aZOuyFO5L24YgS943DgbPIP4Tg9MDt4WBXrxTl7BWclN4W0sqTAcDZkg51weHirSwiTtJCwL3AbE2m/QawoZl9",
        "VcuGkLRPgmnIFRuktW0P936Vc0iNqSUN7yH/rRvcn+SE4F4lbs/Larg0d2mF+9dyYbmqnViphO2wbFjeLJp/h5m0uOXcQNJ/WlDOCZK+V2fRkeNyau2XTQuy",
        "6S3BgfLckt7JIL33675FAEmzJthjcWWDtKZvMEhulmM9tm6wL2WGBvdfnWCPy2wlbcu67H2rzV44Sbep/bi1hO1wfott8rqk4yWtL2kxSQPDb/Eg2k6Q9EaL",
        "y3iuCw4Xby226Y2hrzTLR5IWbJcGuDOBeFm4QVqP9nD/FTnWoScB9nCDexdJ8HV+h8+++Sycz741N1vfgrZ4Q04jXnHB4eKtZLObafhCBRyazJpmNuTGfTn2",
        "BoY2uKYnPzGbS5ouh4dnBno+gNDId83xxPfsfFlJO9BCxIsgUVV2rOAX1WGkiJBSE35TsvLMgNOIGduhkhnt32rn2KZ52TQLvgE2MrOX20nAXQ98HfParRU5",
        "1euOK4lCIXXFNESnv7Jmb6BfN3+bROQAsDvhsx6wZcx8vi7BA9odG9F8eJEy0zvUsUqsT/uyXsnK8wlOIz51weHircIibgywuZk9U0X79WrC8COBMxPccp6k",
        "Qd2k9RFwfw/3HpjltHNIqyfnmfeZ2cfd3DstcH6C7M4Itioj07XBGDF9xcrbDm1Slba6E6cRd7ngcPFWURH3LbCNmT1UVds169Po5KBg4zA4XN8dZ/XwtzmB",
        "XTKs967AHCnLcgoQ95TK6HC94zjV4zRgnJuhW8YBp7ex4IgTIuoaYGsXb6UTcROCqK70R1qvJo3+BZAkQPtPJP2sm7/dAHzQw72/l9S/2QqHNH7fwyXvAjd2",
        "c+8+wO4Jsjsv2KisDGuDsaFqvnzaoU0q0VZm9h7wN3+9dstfg43aWXD8hWjLTWcmAscCO4ZrnfKIuEnAEDO7pe2NLmkmSV8mOO0xTtKa3aR1SIN7f59Bef/Q",
        "II+Du7lvbUnjE55qmbHkbbd6G5ySW7Vi/emxNj7R+EgJ22NgcC/gfJdPw3YSfwdGoZvOlvRs+J0taWm3TGp75nk6dbKkPd3K3zX4zxIa8RtJy3eRzgBJn/Vw",
        "3xhJ8zZRzrkljeoh/U8kTdPFfcuqZ4e/XfGTCrSbSbq2xi+ZqyVZxfrSzm0sCn5U0jbZzfXa/zDE33xOBUXcwbWatczI2L2Ah4FVEtz2FbCxmT3VKa2DgZN6",
        "uO9GM9sqZTlvouf4rAea2Smd7lmRKDzNTAmyehRYzcxUgY7Siyic2NLArDV5rj8HngPurUIbdCXigH2BRam/m4ZhwKvA6WZ2eYn7yGNAUj91Au4J/atsp70n",
        "AvcRnfxN+h54EljFzCa71HDyFHFEHiq2zijJw83sOLds18ZevMHsVleMVKeQMZL6S3o369ktSXs2SPMdSf063bNBKGPSOi3uT4Tj1Gp8W1nJwmo9KWmVDuPI",
        "sBLNnn01ZdxVFA7wyQT3TpS0sj8RTlEiLqOZuD+6NRsbe9cUhh0vae9O6Wzd4J4RkgYnKNcCMYTYlp3u+XnCPW9T2MWfBMep5fj22xj9/2NJu6tTQHpJCycU",
        "SnnxeGfn1pJ6hTJ/HOP+w/xJcCom4twTRAJjp40feFlHP3GSbm9w/ROdZ8y6KU9/SU81Cm/S4fpBki5PWYdz/QlwnFqPb3tL+rqb/bnHdefrMtzbW9JvwrVF",
        "M0bSryT17qF8g0Iduirf8B48CDhOWUXchVXbB91qQ/dv4iTd25I27zBrNqLB9Rc3KItJujTGgYr5w/VbhKXUVCfosnBz4jhO6ce4aSUNkXSSomDzP5U0c4L7",
        "5w8vlgkFCLcJki6YMsbFLN/MYcvJ8ZJODCsrfuLUqZqIu7qnDxane0PPJOmlJgadGyQtKeknMa79TQ/lOCzG/XuEvG5sorwvlt1liOM4pRsnF5F0TviIzJqv",
        "gzuLhdzSTs1E3NUxnv+rJPWpuz0sR0PPDTwCpHX7MRm4CViGKIpDd0wCdjazKzvl/yPgn/TsrPgdotOKWzZhi/eBVc3sQ+9cmgNYE5gLSNp5JgIfAg+amceg",
        "dNqp30wDbAdclFGSQ4BrzWyMW9epYX/pBRwDHML/nu6eCBwP/N5PSTdv6EUlvVfAMsG3krbokO+W4d/y5j1Ji3o7q6+kszJaEpog6QxlGPvW20crSbo4nO4e",
        "20TbjA1pXCxpJbds5u2UCW5Jp036iztQLmJWRtJzBYip8ZI2lrRuky+puLwsaR5vYZB0Xg72Pdstm0nbHCRpUg7tM0nSQW5hF3CO47SGQk5nSJoBuBlYtSZ2",
        "exLY1My+9JeO5gfeosm4ul0wCViwXWMtZtQ2KxE5le6VUxaTgR+a2RNu7WwEXCaDupmfunOcNqBXEZmY2XAij9+n1sBmlwBru3j7L2vn9Bz1BtZy8zbFfjn3",
        "8V4hD8dxHKeOAi6IuHFm9ktgV2B0BW01FtjTzIb45uDvME9F024HVq1JHo7jOE6rBFwHIfdPopiCj1fITo8Cy5nZBf7I/A+qaNrtwBw1ycNxHMdptYALIu5l",
        "4IfAbsAXJbbPcOBAYHUze8Ufly75sKJpOy6yy8aoDNIY4WZ0HBdweYs4mdnFwBJEe+PKtCw5GjgZWMjMTnF/Mj1yL9GBg6yZBNzn5m2KIvzpfepmzoyXS5KG",
        "4zgu4GIJuS/D3rj5gD8SzXq1ipFBTC5sZgeZ2TB/RBq233tAHkvL55nZ+27hpnikJnm0C5eWJA3HcZzkhIDKu0m6U9LEAvy5TZR0R4htOMhbIFWb9Q3Od7/N",
        "yCnzqe7IN5N2WSknH3AdfcG5Q99s+9GzTbTHfyRN7ZZ0nDaZQCn5gDY7UZirNcNvzoyS/gh4IPxuNLPP/FHIrL3WAOYGpkp4+7dT2sXbI9M2OQg4kexn2ycD",
        "vzazv7mVM22vuYFbiEIIJuFZYDMz+8it6Dgu4Mo4uC0EfB9YEFgo/GYFpgGmBQaGS0cRbeYdA3xG5Gj2zfDff5vZW970ThuJgpWAfYO4ng3olzKpcaE/PQic",
        "4Q58c2uvvsBewI+BpTqMa50ZBbwAXAaca2bfuvUcx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ec",
        "x3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ec",
        "x3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx0mKuQkcx3EcJ38kDQBWBeYCpgM+B14GnjMzuYUcF3CO42T50pkDWDO8dPoUkOUE4CPgATP71FugVO0P8CHwoJl9",
        "4taJbcNlgCOBjYF+XVzyMXA+cJKZjXCLOS7gHMdp5qXTFzgZ2LMg4daVkDsL+I2Zfdum9l8UmB+YPfym6XDJqPB7H3gPeNXMRhfU/hOBc4GDzWy895Zubdgb",
        "OB44EOgV45YvgJ3N7G63nuM4jpP25XOeysHJbWLvJST9QtLFkl6TNDGhnSZKeknShZJ2kjRzAe1/tveUbu03jaTbUzzvEyTt4xZ0HMdx0rx85pc0qSQC7ltJ",
        "s9VxdkbSupLOlvReDnabKOkOSbtK6pdT+0+UNJ/3mC7F2z1NtN1kSfvXzCazSvptsMvHksYmtMkHkraTNKiAsg6StI2k1zuVYaSk6/yZdxynzIPtHioX29fI",
        "totI+qukTwq03+eSjpE0Sw7tv5v3mEzFW+1EnKS9JI1pwhYfSJqxBeWeUdKHXZTna0mrttquvby7OY7TBfN4eTJ/Gawj6S7gVeAgoj1tRTELcATwtqSjJU3b",
        "4Pq52qltshRvwE3AuhkkZ8ApVRdxkvYCzgH6N5HMQWY2rOiyhzwP7uJP0wG3t1rEuYBzHKfLcbdk5elfWUNKa0l6FPgXsD6tPTw2EPg98IqkHXu4LsmSaz/v",
        "LpmLt1qIOEmzEh2EaZY7W1iN7vIe1GoR5wLOcZyu+NBN0PTLaz5J1wD3AauUrHhzAldIurmO+wtrIt7qIOL2zOLjy8xGtqoCZvZND39uqYjrVdDDvbykiyS9",
        "HH7/kPSDCnXOZSWdK+m58Dsn+PVxnLpyLzDJzZBqvDBJvwBeALYteXE3A56TtJG3XCnFW9VF3Lpt8AgMAu6UtFbdHuzekk7o5jTTJElDJfUqcfl7STqum+P8",
        "EyUdW+byO06Tz/85JTrEcERFbDZTStcRrWZSOCFooR7HJLj3mHYWb5L+lcLeX0t6JbgMSXqwYd8K2efjLB7OEtQjDiPKcLAhS/FzZYxKXy1pqhKWf6pQtkZc",
        "4SLOqenLqa+kM4IbDxdwje31fUnvqtpcEdrdBVw+4u0tSWt2EMr9JR2SUMhVRsRJGtdGAk6SRhU5E5end/WhwA4xrtsO6C1pRzObUBbxBlwJbB3j8h2JvKAf",
        "6q98p04ED/v7SvoTsAYwN5DkY2tjohBM7fAyXxe4Dpi24lXZEZgVeMl7QM/ijWjZdJ0Et70OrG1mH3foY2OB4yW9BFwL9I3TNYHTJPUys9NKbqq+bfZoDABu",
        "kbSZmd1f1Yd7+RROQK8rw0xcmHm7LoXDzOV8WHOc//ajbTKeuTuixHXdQtL4nGbEJoZZvfvC3uFzOvwul/SUpOE5Lan6DFw34i2Fn7fXJM3ZIN1NE85Yld5P",
        "XFYPYwXrUehMXNaV/UfKdmqpiEsp3qZwob+2HSfVi6iyAk7ShhnXdVwQa3+QtJqkqWOWY57gLPWG8PIokmPa6NnORbzVVcS1sYCrrogLmzPTcksIolwl8aYw",
        "Be447S7eNslBvJVSwIXYpd9kVL+nJf1S0kwZlGtgEHOvu4Crjniro4hrcwFXTRHXpIArXMRlIN4k6UV/fTsu3nIRb6UTcCGuY7PxSydIOl/SIjmVsU+Ig/qJ",
        "C7hqiLe6iTgXcBUUcZL+nkGbFbKcmpF4k6QL/BXuuHir/ynU4Oft5iZjXF6Vl3DrorzTSTqlG3dILuDiibekp01fkTRHk/km3Uc6WdI+LuBKWY/qiDhJy2U0",
        "WOQq4jIUbxNVIcfEjpNxP9o4Z/FWNgG3XxP1+FDSei0q91qKgtq7gCvpzFsGM3ETJW3sAq6U9aiUiBuaUaVzEXEZijdJ+ou/xh0Xb/UXcJLmljSyibFsphKU",
        "/0kXcOWdectgJu4LSdOWxIYu4HIUcXn6gTscWIDIz1szbA1cqQz9xCmZn7dGXAMcgeO0n3jbPDz/U6e4fQLwOLB6xap9MlFA+KQcb2aHFtg28xP5KJuzi/I+",
        "DixN+/noSiTegJtJ5uftVWAdM/sky7KY2XWSdgKuIJ4fxpmBXwFHekuWjur4ict4liuTgw1lLJPjVPAFt5GksSn7zbeStpZ0RJVm4CStnLK+fyiwjH0lnafk",
        "fjh9Bq5kM29NzsR9qBDtwWfgSjUDN4VvJC1ehc5QGsHk4s1xyiHeQjpVE3B3p6jvnwou41kqnmNq9GyXUrx1KN8hCcq1bI2Ez7QtrMN0OfWbG5otW+4xPMOy",
        "547A9RkktylwbRrhlPGy6a3AtiHUkOO0lXgLfblfitsnADuY2fUVrPcKQNLDB3dQ4DJW2Di/pz+l6cUbJVk27YHTgIkxr12sRs2zXgvzXj+ndNcuvYArg4hz",
        "8eY4LRdv3wbxdkNFq//LhNe/B+xiZpMLLOMa5Luv2cXbd/kG2KhA8TYlduqbMS+frUZN9JdWHACSNCOQ1yHFpmcVexX44LVExLl4c5xMBrINmxRvO1ZVvEma",
        "Bdgh4W37mNlXBRd1Tn9SCxNvAJeY2XsFl9UStPOIGjXTIsBzknYoYjlV0rSStgOeABYqq1EK/VozswmSdsxIUE0Rcd0KKhdvjpPJYLYGcEMT4m17M7upwibY",
        "kXin/6bwLzO7owXlbNWm9bFtKN4AnmlBkdci/szN+zUbiuYK73NKcK6hFPQqOsMwE7c90ZHoZul2Ji5j8XYdsLWLN6cNxdtMRK5C0oq37Sou3gB+nODaScCB",
        "LSrnR22WbyvFG8AMBZd3DiBuxJ+xwGM+grmAy0PETQJ2yUvE5SDedsrKB53jVIz9gVmaEG83V1zAzgaslOCWG82sVXGRHyD+BvesmATc14biDfLb3N6deLsX",
        "GBzzllvNbIwPXy7gKiXiXLw5TqakecFNWTa9uQb13zjhOHleC8fUT4BzC87270XvAyuJeAPYWNLuBYq3uKdKJwN/9KGr/rT0xJKZTZI0hMgjeBZ74i4L/zsL",
        "8Xa9izfHScx4or2it9akPklmWd4D7mpxeQ8GehO5E+mdYz6TgQuJZmjbUbxN4XxJ35rZZSURbwAntXAW2GkXARdE3ARJ2wP/BHZqMrltMiqWz7w5TsS/iB/u",
        "qm7iDWDVBNf+s2C3IV2Np+OBfUJ85rWBuUkX+qs7RgEfAve18cxbR3oDF0siaxGXUrzdQRTG0nEK7Vy9JV2u1nNtWIZ1HO+X0oySPovRb8ZJ2iRh2gcn6JcH",
        "t6DucyYcO9b2J6a84k3SPTm+NyZK2jXD8s4m6aWEZXhQ0sCS2d3JMURYaZw+huXUXcL/3alFxWiLmTdJiwIrEm1Or7tYnQB8ATxpZq/5qyxxvxwW/CHdRfcn",
        "UccB25jZ7QmT/zjBtR+2oPrfS3DteKIg8U45Z95uAtbNMZvewN/DTNwlzYq3MPO2RILbHgI2MbNR3uJOKztbq2biaj/zJmkZSY+18QfPI5KW9l6W6tlZvZuZ",
        "uE8lrZYyzTkkTYgZP3X2FtR51wTP1n3+lLTlzFumM3F1mXnzGbhiZuB6la3BMz6d6jNvHcQb8AiwchuP5z8EHnURl6pfPgQsThTb84Hw+wOwuJk9nDLNuKcm",
        "zzazT1tQ7SSRFO7xp6QtZ966m4nbNUV5febN8Zk4n3nr0p6P+ffOf3nYe1hpnsu+ks4OMxddzWaclSTuccZlm17SyBjP02RJS3hrtvXMW1MzcXWbefMZuGJm",
        "4Kzkjd+bbE6ntu3MW7DjosCrPqx/h0XM7A03Q2me0fn4/1OTAB8QnXR8v8Xl2g84rcFlV5jZj7wV23rmrSsmAXs02hNX55m3LERKnTGzpjRYn5JXLs+DDe3k",
        "KmRF7ypd2sQFXHn6+nvAP0pYrtMlfQUcC8zfxSX3A/t4C7p464KGBxt82dSprYDLUcS1m5+32fxRd5s4qcegyyVdRbR/dMXw7IwDHiYKXO+zDOURb1n7ectK",
        "xPUxs793Ku9g4DaS+Xm7F9jcw2Q5lRBwgV5E0Rqyoi8lPMCR59jmj7rbxGnuQ5LoENAjbSSIegGbEMWCnYbI7csTwGPBHmUqa2/g2pKJt44i7kJJOwB3A8OB",
        "5YFdgUEu3pzaCriMY5tOYUrs1G2D5/K687k/6m4Tx0kw7s4M3Eh0crsz70n6bV7ho1JyPLBRyc26URNldPHm/O+HZRuKt47cShT6p9Yizg8xdEkpDjFImj/M",
        "GswZ/ulj4F4ze9ebyGnhc3kDsGWDy/Y3s9NLUNbvAc9S31WVyu55y/AQwzjgHKJ45y+Z2eiC6zEAWAr4MbA3Ga0INnuIodTiTdJ1BZzkvaVVbgoKtucjfmj7",
        "vzxUgvboK+k8SZO6KN8kSee0w3PplHKsWCZmPxopaboSlPfaGo9V/wp7+6r6LGXBB2Xy3Rn6xwfuyLd1M28dmbKcWveX5c+B0Tijgi1azcnAnt30wV7AXsBf",
        "m+xHM0o6KviLelDSkZJm9EfAacAWMa8bCKzS4nfFAKJ9enWdeduyzZdNxwGbmtnzZSmQmT0HbEYUPs9p0cxb283ESVpa0sPtPPMmaakStMOceYeQkrSGpM+7",
        "SPMzSav7SOP08Ozcl6BP/bjFZd3AZ95qPQN3conrdqoHs2/dzFt3M3G13RMXvmJWk7Qw0cmyWal/MPtviYLZP1Eix71rxOx7U4Vrr0rYjzYmcpXTVfD5WYG7",
        "JG0QwmM5Tsdnpx/Jwu190eIiz+Mzb7XmspKXbf9WFqA0Aq7F4q1tRFwQcm/gTmxbyZwJrp07YT/aJIi3nmaT+wHXSFrczIZ5czgdWK0b4d8dL7W4vANrZn8/",
        "bfpdXi5x2V5sdQFKIeBKIt7aSsQ5LaV/HtdK2pTIF1acrQCzAvsBR3tzNLTrYKKTwnNkLBhGUb5Tx+sluPYdM/u4xeWtkzsgn3n738mGUWUuW6sjhbVcwGUs",
        "3q4L/90mAxF3uaQd2yhag1NtkbERcA3Jjrev4wKuR5v2B84icria54GvyZLOBw5o5UdjcIa7c4JbyuDU+LWaPG4+8+YkpqWnUHMQbzsBOwBXZJDe1sD17srB",
        "qYDQ2Ay4gWRLX05jzgJ2K2CczOTUcQZsTLIl+7tK0Eb/AT6q+HPmM29OtQRcHuLNzCaEEC+7ZCTi2sXFiFNd8bY58ZdNO/Mvt2C3dh1MNPNWJD9Le+o4I/ZM",
        "cO1k4I5Wt1OIQ3tBhR+1e4GNPDC9UxkBl5d469CpXcQ57SLergGmTnH7Z8DpbsVuWbsF4+OUU8eteJaWJfJtFZdHzeyLkrTVSbT+NGxa8ebLptk8v1NLOk7S",
        "R0149fhI0l8kTV2VevdqgaFzFW8u4pw2GbC2aEK8jQO2M7PhbslumbvN8j2eKOh6XP5ZloYysxFEIY4mVuj58mXTbPkjcCjJTvh3Zk7gMOAoF3AtFG8u4pya",
        "i7dNiHzDpRFv3wI7mNnDbskembqNnqfNgfUT3DIeuLpMdTCze4h8cqkCJvdl0+zZLcO0dncB12Lx5iLOqbF4a+TnrSfxtp2Z3eyWLC0fFvw8zQKcmfC2K8ro",
        "P9DMziYKNF5mEeczb/kwR0nTqr6Aa5V4cxHn1Ey8bdqkeNvexVupmQA8WODz1JvIm3zSZdtTy2pAMzuvxCLuIWATn3lzKiPgWi3eXMQ5NRJvaU+bThFvN7kl",
        "S83ZZvZpgfkdQzLHvQB3mtm/y2zEkoo4F29OtQRcWcSbizjHxZuLtxIzCTgb+E2Bz9SfiDZsJ7oN+F0VDFoyEefizcmFPjkOEL2IpuezEG/XNyveOoo4SUPC",
        "y7DZsm0K/DNEbJjsj5OTAxsCRxK5mEgj3nzPW+sZD5wLdN73NAr4ALjPzN4vSLgZkduNg1LcfoWZPV0Vo5vZeSHU0TmAuXhznPgDxXHKhuvCTF7W5ZsqpJ0F",
        "Q73FnQTP3hHKn/GStnRrp26jYzJuj2clzd/iOs0i6caU5f9G0lwVbcufSZqs4nlQ0sA270dNUVQ+rcq3Wfv2yqnRlgV+ndHMWy7xSEOaO4Y8muVXkpbz155T",
        "Eqa4CrnRTVEalgGelLRWi16kGwLPA1ukTOIQM6tkyKoWLaf6zJuTO3ntgfsFyZxCFirechBxvYF9/XFySiLednTxVkpmAe6VdLGkmQoSbotJugq4HUgbpus2",
        "oiXgylKwiHPx5lRawK3U5P23Aj/KU7zlIOJW8sfJaTETgni7wU1RXi1BFGP1RUlDJOWyD1nS4pL+AbwIbE/6PWDvAENCzNFqG74YEefizam8gGtWvG1rZuML",
        "7NhZiDj54+S0WLzt4OKtMswOXAS8L+koSdNnINqmC6LwbuAlIu/0zayEjCRyOvtVbdRzviLOxZtTCwH3eMr7rge2LlK8ZSjinvDHyXHx5iRkDqJTxh9JuknS",
        "3pLmiynY+ktaMwjA+4HPgihcj+ZPXY4DtjGzF+pm8JxEnIs3p3DyciNyJvDThF9/ue95iyPiJO1Ict91k4Az/HFyWiTefNm0tUzO4GN4GmDz8EPSCODN8Pu6",
        "w3X9gMHAAkTBt/NwjzE+iLd76tpgGbsYcfHm1EfAmdlzko4HDq+KeGtSxJ1Qdu/kTm15FFhE0qExr59IFG/zQTP7xM2XCacBiwMbZJjmtMAPwq9Ivga2MrMH",
        "6t5oGYk4F29O/ZDUS9IVMVyhXJ2Hn7cMyj9VKFsjrghOix0n7rN1hFrPBElneCSRbtsoiR+4YyT1jTnelZk3JS3Vhm29T+gPSblN0jTeW3q07Vj3A9cto5u1",
        "b27CI0Qm+DFwPNESY2cmAceVZeatq5k4oj1xjcr/Y4/C4FSQPkTufk5xU2QyXowHfgQcQbSkWjVuBJY3sxfbsO3OBjYBvoh5y2TgBGBzMxvjT3+PDHcT5Geb",
        "Xjl3jMlmdiiRi42/Ay+H34XACmZ2eJnFT9XL7zgx2DPupnmn4XghMzuWKMTeZxUp9gjgZ0SHx75u47a7G1gIOBrozmHxWOAaIqfMxwNDJb3a7CxTTowNZTtB",
        "0owtNO1LPjJ0S9MfS30K6hzPAD+pcOeudPkdpwd6A2sRnV50shkv7pC0NHA+4VBCCRFwFfAbM/vAWw3MbARwpKSjgKWBJYDZiPYFfgg8amZjghPmJ4AFS1yd",
        "fsCi4beVpJXMbFgLynEv0alo53+5r9kEfO+W4zjzuAkyFwOfm9kWRNswPi5Z8R4AVjWznVy8ddl2MrPnzOxyMzvZzP5hZvd0WC49vOTirTMLAYe1KO/zAV9m",
        "/l9GAxe4gHOc6jGuZOVxJ9TNtdG4HsTAVcBiwB+JHOO2islE4bTWNLO1zOwxb+LUbOZlji2GvwD2KSCrLD+SPiygvAeY2Zcu4Bynenzo5Sk9SQK3f9DgJTbS",
        "zI4i8t12NPB5gfX4mGi/1iJmtomZPehN2zTzV7DMg1uVsZldAuxJvjNxWW4BuTjHco4GfmJmF2ZiW++LjlMskmYH3gfK4D5nErCAmb3vLfOdNpoPeIvGzsgT",
        "209SP2BbolP6G5D9XuR3gTuJfFk+4AetMn82xhLtMasSY8xsQIvtNguRg/91gCWBGYD+DcSfxUx7auAoovBxczbx0XYR8Ecz+zZmvo1WL8YSnTZ9kWg/4AVZ",
        "zLw5jtPaweyUkpxWO8tbo9s2Oidv+0maUdIOks6X9EIKf2QTJL0k6e+S9pK0qLdc7s/FqxX08feyt1z96OMmcJyW8BuivWe/oDUzcROAs0M5nK45gChyxc+6",
        "aKNM7BdOBl4VfkjqDywMzBd+A4DpiVZLJhG5/fg8/N4G3iyjH82aczPR6c4qcZM3W/3wJVTHae3X/GzAmsBcwNQFZPkt0VLBA2b2mbdArDaaHVgDmDuIbrdf",
        "ez8PMxK5EVmoIkV+HVjZzNyprgs4x3Ecx2l7EXcYkZ+/+Wiwl6sFjCXaC3kzcJyLN8dxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdx",
        "HMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdxHMdx",
        "HMdxHMdxHMdxHMdxHMcpBnMTOK1EUh9gMLA4MB/QG3gJuNfMJrmFHMdxHMcFnNM6oTYQWBRYLIi1xcJvYWDqLm55FtjczD506zmO4zgp3z1zAGsCc4V/+hB4",
        "0Mw+ces4znc7y+yS1pa0j6RTJN0l6T2l4yG3aO7tNbOkEyW9Kmls+L0q6QRJM7qFHMep6NjWV9JZkiZ08W6ZIOkMSX3dUk47do65JG0h6RBJF0p6TNJwZc/K",
        "bu3c2nAmSW/2YPs3XMQ5jlPR8e28GO+Xs91STjt1io0kPaPi+J1bPbe2PDGG/Y93SzmOU7GxbX5Jk2KMbxMlzVfVevbypnYSdIptgVuBHxSY7fxu+dzYLKNr",
        "nPz73pKS1gv/9b3LjtMza8fUN72BtVzAOXV/gRhwcgueGbn1WyqOB7uZWtrvlpH0b+BF4O7w3/cl/VrS1G4hkDSjpKMkPRh+R/rSf9szT07Xloo+3s5OTAYD",
        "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",
        "7gmC0XGK++qqoBCqi18yM3ufyFFumRgEDPGe4Tht9i6okXibjsiR5VIFZ/0WUezUD9rxAfIZuHra3duxR9v3B54BFi9Rsb4AFjWz4d47HKc9qNMM3HEtEG8Q",
        "zfbd5zNxjtMmX73RUuWOQJmWLGcBjvbWcZw2Gotq8kU8K9HG7qlSJvF2+O8CTRSjLWfifAaunnb3dozVBnsDZ5eoSJOAFczsP95DHKf+1GUGbsUmxdta4fd2",
        "E2XwmTin7HwMbAvMFH7bhn/L6vr2+vo1Owc4p0RF6g0c6S3jOE6VvoQ3Uzre7egORNI8kt5Uc7zbTi5GlDP+dGdq9226SGebDK9vu3aU1FvSdSoPkyXN7j3E",
        "cepPXWbgngAmJLznLWD1jm5AOsRObWYmzk+nOmXl/pj/lvb6tiP4tPsxcG9ZikTkK9BxHBdwlRhEvwDOTyjeutyvFv5tLXw51amf2BgW59/SXt/Gdh0HbEJ5",
        "Qm0t6K3iOC7gqsRhwAvNiDcXcY7jpBRx44EfUY49cTN5iziOC7gqDaAjgI0biLgXiKInFHVSdIqIm9sfNSdjxlWorGPaRMRNMrN9gN2A0S0sivuCcxwXcJUb",
        "QD8CVgPOAr7t8KdvgTOAVc2sYRzJDuG4FsigWAsCt0ma1h83p01f0m0lKMzsYmBl4OUWFeF17x6O41QWSTOH06mbSpopwX1ZnETtijNramc/hdoau9+dlS2z",
        "ur4H7mjTNuon6Q+SxhR4CnWCpFm8hzhO/elV14qZ2ZdmdouZ3WpmsQJ/d5h5y2MT8E99YHUy5N4KlfW+dmwgMxtnZkcDSwDXAUV8kPwjHOpyHKfuY4yb4L/i",
        "bW4iFwl5nuDazMxurZndPBJDa+w+C/AuME2ztuyuDZNe3w2jgfnN7EtvM30POJQoDFefHLL4EFjezD7zHuI49aeXmwAkTQfcjh+/d6ry5RXNsuxTgaIe4OLt",
        "v232gpntAiwMHEW2e9U+BjZ38eY4TrsJuLMK2JsyXtLMNbSd74Frrf1/Kml0CffAjZK0h7dQw/ZbQdIxkh4OY0RSJkm60qMvOE4bfhT6AKpZiZYepso5qzPM",
        "bL86CricZy18CbVxG8wC/BRYB1gSmAHoH9eWGS2hjiU6bfoi0f68C3zmLXE7TgOsBCwOLEI0UzcvMACYHhhIFHHmS+BNor2F15rZK249x3EB146D5mbAzSlv",
        "f5toY3KjpdcXiFyYjKyh/b4CZswp+a/MbGbvpo7jOI7zXXwPXHreIorWsBaNnQdvXEfxFsjT59Rr/pg5juM4jvM/SJpF0rcJ95282TFElqRpJZ3ZaQ/LeEmn",
        "SxpUc/vtnOMWuB/5E+o4juM4Tnci5My04q1TOqmcB9dExD0q6asMRNtXkh5x8eY4juM4TiMBMq2k55sRb47jOI7jOE7xIm6uBiLueQ9K7ziO4ziOUz4R17Z7",
        "2RzHcRzHqQ7uY6trITczsDKRi5DH48ZSdRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcerH",
        "/wFOpMQ3E6sfzgAAAABJRU5ErkJggg==",
    })
    local ICON_POS = { ["doors-logo"]=Vector2.new(4,4),["doors-logo-16"]=Vector2.new(108,4),["layout-dashboard"]=Vector2.new(212,4),["user"]=Vector2.new(316,4),["scan-eye"]=Vector2.new(420,4),["globe"]=Vector2.new(524,4),["globe-16"]=Vector2.new(4,108),["bell-ring"]=Vector2.new(108,108),["bell"]=Vector2.new(212,108),["settings"]=Vector2.new(316,108),["chevron-down"]=Vector2.new(420,108),["check"]=Vector2.new(524,108),["x"]=Vector2.new(4,212),["minus"]=Vector2.new(108,212),["maximize-2"]=Vector2.new(212,212),["refresh-cw"]=Vector2.new(316,212),["eraser"]=Vector2.new(420,212),["save"]=Vector2.new(524,212),["folder-open"]=Vector2.new(4,316),["trash"]=Vector2.new(108,316),["siren"]=Vector2.new(212,316),["triangle-alert"]=Vector2.new(316,316),["eye-off"]=Vector2.new(420,316),["crosshair"]=Vector2.new(524,316),["key"]=Vector2.new(4,420),["crucifix"]=Vector2.new(108,420),["skull"]=Vector2.new(212,420),["palette"]=Vector2.new(316,420), }
    local ICON_ALIAS = { ["door-open"] = "doors-logo" }
    local SHEET_URL = nil
    pcall(function()
        local function b64dec(data)
            local f = (crypt and crypt.base64decode) or base64_decode or (base64 and base64.decode)
                or (crypt and crypt.base64 and crypt.base64.decode)
            if f then local ok, out = pcall(f, data); if ok and out then return out end end
            local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            local map = {}
            for i = 1, 64 do map[A:byte(i)] = i - 1 end
            local out, n = {}, 0
            local bits, acc = 0, 0
            for i = 1, #data do
                local v = map[data:byte(i)]
                if v then
                    acc = acc * 64 + v; bits = bits + 6
                    if bits >= 8 then
                        bits = bits - 8
                        local div = 2 ^ bits
                        n = n + 1; out[n] = string.char(math.floor(acc / div) % 256)
                        acc = acc % div
                    end
                end
            end
            return table.concat(out)
        end
        local png = b64dec(SHEET_B64)
        writefile("PulseUI_icons.png", png)
        SHEET_URL = getcustomasset("PulseUI_icons.png")
    end)
    local FALLBACK = { x = "X", minus = "-", ["maximize-2"] = "+", ["chevron-down"] = "v", check = "*", ["triangle-alert"] = "!" }
    local function iconData(name, size)
        if not SHEET_URL then return nil end
        name = ICON_ALIAS[name] or name
        if size and size <= 20 and ICON_POS[name .. "-16"] then name = name .. "-16" end
        local pos = ICON_POS[name]
        if not pos then return nil end
        return { Url = SHEET_URL, ImageRectSize = Vector2.new(96, 96), ImageRectOffset = pos }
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

        -- ───── أيقونة PulseUI (مع بديل نصي) ─────
        local function makeIcon(parent, name, size)
            local box = new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 }, parent)
            local img = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                ScaleType = Enum.ScaleType.Fit, ImageColor3 = theme.Text }, box)
            local txt = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT_B,
                TextSize = math.floor(size * 0.8), TextColor3 = theme.Text, Visible = false }, box)
            local ic = { Box = box, Img = img, Txt = txt }
            function ic.Set(n)
                local d = iconData(n, size)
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

        local logo = makeIcon(header, "doors-logo", 28)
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
        { "Test very important", function() AlertUI.notify("Crucifix is in room 12", "VERY IMPORTANT", "warning") end, "crucifix" },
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
