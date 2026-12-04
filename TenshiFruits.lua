--[[
    NYX.lua — Tenshi Fruits
    Single-file bundle for loadstring executors.
    Usage: loadstring(game:HttpGet("https://raw.githubusercontent.com/syss1211/Tenshi-script/main/NYX.lua"))()
--]]

-- ══════════════════════════════════════════════════════════════════
--  MODULE: CancellationToken
-- ══════════════════════════════════════════════════════════════════
local CancellationToken = {}
CancellationToken.__index = CancellationToken

function CancellationToken.new()
    return setmetatable({
        isCancelled = false,
        isPaused    = false,
        _callbacks  = {},
    }, CancellationToken)
end

function CancellationToken:cancel()
    if self.isCancelled then return end
    self.isCancelled = true
    self.isPaused    = false
    for _, cb in self._callbacks do pcall(cb) end
    table.clear(self._callbacks)
end

function CancellationToken:pause()
    if not self.isCancelled then self.isPaused = true end
end

function CancellationToken:resume()
    self.isPaused = false
end

function CancellationToken:checkPoint()
    if self.isCancelled then error("cancelled", 2) end
    while self.isPaused and not self.isCancelled do task.wait(0.1) end
    if self.isCancelled then error("cancelled", 2) end
end

function CancellationToken:onCancel(cb)
    if self.isCancelled then pcall(cb) else table.insert(self._callbacks, cb) end
end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: Diagnostics
-- ══════════════════════════════════════════════════════════════════
local LEVEL_ORDER = { debug=1, info=2, warn=3, error=4 }

local Diagnostics = {}
Diagnostics.__index = Diagnostics

function Diagnostics.new(maxLines, minLevel)
    return setmetatable({
        _maxLines  = maxLines or 200,
        _minLevel  = minLevel or "info",
        _entries   = {},
        _callbacks = {},
    }, Diagnostics)
end

function Diagnostics:setLevel(level) self._minLevel = level end

function Diagnostics:log(level, module, message)
    if LEVEL_ORDER[level] < LEVEL_ORDER[self._minLevel] then return end
    local entry = { t=os.clock(), level=level, module=module, message=message }
    table.insert(self._entries, entry)
    if #self._entries > self._maxLines then table.remove(self._entries, 1) end
    for _, cb in self._callbacks do pcall(cb, entry) end
    if level == "warn" or level == "error" then
        warn(("[TF:%s] %s"):format(module, message))
    end
end

function Diagnostics:debug(m, msg) self:log("debug", m, msg) end
function Diagnostics:info(m, msg)  self:log("info",  m, msg) end
function Diagnostics:warn(m, msg)  self:log("warn",  m, msg) end
function Diagnostics:error(m, msg) self:log("error", m, msg) end

function Diagnostics:getEntries(level)
    if not level then return self._entries end
    local minOrd = LEVEL_ORDER[level]
    local out = {}
    for _, e in self._entries do
        if LEVEL_ORDER[e.level] >= minOrd then table.insert(out, e) end
    end
    return out
end

function Diagnostics:onLog(cb) table.insert(self._callbacks, cb) end
function Diagnostics:clear()   table.clear(self._entries)         end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: Settings
-- ══════════════════════════════════════════════════════════════════
local SETTINGS_VERSION = 1
local SETTINGS_FILE    = "TenshiFruits_settings.json"

local SETTINGS_DEFAULTS = {
    _version = SETTINGS_VERSION,
    ui       = { mobileMode=false, lowEffects=false, theme="dark", opacity=0.95 },
    farming  = { enabled=false, nearestMode=true, targetBoss=nil,
                 autoAttack=false, maxRetries=5, respawnWait=8 },
    mastery  = { enabled=false, targetType="Fruit", targetLevel=300, autoSwitch=false },
    fruits   = { notifyOnSpawn=true, espEnabled=false, espRange=2000,
                 protectedFruits={}, autoEat=false, autoDrop=false, autoStore=false },
    diagnostics = { logLevel="warn", maxLogLines=200 },
}

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {} for k,v in t do c[k]=deepCopy(v) end return c
end

local function deepMerge(base, over)
    local r = deepCopy(base)
    for k,v in over do
        r[k] = (type(v)=="table" and type(r[k])=="table") and deepMerge(r[k],v) or v
    end
    return r
end

local Settings = {}
Settings.__index = Settings

function Settings.new(caps)
    local self = setmetatable({ _caps=caps, _data=deepCopy(SETTINGS_DEFAULTS) }, Settings)
    self:load()
    return self
end

function Settings:version() return self._data._version or SETTINGS_VERSION end

function Settings:load()
    local raw = nil
    if self._caps and self._caps.readfile then
        local ok, content = pcall(function()
            if isfile(SETTINGS_FILE) then return readfile(SETTINGS_FILE) end -- luacheck: ignore
        end)
        if ok and content and #content > 0 then
            local ok2, dec = pcall(game:GetService("HttpService").JSONDecode,
                game:GetService("HttpService"), content)
            if ok2 then raw = dec end
        end
    end
    if not raw and _G.__TenshiFruits_settings then raw = _G.__TenshiFruits_settings end
    if not raw then return end

    raw._version = SETTINGS_VERSION
    self._data = deepMerge(SETTINGS_DEFAULTS, raw)
    -- Safety resets
    self._data.farming.autoAttack = false
    self._data.fruits.autoEat     = false
    self._data.fruits.autoDrop    = false
    self._data.fruits.autoStore   = false
    self._data.mastery.autoSwitch = false
end

function Settings:save()
    local hs = game:GetService("HttpService")
    local ok, enc = pcall(hs.JSONEncode, hs, self._data)
    if not ok then return end
    _G.__TenshiFruits_settings = self._data
    if self._caps and self._caps.readfile then
        pcall(function() writefile(SETTINGS_FILE, enc) end) -- luacheck: ignore
    end
end

function Settings:get(section) return self._data[section] end
function Settings:set(section, key, value)
    if self._data[section] then self._data[section][key]=value self:save() end
end
function Settings:reset() self._data=deepCopy(SETTINGS_DEFAULTS) self:save() end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: TaskScheduler
-- ══════════════════════════════════════════════════════════════════
local TaskScheduler = {}
TaskScheduler.__index = TaskScheduler

function TaskScheduler.new()
    return setmetatable({ _tasks={} }, TaskScheduler)
end

function TaskScheduler:start(name, primary, fn)
    if self._tasks[name] then self:_cancel(name) end

    if primary then
        local toCancel = {}
        for n, h in self._tasks do
            if h.isPrimary and (h.state=="Running" or h.state=="Paused") then
                table.insert(toCancel, n)
            end
        end
        for _, n in toCancel do self:_cancel(n) end
    end

    local token = CancellationToken.new()
    local handle = {
        name=name, state="Preparing", token=token, isPrimary=primary,
        pause  = function(self)
            if self.state=="Running" then self.state="Paused" self.token:pause() end
        end,
        resume = function(self)
            if self.state=="Paused" then self.state="Running" self.token:resume() end
        end,
        stop   = function(self) self.token:cancel() end,
    }
    self._tasks[name] = handle

    task.spawn(function()
        handle.state = "Running"
        local ok, err = pcall(fn, token)
        if not ok then
            handle.state = (type(err)=="string" and err:find("cancelled")) and "Cancelled" or "Failed"
            if handle.state == "Failed" then
                warn("[TenshiFruits] Task '"..name.."' failed: "..tostring(err))
            end
        else
            handle.state = "Completed"
        end
        self._tasks[name] = nil
    end)

    return handle
end

function TaskScheduler:_cancel(name)
    local h = self._tasks[name]
    if h then h.token:cancel() self._tasks[name]=nil end
end

function TaskScheduler:stopAll()
    local names = {}
    for n in self._tasks do table.insert(names, n) end
    for _, n in names do self:_cancel(n) end
end

function TaskScheduler:getState(name)
    return self._tasks[name] and self._tasks[name].state or "Idle"
end

function TaskScheduler:getHandle(name) return self._tasks[name] end

function TaskScheduler:snapshot()
    local out = {}
    for _, h in self._tasks do
        table.insert(out, {name=h.name, state=h.state, primary=h.isPrimary})
    end
    return out
end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: CharacterLifecycle
-- ══════════════════════════════════════════════════════════════════
local Players = game:GetService("Players")

local CharacterLifecycle = {}
CharacterLifecycle.__index = CharacterLifecycle

function CharacterLifecycle.new(player, callbacks)
    local lp  = player or Players.LocalPlayer
    local cbs = callbacks or {}
    local self = setmetatable({
        player=lp, character=nil, humanoid=nil, rootPart=nil,
        isDead=false, _charConnections={}, _rootConn=nil, _callbacks=cbs,
    }, CharacterLifecycle)

    self._rootConn = lp.CharacterAdded:Connect(function(char)
        self:_bindCharacter(char)
        if self.isDead then
            self.isDead = false
            if cbs.onRespawned then cbs.onRespawned(char) end
        else
            if cbs.onSpawned then cbs.onSpawned(char) end
        end
    end)

    self:_bindCharacter(lp.Character)
    return self
end

function CharacterLifecycle:_bindCharacter(char)
    for _, c in self._charConnections do c:Disconnect() end
    table.clear(self._charConnections)
    if not char then return end

    self.character = char
    self.humanoid  = nil
    self.rootPart  = nil

    local humanoid = char:WaitForChild("Humanoid", 5)
    if not humanoid then return end
    self.humanoid = humanoid
    self.rootPart = char:FindFirstChild("HumanoidRootPart")

    table.insert(self._charConnections, humanoid.Died:Connect(function()
        self.isDead = true
        if self._callbacks.onDied then self._callbacks.onDied() end
    end))

    table.insert(self._charConnections, char.DescendantAdded:Connect(function(d)
        if d.Name=="HumanoidRootPart" and d:IsA("BasePart") then self.rootPart=d end
    end))
end

function CharacterLifecycle:getPosition()
    local rp = self.rootPart
    return (rp and rp.Parent) and rp.Position or nil
end

function CharacterLifecycle:isAlive()
    return not self.isDead
        and self.humanoid ~= nil
        and self.humanoid.Health > 0
        and self.character ~= nil
        and self.character.Parent ~= nil
end

function CharacterLifecycle:waitForRespawn(timeout)
    local deadline = os.clock() + timeout
    while os.clock() < deadline do
        if self:isAlive() then return true end
        task.wait(0.2)
    end
    return false
end

function CharacterLifecycle:destroy()
    if self._rootConn then self._rootConn:Disconnect() self._rootConn=nil end
    for _, c in self._charConnections do c:Disconnect() end
    table.clear(self._charConnections)
end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: GameAdapter  (UNVERIFIED — awaiting runtime dump)
-- ══════════════════════════════════════════════════════════════════
local GameAdapter = {}
GameAdapter.ReplicatedStorage = game:GetService("ReplicatedStorage")
GameAdapter.Workspace         = workspace
GameAdapter.Players           = Players

GameAdapter.UNVERIFIED = {
    Remotes = {
        QuestStart     = "UNVERIFIED",
        QuestComplete  = "UNVERIFIED",
        AttackEnemy    = "UNVERIFIED",
        TeleportPlayer = "UNVERIFIED",
        FruitNotify    = "UNVERIFIED",
    },
    FruitContainer = "UNVERIFIED",
    Quests         = {},
    Seas           = { "First Sea", "Second Sea", "Third Sea" },
}

function GameAdapter.probe()
    local report = {}
    local rs = GameAdapter.ReplicatedStorage

    local function checkFolder(name)
        local f = rs:FindFirstChild(name)
        if f then
            local children = {}
            for _, v in f:GetChildren() do
                table.insert(children, v.Name.."("..v.ClassName..")")
            end
            report[name] = children
        else
            report[name] = "not found"
        end
    end

    checkFolder("Remotes")
    checkFolder("Events")
    checkFolder("Functions")
    checkFolder("GameEvents")

    local wsChildren = {}
    for _, v in workspace:GetChildren() do
        table.insert(wsChildren, v.Name.."("..v.ClassName..")")
    end
    report["Workspace.Children"] = wsChildren
    return report
end

-- ══════════════════════════════════════════════════════════════════
--  MODULE: UI
-- ══════════════════════════════════════════════════════════════════
local UserInputService = game:GetService("UserInputService")

local THEME = {
    bg          = Color3.fromRGB(22,  22,  26),
    bgPanel     = Color3.fromRGB(30,  30,  36),
    bgRow       = Color3.fromRGB(38,  38,  46),
    accent      = Color3.fromRGB(120, 80,  220),
    accentHover = Color3.fromRGB(150, 100, 255),
    gold        = Color3.fromRGB(212, 175, 55),
    text        = Color3.fromRGB(220, 220, 228),
    textMuted   = Color3.fromRGB(130, 130, 145),
    danger      = Color3.fromRGB(220, 70,  70),
    success     = Color3.fromRGB(70,  200, 120),
    warn        = Color3.fromRGB(220, 180, 50),
    font        = Enum.Font.Gotham,
    fontBold    = Enum.Font.GothamBold,
    fontSize    = 13,
}

local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local function px(n) return UDim.new(0, n) end

local function mkLabel(parent, text, size, color, font, lo)
    local l = Instance.new("TextLabel")
    l.Text               = text
    l.TextSize           = size or THEME.fontSize
    l.TextColor3         = color or THEME.text
    l.Font               = font or THEME.font
    l.BackgroundTransparency = 1
    l.Size               = UDim2.new(1, 0, 0, (size or THEME.fontSize) + 6)
    l.TextXAlignment     = Enum.TextXAlignment.Left
    l.TextWrapped        = true
    if lo then l.LayoutOrder = lo end
    l.Parent             = parent
    return l
end

local function mkFrame(parent, bg, size, pos)
    local f = Instance.new("Frame")
    f.BackgroundColor3 = bg or THEME.bgPanel
    f.BorderSizePixel  = 0
    f.Size             = size or UDim2.new(1,0,1,0)
    if pos then f.Position = pos end
    f.Parent           = parent
    return f
end

local function mkCorner(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 6)
    c.Parent = parent
end

local function mkButton(parent, text, color)
    local b = Instance.new("TextButton")
    b.Text             = text
    b.TextSize         = THEME.fontSize
    b.TextColor3       = THEME.text
    b.Font             = THEME.fontBold
    b.BackgroundColor3 = color or THEME.accent
    b.BorderSizePixel  = 0
    b.AutoButtonColor  = false
    b.Size             = UDim2.new(0, 80, 0, 28)
    b.Parent           = parent
    mkCorner(b, 5)
    b.MouseEnter:Connect(function()  b.BackgroundColor3 = THEME.accentHover end)
    b.MouseLeave:Connect(function()  b.BackgroundColor3 = color or THEME.accent end)
    return b
end

local function mkListLayout(parent, dir, padding)
    local l = Instance.new("UIListLayout")
    l.FillDirection = dir or Enum.FillDirection.Vertical
    l.SortOrder     = Enum.SortOrder.LayoutOrder
    l.Padding       = UDim.new(0, padding or 6)
    l.Parent        = parent
    return l
end

local UI = {}
UI.__index = UI

function UI.new(scheduler, diagnostics)
    local lp = Players.LocalPlayer

    -- Executors often block parenting to PlayerGui; prefer gethui() or CoreGui.
    local guiParent
    if type(gethui) == "function" then -- luacheck: ignore
        guiParent = gethui() -- luacheck: ignore
    else
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        guiParent = ok and cg or lp:WaitForChild("PlayerGui")
    end

    local existing = guiParent:FindFirstChild("TenshiFruitsGui")
    if existing then existing:Destroy() end

    -- Also clean up PlayerGui copy in case it landed there before
    local pgOld = lp:FindFirstChild("PlayerGui")
    if pgOld then
        local old2 = pgOld:FindFirstChild("TenshiFruitsGui")
        if old2 then old2:Destroy() end
    end

    local gui = Instance.new("ScreenGui")
    gui.Name              = "TenshiFruitsGui"
    gui.ResetOnSpawn      = false
    gui.ZIndexBehavior    = Enum.ZIndexBehavior.Sibling
    gui.IgnoreGuiInset    = true
    gui.DisplayOrder      = 999

    local W = isMobile and 320 or 420
    local H = isMobile and 480 or 560
    local main = mkFrame(gui, THEME.bg,
        UDim2.new(0,W,0,H), UDim2.new(0.5,-W/2, 0.5,-H/2))
    mkCorner(main, 10)
    local stroke = Instance.new("UIStroke")
    stroke.Color       = THEME.accent
    stroke.Thickness   = 1
    stroke.Transparency = 0.5
    stroke.Parent      = main

    -- Title bar
    local titleBar = mkFrame(main, THEME.bgPanel, UDim2.new(1,0,0,36))
    mkCorner(titleBar, 10)
    mkFrame(main, THEME.bgPanel, UDim2.new(1,0,0,10), UDim2.new(0,0,0,26)).ZIndex = titleBar.ZIndex-1

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Text="✦ TENSHI FRUITS" titleLbl.TextSize=15 titleLbl.TextColor3=THEME.gold
    titleLbl.Font=THEME.fontBold titleLbl.BackgroundTransparency=1
    titleLbl.Size=UDim2.new(1,-50,1,0) titleLbl.Position=UDim2.new(0,12,0,0)
    titleLbl.TextXAlignment=Enum.TextXAlignment.Left titleLbl.Parent=titleBar

    local verLbl = Instance.new("TextLabel")
    verLbl.Text="v0.1" verLbl.TextSize=11 verLbl.TextColor3=THEME.textMuted
    verLbl.Font=THEME.font verLbl.BackgroundTransparency=1
    verLbl.Size=UDim2.new(0,40,1,0) verLbl.Position=UDim2.new(1,-44,0,0)
    verLbl.TextXAlignment=Enum.TextXAlignment.Right verLbl.Parent=titleBar

    -- Drag
    do
        local dragging, dragStart, startPos
        titleBar.InputBegan:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1
            or inp.UserInputType==Enum.UserInputType.Touch then
                dragging=true dragStart=inp.Position startPos=main.Position
            end
        end)
        titleBar.InputEnded:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1
            or inp.UserInputType==Enum.UserInputType.Touch then dragging=false end
        end)
        UserInputService.InputChanged:Connect(function(inp)
            if dragging and (inp.UserInputType==Enum.UserInputType.MouseMovement
            or inp.UserInputType==Enum.UserInputType.Touch) then
                local d=inp.Position-dragStart
                main.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,
                    startPos.Y.Scale,startPos.Y.Offset+d.Y)
            end
        end)
    end

    -- Tab bar
    local TAB_H = 32
    local tabBar = mkFrame(main, THEME.bgPanel, UDim2.new(1,0,0,TAB_H), UDim2.new(0,0,0,36))
    mkListLayout(tabBar, Enum.FillDirection.Horizontal, 2)

    local contentY = 36 + TAB_H + 2
    local content = mkFrame(main, THEME.bg,
        UDim2.new(1,0,1,-contentY-10), UDim2.new(0,0,0,contentY))
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft=px(10) pad.PaddingRight=px(10) pad.PaddingTop=px(8) pad.Parent=content

    local panels = {}
    local activeTab = nil

    local function makeTab(name, lo)
        local btn = Instance.new("TextButton")
        btn.Text=name btn.TextSize=12 btn.Font=THEME.font btn.TextColor3=THEME.textMuted
        btn.BackgroundColor3=THEME.bgPanel btn.BorderSizePixel=0 btn.AutoButtonColor=false
        btn.LayoutOrder=lo btn.Size=UDim2.new(0,76,1,0) btn.Parent=tabBar

        local panel = mkFrame(content, THEME.bg, UDim2.new(1,0,1,0))
        panel.Visible=false
        mkListLayout(panel, Enum.FillDirection.Vertical, 6)
        panels[name]={btn=btn, panel=panel}

        local function activate()
            if activeTab then
                panels[activeTab].panel.Visible=false
                panels[activeTab].btn.TextColor3=THEME.textMuted
                panels[activeTab].btn.Font=THEME.font
            end
            activeTab=name panel.Visible=true
            btn.TextColor3=THEME.text btn.Font=THEME.fontBold
        end
        btn.MouseButton1Click:Connect(activate)
        panels[name].activate = activate
        return panel
    end

    local dashPanel  = makeTab("Dashboard", 1)
    local farmPanel  = makeTab("Farming",   2)
    local mastPanel  = makeTab("Mastery",   3)
    local fruitPanel = makeTab("Fruits",    4)
    local diagPanel  = makeTab("Logs",      5)

    -- Activate dashboard directly (no :Fire() — not a standard Roblox API)
    panels["Dashboard"].activate()

    -- Dashboard
    mkLabel(dashPanel, "STATUS", 11, THEME.textMuted, THEME.fontBold, 1)
    local statusRow = mkFrame(dashPanel, THEME.bgRow, UDim2.new(1,0,0,56))
    statusRow.LayoutOrder=2 mkCorner(statusRow,6)
    local sPad=Instance.new("UIPadding") sPad.PaddingLeft=px(10) sPad.PaddingTop=px(8) sPad.Parent=statusRow
    local sTask  = mkLabel(statusRow, "Task: —",     12, THEME.text)
    local sState = mkLabel(statusRow, "State: Idle", 12, THEME.textMuted)
    sTask.LayoutOrder=1 sState.LayoutOrder=2

    mkLabel(dashPanel, "CONTROLS", 11, THEME.textMuted, THEME.fontBold, 3)
    local ctrlRow = mkFrame(dashPanel, THEME.bg, UDim2.new(1,0,0,36))
    ctrlRow.LayoutOrder=4
    mkListLayout(ctrlRow, Enum.FillDirection.Horizontal, 6)

    local btnStart   = mkButton(ctrlRow, "Start",    THEME.accent)
    local btnPause   = mkButton(ctrlRow, "Pause",    THEME.bgRow)
    local btnStop    = mkButton(ctrlRow, "Stop",     THEME.danger)
    local btnStopAll = mkButton(ctrlRow, "Stop All", THEME.danger)
    btnStopAll.Size = UDim2.new(0,68,0,28)
    btnStopAll.MouseButton1Click:Connect(function()
        if scheduler then scheduler:stopAll() end
    end)

    -- Unverified panels
    mkLabel(farmPanel,  "Farming",  14, THEME.gold, THEME.fontBold, 1)
    local wn=mkLabel(farmPanel, "Quest/NPC data unverified.\nSupply a runtime workspace dump to enable.", 12, THEME.warn, nil, 2)
    wn.Size=UDim2.new(1,0,0,40)

    mkLabel(mastPanel,  "Mastery",  14, THEME.gold, THEME.fontBold, 1)
    mkLabel(mastPanel,  "Requires verified quest/combat data.", 12, THEME.warn, nil, 2)

    mkLabel(fruitPanel, "Fruits",   14, THEME.gold, THEME.fontBold, 1)
    mkLabel(fruitPanel, "Fruit spawn paths unverified.", 12, THEME.warn, nil, 2)

    -- Logs panel
    mkLabel(diagPanel, "Diagnostics", 14, THEME.gold, THEME.fontBold, 1)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Size=UDim2.new(1,0,1,-30) scroll.CanvasSize=UDim2.new(0,0,0,0)
    scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
    scroll.BackgroundColor3=THEME.bgPanel scroll.BorderSizePixel=0
    scroll.ScrollBarThickness=4 scroll.LayoutOrder=2 scroll.Parent=diagPanel
    mkCorner(scroll, 6)
    mkListLayout(scroll, Enum.FillDirection.Vertical, 0)
    local lPad=Instance.new("UIPadding") lPad.PaddingLeft=px(6) lPad.Parent=scroll

    local lineN = 0
    local function appendLog(e)
        lineN+=1
        local col = e.level=="error" and THEME.danger
            or e.level=="warn"  and THEME.warn
            or e.level=="debug" and THEME.textMuted
            or THEME.text
        local l=Instance.new("TextLabel")
        l.Text=("[%s][%s] %s"):format(e.module, e.level, e.message)
        l.TextSize=11 l.Font=Enum.Font.Code l.TextColor3=col
        l.BackgroundTransparency=1 l.Size=UDim2.new(1,0,0,16)
        l.TextXAlignment=Enum.TextXAlignment.Left l.TextWrapped=true
        l.LayoutOrder=lineN l.Parent=scroll
    end

    if diagnostics then
        diagnostics:onLog(appendLog)
        for _, e in diagnostics:getEntries() do appendLog(e) end
    end

    gui.Parent = guiParent

    return setmetatable({
        _gui=gui, _sTask=sTask, _sState=sState,
        _btnStart=btnStart, _btnPause=btnPause, _btnStop=btnStop,
    }, UI)
end

function UI:setStatus(name, state)
    if self._sTask  then self._sTask.Text  = "Task: "  .. (name  or "—")    end
    if self._sState then self._sState.Text = "State: " .. (state or "Idle") end
end

function UI:onStart(fn) self._btnStart.MouseButton1Click:Connect(fn) end
function UI:onPause(fn) self._btnPause.MouseButton1Click:Connect(fn) end
function UI:onStop(fn)  self._btnStop.MouseButton1Click:Connect(fn)  end
function UI:destroy()   if self._gui then self._gui:Destroy() end    end

-- ══════════════════════════════════════════════════════════════════
--  BOOTSTRAP + MAIN
-- ══════════════════════════════════════════════════════════════════

-- ══════════════════════════════════════════════════════════════════
--  BOOT SPLASH (visible diagnostics)
-- ══════════════════════════════════════════════════════════════════
local function bootParent()
    local lp = Players.LocalPlayer
    if type(gethui) == "function" then
        local ok, h = pcall(gethui) -- luacheck: ignore
        if ok and h then return h end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return lp:WaitForChild("PlayerGui")
end

local splash, splashLabel
do
    local ok = pcall(function()
        local parent = bootParent()
        local old = parent:FindFirstChild("TenshiFruitsBoot")
        if old then old:Destroy() end
        splash = Instance.new("ScreenGui")
        splash.Name = "TenshiFruitsBoot"
        splash.ResetOnSpawn = false
        splash.DisplayOrder = 1000
        local fr = Instance.new("Frame")
        fr.Size = UDim2.new(0, 420, 0, 90)
        fr.Position = UDim2.new(0.5, -210, 0, 20)
        fr.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
        fr.BorderSizePixel = 0
        fr.Parent = splash
        splashLabel = Instance.new("TextLabel")
        splashLabel.Size = UDim2.new(1, -16, 1, -8)
        splashLabel.Position = UDim2.new(0, 8, 0, 4)
        splashLabel.BackgroundTransparency = 1
        splashLabel.TextColor3 = Color3.fromRGB(212, 175, 55)
        splashLabel.TextWrapped = true
        splashLabel.TextXAlignment = Enum.TextXAlignment.Left
        splashLabel.TextYAlignment = Enum.TextYAlignment.Top
        splashLabel.TextSize = 13
        splashLabel.Text = "Tenshi Fruits: loading..."
        splashLabel.Parent = fr
        splash.Parent = parent
    end)
    if not ok then warn("[TenshiFruits] splash failed") end
end

local function main()-- Idempotency teardown
if _G["__TenshiFruits_loaded__"] then
    local lp = Players.LocalPlayer
    local pg = lp:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("TenshiFruitsGui")
    if old then old:Destroy() end

    local t = _G["__TenshiFruits_pollToken__"]
    if t and type(t.cancel)=="function" then t:cancel() end

    local lc = _G["__TenshiFruits_lifecycle__"]
    if lc and type(lc.destroy)=="function" then lc:destroy() end

    local sc = _G["__TenshiFruits_scheduler__"]
    if sc and type(sc.stopAll)=="function" then sc:stopAll() end

    _G["__TenshiFruits_loaded__"]    = nil
    _G["__TenshiFruits_pollToken__"] = nil
    _G["__TenshiFruits_lifecycle__"] = nil
    _G["__TenshiFruits_scheduler__"] = nil
end
_G["__TenshiFruits_loaded__"] = true

-- Executor capability detection
local function probe(name)
    local ok, env = pcall(function() return getfenv() end)
    if ok and type(env) == "table" and env[name] ~= nil then return true end
    local ok2, genv = pcall(function() return getgenv() end) -- luacheck: ignore
    if ok2 and type(genv) == "table" and genv[name] ~= nil then return true end
    return false
end
local caps = {
    readfile  = probe("readfile") and probe("writefile") and probe("isfile"),
    drawing   = probe("Drawing"),
    hookfunction = probe("hookfunction") or probe("replaceclosure"),
    gethui    = probe("gethui"),
    isClient  = game:GetService("RunService"):IsClient(),
}
if probe("identifyexecutor") then
    local ok,n,v = pcall(identifyexecutor) -- luacheck: ignore
    caps.executorName    = ok and n or "unknown"
    caps.executorVersion = ok and v or "unknown"
else
    caps.executorName="unknown" caps.executorVersion="unknown"
end

local diag     = Diagnostics.new(200, "debug")
diag:info("Loader", "Tenshi Fruits starting | Executor: "..caps.executorName.." "..caps.executorVersion)
diag:info("Loader", "File I/O: "..tostring(caps.readfile).." | Drawing: "..tostring(caps.drawing))

if not caps.isClient then
    diag:error("Loader", "Not running as client. Abort.")
    _G["__TenshiFruits_loaded__"] = nil
    return
end

local settings  = Settings.new(caps)
diag:info("Loader", "Settings v"..settings:version())

local scheduler = TaskScheduler.new()
_G["__TenshiFruits_scheduler__"] = scheduler

local lifecycle = CharacterLifecycle.new(nil, {
    onSpawned = function(char)
        diag:info("Lifecycle", "Spawned: "..char.Name)
    end,
    onDied = function()
        diag:warn("Lifecycle", "Died — pausing primary tasks")
        local names={}
        for _,h in scheduler:snapshot() do
            if h.primary and h.state=="Running" then table.insert(names,h.name) end
        end
        for _,n in names do
            local h=scheduler:getHandle(n) if h then h:pause() end
        end
    end,
    onRespawned = function(char)
        diag:info("Lifecycle", "Respawned: "..char.Name)
        local names={}
        for _,h in scheduler:snapshot() do
            if h.state=="Paused" then table.insert(names,h.name) end
        end
        for _,n in names do
            local h=scheduler:getHandle(n) if h then h:resume() end
        end
    end,
})
_G["__TenshiFruits_lifecycle__"] = lifecycle

-- Game probe
local ok, probeReport = pcall(GameAdapter.probe)
if ok then
    diag:info("GameAdapter", "Probe done")
    for k,v in probeReport do
        if type(v)=="table" then
            diag:debug("GameAdapter", k..": "..table.concat(v,", "))
        else
            diag:debug("GameAdapter", k..": "..tostring(v))
        end
    end
else
    diag:warn("GameAdapter", "Probe error: "..tostring(probeReport))
end

-- UI
local ui
local uiOk, uiErr = pcall(function()
    ui = UI.new(scheduler, diag)
end)
if not uiOk then
    warn("[TenshiFruits] UI failed: " .. tostring(uiErr))
    _G["__TenshiFruits_loaded__"] = nil
    return
end
diag:info("Loader", "UI ready")

-- Dashboard poll
local pollToken = CancellationToken.new()
_G["__TenshiFruits_pollToken__"] = pollToken
task.spawn(function()
    while not pollToken.isCancelled do
        task.wait(0.5)
        if pollToken.isCancelled then break end
        local snap=scheduler:snapshot()
        local primary=nil
        for _,h in snap do if h.primary then primary=h break end end
        ui:setStatus(primary and primary.name or "—", primary and primary.state or "Idle")
    end
end)

diag:info("Loader", "Phase 2 ready. Supply runtime dump to unlock features.")

end

local ok, err = xpcall(main, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not ok then
    warn("[TenshiFruits] FATAL: " .. tostring(err))
    _G["__TenshiFruits_loaded__"] = nil
    if splashLabel then
        splashLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
        splashLabel.Text = "Tenshi Fruits ERROR:\n" .. tostring(err):sub(1, 400)
    end
else
    if splash then splash:Destroy() end
end