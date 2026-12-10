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

function GUI:create()
    -- حذف الواجهة القديمة إن وجدت
    if CoreGui:FindFirstChild("DoorsScript_GUI") then
        CoreGui.DoorsScript_GUI:Destroy()
    end
    
    -- الإطار الرئيسي
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name            = "DoorsScript_GUI"
    ScreenGui.ResetOnSpawn    = false
    ScreenGui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
    ScreenGui.IgnoreGuiInset  = true
    ScreenGui.Parent          = CoreGui

    -- الحاوية الرئيسية - تصميم أسود/أبيض
    local MainFrame = Instance.new("Frame")
    MainFrame.Name            = "MainFrame"
    MainFrame.Size            = UDim2.new(0, 280, 0, 380)
    MainFrame.Position        = UDim2.new(0, 20, 0.5, -190)
    MainFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    MainFrame.BorderSizePixel = 0
    MainFrame.ClipsDescendants = true
    MainFrame.Parent          = ScreenGui

    -- حواف دائرية
    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 10)
    Corner.Parent       = MainFrame

    -- خط علوي أبيض (شريط التصميم)
    local TopBar = Instance.new("Frame")
    TopBar.Name              = "TopBar"
    TopBar.Size              = UDim2.new(1, 0, 0, 36)
    TopBar.BackgroundColor3  = Color3.fromRGB(255, 255, 255)
    TopBar.BorderSizePixel   = 0
    TopBar.Parent            = MainFrame

    local TopCorner = Instance.new("UICorner")
    TopCorner.CornerRadius = UDim.new(0, 10)
    TopCorner.Parent       = TopBar

    -- تغطية الجزء السفلي من الزوايا الدائرية للـ TopBar
    local TopBarFix = Instance.new("Frame")
    TopBarFix.Size            = UDim2.new(1, 0, 0.5, 0)
    TopBarFix.Position        = UDim2.new(0, 0, 0.5, 0)
    TopBarFix.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    TopBarFix.BorderSizePixel = 0
    TopBarFix.Parent          = TopBar

    -- العنوان
    local Title = Instance.new("TextLabel")
    Title.Name            = "Title"
    Title.Size            = UDim2.new(1, -40, 1, 0)
    Title.Position        = UDim2.new(0, 10, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text            = "◈ DOORS SCRIPT"
    Title.TextColor3      = Color3.fromRGB(10, 10, 10)
    Title.TextSize        = 14
    Title.Font            = Enum.Font.GothamBold
    Title.TextXAlignment  = Enum.TextXAlignment.Left
    Title.Parent          = TopBar

    -- زر الإغلاق
    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Name             = "CloseBtn"
    CloseBtn.Size             = UDim2.new(0, 20, 0, 20)
    CloseBtn.Position         = UDim2.new(1, -28, 0.5, -10)
    CloseBtn.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    CloseBtn.Text             = "✕"
    CloseBtn.TextColor3       = Color3.fromRGB(255, 255, 255)
    CloseBtn.TextSize         = 12
    CloseBtn.Font             = Enum.Font.GothamBold
    CloseBtn.BorderSizePixel  = 0
    CloseBtn.Parent           = TopBar

    local CloseCorner = Instance.new("UICorner")
    CloseCorner.CornerRadius = UDim.new(1, 0)
    CloseCorner.Parent       = CloseBtn

    -- حاوية الأزرار (قابلة للتمرير)
    local ScrollFrame = Instance.new("ScrollingFrame")
    ScrollFrame.Name              = "ScrollFrame"
    ScrollFrame.Size              = UDim2.new(1, -16, 1, -44)
    ScrollFrame.Position          = UDim2.new(0, 8, 0, 40)
    ScrollFrame.BackgroundTransparency = 1
    ScrollFrame.BorderSizePixel   = 0
    ScrollFrame.ScrollBarThickness = 3
    ScrollFrame.ScrollBarImageColor3 = Color3.fromRGB(255,255,255)
    ScrollFrame.CanvasSize        = UDim2.new(0, 0, 0, 0)
    ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    ScrollFrame.Parent            = MainFrame

    local ListLayout = Instance.new("UIListLayout")
    ListLayout.SortOrder    = Enum.SortOrder.LayoutOrder
    ListLayout.Padding      = UDim.new(0, 6)
    ListLayout.Parent       = ScrollFrame

    local Padding = Instance.new("UIPadding")
    Padding.PaddingTop    = UDim.new(0, 4)
    Padding.PaddingBottom = UDim.new(0, 8)
    Padding.PaddingLeft   = UDim.new(0, 4)
    Padding.PaddingRight  = UDim.new(0, 4)
    Padding.Parent        = ScrollFrame

    -- ──────────────────────────────────────────────────────
    -- دالة إنشاء عنوان قسم
    -- ──────────────────────────────────────────────────────
    local function createSectionLabel(text, order)
        local Label = Instance.new("TextLabel")
        Label.LayoutOrder        = order
        Label.Size               = UDim2.new(1, 0, 0, 20)
        Label.BackgroundColor3   = Color3.fromRGB(40, 40, 40)
        Label.BorderSizePixel    = 0
        Label.Text               = text
        Label.TextColor3         = Color3.fromRGB(180, 180, 180)
        Label.TextSize           = 10
        Label.Font               = Enum.Font.GothamBold
        Label.TextXAlignment     = Enum.TextXAlignment.Left
        Label.Parent             = ScrollFrame
        local LC = Instance.new("UICorner")
        LC.CornerRadius = UDim.new(0, 4)
        LC.Parent       = Label
        local LP = Instance.new("UIPadding")
        LP.PaddingLeft = UDim.new(0, 8)
        LP.Parent      = Label
        return Label
    end

    -- ──────────────────────────────────────────────────────
    -- دالة إنشاء زر Toggle
    -- ──────────────────────────────────────────────────────
    local function createToggleButton(labelText, order, featureKey, callback)
        local BtnFrame = Instance.new("Frame")
        BtnFrame.LayoutOrder        = order
        BtnFrame.Size               = UDim2.new(1, 0, 0, 36)
        BtnFrame.BackgroundColor3   = Color3.fromRGB(25, 25, 25)
        BtnFrame.BorderSizePixel    = 0
        BtnFrame.Parent             = ScrollFrame
        local BFC = Instance.new("UICorner")
        BFC.CornerRadius = UDim.new(0, 6)
        BFC.Parent       = BtnFrame

        -- النص
        local BtnLabel = Instance.new("TextLabel")
        BtnLabel.Size               = UDim2.new(1, -60, 1, 0)
        BtnLabel.Position           = UDim2.new(0, 10, 0, 0)
        BtnLabel.BackgroundTransparency = 1
        BtnLabel.Text               = labelText
        BtnLabel.TextColor3         = Color3.fromRGB(220, 220, 220)
        BtnLabel.TextSize           = 12
        BtnLabel.Font               = Enum.Font.Gotham
        BtnLabel.TextXAlignment     = Enum.TextXAlignment.Left
        BtnLabel.Parent             = BtnFrame

        -- مؤشر الحالة (ON/OFF)
        local StateIndicator = Instance.new("TextLabel")
        StateIndicator.Size               = UDim2.new(0, 44, 0, 22)
        StateIndicator.Position           = UDim2.new(1, -50, 0.5, -11)
        StateIndicator.BackgroundColor3   = Color3.fromRGB(60, 60, 60)
        StateIndicator.BorderSizePixel    = 0
        StateIndicator.Text               = "OFF"
        StateIndicator.TextColor3         = Color3.fromRGB(150, 150, 150)
        StateIndicator.TextSize           = 10
        StateIndicator.Font               = Enum.Font.GothamBold
        StateIndicator.Parent             = BtnFrame
        local SIC = Instance.new("UICorner")
        SIC.CornerRadius = UDim.new(0, 4)
        SIC.Parent       = StateIndicator

        -- تفعيل حسب الحالة الأولية
        if featureKey and Config.Features[featureKey] then
            StateIndicator.Text         = "ON"
            StateIndicator.TextColor3   = Color3.fromRGB(10, 10, 10)
            StateIndicator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        end

        -- زر الضغط الشفاف فوق الإطار بأكمله
        local Btn = Instance.new("TextButton")
        Btn.Size                 = UDim2.new(1, 0, 1, 0)
        Btn.BackgroundTransparency = 1
        Btn.Text                 = ""
        Btn.Parent               = BtnFrame

        Btn.MouseButton1Click:Connect(function()
            if featureKey then
                Config.Features[featureKey] = not Config.Features[featureKey]
                local isOn = Config.Features[featureKey]
                StateIndicator.Text       = isOn and "ON"  or "OFF"
                StateIndicator.TextColor3 = isOn and Color3.fromRGB(10,10,10) or Color3.fromRGB(150,150,150)
                StateIndicator.BackgroundColor3 = isOn and Color3.fromRGB(255,255,255) or Color3.fromRGB(60,60,60)
            end
            if callback then callback() end
        end)

        return BtnFrame, StateIndicator
    end

    -- ──────────────────────────────────────────────────────
    -- دالة إنشاء قائمة منسدلة (Dropdown)
    -- ──────────────────────────────────────────────────────
    local function createDropdown(labelText, options, order, onSelect)
        local DFrame = Instance.new("Frame")
        DFrame.LayoutOrder      = order
        DFrame.Size             = UDim2.new(1, 0, 0, 36)
        DFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
        DFrame.BorderSizePixel  = 0
        DFrame.ClipsDescendants = true
        DFrame.Parent           = ScrollFrame
        local DFC = Instance.new("UICorner")
        DFC.CornerRadius = UDim.new(0, 6)
        DFC.Parent       = DFrame

        local DLabel = Instance.new("TextLabel")
        DLabel.Size              = UDim2.new(1, -100, 0, 36)
        DLabel.Position          = UDim2.new(0, 10, 0, 0)
        DLabel.BackgroundTransparency = 1
        DLabel.Text              = labelText
        DLabel.TextColor3        = Color3.fromRGB(220, 220, 220)
        DLabel.TextSize          = 12
        DLabel.Font              = Enum.Font.Gotham
        DLabel.TextXAlignment    = Enum.TextXAlignment.Left
        DLabel.Parent            = DFrame

        local DSelected = Instance.new("TextButton")
        DSelected.Size           = UDim2.new(0, 80, 0, 24)
        DSelected.Position       = UDim2.new(1, -86, 0.5, -12)
        DSelected.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        DSelected.Text           = options[1] or "..."
        DSelected.TextColor3     = Color3.fromRGB(10, 10, 10)
        DSelected.TextSize       = 10
        DSelected.Font           = Enum.Font.GothamBold
        DSelected.BorderSizePixel = 0
        DSelected.Parent         = DFrame
        local DSC = Instance.new("UICorner")
        DSC.CornerRadius = UDim.new(0, 4)
        DSC.Parent       = DSelected

        -- حالة التوسع
        local expanded = false
        local optionButtons = {}

        DSelected.MouseButton1Click:Connect(function()
            expanded = not expanded
            if expanded then
                -- إضافة خيارات
                DFrame.Size = UDim2.new(1, 0, 0, 36 + (#options * 28))
                for i, opt in ipairs(options) do
                    if not optionButtons[i] then
                        local OptBtn = Instance.new("TextButton")
                        OptBtn.Size           = UDim2.new(1, -10, 0, 24)
                        OptBtn.Position       = UDim2.new(0, 5, 0, 36 + (i-1)*28)
                        OptBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
                        OptBtn.Text           = opt
                        OptBtn.TextColor3     = Color3.fromRGB(220, 220, 220)
                        OptBtn.TextSize       = 11
                        OptBtn.Font           = Enum.Font.Gotham
                        OptBtn.BorderSizePixel = 0
                        OptBtn.Parent         = DFrame
                        local OBC = Instance.new("UICorner")
                        OBC.CornerRadius = UDim.new(0, 4)
                        OBC.Parent       = OptBtn
                        optionButtons[i]  = OptBtn

                        OptBtn.MouseButton1Click:Connect(function()
                            DSelected.Text = opt
                            expanded = false
                            DFrame.Size = UDim2.new(1, 0, 0, 36)
                            for _, ob in pairs(optionButtons) do ob:Destroy() end
                            optionButtons = {}
                            if onSelect then onSelect(opt) end
                        end)
                    end
                end
            else
                DFrame.Size = UDim2.new(1, 0, 0, 36)
                for _, ob in pairs(optionButtons) do ob:Destroy() end
                optionButtons = {}
            end
        end)

        return DFrame
    end

    -- ══════════════════════════════════════════════════════
    -- إنشاء الأقسام والأزرار
    -- ══════════════════════════════════════════════════════

    -- قسم الحركة
    createSectionLabel("  ⚡ MOVEMENT", 1)
    createToggleButton("WalkSpeed Boost", 2, "Speed")
    
    -- قسم الكشف
    createSectionLabel("  🚪 DOORS", 3)
    createToggleButton("Door ESP", 4, "DoorESP")
    createToggleButton("Block Dangerous Doors", 5, "DoorBlock")

    -- قسم العناصر
    createSectionLabel("  🔑 ITEMS ESP", 6)
    createToggleButton("Item ESP", 7, "ItemESP")

    -- قائمة ESP Mode
    createDropdown("ESP Mode", {"Text", "Hitbox", "Both"}, 8, function(opt)
        if opt == "Text" or opt == "Hitbox" or opt == "Both" then
            Config.ESPMode = opt
        end
    end)

    -- قسم الوحوش
    createSectionLabel("  👾 MONSTERS", 9)
    createToggleButton("Monster ESP", 10, "MonsterESP")
    createToggleButton("Monster Warning", 11, "MonsterWarn")

    -- قسم الغرف
    createSectionLabel("  🏠 ROOM RANGE", 12)
    createDropdown("ESP Range", {"1 Room", "2 Rooms", "3 Rooms", "5 Rooms"}, 13, function(opt)
        local n = opt:match("(%d+)")
        if n then Config.ESPRoomRange = tonumber(n) end
    end)

    -- ══════════════════════════════════════════════════════
    -- جعل النافذة قابلة للسحب (Draggable)
    -- ══════════════════════════════════════════════════════
    local dragging, dragStart, startPos
    
    TopBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or
           input.UserInputType == Enum.UserInputType.Touch then
            dragging  = true
            dragStart = input.Position
            startPos  = MainFrame.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or
                         input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or
           input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    -- زر الإغلاق
    CloseBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = not MainFrame.Visible
    end)

    -- حفظ مرجع الـ GUI
    self.ScreenGui  = ScreenGui
    self.MainFrame  = MainFrame
    
    -- ── زر صغير لإعادة فتح الواجهة عند الإخفاء ──
    local MiniBtn = Instance.new("TextButton")
    MiniBtn.Size            = UDim2.new(0, 28, 0, 28)
    MiniBtn.Position        = UDim2.new(0, 20, 0.5, -14)
    MiniBtn.BackgroundColor3 = Color3.fromRGB(255,255,255)
    MiniBtn.Text            = "◈"
    MiniBtn.TextColor3      = Color3.fromRGB(10,10,10)
    MiniBtn.TextSize        = 14
    MiniBtn.Font            = Enum.Font.GothamBold
    MiniBtn.BorderSizePixel = 0
    MiniBtn.Visible         = false
    MiniBtn.Parent          = ScreenGui
    local MiniBtnC = Instance.new("UICorner")
    MiniBtnC.CornerRadius = UDim.new(0, 6)
    MiniBtnC.Parent       = MiniBtn

    CloseBtn.MouseButton1Click:Connect(function()
        MiniBtn.Visible = not MainFrame.Visible
    end)
    MiniBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = true
        MiniBtn.Visible   = false
    end)

    return ScreenGui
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
    BB.Size          = UDim2.new(0, 100, 0, 30)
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
    TL.TextSize          = 11
    TL.Font              = Enum.Font.GothamBold
    TL.Parent            = BB
    local TLC = Instance.new("UICorner")
    TLC.CornerRadius = UDim.new(0, 4)
    TLC.Parent       = TL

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
    warningLabel.Name              = "MonsterWarning"
    warningLabel.Size              = UDim2.new(0, 300, 0, 50)
    warningLabel.Position          = UDim2.new(0.5, -150, 0, 80)
    warningLabel.BackgroundColor3  = Color3.fromRGB(180, 0, 0)
    warningLabel.BorderSizePixel   = 0
    warningLabel.Text              = ""
    warningLabel.TextColor3        = Color3.fromRGB(255, 255, 255)
    warningLabel.TextSize          = 18
    warningLabel.Font              = Enum.Font.GothamBold
    warningLabel.Visible           = false
    warningLabel.ZIndex            = 10
    warningLabel.Parent            = screenGui
    local WC = Instance.new("UICorner")
    WC.CornerRadius = UDim.new(0, 8)
    WC.Parent       = warningLabel
end

function MonsterSystem.showWarning(monsterName)
    if not warningLabel then return end
    warningLabel.Text    = "⚠ WARNING: " .. monsterName .. " NEARBY!"
    warningLabel.Visible = true
    
    -- إخفاء التحذير بعد 3 ثوان
    task.delay(3, function()
        if warningLabel then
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
