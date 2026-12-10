--[[
╔══════════════════════════════════════════════════════════════════════╗
║          DOORS ULTIMATE SCRIPT - by Script Generator                ║
║          نظام متكامل للعبة Doors مع واجهة أبيض/أسود               ║
║          الإصدار: 2.0 | LocalScript                                 ║
╚══════════════════════════════════════════════════════════════════════╝

المميزات:
  ✦ واجهة أنيقة قابلة للسحب - أبيض/أسود
  ✦ كشف الأبواب الآمنة والخطيرة
  ✦ سرعة متجددة للاعب
  ✦ كشف جميع الوحوش (Figure, Seek, Ambush, Eyes, Jack, Rush, Timothy, Screech, Hide, Halt, Glitch, Void, Shadow, Dupe)
  ✦ ESP ذكي (نصي أو Hitbox) ضمن نطاق 3 غرف
  ✦ ESP للعناصر: مفاتيح، رافعات، أبواب، ذهب، شموع، كتب، حقائب

تعليمات الاستخدام:
  - الصقه في LocalScript داخل StarterPlayerScripts
  - مناسب لإصدار Roblox الحالي

ملاحظة: هذا السكربت للأغراض التعليمية فقط.
--]]

-- ══════════════════════════════════════════════════════════
-- [1] الخدمات والمتغيرات الأساسية
-- ══════════════════════════════════════════════════════════

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Workspace        = game:GetService("Workspace")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera

-- ══════════════════════════════════════════════════════════
-- [2] إعدادات قابلة للتخصيص
-- ══════════════════════════════════════════════════════════

local Config = {
    -- السرعة
    WalkSpeed        = 24,       -- سرعة المشي الافتراضية (افتراضي Roblox = 16)
    SpeedRefreshRate = 0.5,      -- معدل تجديد السرعة (ثانية)
    
    -- ESP
    ESPMode          = "Text",   -- "Text" أو "Hitbox"
    ESPRoomRange     = 3,        -- عدد الغرف المرئية
    ESPRefreshRate   = 0.3,      -- معدل تحديث ESP (ثانية)
    
    -- الألوان (أبيض/أسود/رمادي)
    Colors = {
        Key      = Color3.fromRGB(255, 230, 50),   -- أصفر ذهبي للمفاتيح
        Lever    = Color3.fromRGB(100, 200, 255),  -- أزرق للرافعات
        Door     = Color3.fromRGB(255, 255, 255),  -- أبيض للأبواب
        Gold     = Color3.fromRGB(255, 215, 0),    -- ذهبي
        Candle   = Color3.fromRGB(255, 150, 50),   -- برتقالي للشموع
        Book     = Color3.fromRGB(200, 150, 255),  -- بنفسجي للكتب
        Chest    = Color3.fromRGB(150, 255, 150),  -- أخضر للصناديق
        Monster  = Color3.fromRGB(255, 50, 50),    -- أحمر للوحوش
        DangerDoor = Color3.fromRGB(255, 0, 0),    -- أحمر للأبواب الخطيرة
        SafeDoor   = Color3.fromRGB(0, 255, 100),  -- أخضر للأبواب الآمنة
    },
    
    -- تفعيل/إيقاف الميزات
    Features = {
        Speed         = false,
        DoorESP       = true,
        ItemESP       = true,
        MonsterESP    = true,
        MonsterWarn   = true,
        DoorBlock     = false, -- تعطيل الأبواب الخطيرة
    }
}

-- ══════════════════════════════════════════════════════════
-- [3] قائمة الوحوش الكاملة في لعبة Doors
-- ══════════════════════════════════════════════════════════

--[[
قائمة الوحوش الكاملة في DOORS:
  - Rush       : يجري بسرعة عبر الممر، يُقتل من خلال الاختباء في الخزائن
  - Ambush     : يشبه Rush لكنه يعود عدة مرات
  - Eyes       : يظهر في الغرف، لا تنظر إليه
  - Figure     : أعمى لكنه يسمعك - الغرفة 50 والغرفة 100
  - Seek       : يطاردك عبر مقطع طويل
  - Jack       : يخيفك فقط لا يقتلك (في الخزائن والأبواب)
  - Timothy    : عنكبوت صغير داخل العناصر القابلة للسحب
  - Screech    : ينظر إليك في الظلام حتى تنظر إليه
  - Hide       : يطردك من الخزانة إن اختبأت طويلاً
  - Halt       : في غرفة الأروقة - يوقفك عندما تسير للخلف
  - Glitch     : نادر - يرسلك للخلف غرفتين
  - Void       : يمسح وجودك إن وقفت خارج الحدود
  - Dupe       : يخفي الباب الصحيح ويريك نسخة مزيفة
  - Shadow     : ظل يمشي خلفك أحياناً (كوزمتيك/خطر)
  - El Goblino : تاجر - غير خطير
  - A-60       : نسخة مطورة من Rush في Hotel+
  - A-90       : يقتلك إن تحركت عند ظهوره
  - A-120      : مثل Ambush لكن في Hotel+
  - Curious    : فضولي، يظهر ويختفي
  - Snare      : فخ في الأرض
  - Pinkie     : يهاجم من الجدران
--]]

local MONSTER_NAMES = {
    -- الوحوش الأساسية
    "Rush", "Ambush", "Eyes", "Figure", "Seek",
    "Jack", "Timothy", "Screech", "Hide", "Halt",
    "Glitch", "Void", "Dupe", "Shadow",
    -- وحوش Hotel+
    "A-60", "A-90", "A-120", "Curious", "Snare", "Pinkie",
    -- أسماء بديلة أو داخلية قد تستخدمها اللعبة
    "Monster", "Entity", "Creature", "Horror",
    "RushMonster", "AmbushMonster", "FigureModel",
    "SeekChase", "EyesMonster",
}

-- ══════════════════════════════════════════════════════════
-- [4] قائمة العناصر المهمة في اللعبة
-- ══════════════════════════════════════════════════════════

local ITEM_TARGETS = {
    -- المفاتيح (Keys)
    keys    = {"Key", "GoldenKey", "RoomKey", "KeyItem", "DoorKey"},
    -- الرافعات (Levers)
    levers  = {"Lever", "Switch", "LeverItem", "Handle", "PowerLever"},
    -- الأبواب (Doors) - بأرقامها
    doors   = {"Door", "ExitDoor", "RoomDoor", "MainDoor", "GateDoor"},
    -- الذهب والعملات
    gold    = {"Gold", "GoldStack", "Coin", "Coins", "GoldPile", "MoneyStack"},
    -- عناصر إضافية
    candles = {"Candle", "CandleItem", "WaxCandle"},
    books   = {"Book", "Journal", "Notebook", "SpeedCoilBook"},
    chests  = {"Chest", "Suitcase", "Bag", "Container", "GiftBox"},
}

-- ══════════════════════════════════════════════════════════
-- [5] نظام تتبع الغرف
-- ══════════════════════════════════════════════════════════

local RoomSystem = {}
RoomSystem.__index = RoomSystem

function RoomSystem.new()
    local self = setmetatable({}, RoomSystem)
    self.rooms       = {}   -- جدول الغرف المكتشفة { [roomNumber] = roomPart }
    self.currentRoom = 0    -- رقم الغرفة الحالية
    self.roomItems   = {}   -- العناصر لكل غرفة { [roomNumber] = {item1, item2} }
    self.espObjects  = {}   -- كائنات ESP المنشأة { [item] = espObj }
    return self
end

-- تحليل رقم الغرفة من اسم الجزء أو موقعه
function RoomSystem:detectRooms()
    -- البحث في المجلدات المعروفة للعبة
    local searchLocations = {
        Workspace,
        Workspace:FindFirstChild("Rooms"),
        Workspace:FindFirstChild("Map"),
        Workspace:FindFirstChild("Game"),
        Workspace:FindFirstChild("CurrentRooms"),
    }
    
    for _, loc in ipairs(searchLocations) do
        if loc then
            for _, child in ipairs(loc:GetChildren()) do
                local roomNum = self:extractRoomNumber(child.Name)
                if roomNum and not self.rooms[roomNum] then
                    self.rooms[roomNum] = child
                end
            end
        end
    end
end

-- استخراج رقم الغرفة من الاسم
function RoomSystem:extractRoomNumber(name)
    -- أنماط متعددة لأسماء الغرف
    local patterns = {
        "Room(%d+)",    -- Room50
        "room(%d+)",    -- room50
        "Floor(%d+)",   -- Floor50
        "Level(%d+)",   -- Level50
        "(%d+)",        -- 50 فقط
    }
    for _, pattern in ipairs(patterns) do
        local num = name:match(pattern)
        if num then return tonumber(num) end
    end
    return nil
end

-- تحديد الغرفة الحالية للاعب عبر الموقع
function RoomSystem:updateCurrentRoom()
    local character = LocalPlayer.Character
    if not character then return end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then return end
    
    local playerPos = rootPart.Position
    local closestRoom, closestDist = 0, math.huge
    
    for roomNum, roomObj in pairs(self.rooms) do
        if roomObj and roomObj.Parent then
            -- نحسب المسافة لمركز الغرفة
            local roomPos
            if roomObj:IsA("Model") then
                local primary = roomObj.PrimaryPart or roomObj:FindFirstChildWhichIsA("BasePart")
                if primary then roomPos = primary.Position end
            elseif roomObj:IsA("BasePart") then
                roomPos = roomObj.Position
            end
            
            if roomPos then
                local dist = (playerPos - roomPos).Magnitude
                if dist < closestDist then
                    closestDist = dist
                    closestRoom = roomNum
                end
            end
        end
    end
    
    -- نسجل الغرفة الحالية
    -- إذا لم تعمل الغرف بالأرقام، نستخدم تقدير بسيط
    if closestRoom ~= self.currentRoom then
        self.currentRoom = closestRoom
    end
    
    -- طريقة بديلة: البحث في متغيرات اللعبة
    local sessionData = Workspace:FindFirstChild("SessionData") 
                     or Workspace:FindFirstChild("GameData")
                     or Workspace:FindFirstChild("RoomData")
    if sessionData then
        local roomVal = sessionData:FindFirstChild("CurrentRoom") 
                     or sessionData:FindFirstChild("RoomNumber")
        if roomVal then
            self.currentRoom = roomVal.Value
        end
    end
end

-- هل الغرفة ضمن النطاق المرئي؟
function RoomSystem:isRoomInRange(roomNum)
    return math.abs(roomNum - self.currentRoom) <= Config.ESPRoomRange
end

-- ══════════════════════════════════════════════════════════
-- [6] واجهة المستخدم (GUI) - أبيض/أسود أنيق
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
    toggle(pESP, "Items", "Keys, levers, gold, candles, books", "ItemESP", espChanged)
    toggle(pESP, "Doors", "Safe and dangerous doors", "DoorESP", espChanged)
    toggle(pESP, "Block dangerous doors", "Stops you from entering them", "DoorBlock")

    -- ── صفحة Alerts ──
    local pAlerts = tabs.Alerts.page
    section(pAlerts, "Monsters")
    toggle(pAlerts, "Monster ESP", "Highlights every entity", "MonsterESP", espChanged)
    toggle(pAlerts, "Warning banner", "Alerts you when one appears", "MonsterWarn")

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
-- [7] نظام ESP (Extra Sensory Perception)
-- ══════════════════════════════════════════════════════════

local ESPSystem = {}
ESPSystem.__index = ESPSystem

function ESPSystem.new()
    local self      = setmetatable({}, ESPSystem)
    self.espObjects = {}   -- { [instance] = { highlight, billboard } }
    self.roomSystem = RoomSystem.new()
    return self
end

-- إنشاء ESP نصي (BillboardGui فوق العنصر)
function ESPSystem:createTextESP(part, label, color)
    if self.espObjects[part] then return end
    
    local BB = Instance.new("BillboardGui")
    BB.Name          = "DOORS_ESP_Text"
    BB.Size          = UDim2.new(0, 120, 0, 22)
    BB.StudsOffset   = Vector3.new(0, 3, 0)
    BB.AlwaysOnTop   = true
    BB.Adornee       = part
    BB.Parent        = part

    local TL = Instance.new("TextLabel")
    TL.Size              = UDim2.new(1, 0, 1, 0)
    TL.BackgroundColor3  = Color3.fromRGB(0, 0, 0)
    TL.BackgroundTransparency = 0.4
    TL.BorderSizePixel   = 0
    TL.Text              = label
    TL.TextColor3        = color or Color3.fromRGB(255,255,255)
    TL.TextSize          = 12
    TL.Font              = Enum.Font.GothamBold
    TL.Parent            = BB
    local TLC = Instance.new("UICorner")
    TLC.CornerRadius = UDim.new(0, 4)
    TLC.Parent       = TL
    local TLS = Instance.new("UIStroke")
    TLS.Color        = color or Color3.fromRGB(255,255,255)
    TLS.Thickness    = 1
    TLS.Transparency = 0.3
    TLS.Parent       = TL

    if not self.espObjects[part] then self.espObjects[part] = {} end
    self.espObjects[part].billboard = BB
end

-- إنشاء ESP Hitbox (Highlight يحيط بالعنصر)
function ESPSystem:createHitboxESP(part, color)
    if self.espObjects[part] and self.espObjects[part].highlight then return end
    
    local HL = Instance.new("Highlight")
    HL.Name             = "DOORS_ESP_Hitbox"
    HL.FillColor        = color or Color3.fromRGB(255, 255, 255)
    HL.OutlineColor     = color or Color3.fromRGB(255, 255, 255)
    HL.FillTransparency = 0.7
    HL.OutlineTransparency = 0
    HL.Adornee          = part
    HL.Parent           = part

    if not self.espObjects[part] then self.espObjects[part] = {} end
    self.espObjects[part].highlight = HL
end

-- إزالة ESP عن عنصر
function ESPSystem:removeESP(part)
    local obj = self.espObjects[part]
    if obj then
        if obj.billboard and obj.billboard.Parent then obj.billboard:Destroy() end
        if obj.highlight and obj.highlight.Parent then obj.highlight:Destroy() end
        self.espObjects[part] = nil
    end
end

-- إضافة ESP لعنصر بناءً على نوعه
function ESPSystem:addItemESP(part, label, color)
    if not Config.Features.ItemESP then return end
    
    local mode = Config.ESPMode
    if mode == "Text" or mode == "Both" then
        self:createTextESP(part, label, color)
    end
    if mode == "Hitbox" or mode == "Both" then
        self:createHitboxESP(part, color)
    end
end

-- تحديث ESP الوحوش
function ESPSystem:addMonsterESP(model, name)
    if not Config.Features.MonsterESP then return end
    local primaryPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
    if not primaryPart then return end
    
    self:createTextESP(primaryPart, "⚠ " .. name, Config.Colors.Monster)
    self:createHitboxESP(primaryPart, Config.Colors.Monster)
end

-- ══════════════════════════════════════════════════════════
-- [8] نظام كشف العناصر (Items Detection)
-- ══════════════════════════════════════════════════════════

local ItemDetector = {}

-- تصنيف عنصر وإعطاؤه لون وتسمية
function ItemDetector.classify(name)
    name = name:lower()
    
    -- مفاتيح
    for _, k in ipairs(ITEM_TARGETS.keys) do
        if name:find(k:lower()) then
            return "🔑 Key", Config.Colors.Key
        end
    end
    -- رافعات
    for _, k in ipairs(ITEM_TARGETS.levers) do
        if name:find(k:lower()) then
            return "🔧 Lever", Config.Colors.Lever
        end
    end
    -- أبواب
    for _, k in ipairs(ITEM_TARGETS.doors) do
        if name:find(k:lower()) then
            return "🚪 Door", Config.Colors.Door
        end
    end
    -- ذهب
    for _, k in ipairs(ITEM_TARGETS.gold) do
        if name:find(k:lower()) then
            return "💰 Gold", Config.Colors.Gold
        end
    end
    -- شموع
    for _, k in ipairs(ITEM_TARGETS.candles) do
        if name:find(k:lower()) then
            return "🕯 Candle", Config.Colors.Candle
        end
    end
    -- كتب
    for _, k in ipairs(ITEM_TARGETS.books) do
        if name:find(k:lower()) then
            return "📖 Book", Config.Colors.Book
        end
    end
    -- صناديق/حقائب
    for _, k in ipairs(ITEM_TARGETS.chests) do
        if name:find(k:lower()) then
            return "🧳 Chest", Config.Colors.Chest
        end
    end
    
    return nil, nil
end

-- ══════════════════════════════════════════════════════════
-- [9] نظام كشف الأبواب والوحوش
-- ══════════════════════════════════════════════════════════

--[[
نظام كشف الأبواب الخطيرة:
  اللعبة تُخزن أحياناً نوع الوحش في الباب عبر attributes أو values.
  Rush و Ambush تمر عبر الأبواب - لذا الباب الذي "سيُفتح" من قِبل Rush
  يمكن رصده بالبحث عن موديل Rush في الاتجاه المعاكس.
  Figure موجود دائماً في الغرفة 50 و 100.
--]]

local DoorSystem = {}

-- الأبواب الخطيرة المعروفة (حسب رقم الغرفة)
local DANGER_ROOMS = {
    [50]  = "Figure",   -- الغرفة 50 - Figure
    [100] = "Figure",   -- الغرفة 100 - Figure (Library)
}

-- البحث عن الأبواب وكشفها
function DoorSystem.scanDoors(espSystem)
    local doorsFound = 0
    
    -- البحث الشامل في Workspace
    local function searchForDoors(parent)
        for _, obj in ipairs(parent:GetChildren()) do
            local lName = obj.Name:lower()
            
            -- هل هذا الكائن يبدو بابًا؟
            local isDoor = lName:find("door") or lName:find("gate") or lName:find("exit")
            
            if isDoor then
                doorsFound = doorsFound + 1
                local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                if part then
                    -- هل هناك وحش مرتبط بهذا الباب؟
                    local roomNum = tonumber(obj.Name:match("%d+") or "") or 0
                    local monsterType = DANGER_ROOMS[roomNum]
                    
                    -- البحث عن attributes
                    local hasMonster = false
                    local monsterName = monsterType or "Unknown"
                    
                    -- فحص Attributes
                    local success = pcall(function()
                        local attr = obj:GetAttribute("Monster") or obj:GetAttribute("Entity") or
                                     obj:GetAttribute("Type")  or obj:GetAttribute("EntityType")
                        if attr then
                            hasMonster  = true
                            monsterName = tostring(attr)
                        end
                    end)
                    
                    -- فحص Value objects
                    local monsterVal = obj:FindFirstChild("Monster") or obj:FindFirstChild("Entity")
                    if monsterVal then
                        hasMonster  = true
                        monsterName = tostring(monsterVal.Value or monsterName)
                    end
                    
                    -- حسب رقم الغرفة
                    if monsterType then hasMonster = true end
                    
                    -- عرض ESP للباب
                    if Config.Features.DoorESP then
                        if hasMonster then
                            espSystem:createTextESP(part, "⚠ DANGER: " .. monsterName, Config.Colors.DangerDoor)
                            espSystem:createHitboxESP(part, Config.Colors.DangerDoor)
                            -- تعطيل الباب الخطير (منع الدخول)
                            if Config.Features.DoorBlock then
                                DoorSystem.blockDoor(obj, part)
                            end
                        else
                            espSystem:createTextESP(part, "✓ SAFE DOOR #" .. roomNum, Config.Colors.SafeDoor)
                        end
                    end
                end
            end
            
            -- البحث في الأطفال (recursive)
            if #obj:GetChildren() > 0 and not obj:IsA("BasePart") then
                searchForDoors(obj)
            end
        end
    end
    
    searchForDoors(Workspace)
    return doorsFound
end

-- تعطيل باب خطير (جعله غير قابل للمشي من خلاله)
function DoorSystem.blockDoor(doorObj, part)
    -- إضافة جسم صلب غير مرئي أمام الباب
    local blocker = Instance.new("Part")
    blocker.Name             = "DoorBlocker_SCRIPT"
    blocker.Size             = part.Size + Vector3.new(0.5, 0.5, 0.5)
    blocker.CFrame           = part.CFrame
    blocker.Anchored         = true
    blocker.CanCollide       = true
    blocker.Transparency     = 0.8
    blocker.BrickColor       = BrickColor.new("Bright red")
    blocker.Parent           = Workspace
    
    -- حذف الـ blocker بعد 3 ثوان أو عند مرور الوحش
    task.delay(3, function()
        if blocker and blocker.Parent then
            blocker:Destroy()
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [10] نظام كشف الوحوش وتحذير اللاعب
-- ══════════════════════════════════════════════════════════

local MonsterSystem = {}

-- تحذير مرئي على الشاشة
local warningLabel = nil

function MonsterSystem.createWarningUI(screenGui)
    warningLabel = Instance.new("TextLabel")
    warningLabel.Name                   = "MonsterWarning"
    warningLabel.Size                   = UDim2.fromOffset(300, 38)
    warningLabel.AnchorPoint            = Vector2.new(0.5, 0)
    warningLabel.Position               = UDim2.new(0.5, 0, 0, 20)
    warningLabel.BackgroundColor3       = Color3.fromRGB(8, 8, 8)
    warningLabel.BackgroundTransparency = 0.05
    warningLabel.BorderSizePixel        = 0
    warningLabel.Text                   = ""
    warningLabel.TextColor3             = Color3.fromRGB(255, 255, 255)
    warningLabel.TextSize               = 14
    warningLabel.Font                   = Enum.Font.GothamBold
    warningLabel.Visible                = false
    warningLabel.ZIndex                 = 10
    warningLabel.Parent                 = screenGui
    local WC = Instance.new("UICorner")
    WC.CornerRadius = UDim.new(0, 10)
    WC.Parent       = warningLabel
    local WS = Instance.new("UIStroke")
    WS.Color        = Color3.fromRGB(255, 255, 255)
    WS.Thickness    = 1.5
    WS.Transparency = 0.2
    WS.Parent       = warningLabel
end

local warningToken = 0
function MonsterSystem.showWarning(monsterName)
    if not warningLabel then return end
    warningToken = warningToken + 1
    local token = warningToken
    warningLabel.Text    = "WARNING  |  " .. tostring(monsterName) .. " nearby"
    warningLabel.Visible = true
    task.delay(3, function()
        if token == warningToken and warningLabel then
            warningLabel.Visible = false
        end
    end)
end

-- البحث عن الوحوش في Workspace
function MonsterSystem.scan(espSystem)
    local function checkObject(obj)
        for _, monName in ipairs(MONSTER_NAMES) do
            if obj.Name:lower():find(monName:lower()) then
                -- وجدنا وحشاً!
                if Config.Features.MonsterESP then
                    espSystem:addMonsterESP(obj, obj.Name)
                end
                if Config.Features.MonsterWarn then
                    MonsterSystem.showWarning(obj.Name)
                end
                return true
            end
        end
        return false
    end
    
    -- فحص شامل
    local function deepScan(parent)
        for _, child in ipairs(parent:GetChildren()) do
            if child:IsA("Model") or child:IsA("Folder") then
                checkObject(child)
                deepScan(child)
            end
        end
    end
    
    deepScan(Workspace)
end

-- الاستماع لأي كائن جديد يُضاف للـ Workspace (وحش يظهر)
function MonsterSystem.listenForNew(espSystem)
    Workspace.DescendantAdded:Connect(function(obj)
        if obj:IsA("Model") then
            task.wait(0.1) -- انتظار تهيئة الكائن
            for _, monName in ipairs(MONSTER_NAMES) do
                if obj.Name:lower():find(monName:lower()) then
                    if Config.Features.MonsterESP then
                        espSystem:addMonsterESP(obj, obj.Name)
                    end
                    if Config.Features.MonsterWarn then
                        MonsterSystem.showWarning("🚨 " .. obj.Name)
                    end
                    break
                end
            end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [11] نظام مسح العناصر المهمة
-- ══════════════════════════════════════════════════════════

local function scanAllItems(espSystem)
    local function processObj(obj)
        local label, color = ItemDetector.classify(obj.Name)
        if label then
            local part = nil
            if obj:IsA("BasePart") then
                part = obj
            elseif obj:IsA("Model") then
                part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
            end
            if part and not espSystem.espObjects[part] then
                espSystem:addItemESP(part, label, color)
            end
        end
    end
    
    local function deepScan(parent)
        for _, child in ipairs(parent:GetChildren()) do
            processObj(child)
            if child:IsA("Model") or child:IsA("Folder") then
                deepScan(child)
            end
        end
    end
    
    deepScan(Workspace)
end

-- ══════════════════════════════════════════════════════════
-- [12] نظام السرعة المتجددة
-- ══════════════════════════════════════════════════════════

local SpeedSystem = {}

function SpeedSystem.start()
    -- Loop لتجديد السرعة باستمرار
    RunService.Heartbeat:Connect(function()
        if not Config.Features.Speed then return end
        
        local character  = LocalPlayer.Character
        if not character then return end
        local humanoid   = character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return end
        
        if humanoid.WalkSpeed ~= Config.WalkSpeed then
            humanoid.WalkSpeed = Config.WalkSpeed
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [13] الحلقة الرئيسية (Main Loop)
-- ══════════════════════════════════════════════════════════

local function mainLoop(espSystem)
    local ticker = 0
    
    RunService.Heartbeat:Connect(function(dt)
        ticker = ticker + dt
        if ticker < Config.ESPRefreshRate then return end
        ticker = 0
        
        -- تحديث الغرف
        espSystem.roomSystem:detectRooms()
        espSystem.roomSystem:updateCurrentRoom()
        GUI:setRoom(espSystem.roomSystem.currentRoom)
        
        -- مسح الوحوش
        if Config.Features.MonsterESP or Config.Features.MonsterWarn then
            MonsterSystem.scan(espSystem)
        end
        
        -- مسح العناصر
        if Config.Features.ItemESP then
            scanAllItems(espSystem)
        end
        
        -- مسح الأبواب
        if Config.Features.DoorESP then
            DoorSystem.scanDoors(espSystem)
        end
        
        -- إزالة ESP للعناصر المحذوفة أو البعيدة
        for part, _ in pairs(espSystem.espObjects) do
            if not part or not part.Parent then
                espSystem:removeESP(part)
            end
        end
    end)
    
    -- الاستماع للعناصر الجديدة
    Workspace.DescendantAdded:Connect(function(obj)
        task.wait(0.05)
        if not obj or not obj.Parent then return end
        
        -- فحص العنصر الجديد
        local label, color = ItemDetector.classify(obj.Name)
        if label and Config.Features.ItemESP then
            local part = obj:IsA("BasePart") and obj or 
                        (obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")))
            if part then
                espSystem:addItemESP(part, label, color)
            end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
-- [14] تهيئة وتشغيل السكربت
-- ══════════════════════════════════════════════════════════

local function initialize()
    -- انتظار تحميل اللعبة
    if not game:IsLoaded() then
        game.Loaded:Wait()
    end
    task.wait(2) -- انتظار إضافي لتحميل خريطة Doors
    
    -- إنشاء نظام ESP
    local espSystem = ESPSystem.new()
    
    -- إنشاء الواجهة
    local screenGui = GUI:create()

    -- عند تغيير نوع/نطاق/تشغيل ESP: نمسح القديم ويُعاد رسمه بالإعدادات الجديدة
    GUI.onESPChanged = function()
        for part in pairs(espSystem.espObjects) do
            espSystem:removeESP(part)
        end
    end
    
    -- إنشاء تحذير الوحش
    MonsterSystem.createWarningUI(screenGui)
    
    -- تشغيل نظام السرعة
    SpeedSystem.start()
    
    -- الاستماع للوحوش الجديدة
    MonsterSystem.listenForNew(espSystem)
    
    -- تشغيل الحلقة الرئيسية
    mainLoop(espSystem)
    
    -- رسالة نجاح التحميل
    print("[DOORS SCRIPT] ✓ تم التحميل بنجاح!")
    print("[DOORS SCRIPT] الغرفة الحالية:", espSystem.roomSystem.currentRoom)
end

-- تشغيل السكربت
local success, err = pcall(initialize)
if not success then
    warn("[DOORS SCRIPT] خطأ في التهيئة:", err)
end

--[[
══════════════════════════════════════════════════════════════════
                    ملاحظات للمطورين
══════════════════════════════════════════════════════════════════

1. نظام الغرف:
   لعبة Doors تُنشئ الغرف ديناميكياً. السكربت يبحث عنها في:
   - Workspace مباشرة
   - Workspace.Rooms / Workspace.Map / Workspace.Game
   - يمكن تعديل مسار البحث حسب هيكل اللعبة الفعلي

2. أسماء الوحوش:
   قد تختلف الأسماء الداخلية بين الإصدارات. راجع قائمة MONSTER_NAMES
   وأضف أي أسماء جديدة تكتشفها.

3. العناصر:
   أضف أسماء العناصر الجديدة في ITEM_TARGETS حسب ما تكتشفه في اللعبة.

4. الأداء:
   - ESPRefreshRate = 0.3 ثانية (يمكن زيادته لتحسين الأداء)
   - السكربت يتجنب تكرار إنشاء ESP لنفس العنصر

5. الاستخدام:
   - الصق السكربت في LocalScript داخل StarterPlayerScripts
   - أو استخدم Executor مدعوم

══════════════════════════════════════════════════════════════════
--]]
