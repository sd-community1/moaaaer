--[[
══════════════════════════════════════════════════════════════════════
  DOORS LITE  v5  -  LocalScript
  واجهة WindUI + عالمان (The Mines / The Outdoors) + أداء خفيف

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
local statusPara = nil

local function updateStatus(current)
    if statusPara then
        pcall(function()
            statusPara:SetDesc(string.format("Room %d   |   tracked %d   |   shown %d", current, entryCount, visibleCount))
        end)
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
-- [12] الواجهة (WindUI)
-- ══════════════════════════════════════════════════════════
local WINDUI_URL = "https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua"

local function loadWindUI()
    local ok, lib = pcall(function()
        return loadstring(game:HttpGet(WINDUI_URL))()
    end)
    if ok and type(lib) == "table" then return lib end
    warn("[DoorsLite] WindUI failed to load, running without UI:", tostring(lib))
    return nil
end

local function buildUI()
    local WindUI = loadWindUI()
    if not WindUI then return end

    local function hex(s) return Color3.fromHex(s) end

    -- ثيمات: الأسود هو الطاغي (Obsidian الافتراضي)، ويمكن تغييرها في أي وقت
    pcall(function() WindUI:AddTheme({ Name = "Obsidian", Accent = hex("#161616"), Background = hex("#050505"),
        Outline = hex("#FFFFFF"), Text = hex("#FFFFFF"), Placeholder = hex("#8A8A8A"),
        Button = hex("#2B2B2B"), Icon = hex("#D4D4D4") }) end)
    pcall(function() WindUI:AddTheme({ Name = "Graphite", Accent = hex("#1F1F1F"), Background = hex("#0D0D0D"),
        Outline = hex("#BDBDBD"), Text = hex("#F0F0F0"), Placeholder = hex("#8A8A8A"),
        Button = hex("#3A3A3A"), Icon = hex("#C8C8C8") }) end)
    pcall(function() WindUI:AddTheme({ Name = "Paper", Accent = hex("#F2F2F2"), Background = hex("#FFFFFF"),
        Outline = hex("#000000"), Text = hex("#0A0A0A"), Placeholder = hex("#6B6B6B"),
        Button = hex("#D9D9D9"), Icon = hex("#262626") }) end)

    local okW, Window = pcall(function()
        return WindUI:CreateWindow({
            Title = "DOORS LITE",
            Icon = "door-open",
            Author = WORLD_TITLE,
            Folder = "DoorsLite",
            Size = UDim2.fromOffset(600, 470),
            Theme = "Obsidian",
            Transparent = false,
            Acrylic = false,                 -- بدون Blur (أخف)
            Resizable = true,
            SideBarWidth = 170,
            ToggleKey = Enum.KeyCode.RightShift,
        })
    end)
    if not okW or not Window then warn("[DoorsLite] CreateWindow failed:", tostring(Window)); return end
    uiWindow = Window

    -- ───── عناصر مساعدة (كل عنصر داخل pcall حتى لا تنهار الواجهة كلها) ─────
    local function safe(fn)
        local ok, r = pcall(fn)
        if not ok then warn("[DoorsLite] UI:", tostring(r)) end
        return ok and r or nil
    end
    local function section(tab, title) safe(function() tab:Section({ Title = title }) end) end
    local function paragraph(tab, title, desc) return safe(function() return tab:Paragraph({ Title = title, Desc = desc }) end) end

    local function featureToggle(tab, key, title, desc, rescan)
        safe(function()
            tab:Toggle({
                Title = title, Desc = desc, Value = Config.Features[key],
                Callback = function(state)
                    Config.Features[key] = state
                    if rescan then rescanAll() else forceRefresh() end
                end,
            })
        end)
    end

    local function slider(tab, title, desc, min, max, step, get, set)
        safe(function()
            tab:Slider({
                Title = title, Desc = desc, Step = step,
                Value = { Min = min, Max = max, Default = get() },
                Callback = function(v) set(v); forceRefresh() end,
            })
        end)
    end

    local function dropdown(tab, title, values, current, onPick)
        safe(function()
            tab:Dropdown({
                Title = title, Values = values, Value = current,
                Callback = function(sel)
                    if type(sel) == "table" then sel = sel[1] end
                    onPick(sel)
                end,
            })
        end)
    end

    local function colorpicker(tab, title, colorKey)
        safe(function()
            tab:Colorpicker({
                Title = title, Default = Config.Colors[colorKey],
                Callback = function(c) applyColor(colorKey, c) end,
            })
        end)
    end

    -- ───── Overview ─────
    local tOverview = Window:Tab({ Title = "Overview", Icon = "info" })
    section(tOverview, "Detected world")
    paragraph(tOverview, WORLD_TITLE, "Components for this world are shown in the World tab.")
    statusPara = paragraph(tOverview, "Status", "Waiting for the first scan...")
    safe(function() tOverview:Button({ Title = "Refresh now", Desc = "Run a full scan immediately", Callback = forceRefresh }) end)
    safe(function() tOverview:Button({ Title = "Clear all ESP", Desc = "Removes everything, then rescans", Callback = rescanAll }) end)

    -- ───── Player ─────
    local tPlayer = Window:Tab({ Title = "Player", Icon = "zap" })
    section(tPlayer, "Speed")
    featureToggle(tPlayer, "Speed", "Speed boost", "Keeps WalkSpeed at the value below")
    slider(tPlayer, "Walk speed", "High values can be flagged by the game's own checks", 16, 100, 1,
        function() return Config.WalkSpeed end, function(v) Config.WalkSpeed = v end)

    -- ───── ESP ─────
    local tESP = Window:Tab({ Title = "ESP", Icon = "eye" })
    section(tESP, "Display")
    dropdown(tESP, "Style", { "Text", "Outline", "Both" }, Config.ESPMode, function(sel)
        Config.ESPMode = sel; forceRefresh()
    end)
    local rangeMap = { ["1 room"] = 1, ["2 rooms"] = 2, ["3 rooms"] = 3, ["5 rooms"] = 5 }
    local rangeName = (Config.ESPRoomRange .. (Config.ESPRoomRange == 1 and " room" or " rooms"))
    dropdown(tESP, "Room range", { "1 room", "2 rooms", "3 rooms", "5 rooms" }, rangeName, function(sel)
        Config.ESPRoomRange = rangeMap[sel] or 3; forceRefresh()
    end)
    slider(tESP, "Render distance", "Farther objects are not drawn", 50, 400, 10,
        function() return Config.RenderDist end, function(v) Config.RenderDist = v end)
    slider(tESP, "Max shown", "Most objects drawn at once", 10, 80, 1,
        function() return Config.MaxShown end, function(v) Config.MaxShown = v end)
    slider(tESP, "Max outlines", "Outline follows the object's shape (limit 30)", 0, 30, 1,
        function() return Config.MaxOutlines end, function(v) Config.MaxOutlines = v end)
    slider(tESP, "Full scan every (s)", "Heavy scan interval. Lower = fresher, higher = lighter", 1, 15, 1,
        function() return Config.RefreshInterval end, function(v) Config.RefreshInterval = v end)
    section(tESP, "Targets")
    featureToggle(tESP, "ObjectiveESP", "Objectives", "Keys, levers, books, breakers", true)
    featureToggle(tESP, "ItemESP", "Items", "Everything you can pick up", true)
    featureToggle(tESP, "CurrencyESP", "Gold", "Gold and stardust", true)
    featureToggle(tESP, "DoorESP", "Doors", "Exit door of each room", true)
    featureToggle(tESP, "HidingESP", "Hiding spots", "Closets, lockers, beds", true)
    featureToggle(tESP, "ChestESP", "Chests", "Chests, toolboxes, locked lockers", true)
    featureToggle(tESP, "EntityESP", "Entities", "Monsters and traps", true)
    safe(function()
        tESP:Toggle({ Title = "Show distance", Desc = "Updated once per second", Value = Config.ShowDistance,
            Callback = function(s) Config.ShowDistance = s; forceRefresh() end })
    end)
    featureToggle(tESP, "DoorBlock", "Disable Dupe doors", "Fake doors only", true)
    section(tESP, "Colors")
    colorpicker(tESP, "Objectives", "Objective")
    colorpicker(tESP, "Items", "Item")
    colorpicker(tESP, "Gold", "Currency")
    colorpicker(tESP, "Doors", "Door")
    colorpicker(tESP, "Hiding spots", "Hiding")
    colorpicker(tESP, "Chests", "Chest")
    colorpicker(tESP, "Entities", "Entity")

    -- ───── World (حسب العالم المكتشف) ─────
    local groups = WORLD_GROUPS[WORLD]
    local tWorld = Window:Tab({ Title = WORLD == "Hotel" and "World" or WORLD_TITLE, Icon = "map" })
    if groups then
        section(tWorld, WORLD_TITLE)
        for _, g in ipairs(groups) do
            safe(function()
                tWorld:Toggle({
                    Title = g.title, Desc = g.desc, Value = Config.Groups[g.key],
                    Callback = function(state) Config.Groups[g.key] = state; rescanAll() end,
                })
            end)
        end
    else
        section(tWorld, "General")
        paragraph(tWorld, "Floor: " .. FloorName, "No world-specific components for this floor. Use the ESP tab.")
    end

    -- ───── Alerts ─────
    local tAlerts = Window:Tab({ Title = "Alerts", Icon = "bell" })
    section(tAlerts, "Monsters")
    featureToggle(tAlerts, "MonsterWarn", "Warning text", "Shows a text warning when an entity spawns")
    safe(function() tAlerts:Button({ Title = "Test warning", Callback = function() MonsterUI.show("WARNING  |  Test") end }) end)
    section(tAlerts, "Developer")
    featureToggle(tAlerts, "Debug", "Debug log", "Prints unknown models to the console")

    -- ───── Settings ─────
    local tSettings = Window:Tab({ Title = "Settings", Icon = "settings" })
    section(tSettings, "Appearance")
    dropdown(tSettings, "Theme", { "Obsidian", "Graphite", "Paper", "Dark", "Light" }, "Obsidian", function(sel)
        safe(function() WindUI:SetTheme(sel) end)
    end)
    safe(function()
        tSettings:Slider({
            Title = "UI scale", Step = 0.05,
            Value = { Min = 0.7, Max = 1.3, Default = 1 },
            Callback = function(v) safe(function() Window:SetUIScale(v) end) end,
        })
    end)
    section(tSettings, "Script")
    safe(function() tSettings:Button({ Title = "Unload script", Desc = "Removes the UI and every ESP object", Callback = unload }) end)

    safe(function() WindUI:Notify({ Title = "Doors Lite", Content = "World: " .. WORLD_TITLE, Duration = 4 }) end)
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

    print("[DoorsLite] v5 loaded | world:", WORLD_TITLE)
end

local ok, err = pcall(initialize)
if not ok then warn("[DoorsLite] init error:", tostring(err)) end
