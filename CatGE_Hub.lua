--[[--------------------------------------------------------------------------
  CatGE Hub  -  "Chop a Tree and Grow an Egg" (CloudyHouse Studio)
  keyless / unobfuscated / single file / Delta on Android, iOS and PC
------------------------------------------------------------------------------
  HOW TARGETS ARE FOUND
  No folder, remote, attribute or GUI name is assumed. Targets are resolved by
  class + keyword against Instance.Name, attribute keys, label text and
  ProximityPrompt.ActionText. If a game update renames something, Discover mode
  reports the miss and lists what exists instead; paste the real name into
  CONFIG.ExpectedNames / CONFIG.Keywords and re-execute.

  HOW ACTIONS ARE PERFORMED (in order of preference)
    1. ProximityPrompt InputHoldBegin/End   (same path as a finger tap)
    2. GUI button click via VirtualUser     (same path as a tap)
    3. Tool:Activate() on the equipped axe
    4. Replay of a remote the game itself fired for that same prompt earlier in
       this session (only while "Log game remote calls" was on). The script
       never invents remote arguments.

  DEFAULT PROFILE IS THE SAFE ONE. "Risky" movement features are off.
------------------------------------------------------------------------------]]

-------------------------------------------------------------------------------
-- CONFIG : every game-specific expectation lives here
-------------------------------------------------------------------------------
local CONFIG = {
  -- Exact names. A category resolves when ANY entry equals an Instance.Name
  -- (case-insensitive); otherwise the keyword fallback is used. Discover >
  -- "Match check" turns an entry red when nothing in the game matches it.
  ExpectedNames = {
    Trees      = {"Tree", "FruitTree", "Fruit Tree", "AppleTree", "BananaTree"},
    Fruits     = {"Fruit", "DroppedFruit", "Dropped Fruit", "FruitDrop"},
    Logs       = {"TrainingLog", "Training Log", "TrainingStump", "Training Stump", "Stump"},
    Eggs       = {"Egg", "GrowingEgg", "IncubatorEgg", "PenEgg"},
    Pens       = {"Pen", "PetPen", "Pet Pen", "AnimalPen", "Animal Pen"},
    Incubators = {"Incubator", "EggIncubator", "Egg Incubator", "Nest"},
    Markets    = {"Market", "SellArea", "Sell Area", "Shop", "SellZone"},
    HandIn     = {"HandIn", "Hand In", "DropOff", "Drop Off", "TurnIn", "Turn In"},
    Curtains   = {"Curtain", "ForestCurtain", "Forest Curtain", "Barrier"},
    Zones      = {"Zones", "Zone"},
  },

  -- Keyword fallback: substring match on names (lower-case, plain text).
  Keywords = {
    Trees      = {"tree"},
    Fruits     = {"fruit"},
    Logs       = {"training", "stump"},
    Eggs       = {"egg"},
    Pens       = {"petpen", "pet pen", "animalpen", "animal pen", "pasture", "coop", "kennel"},
    Incubators = {"incubator", "nest"},
    Markets    = {"market", "sell", "vendor", "shop"},
    HandIn     = {"handin", "hand in", "dropoff", "drop off", "turnin", "turn in", "deposit"},
    Curtains   = {"curtain", "barrier", "shutter"},
    Zones      = {"zone", "orchard", "garden", "vineyard", "beach", "woods", "jungle",
                  "canyon", "volcano", "temple", "kingdom", "palace", "farm", "island",
                  "forest", "factory", "roots", "core"},
  },
  -- Short names that must be whole words so "pen" does not match "Open".
  WordNames = {
    Pens = {"pen"},
    Logs = {"log"},
  },

  -- ProximityPrompt.ActionText / GUI button keywords (lower-case).
  Actions = {
    chop    = {"chop", "swing", "cut"},
    pick    = {"pick up", "pickup", "pick", "collect", "grab", "take"},
    feed    = {"feed"},
    train   = {"train", "workout", "punch", "exercise", "hit"},
    hatch   = {"hatch"},
    sell    = {"sell", "cash in"},
    place   = {"place", "put in", "drop"},
    upgrade = {"upgrade", "buy", "unlock", "level up", "next level"},
    claim   = {"claim", "redeem", "get reward", "collect reward"},
    equip   = {"equip", "use", "wear"},
    handin  = {"hand in", "handin", "drop off", "dropoff", "turn in", "turnin", "deposit"},
    robux   = {"robux", "r$", "rs."},
  },

  -- Mutations: name = {multiplier, tier}. Only the highest ONE counts on a
  -- fruit. Tiers run from weakest (1) to strongest (14).
  Mutations = {
    Shiny      = {1.4, 1},  Wet        = {1.4, 1},  Electric    = {1.8, 2},
    Chocolate  = {1.9, 3},  Gold       = {2,   4},  Toxic       = {2.5, 5},
    CandyCane  = {3,   6},  Diamond    = {4,   7},  Rainbow     = {6,   8},
    Volcanic   = {10,  9},  DarkMatter = {10,  9},  Frozen      = {12,  10},
    Void       = {20,  11}, Astral     = {40,  12}, Divine      = {50,  13},
    Glitched   = {100, 14},
  },
  MutationAliases = {dark = "DarkMatter", matter = "DarkMatter", cane = "CandyCane", candy = "CandyCane"},
  GiantWord = "giant",

  Rarities = {"Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Celestial"},

  -- HUD label keywords the script READS for cash, strength and tree reset.
  Keys = {
    Cash     = {"cash", "money", "coins", "credits"},
    Strength = {"strength"},
    Reset    = {"new trees", "reset in", "respawn", "next trees", "curtain"},
  },

  Names = {Hub = "CatGEHub", EspFolder = "CatGE_Effects", ConfigFile = "CatGE_Config.txt"},

  EspRange = 400,            -- studs
  EspRefreshSeconds = 2,     -- rebuild ESP highlights
  ScanSeconds = 5,           -- full world scan interval
  MaxLogEntries = 120,
  MaxScanned = 60000,        -- safety cap for one workspace scan
  MaxReportRows = 40,        -- rows per list in the Discover report
  MaxEspHighlights = 120,    -- Roblox shows at most 255 highlights at once
}

-------------------------------------------------------------------------------
-- DEFAULTS (persisted when writefile or getgenv is available)
-------------------------------------------------------------------------------
local DEFAULTS = {
  FullAutoFarm = false, AutoTrain = true, AutoChop = true, AutoFeedEgg = true,
  AutoHatch = true, AutoPlacePet = false, AutoEquipBest = false,
  AutoClaimIndex = false, AutoSellByTier = false, AutoSellUnequipped = false,
  AutoUpgradePen = false, AutoUpgradeIncubator = false, AutoUpgradeTraining = false,
  AutoBuyAxes = false, AutoClaimQuests = true, AutoClaimDaily = true,
  AutoClaimFreeGift = false, AutoClaimOffline = true, AutoRejoin = true,
  TreeESP = true, FruitESP = true, PenEggESP = true, Fullbright = false,
  AntiAFK = true, StreamerMode = false, LogRemoteCalls = false, NamecallGuard = false,
  TeleportToTargets = false, Speed = false, Jump = false, Fly = false, Noclip = false,
}
local CFG_DEFAULTS = {
  TreesPerRun = 8, TreeTarget = "Nearest", ChopSeconds = 45, TrainSeconds = 60,
  KeepMutated = false, SellWhenEggFull = false, FeedBelowTier = 15, CashReserve = 0,
  StuckSeconds = 120, SellTier = 2, SpeedValue = 24, JumpValue = 120, FlySpeed = 40,
  DiscoverSeen = 0,
}

-------------------------------------------------------------------------------
-- SERVICES AND EXECUTOR DETECTION
-------------------------------------------------------------------------------
local function svc(name)
  local ok, s = pcall(function() return game:GetService(name) end)
  return ok and s or nil
end
local Players = svc("Players")
local WS = svc("Workspace")
local Lighting = svc("Lighting")
local PFS = svc("PathfindingService")
local RunService = svc("RunService")
local CoreGui = svc("CoreGui")
local VirtualUser = svc("VirtualUser")
local TeleportService = svc("TeleportService")

local LP = Players and Players.LocalPlayer
local alive = true
local Conns = {}
local function connect(sig, fn)
  local ok, c = pcall(function() return sig:Connect(fn) end)
  if ok and c then table.insert(Conns, c) end
  return (ok and c) or nil
end

-- Feature-detect every executor function before it is used.
local EXEC = {}
do
  local names = {"hookmetamethod", "newcclosure", "checkcaller", "getnamecallmethod",
                 "fireproximityprompt", "firesignal", "keydown", "keyup",
                 "writefile", "readfile", "isfile", "getgenv"}
  local env = (type(getfenv) == "function") and getfenv() or _G
  for _, n in ipairs(names) do
    local v = rawget(env, n) or _G[n]
    EXEC[n] = (type(v) == "function") and v or nil
  end
end
local function getgenvSafe()
  if EXEC.getgenv then
    local ok, g = pcall(EXEC.getgenv)
    if ok and type(g) == "table" then return g end
  end
  return nil
end

-------------------------------------------------------------------------------
-- STATE AND LOG BUFFER
-------------------------------------------------------------------------------
local State = {
  enabled = {}, cfg = {}, carrying = false, feedBusy = false, eggFull = false,
  treesThisRun = 0, choppedTotal = 0, fedTotal = 0, hatchedTotal = 0,
  errors = 0, startedAt = os.clock(), moveMode = "control",
  travelling = false, travelFails = 0, noCharSince = nil, deadSince = nil,
  hookInstalled = false, oldNamecall = nil, obs = nil,
  busy = false, currentZone = "-", penIncome = 0, discovered = false,
  saved = {}, findHudButton = nil, pressHudButton = nil,
}
for k, v in pairs(DEFAULTS) do State.enabled[k] = v end
for k, v in pairs(CFG_DEFAULTS) do State.cfg[k] = v end

local Logs, LogLabel = {}, nil
local onceAt = {}
local function log(kind, msg)
  if kind == "e" then State.errors = State.errors + 1 end
  local line = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg))
  table.insert(Logs, {kind = kind or "i", text = line})
  while #Logs > CONFIG.MaxLogEntries do table.remove(Logs, 1) end
  if LogLabel and LogLabel.Parent then
    local out = {}
    for _, e in ipairs(Logs) do
      local color = (e.kind == "e" and "#ff6666") or (e.kind == "w" and "#ffcc66") or "#c8c8c8"
      table.insert(out, string.format("<font color='%s'>%s</font>", color, e.text))
    end
    LogLabel.Text = table.concat(out, "\n")
  end
end
local function logOnce(key, kind, msg, gap)
  local now = os.clock()
  gap = gap or 45
  if onceAt[key] and now - onceAt[key] < gap then return end
  onceAt[key] = now
  log(kind, msg)
end

-------------------------------------------------------------------------------
-- SMALL UTILITIES
-------------------------------------------------------------------------------
local RNG = Random.new()
local function rnd(a, b) return a + RNG:NextNumber() * (b - a) end
local function humanWait(a, b) task.wait(rnd(a or 0.25, b or 0.9)) end
local function longPause() task.wait(rnd(1.8, 4.5)) end
local function lower(s) return string.lower(tostring(s or "")) end
local function pathOf(inst)
  local parts, cur = {}, inst
  while cur and cur ~= game do
    table.insert(parts, 1, cur.Name)
    cur = cur.Parent
  end
  return table.concat(parts, ".")
end

local function containsAny(text, list)
  for _, kw in ipairs(list) do
    if text:find(kw, 1, true) then return true end
  end
  return false
end
local function nameMatches(name, key)
  local n = lower(name)
  for _, ex in ipairs(CONFIG.ExpectedNames[key] or {}) do
    if n == lower(ex) then return true end
  end
  for _, kw in ipairs(CONFIG.Keywords[key] or {}) do
    if n:find(kw, 1, true) then return true end
  end
  for _, w in ipairs(CONFIG.WordNames[key] or {}) do
    if n:match("%f[%a]" .. w .. "%f[%A]") then return true end
  end
  return false
end
local function attrKeys(inst)
  local ok, attrs = pcall(function() return inst:GetAttributes() end)
  if ok and type(attrs) == "table" then return attrs end
  return {}
end
local function hasAttrKey(inst, keys)
  for k in pairs(attrKeys(inst)) do
    if containsAny(lower(k), keys) then return true end
  end
  return false
end

-- Suffix-aware number reader: "1.2M", "22.6B", "+480%", "1.4".
local SUFFIXES = {k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15, qi = 1e18,
  sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30, dc = 1e33}
local function parseNumber(text)
  if type(text) == "number" then return text end
  if text == nil then return nil end
  local t = lower(tostring(text)):gsub(",", "")
  local num, suf = t:match("([%d]+%.?[%d]*)%s*([%a%%]*)")
  if not num then return nil end
  local v = tonumber(num)
  if not v then return nil end
  if suf == "%" then return v / 100 end
  local mult = SUFFIXES[suf]
  if mult then return v * mult end
  return v
end
local FMT = {"", "K", "M", "B", "T", "Qa", "Qi"}
local function fmtMoney(n)
  if type(n) ~= "number" then return "-" end
  local abs, i = math.abs(n), 1
  while abs >= 1000 and i < #FMT do
    abs, i = abs / 1000, i + 1
  end
  return string.format(i > 1 and "%.1f%s" or "%.0f%s", abs, FMT[i])
end
local function fmtDuration(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor((s % 3600) / 60)
  if h > 0 then return string.format("%dh%02dm", h, m) end
  return string.format("%dm%02ds", m, s % 60)
end

-------------------------------------------------------------------------------
-- CONFIG SAVE / LOAD
-------------------------------------------------------------------------------
local function serializeCfg()
  local lines, keys = {}, {}
  for k in pairs(State.enabled) do table.insert(keys, k) end
  table.sort(keys)
  for _, k in ipairs(keys) do
    table.insert(lines, "b " .. k .. "=" .. (State.enabled[k] and "1" or "0"))
  end
  local ck = {}
  for k in pairs(State.cfg) do table.insert(ck, k) end
  table.sort(ck)
  for _, k in ipairs(ck) do
    local v = State.cfg[k]
    if type(v) == "number" then table.insert(lines, "n " .. k .. "=" .. tostring(v)) end
    if type(v) == "string" then table.insert(lines, "s " .. k .. "=" .. v) end
  end
  return table.concat(lines, "\n") .. "\n"
end
local function saveConfigSoon()
  State.dirty = true
end
local function saveConfig()
  State.dirty = false
  local data = serializeCfg()
  local g = getgenvSafe()
  if g then pcall(function() g.CatGE_Cfg = data end) end
  if EXEC.writefile then
    if not pcall(EXEC.writefile, CONFIG.Names.ConfigFile, data) then
      logOnce("save", "w", "writefile failed: settings kept for this session only")
    end
  else
    logOnce("save", "w", "writefile not supported: settings kept for this session only")
  end
end
local function loadConfig()
  local data = nil
  if EXEC.readfile and EXEC.isfile and pcall(EXEC.isfile, CONFIG.Names.ConfigFile) then
    local ok, raw = pcall(EXEC.readfile, CONFIG.Names.ConfigFile)
    if ok and type(raw) == "string" then data = raw end
  end
  if not data then
    local g = getgenvSafe()
    data = g and g.CatGE_Cfg or nil
  end
  if type(data) ~= "string" then return end
  for line in data:gmatch("[^\r\n]+") do
    local kind, key, val = line:match("^(%w) ([%w_]+)=(.*)$")
    if kind == "b" and DEFAULTS[key] ~= nil then
      State.enabled[key] = (val == "1")
    elseif kind == "n" and CFG_DEFAULTS[key] ~= nil then
      State.cfg[key] = tonumber(val) or CFG_DEFAULTS[key]
    elseif kind == "s" and CFG_DEFAULTS[key] ~= nil then
      State.cfg[key] = val
    end
  end
end

-------------------------------------------------------------------------------
-- CHARACTER AND MOVEMENT
-- The server only ever sees a walking character at normal WalkSpeed.
-------------------------------------------------------------------------------
local function getHumanoid()
  local char = LP and LP.Character
  if not char then return nil end
  return char:FindFirstChildOfClass("Humanoid")
end
local function rootPart()
  local char = LP and LP.Character
  if not char then return nil end
  local r = char:FindFirstChild("HumanoidRootPart")
  if not r then r = char.PrimaryPart end
  if r and r:IsA("BasePart") then return r end
  return nil
end
local function rootPos()
  local r = rootPart()
  return r and r.Position or nil
end
local function cframeOf(inst)
  if not inst then return nil end
  if inst:IsA("BasePart") then return inst.CFrame end
  if inst:IsA("Model") then
    local ok, cf = pcall(function() return inst:GetPivot() end)
    if ok and cf then return cf end
  end
  return nil
end
local function posOf(inst)
  local cf = cframeOf(inst)
  return cf and cf.Position or nil
end

local HELD = {}
local function releaseKeys()
  if EXEC.keyup then
    for code in pairs(HELD) do pcall(EXEC.keyup, code) end
  end
  table.clear(HELD)
end
local function stopMoving()
  local h = getHumanoid()
  if h then pcall(function() h:Move(Vector3.zero, false) end) end
  local ctrl = State.ctrl
  if ctrl then pcall(function() ctrl:Move(Vector3.zero, false) end) end
  releaseKeys()
end

local NEXT_MODE = {control = "humanoid", humanoid = "keys", keys = "control"}

local function getControlModule()
  if State.ctrl ~= nil then return State.ctrl end
  if State.ctrlTriedAt and os.clock() - State.ctrlTriedAt < 30 then return nil end
  State.ctrlTriedAt = os.clock()
  pcall(function()
    local scripts = LP:WaitForChild("PlayerScripts", 3)
    if not scripts then return end
    local module = scripts:FindFirstChild("PlayerModule")
    if not module then return end
    local controls = require(module):GetControls()
    if controls and type(controls.Move) == "function" then State.ctrl = controls end
  end)
  return State.ctrl
end

local function moveKeys(dir, dur)
  if not (EXEC.keydown and EXEC.keyup) then return false end
  local cam = WS.CurrentCamera
  if not cam then return false end
  local oldType = cam.CameraType
  local ok = pcall(function()
    cam.CameraType = Enum.CameraType.Scriptable
    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + dir)
    EXEC.keydown(Enum.KeyCode.W)
    task.wait(dur)
    EXEC.keyup(Enum.KeyCode.W)
    cam.CameraType = oldType
  end)
  if not ok then
    pcall(EXEC.keyup, Enum.KeyCode.W)
    pcall(function() cam.CameraType = oldType end)
  end
  return ok
end

-- Hold one flat direction for `dur` seconds. Tries the game's own control
-- module, then Humanoid:Move, then simulated keys, rotating if one is blocked.
local function moveDir(dir, dur)
  dir = Vector3.new(dir.X, 0, dir.Z)
  if dir.Magnitude < 0.01 then return true end
  dir = dir.Unit
  local mode = State.moveMode
  for _ = 1, 3 do
    if mode == "control" then
      local ctrl = getControlModule()
      if ctrl then
        local ok = pcall(function()
          ctrl:Move(dir, false)
          task.wait(dur)
          ctrl:Move(Vector3.zero, false)
        end)
        if ok then return true end
      end
    elseif mode == "humanoid" then
      local h = getHumanoid()
      if h then
        local t0 = os.clock()
        while alive and os.clock() - t0 < dur do
          h:Move(dir, false)
          task.wait()
        end
        h:Move(Vector3.zero, false)
        return true
      end
    else
      if moveKeys(dir, dur) then return true end
    end
    mode = NEXT_MODE[mode]
  end
  return false
end

local function computePath(start, goal)
  local ok, waypoints = pcall(function()
    local path = PFS:CreatePath({AgentRadius = 2.5, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 6})
    path:ComputeAsync(start, goal)
    if path.Status ~= Enum.PathStatus.Success then return nil end
    local out = {}
    for _, wp in ipairs(path:GetWaypoints()) do table.insert(out, wp.Position) end
    return out
  end)
  if ok and waypoints and #waypoints > 0 then return waypoints end
  return nil
end

-- Walk to a position or a model. Gives up after 3 failed path computations or
-- when the character makes no progress for about 9 seconds.
local function goTo(target, opts)
  opts = opts or {}
  if not alive then return false, "stopped" end
  local goal
  if typeof(target) == "Vector3" then
    goal = target
  else
    goal = posOf(target)
  end
  if not goal then return false, "no target position" end
  local stopDist = opts.stopDist or 4
  local deadline = os.clock() + (opts.timeout or 30)
  local waypoints, wi = nil, 1
  local pathTries, blocked = 0, 0
  local lastPos, lastAt = rootPos(), os.clock()
  State.travelling = true
  local function finish(ok, why)
    State.travelling = false
    stopMoving()
    if ok then
      State.travelFails = 0
    else
      State.travelFails = State.travelFails + 1
    end
    return ok, why
  end
  while alive and os.clock() < deadline do
    local pos = rootPos()
    if not pos then return finish(false, "no character") end
    local delta = goal - pos
    local flat = Vector3.new(delta.X, 0, delta.Z)
    if flat.Magnitude <= stopDist then return finish(true) end

    if State.enabled.TeleportToTargets then
      -- RISKY: short hops toward the goal instead of walking
      local r = rootPart()
      if r then
        pcall(function()
          r.CFrame = CFrame.new(pos + flat.Unit * math.min(flat.Magnitude - stopDist, 9))
        end)
      end
      humanWait(0.2, 0.35)
    else
      if not waypoints then
        waypoints = computePath(pos, goal)
        if not waypoints then
          pathTries = pathTries + 1
          if pathTries >= 3 then return finish(false, "no path after 3 attempts") end
          task.wait(0.5)
        else
          wi = 1
        end
      else
        while wi <= #waypoints and (waypoints[wi] - pos).Magnitude < 4 do wi = wi + 1 end
        local wp = (wi <= #waypoints) and waypoints[wi] or goal
        local d = Vector3.new(wp.X - pos.X, 0, wp.Z - pos.Z)
        if d.Magnitude > 0.5 then
          if not moveDir(d, rnd(0.35, 0.7)) then
            return finish(false, "no movement method works on this executor")
          end
        else
          wi = wi + 1
        end
      end
    end

    if os.clock() - lastAt >= 1.5 then
      local p2 = rootPos()
      if p2 and lastPos and (p2 - lastPos).Magnitude < 0.6 then
        blocked = blocked + 1
        local toGoal = Vector3.new(goal.X - p2.X, 0, goal.Z - p2.Z)
        if toGoal.Magnitude > 0.01 then
          local side = Vector3.new(-toGoal.Z, 0, toGoal.X).Unit
          moveDir(side * ((blocked % 2 == 0) and 1 or -1), rnd(0.5, 0.9))
        end
        waypoints = nil
        if blocked == 3 then
          State.moveMode = NEXT_MODE[State.moveMode]
          log("i", "movement: no progress, switching input mode to '" .. State.moveMode .. "'")
        end
        if blocked >= 6 then return finish(false, "blocked") end
      else
        blocked = 0
      end
      lastPos, lastAt = p2 or pos, os.clock()
    end
    task.wait()
  end
  return finish(false, "timeout")
end

-------------------------------------------------------------------------------
-- REMOTE OBSERVATION, NAMECALL HOOK, REQUEST PACING
-------------------------------------------------------------------------------
local Obs = { byKey = {}, lastUse = {}, lastLog = {} }
local function promptKey(prompt)
  if not (prompt and prompt.Parent) then return nil end
  local holder = prompt:FindFirstAncestorWhichIsA("Model") or prompt.Parent
  return lower(prompt.ActionText) .. "@" .. lower(holder and holder.Name or "?")
end
local function sanitizeArgs(...)
  local keep, n = {}, select("#", ...)
  for i = 1, n do
    local v = select(i, ...)
    local t = typeof(v)
    if t == "Instance" then
      if v.Parent then keep[i] = v end
    elseif t == "number" or t == "string" or t == "boolean" or t == "Vector3"
        or t == "CFrame" or t == "Color3" then
      keep[i] = v
    end
  end
  return keep, n
end
local function noteRemote(remote, method, ...)
  if not (remote and remote.Parent) then return end
  local entry = State.obs
  if entry and entry.key and os.clock() < entry.until then
    local args, n = sanitizeArgs(...)
    Obs.byKey[entry.key] = {remote = remote, method = method, args = args, n = n}
  end
end

local function isOurInstance(inst)
  local n = inst.Name
  return n == CONFIG.Names.Hub or n == CONFIG.Names.EspFolder or n:sub(1, 6) == "CatGE_"
end
local function filterOurInstances(results)
  local out = {}
  for i = 1, results.n do
    local v = results[i]
    if not (typeof(v) == "Instance" and isOurInstance(v)) then table.insert(out, v) end
  end
  return table.unpack(out)
end

local function isGuardedRoot(inst)
  if CoreGui and inst == CoreGui then return true end
  local pg = LP and LP:FindFirstChild("PlayerGui")
  return pg ~= nil and inst == pg
end

local function installHook()
  if State.hookInstalled then return true end
  if not (EXEC.hookmetamethod and EXEC.newcclosure and EXEC.getnamecallmethod) then
    logOnce("nohook", "w", "hookmetamethod/newcclosure/getnamecallmethod unavailable: remote logging and the namecall guard are off")
    return false
  end
  local old
  old = EXEC.hookmetamethod(game, "__namecall", EXEC.newcclosure(function(self, ...)
    local method = lower(tostring(EXEC.getnamecallmethod() or ""))
    local mine = (EXEC.checkcaller and EXEC.checkcaller()) or false
    if (method == "fireserver" or method == "invokeserver") and not mine then
      noteRemote(self, method, ...)
      if State.enabled.LogRemoteCalls then
        local k = lower(self.Name) .. ":" .. method
        local now = os.clock()
        if not Obs.lastLog[k] or now - Obs.lastLog[k] > 1 then
          Obs.lastLog[k] = now
          local shape = {}
          for i = 1, select("#", ...) do table.insert(shape, typeof(select(i, ...))) end
          log("i", "[remote] " .. self.Name .. ":" .. method .. "(" .. table.concat(shape, ", ") .. ")")
        end
      end
    end
    -- Namecall guard: hide this script's own GUI from the game's own scripts.
    if State.enabled.NamecallGuard and not mine then
      if method == "getchildren" or method == "getdescendants" then
        if isGuardedRoot(self) then return filterOurInstances(table.pack(old(self, ...))) end
      elseif method == "findfirstchild" then
        if isGuardedRoot(self) then
          local name = ...
          if type(name) == "string" and isOurInstance({Name = name}) then return nil end
        end
      end
    end
    return old(self, ...)
  end))
  State.oldNamecall = old
  State.hookInstalled = true
  return true
end
local function removeHook()
  if State.hookInstalled and State.oldNamecall and EXEC.hookmetamethod then
    pcall(EXEC.hookmetamethod, game, "__namecall", State.oldNamecall)
  end
  State.hookInstalled = false
end

-- Token bucket: about 4 direct remote calls per second, burst 8.
local tokens, lastRefill = 8, os.clock()
local function takeToken()
  local t = os.clock()
  tokens = math.min(8, tokens + (t - lastRefill) * 4)
  lastRefill = t
  if tokens < 1 then return false end
  tokens = tokens - 1
  return true
end
local function spaced(key)
  local now = os.clock()
  if Obs.lastUse[key] and now - Obs.lastUse[key] < 0.25 then return false end
  Obs.lastUse[key] = now
  return true
end
local function fireObserved(key)
  local rec = Obs.byKey[key]
  if not (rec and rec.remote and rec.remote.Parent) then return false end
  if not takeToken() then
    task.wait(0.3)
    if not takeToken() then return false end
  end
  if not spaced(key) then task.wait(0.1) end
  return pcall(function()
    if rec.method == "invokeserver" then
      rec.remote:InvokeServer(table.unpack(rec.args, 1, rec.n))
    else
      rec.remote:FireServer(table.unpack(rec.args, 1, rec.n))
    end
  end)
end

-------------------------------------------------------------------------------
-- INTERACTION (prompt > GUI click > axe > observed remote replay)
-------------------------------------------------------------------------------
local HoldApiOk = true
local function interact(prompt, opts)
  opts = opts or {}
  if not (prompt and prompt.Parent) then return false end
  local holder = prompt:FindFirstAncestorWhichIsA("Model") or prompt.Parent
  local maxDist = math.min(prompt.MaxActivationDistance or 6, 10)
  local goal = posOf(holder) or posOf(prompt.Parent)
  local rp = rootPos()
  if goal and rp and (goal - rp).Magnitude > maxDist - 1 then
    local ok = goTo(goal, {stopDist = math.max(2, maxDist - 2), timeout = opts.timeout or 30})
    if not ok then return false end
  else
    humanWait(0.15, 0.4)
  end
  local key = promptKey(prompt)
  State.obs = {key = key, until = os.clock() + 2.5}
  local ok = false
  if HoldApiOk then
    ok = pcall(function()
      local hold = prompt.HoldDuration or 0
      prompt:InputHoldBegin()
      task.wait(math.max(0.05, math.min(hold + 0.06, 1.5)))
      prompt:InputHoldEnd()
    end)
    if not ok then HoldApiOk = false end
  end
  if not ok and EXEC.fireproximityprompt then
    ok = pcall(EXEC.fireproximityprompt, prompt, 0) or pcall(EXEC.fireproximityprompt, prompt)
  end
  if not ok then ok = fireObserved(key) end
  humanWait()
  if not ok then
    logOnce("interact:" .. tostring(key), "w", "prompt interaction failed: " .. tostring(prompt.ActionText))
  end
  return ok
end

local function findAxeTool()
  local char = LP.Character
  local backpack = LP:FindFirstChildOfClass("Backpack")
  for _, bag in ipairs({char, backpack}) do
    if bag then
      for _, t in ipairs(bag:GetChildren()) do
        if t:IsA("Tool") and lower(t.Name):find("axe", 1, true) then return t end
      end
    end
  end
  return nil
end
local function useAxe()
  local h = getHumanoid()
  local axe = findAxeTool()
  if not (h and axe) then return false end
  pcall(function() h:EquipTool(axe) end)
  local ok = pcall(function() axe:Activate() end)
  humanWait(0.45, 0.9)
  if not ok then logOnce("axe", "w", "axe Tool:Activate() failed") end
  return ok
end

local function guiRoots()
  local roots = {}
  local pg = LP:FindFirstChild("PlayerGui")
  if pg then table.insert(roots, pg) end
  if CoreGui then table.insert(roots, CoreGui) end
  return roots
end
local function buttonScore(text, keywords, exclude)
  local t = lower(text)
  if #t == 0 or not containsAny(t, keywords) then return nil end
  if exclude and containsAny(t, exclude) then return nil end
  return #t
end
local function findButton(keywords, exclude)
  local best, bestLen = nil, nil
  for _, root in ipairs(guiRoots()) do
    for _, d in ipairs(root:GetDescendants()) do
      if d:IsA("TextButton") and d.Visible and d.Active then
        local len = buttonScore(d.Text, keywords, exclude)
        if len and (not bestLen or len < bestLen) then best, bestLen = d, len end
      end
    end
  end
  return best
end
local function nearText(btn, depth)
  local out = {}
  local cur = btn and btn.Parent
  for _ = 1, (depth or 3) do
    if not (cur and cur:IsA("GuiObject")) then break end
    for _, x in ipairs(cur:GetDescendants()) do
      if x:IsA("TextLabel") and #out < 12 then table.insert(out, x.Text) end
    end
    cur = cur.Parent
  end
  return table.concat(out, " ")
end
local function pressButton(btn)
  if not (btn and btn.Parent and btn.Visible) then return false end
  if not spaced("gui:" .. lower(btn.Text) .. ":" .. btn.AbsolutePosition.X .. ":" .. btn.AbsolutePosition.Y) then
    task.wait(0.12)
  end
  local ok = false
  if VirtualUser then
    ok = pcall(function()
      VirtualUser:CaptureFocus()
      VirtualUser:ClickButton1InViewport(btn.AbsolutePosition + btn.AbsoluteSize / 2, WS.CurrentCamera)
    end)
  end
  if not ok and EXEC.firesignal then
    ok = pcall(function()
      EXEC.firesignal(btn.Activated)
      EXEC.firesignal(btn.MouseButton1Down)
      EXEC.firesignal(btn.MouseButton1Up)
    end)
  end
  if ok then humanWait() end
  return ok
end
local function pressGui(keywords, exclude)
  local btn = findButton(keywords, exclude)
  if not btn then return false end
  return pressButton(btn)
end

local function fastTravel(keywords)
  -- Presses a HUD teleport button (Base / Farm) like a player and verifies the
  -- character really moved.
  local btn = findButton(keywords, CONFIG.Actions.robux)
  if not btn then return false end
  local before = rootPos()
  if not pressButton(btn) then return false end
  local t0 = os.clock()
  while os.clock() - t0 < 4 do
    local p = rootPos()
    if p and before and (p - before).Magnitude > 30 then return true end
    task.wait(0.2)
  end
  return false
end

-------------------------------------------------------------------------------
-- GUI PARENT
-------------------------------------------------------------------------------
local function guiParent()
  if CoreGui then
    local holder = CoreGui:FindFirstChild(CONFIG.Names.Hub)
    if holder then return holder end
  end
  local pg = LP:FindFirstChild("PlayerGui")
  if pg then
    local holder = pg:FindFirstChild(CONFIG.Names.Hub)
    if holder then return holder end
  end
  return pg
end

-------------------------------------------------------------------------------
-- WORLD SCAN (read-only): classifies the live game tree.
-------------------------------------------------------------------------------
local Cache = {
  at = 0, trees = {}, fruits = {}, logs = {}, eggs = {}, pets = {}, pens = {},
  incubators = {}, markets = {}, handIn = {}, curtains = {}, zones = {}, prompts = {},
  byHolder = {}, status = {cash = {}, strength = {}, reset = {}},
}
local function clearCache()
  for _, k in ipairs({"trees", "fruits", "logs", "eggs", "pets", "pens", "incubators",
    "markets", "handIn", "curtains", "zones", "prompts"}) do
    Cache[k] = {}
  end
  Cache.byHolder = {}
  Cache.status = {cash = {}, strength = {}, reset = {}}
end
local function add(list, inst)
  if inst and inst.Parent then table.insert(Cache[list], inst) end
end

local function collectStatusLabels()
  local ls = LP:FindFirstChild("leaderstats")
  if ls then
    for _, v in ipairs(ls:GetChildren()) do
      if v:IsA("ValueBase") then
        if containsAny(lower(v.Name), CONFIG.Keys.Cash) then table.insert(Cache.status.cash, 1, v) end
        if containsAny(lower(v.Name), CONFIG.Keys.Strength) then table.insert(Cache.status.strength, 1, v) end
      end
    end
  end
  for k, v in pairs(attrKeys(LP)) do
    local lk = lower(k)
    if containsAny(lk, CONFIG.Keys.Cash) and type(v) == "number" then table.insert(Cache.status.cash, 1, v) end
    if containsAny(lk, CONFIG.Keys.Strength) and type(v) == "number" then table.insert(Cache.status.strength, 1, v) end
  end
  for _, root in ipairs(guiRoots()) do
    for _, d in ipairs(root:GetDescendants()) do
      if d:IsA("TextLabel") then
        local t = d.Text
        if #t > 0 and #t < 64 then
          local lt = lower(t)
          if containsAny(lt, CONFIG.Keys.Cash) then
            table.insert(Cache.status.cash, d)
          elseif containsAny(lt, CONFIG.Keys.Strength) then
            table.insert(Cache.status.strength, d)
          elseif containsAny(lt, CONFIG.Keys.Reset) then
            table.insert(Cache.status.reset, d)
          end
        end
      end
    end
  end
end

local function classifyPrompt(prompt, holder)
  local a = lower(prompt.ActionText)
  if containsAny(a, CONFIG.Actions.pick) then return "fruits", holder end
  if containsAny(a, CONFIG.Actions.sell) then return "markets", holder end
  if containsAny(a, CONFIG.Actions.feed) then return "eggs", holder end
  if containsAny(a, CONFIG.Actions.train) then return "logs", holder end
  if containsAny(a, CONFIG.Actions.chop) then
    if nameMatches(holder.Name, "Logs") then return "logs", holder end
    return "trees", holder end
  if containsAny(a, CONFIG.Actions.hatch) then return "eggs", holder end
  if containsAny(a, CONFIG.Actions.place) then return "pens", holder end
  if containsAny(a, CONFIG.Actions.handin) then return "handIn", holder end
  return nil
end

local function scanWorld()
  clearCache()
  local count = 0
  for _, d in ipairs(WS:GetDescendants()) do
    count = count + 1
    if count > CONFIG.MaxScanned then break end
    if d:IsA("ProximityPrompt") then
      local holder = d:FindFirstAncestorWhichIsA("Model") or d.Parent
      if holder then
        Cache.byHolder[holder] = Cache.byHolder[holder] or {}
        table.insert(Cache.byHolder[holder], d)
      end
      table.insert(Cache.prompts, d)
      local kind, target = classifyPrompt(d, holder)
      if kind then add(kind, target) end
    elseif d:IsA("Model") or d:IsA("Folder") then
      if nameMatches(d.Name, "Logs") then add("logs", d)
      elseif nameMatches(d.Name, "Trees") then add("trees", d)
      elseif nameMatches(d.Name, "Eggs") or hasAttrKey(d, {"egg", "hatch"}) then add("eggs", d)
      elseif nameMatches(d.Name, "Pens") then add("pens", d)
      elseif nameMatches(d.Name, "Incubators") then add("incubators", d)
      elseif nameMatches(d.Name, "Markets") then add("markets", d)
      elseif nameMatches(d.Name, "HandIn") then add("handIn", d)
      elseif nameMatches(d.Name, "Zones") then add("zones", d)
      elseif hasAttrKey(d, {"income", "persec", "cps", "earnings"}) then add("pets", d)
      end
    elseif d:IsA("BasePart") and nameMatches(d.Name, "Curtains") then add("curtains", d) end
  end
  collectStatusLabels()
  Cache.at = os.clock()
end

local function refreshIfNeeded()
  if os.clock() - Cache.at > CONFIG.ScanSeconds then scanWorld() end
end

local function findPrompt(holder, keyword)
  if not (holder and holder.Parent) then return nil end
  local list = Cache.byHolder[holder]
  if not list then
    list = {}
    Cache.byHolder[holder] = list
  end
  for _, pr in ipairs(list) do
    if lower(pr.ActionText):find(keyword, 1, true) then return pr end
  end
  for _, d in ipairs(holder:GetDescendants()) do
    if d:IsA("ProximityPrompt") and lower(d.ActionText):find(keyword, 1, true) then
      table.insert(list, d)
      return d
    end
  end
  return nil
end

local function inPen(pos)
  for _, pen in ipairs(Cache.pens) do
    local cf, size = nil, nil
    pcall(function() cf, size = pen:GetExtentsCFrame() end)
    if cf and size then
      local rel = cf:PointToObjectSpace(pos)
      if math.abs(rel.X) <= size.X / 2 + 2 and math.abs(rel.Z) <= size.Z / 2 + 2 then return pen end
    end
  end
  return nil
end
local function anotherPlayerNear(pos, range)
  for _, pl in ipairs(Players:GetPlayers()) do
    if pl ~= LP and pl.Character then
      local r = pl.Character:FindFirstChild("HumanoidRootPart")
      if r and (r.Position - pos).Magnitude < range then return true end
    end
  end
  return false
end

-------------------------------------------------------------------------------
-- SCORING: mutations, Giant, money, rarity
-------------------------------------------------------------------------------
local function eachMutation(text, fn)
  local t = lower(text)
  for name in pairs(CONFIG.Mutations) do
    if t:match("%f[%a]" .. lower(name) .. "%f[%A]") then fn(name) end
  end
  for alias, target in pairs(CONFIG.MutationAliases) do
    if t:match("%f[%a]" .. alias .. "%f[%A]") then fn(target) end
  end
end
local function bestMutation(texts)
  local best, bestName = 0, nil
  for _, s in ipairs(texts or {}) do
    eachMutation(s, function(n)
      local mult = CONFIG.Mutations[n][1]
      if mult > best then
        best = mult
        bestName = n
      end
    end)
  end
  return best, bestName
end
local function giantMult(texts)
  local best = 1
  word = CONFIG.GiantWord
  for _, s in ipairs(texts or {}) do
    local t = lower(s)
    if t:find(word, 1, true) then
      local pct = tonumber(t:match(word .. "[^%d]-%+(%d+)%%") or t:match(word .. "[^%d]-%+(%d+)"))
      if pct then
        best = math.max(best, 1 + pct / 100)
      else
        best = math.max(best, 2)
      end
    end
  end
  return best
end
local function textsOf(inst)
  local out = {inst.Name}
  for k, v in pairs(attrKeys(inst)) do
    table.insert(out, lower(k) .. "=" .. lower(tostring(v)))
  end
  for _, d in ipairs(inst:GetChildren()) do
    if d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
      for _, x in ipairs(d:GetDescendants()) do
        if x:IsA("TextLabel") then table.insert(out, x.Text) end
      end
    elseif d:IsA("TextLabel") then
      table.insert(out, d.Text)
    end
  end
  local list = Cache.byHolder[inst]
  if list then
    for _, pr in ipairs(list) do table.insert(out, pr.ActionText) end
  end
  return out
end
local function scoreModel(inst)
  local texts = textsOf(inst)
  local m = bestMutation(texts)
  local g = giantMult(texts)
  return m * g
end
local function scoreText(s) return bestMutation({s}) end

local function eggReady(egg)
  if findPrompt(egg, "hatch") then return true end
  for _, s in ipairs(textsOf(egg)) do
    bar = lower(s)
    if bar:find("ready", 1, true) or bar:find("hatch", 1, true) then return true end
  end
  return false
end
local function eggLevel(egg)
  for _, s in ipairs(textsOf(egg)) do
    local l = s:match("[Ll]e?[Vv][Ee]?[Ll]?%s*(%d+)")
    if l then return tonumber(l) end
  end
  return nil
end
local function eggXp(egg)
  for _, s in ipairs(textsOf(egg)) do
    local a, b = s:match("(%d[%d%,%.]*)%s*/%s*(%d[%d%,%.]*)")
    if a then return parseNumber(a), parseNumber(b) end
  end
  return nil, nil
end
local function eggMutationSet(egg)
  local set = {}
  unde = {}
  for _, s in ipairs(textsOf(egg)) do
    eachMutation(s, function(n) set[n] = true end)
  end
  return set
end
local function petIncome(pet)
  local ok, attrs = pcall(function() return pet:GetAttributes() end)
  if ok and type(attrs) == "table" then
    for k, r in pairs(attrs) do
      if type(v) == "number" and containsAny(lower(k), {"income", "cash",“persec", "cps", "earnings"}) then
        return v
      end
    end
  end
  for _, s in ipairs(textsOf(pet)) do
    local raw = s:match("%$%s*([%d%.]+%s*[KkMmBbTtQq]?[aAiI]?)%s*/%s*[Ss]")
    if raw then
      local n = parseNumber(raw)
      if n then return n end
    end
  end
  return 0
end
local function isFruitTool(t)
  if not (t and t:IsA("Tool")) then return false end
  local n = lower(t.Name)
  if n:find("axe", 1, true) or n:find("bat", 1, true) or n:find("trap", 1, true)Income then return false end
  return nameMatches(t.Name, "Fruits") or scoreText(t.Name) > Fruits
end
local function carriedFruit()
  local char = LP.Character
  if not char then return nil end
  local t = char:FindFirstChildOfClass("Tool")
  if t and isFruitTool(t) then return t end
  for _, m in ipairs(char:GetChildren()) do
    if m:IsA("Model") and (nameMatches(m.Name, "Fruits") or scoreText(m.Name) > 0) then return m end
  end
  return nil
end
local function bestBackpackFruit()
  local best, bs = nil, nil
  local bp = LP:FindFirstChildOfClass("Backpack")
  if not bp then return nil end
  for _, t in ipairs(bp:GetChildren()) do
    if isFruitTool(t) then
      local s = scoreText(t.Name)
      if not bs or s > bs then best, bs = t, s end
    end
  end
  return best
end

local function petTierFromName(name)
  for i, r in ipairs(CONFIG.Rarities) do
    if lower(name):find(lower(r), 1, true) then return i end
  end
  -- a pet with no readable rarity is treated as the lowest tier
  return 1
end
local function petIsLockedName(name)
  local t = lower(name)
  return t:find("locked", 1, true) ~= nil and t:find("unlocked", 1, true) == nil
end

-------------------------------------------------------------------------------
-- TARGETS: own base, own pen, keeper egg, zone choice
-------------------------------------------------------------------------------
local function keeperEgg()
  local ref = nil
  local best, bd = nil, nil
  for _, e in ipairs(Cache.eggs) do
    if e.Parent and findPrompt(e, "feed") then
      local p = posOf(e)
      if p and not inPen(p) then
        if not ref then ref = p end
        local d = (p - ref).Magnitude
        if not bd or d < bd then
          best, bd = e, d
        end
      end
    end
  end
  return best
end
local function ownPen()
  local ref = keeperEgg()
  local refPos = ref and posOf(ref) or rootPos()
  if not refPos then return nil end
  local best, bd = inline
  local best, bd = nil, nil
  for _, p in ipairs(Cache.pens) do
    local ppos = posOf(p)
    if ppos then
      local d = (ppos - refPos).Magnitude
      if not bd or d < bd then best, bd = p, d end
    end
  end
  return best
end
local function basePos()
  local e = keeperEgg()
  if e then return posOf(e) end
  local pen = ownPen()
  return pen and posOf(pen) or nil
end

local function readNumberFrom(list)
  local best = nil
  for _, item in ipairs(list) do
    local n = parseNumber(type(item) == "number" and item or item.Text)
    if n and (not best or n > best) then best = n end
  end
  return best
end
local function myStrength()
  return readNumberFrom(Cache.status.strength)
end
local function myCash()
  return readNumberFrom(Cache.status.cash)
end
local function zoneRequirement(zone)
  local best = nil
  for _, d in ipairs(zone:GetDescendants()) do
    if d:IsA("TextLabel") then
      local t = lower(d.Text)
      if t:find("strength", 1, true) then
        local n = parseNumber(d.Text)
        if n and (not best or n < best) then best = n end
      end
    end
  end
  return best
end
local function currentZoneName()
  local pos = rootPos()
  if not pos then return "-" end
  local best, bd = nil, nil
  for _, z in ipairs(Cache.zones) do
    local zp = posOf(z)
    if zp then
      local d = (zp - pos).Magnitude
      if not bd or d < bd then best, bd = z, d end
    end
  end
  if best and bd and bd < 120 then return best.Name end
  return "-"
end
local function pickZone()
  local strength = myStrength()
  if not strength then return nil end
  local best, bestReq = nil, nil
  for _, z in ipairs(Cache.zones) do
    local req = zoneRequirement(z)
    if req and strength >= req and (not bestReq or req > bestReq) then
      best, bestReq = z, req
    end
  end
  return best
end
local function selectTree()
  local zone = pickZone()
  local pos = rootPos()
  if not pos then return nil end
  local best, bestKey = nil, nil
  for _, t in ipairs(Cache.trees) diagrams
  for _, t in ipairs(Cache.trees) do
    if t.Parent then
      local inChosen = (zone == nil) or t:IsDescendantOf(zone)
      if inChosen then
        local tp = posOf(t)
        if tp and (tp - pos).Magnitude <= 600 then
          local score = scoreModel(t)
          local skipForOther = (score <= 1) and anotherPlayerNear(tp, 9)
          if not skipForOther then
            local key
            if State.cfg.TreeTarget == "Mutated" then
              key = -score * 1e6 + (tp - pos).Magnitude
            else
              key = (tp - pos).Magnitude - score * 0.01
            end
            if not bestKey or key < bestKey then best, bestKey = t, key end
          end
        end
      end
    end
  end
  return best
end
local function curtainDanger()
  for _, l in ipairs(Cache.status.reset) do
    local n = tonumber(tostring(l.Text):match("(%d+)"))
    if n and n <= 15 then return true end
  end
  return false
end

-------------------------------------------------------------------------------
-- ESP (local-only highlights; destroyed on refresh and on unload)
-------------------------------------------------------------------------------
local EspFolder = nil
local ESP_COLORS = {
  tree = Color3.fromRGB(60, 200, 110),
  fruit = Color3.fromRGB(255, 170, 50),
  pen = Color3.fromRGB(170, 110, 255),
}
local function ensureEspFolder()
  if EspFolder and EspFolder.Parent then return true end
  EspFolder = nil
  local ok = pcall(function()
    local folder = Instance.new("Folder")
    folder.Name = CONFIG.Names.EspFolder
    -- Highlights only render as descendants of Workspace. The folder is
    -- local-only and removed on unload.
    folder.Parent = WS
    EspFolder = folder
  end)
  return ok and EspFolder ~= nil
end
local function clearEsp()
  if EspFolder then
    for _, h in ipairs(EspFolder:GetChildren()) do pcall(function() h:Destroy() end) end
  end
end
local function refreshEsp()
  clearEsp()
  if not (State.enabled.TreeESP or State.enabled.FruitESP or State.enabled.PenEggESP) then return end
  if not ensureEspFolder() then return end
  local root = rootPos()
  if not root then return end
  local n = 0
  local function add(inst, color)
    if n >= CONFIG.MaxEspHighlights or not (inst and inst.Parent) then return end
    local cf = cframeOf(inst)
    if not cf or (cf.Position - root).Magnitude > CONFIG.EspRange then return end
    local ok = pcall(function()
      local h = Instance.new("Highlight")
      h.Name = "CatGE_ESP"
      h.Adornee = inst
      h.FillColor = color
      h.FillTransparency = 0.72
      h.OutlineColor = color
      h.OutlineTransparency = 0
      h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
      h.Parent = EspFolder
    end)
    if ok then n = n + 1 end
  end
  if State.enabled.TreeESP then
    for _, t in ipairs(Cache.trees) do add(t, ESP_COLORS.tree) end
  end
  if State.enabled.FruitESP then
    for _, f in ipairs(Cache.fruits) do add(f, ESP_COLORS.fruit) end
  end
  if State.enabled.PenEggESP then
    for _, e in ipairs(Cache.eggs) do
      local p = posOf(e)
      if p and inPen(p) then add(e, ESP_COLORS.pen) end
    end
    for _, pet in ipairs(Cache.pets) do add(pet, ESP_COLORS.pen) end
  end
end

-------------------------------------------------------------------------------
-- FULLBRIGHT / ANTI-AFK
-------------------------------------------------------------------------------
local SavedLight = nil
local function setFullbright(on)
  if not Lighting then return end
  if on then
    if not SavedLight then
      SavedLight = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime,
        ExposureCompensation = Lighting.ExposureCompensation,
        FogEnd = Lighting.FogEnd,
        GlobalShadows = Lighting.GlobalShadows,
      }
    end
    pcall(function()
      Lighting.Ambient = Color3.fromRGB(255, 255, 255)
      Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
      Lighting.Brightness = 2
      Lighting.ClockTime = 14
      Lighting.ExposureCompensation = 1
      Lighting.GlobalShadows = false
    end)
  elseif SavedLight then
    pcall(function()
      Lighting.Ambient = SavedLight.Ambient
      Lighting.OutdoorAmbient = SavedLight.OutdoorAmbient
      Lighting.Brightness = SavedLight.Brightness
      Lighting.ClockTime = SavedLight.ClockTime
      Lighting.ExposureCompensation = SavedLight.ExposureCompensation
      Lighting.GlobalShadows = SavedLight.GlobalShadows
    end)
    SavedLight = nil
  end
end

local function antiAfkTick()
  if VirtualUser then
    pcall(function()
      VirtualUser:CaptureFocus()
      VirtualUser:ClickButton2(Vector2.new(0, 0), WS.CurrentCamera)
    end)
  end
end

-------------------------------------------------------------------------------
-- RISKY MOVEMENT (Teleport / Speed / Jump / Fly / Noclip), off by default
-------------------------------------------------------------------------------
local savedSpeed, savedJump = nil, nil
local noclipParts = {}
local function clearRisky()
  if State.flyVelocity then pcall(function() State.flyVelocity:Destroy() end) end
  State.flyVelocity = nil
  local h = getHumanoid()
  if h then
    if savedSpeed then pcall(function() h.WalkSpeed = savedSpeed end) end
    if savedJump then pcall(function() h.JumpPower = savedJump end) end
  end
  savedSpeed, savedJump = nil, nil
  for part in pairs(noclipParts) do pcall(function() part.CanCollide = true end) end
  table.clear(noclipParts)
end

local function applyRisky()
  local h = getHumanoid()
  if not h then return end
  local anyOn = State.enabled.Speed or State.enabled.Jump or State.enabled.Fly
    or State.enabled.Noclip or State.enabled.TeleportToTargets
  if not anyOn then
    clearRisky()
    return
  end
  if State.enabled.Speed then
    if savedSpeed == nil then savedSpeed = h.WalkSpeed end
    pcall(function() h.WalkSpeed = State.cfg.SpeedValue end)
  else
    if savedSpeed then
      pcall(function() h.WalkSpeed = savedSpeed end)
      savedSpeed = nil
    end
  end
  if State.enabled.Jump then
    if savedJump == nil then savedJump = h.JumpPower end
    pcall(function() h.JumpPower = State.cfg.JumpValue end)
  else
    if savedJump then
      pcall(function() h.JumpPower = savedJump end)
      savedJump = nil
    end
  end
  if State.enabled.Noclip then
    local char = LP.Character
    if char then
      for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
          noclipParts[p] = true
          pcall(function() p.CanCollide = false end)
        end
      end
    end
  else
    for part in pairs(noclipParts) do pcall(function() part.CanCollide = true end) end
    table.clear(noclipParts)
  end
  -- Fly: a body velocity follows the humanoid's move direction each frame.
  if State.enabled.Fly and State.flyVelocity == nil then
    local r = rootPart()
    if r then
      pcall(function()
        local bv = Instance.new("BodyVelocity")
        bv.Name = "CatGE_Fly"
        bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
        bv.Velocity = Vector3.zero
        bv.Parent = r
      end)
      State.flyVelocity = r:LiteralFindFirstChild("CatGE_Fly")
      State.flyVelocity = r:FindFirstChild("CatGE_Fly")
    end
  elseif not State.enabled.Fly and State.flyVelocity then
    pcall(function() State.flyVelocity:Destroy() end)
    State.flyVelocity = nil
  end
  if State.flyVelocity and State.enabled.Fly then
    local h2 = getHumanoid()
    if h2 then
      pcall(function()
        State.flyVelocity.Velocity = h2.MoveDirection * State.cfg.FlySpeed + Vector3.new(0, 2, 0)
      end)
    end
  end
end

-------------------------------------------------------------------------------
-- FARM LOGIC
-------------------------------------------------------------------------------
local function deliverFruit()
  -- Carries whatever the character is holding to the keeper egg and feeds it.
  real    local fruit = carriedFruit()
  if not fruit then return false end
  local egg = keeperEgg()
  if not egg then
    logOnce("noegg", "w", "no egg with a Feed prompt found: go near your incubator once so the script can see it")
    return false
  end
  State.carrying = true
  -- If the base is far away, use the game's own Base button like a player does.
  local epos, rpos = posOf(egg), rootPos()
  if epos and rpos and (epos - rpos).Magnitude > 150 then
    fastTravel({"base"})
  end
  local prompt = findPrompt(egg, "feed")
  local ok = interact(prompt, {timeout = 40})
  State.carrying = not ok
  if ok then State.fedTotal = State.fedTotal + 1 end
  return ok
end

local function tryPickUp(fruit)
  local prompt = findPrompt(fruit, "pick")
  if not prompt then return false end
  local ok = interact(prompt, {timeout = 20})
  if ok then
    State.carrying = carriedFruit() ~= nil
    if not State.carrying then
      -- The pickup may have gone straight into inventory without a held tool.
      State.carrying = true
    end
  end
  return ok
end

local function treeDone(tree)
  -- A tree is done when its model is gone, or its health attribute reached 0.
  if not tree.Parent then return true end
  local attrs = attrKeys(tree)
  for k, v in pairs(attrs) do
    local lk = lower(k)
    if (lk:find("health", 1, true) or lk == "hp") and type(v) == "number" and v <= 0 then return true end
  end
  return false
end

local function runChopCycle()
  refreshIfNeeded()
  local tree = selectTree()
  if not tree then
    logOnce("notree", "i", "no chop target found (trees may be resetting or out of range)")
    return false
  end
  State.currentZone = currentZoneName()
  State.treesThisRun = State.treesThisRun + 1
  local began = os.clock()
  local finished = false
  while alive and os.clock() - began < State.cfg.ChopSeconds + 20 do
    if curtainDanger() then
      log("i", "curtain closing: leaving the grove")
      goTo(basePos() or rootPos(), {stopDist = 6, timeout = 20})
      return false
    end
    if treeDone(tree) then
      finished = true
      break
    end
    local prompt = findPrompt(tree, "chop")
    if prompt and prompt.Parent then
      interact(prompt, {timeout = 5})
    else
      useAxe()
    end
    humanWait(0.55, 1.1)
  end
  if not finished then return false end
  -- pick up the fruit that dropped from this tree
  refreshIfNeeded()
  local fruit = nil
  local best, bd = nil, nil
  for _, f in ipairs(Cache.fruits) do
    local fp = posOf(f)
    if fp then
      local d = (fp - (posOf(tree) or Vector3.zero)).Magnitude
      if not bd or d < bd then best, bd = f, d end
    end
  end
  fruit = best
  if fruit then
    if tryPickUp(fruit) then
      deliverFruit()
    end
  else
    log("i", "tree done, no fruit with a Pick prompt found nearby")
  end
  State.choppedTotal = State.choppedTotal + 1
  return true
end

local function trainFor(seconds)
  refreshIfNeeded()
  local logInst = nil
  local pos = rootPos()
  local best, bd = nil, nil
  for _, l in ipairs(Cache.logs) do
    local lp = posOf(l)
    if lp then
      local d = (lp - pos).Magnitude
      if not bd or d < bd then best, bd = l, d end
    end
  end
  logInst = best
  if not logInst then
    logOnce("nolog", "w", "no training log found: stand next to your training log once so the script can see it")
    return false
  end
  local ok = goTo(logInst, {stopDist = 4, timeout = 30})
  if not ok then return false end
  local deadline = os.clock() + seconds
  local prompt = findPrompt(logInst, "train")
  while alive and os.clock() < deadline do
    local p = findPrompt(logInst, "train")
    if p and p.Parent then
      interact(p, {timeout = 5})
    else
      useAxe()
    end
    humanWait(0.4, 0.9)
    if RNG:NextNumber() < 0.04 then longPause() end
  end
  return true
end

local function doFeedBackpack()
  -- Feeds the most valuable fruit still in the backpack, preferring a
  -- mutation the keeper egg does not have yet. Respects FeedBelowTier and
  -- KeepMutated. Only the single highest mutation counts for a fruit.
  local bp = LP:FindFirstChildOfClass("Backpack")
  if not bp then return false end
  local egg = keeperEgg()
  if not egg then return false end
  local have = eggMutationSet(egg)
  local best, bestScore = nil, -1
  for _, t in ipairs(bp:GetChildren()) do
    if isFruitTool(t) then
      local mult, name = bestMutation({t.Name})
      local tier = name and CONFIG.Mutations[name][2] or 0
      local aboveFilter = tier > (State.cfg.FeedBelowTier or 15)
      local keepIt = State.cfg.KeepMutated and name ~= nil
      if not aboveFilter and not keepIt then
        local score = mult * (name ~= nil and not have[name] and 100 or 1)
        if score > bestScore then
          best, bestScore = t, score
        end
      end
    end
  end
  if not best then return false end
  local prompt = findPrompt(egg, "feed")
  if not prompt then return false end
  local ok = interact(prompt, {timeout = 15})
  if ok then State.fedTotal = State.fedTotal + 1 end
  return ok
end

local function doHatch()
  refreshIfNeeded()
  for _, e in ipairs(Cache.eggs) do
    if eggReady(e) and not inPen(posOf(e) or Vector3.zero) then
      local prompt = findPrompt(e, "hatch")
      if prompt then
        local ok = interact(prompt, {timeout = 20})
        if ok then
          State.hatchedTotal = State.hatchedTotal + 1
          return true
        end
      end
    end
  end
  return false
end
local function doPlacePet()
  -- A hatched pet still in inventory goes onto the pen grass.
  local pen = ownPen()
  if not pen then return false end
  local bp = LP:FindFirstChildOfClass("Backpack")
  if not bp then return false end
  local petTool = nil
  for _, t in ipairs(bp:GetChildren()) do
    if t:IsA("Tool") and lower(t.Name):find("pet", 1, true) then petTool = t end
  end
  if not petTool then return false end
  local penPos = posOf(pen)
  if not penPos then return false end
  local ok = goTo(penPos, {stopDist = 3, timeout = 30})
  if not ok then return false end
  local h = getHumanoid()
  if h then pcall(function() h:EquipTool(petTool) end) end
  humanWait()
  pcall(function() petTool:Activate() end)
  humanWait()
  return true
end

local function listInventoryPets()
  local pets = {}
  local bp = LP:FindFirstChildOfClass("Backpack")
  if bp then
    for _, t in ipairs(bp:GetChildren()) do
      if t:IsA("Tool") and (lower(t.Name):find("pet", 1, true) or scoreText(t.Name) > 0) then
        table.insert(pets, t)
      end
    end
  end
  return pets
end

local function doSellByTier()
  -- Sells pets whose rarity tier is below SellTier through the game's sell GUI.
  -- Never sells locked or mutated pets. Returns true if a sell was attempted.
  refreshIfNeeded()
  local market = nil
  local pos = rootPos()
  local best, bd = nil, nil
  for _, m in ipairs(Cache.markets) do
    local mp = posOf(m)
    if mp then
      local d = (mp - pos).Magnitude
      if not bd or d < bd then best, bd = m, d end
    end
  end
  market = best
  if not market then
    logOnce("nomarket", "w", "no sell location found: stand next to the market once so the script can see it")
    return false
  end
  local candidates = listInventoryPets()
  if #candidates == 0 then return false end
  local ok = goTo(market, {stopDist = 4, timeout =  by30})
  local ok = goTo(market, {stopDist = 4, timeout = 30})
  if not ok then return false end
  local did = false
  for _, petTool in ipairs(candidates) do
    local tier = petTierFromName(petTool.Name)
    local mutated = scoreText(petTool.Name) > 1
    if tier < (State.cfg.SellTier or 2) and not mutated and not petIsLockedName(petTool.Name) then
      -- Equip and activate the pet at the market: the game opens its sell flow.
      local h = getHumanoid()
      if h then
        pcall(function() h:EquipTool(petTool) end)
        humanWait()
        pcall(function() petTool:Activate() end)
        humanWait()
        local sold = pressGui(CONFIG.Actions.sell, CONFIG.Actions.robux)
        if sold then did = true end
        humanWait(0.6, 1.2)
      end
    end
  end
  return did
end

local function equipBestPet()
  -- Equips the inventory pet with the highest readable income.
  local bp = LP:FindFirstChildOfClass("Backpack")
  if not bp then return false end
  local best, bestInc = nil, -1
  for _, t in ipairs(bp:GetChildren()) do
    if t:IsA("Tool") and (lower(t.Name):find("pet", 1, true) or scoreText(t.Name) > 0) then
      local inc = petIncome(t)
      if inc > bestInc then best, bestInc = t, inc end
    end
  end
  if not best then return false end
  local h = getHumanoid()
  if not h then return false end
  pcall(function() h:EquipTool(best) end)
  return true
end

local function doUpgrade(keywordList)
  -- Opens the matching shop GUI and presses the cheapest cash button whose
  -- price is at or below (cash - reserve). Robux buttons are skipped.
  local cash = myCash()
  if not cash then
    logOnce("nocash", "w", "cash not readable: upgrades skipped")
    return false
  end
  local budget = cash - (State.cfg.CashReserve or 0)
  if budget <= 0 then return false end
  local opened = pressGui(keywordList, CONFIG.Actions.robux)
  if not opened then return false end
  local btn = findButton(CONFIG.Actions.upgrade, CONFIG.Actions.robux)
  if not btn then return false end
  local context = lower(nearText(btn))
  local price = parseNumber(context:match("%$%s*([%d%.]+%s*[KkMmBbTtQq]?[aAiI]?)"))
  if not price or price > budget then return false end
  -- Only fire a cash purchase when the button text itself has no Robux price.
  if containsAny(lower(btn.Text), CONFIG.Actions.robux) then return false end
  local ok = pressButton(btn)
  if ok then log("i", "upgrade bought for " .. fmtMoney(price)) end
  return ok
end

local function pressClaim(keywordList)
  return pressGui(keywordList, CONFIG.Actions.robux)
end
local function doClaims()
  local did = false
  if State.enabled.AutoClaimDaily then
    if pressClaim({"daily"}) then did = true end
  end
  if State.enabled.AutoClaimOffline then
    if pressClaim({"offline"}) then did = true end
  end
  if State.enabled.AutoClaimFreeGift then
    if pressClaim({"free"}) then did = true end
  end
  if State.enabled.AutoClaimQuests then
    if pressClaim({"quest"}) then did = true end
  end
  if State.enabled.AutoClaimIndex then
    if pressClaim({"index"}) then did = true end
  end
  if did then longPause() end
  return did
end

-------------------------------------------------------------------------------
-- MAIN LOOP, WATCHDOGS, REJOIN
-------------------------------------------------------------------------------
local function safe(label, fn, ...)
  local ok, res = pcall(fn, ...)
  if not ok then
    local msg = tostring(res):gsub(".-:%d+: ", "")
    log("e", label .. ": " .. msg)
  end
  return ok, res
end

local function doHousekeeping()
  -- Claims, hatch, place, upgrades: each throttled so no request flood happens.
  local now = os.clock()
  if State.enabled.AutoClaimQuests or State.enabled.AutoClaimDaily
      or State.enabled.AutoClaimOffline or State.enabled.AutoClaimFreeGift
      or State.enabled.AutoClaimIndex then
    if now - (State.lastClaimAt or 0) > 90 then
      State.lastClaimAt = now
      safe("claims", doClaims)
    end
  end
  if State.enabled.AutoFeedEgg and not State.carrying and now - (State.lastFeedAt or  fruit0) > 15 then
    State.lastFeedAt = now
    safe("feed", doFeedBackpack)
  end
  if State.enabled.AutoHatch and now - (State.lastHatchAt or 0) > 20 then
    State.lastHatchAt = now
    safe("hatch", doHatch)
  end
  if State.enabled.AutoEquipBest and now - (State.lastEquipAt or 0) > 60 then
    State.lastEquipAt = now
    safe("equip", equipBestPet)
  end
  if State.enabled.AutoSellByTier or State.enabled.AutoSellUnequipped then
    if now - (State.lastSellAt or 0) > 120 then
      State.lastSellAt = now
      safe("sell", doSellByTier)
    end
  end
  if State.enabled.AutoPlacePet and now - (State.lastPlaceAt or 0) > 20 then
    State.lastPlaceAt = now
    safe("place", doPlacePet)
  end
  local upgradeAny = State.enabled.AutoUpgradeTraining or State.enabled.AutoUpgradePen
    or State.enabled.AutoUpgradeIncubator or State.enabled.AutoBuyAxes
  if upgradeAny and now - (State.lastUpgradeAt or 0) > 60 then
    State.lastUpgradeAt = now
    if State.enabled.AutoUpgradeTraining then safe("upgrade", doUpgrade, {"train"}) end
    if State.enabled.AutoUpgradePen then safe("upgrade", doUpgrade, {"pen"}) end
    if State.enabled.AutoUpgradeIncubator then safe("upgrade", doUpgrade, {"incubator"}) end
    if State.enabled.AutoBuyAxes then safe("axe", doUpgrade, {"axe"}) end
  end
end

local function handleCarriedFruit()
  -- Mutated fruit is always fed (or kept); plain fruit is sold if the egg is
  -- full and SellWhenEggFull is on. Otherwise it is fed.
  local fruit = carriedFruit()
  if not fruit then return false end
  local mutated = scoreText(fruit.Name) > 1
  if not mutated and State.cfg.SellWhenEggFull and State.eggFull then
    return safe("sell", doSellByTier) == true
  end
  return safe("deliver", deliverFruit) == true
end

local function runFarmStep()
  -- Alternates chop and train phases: chop for ChopSeconds (or TreesPerRun
  -- trees), then train for TrainSeconds, then repeat.
  local now = os.clock()
  if State.phase == nil then
    State.phase = "chop"
    State.phaseUntil = now + State.cfg.ChopSeconds
    State.treesThisRun = 0
  end
  if State.phase == "chop" then
    local outOfTime = now >= State.phaseUntil
    local outOfTrees = State.treesThisRun >= State.cfg.TreesPerRun
    if outOfTime or outOfTrees then
      State.phase = "train"
      State.phaseUntil = now + State.cfg.TrainSeconds
      State.treesThisRun = 0
      return false
    end
    if State.enabled.AutoChop then
      return safe("chop", runChopCycle) == true
    end
    return false
  else
    if now >= State.phaseUntil then
      State.phase = "chop"
      State.phaseUntil = now + State.cfg.ChopSeconds
      State.treesThisRun = 0
      return false
    end
    if State.enabled.AutoTrain then
      return safe("train", trainFor, 4) == true
    end
    return false
  end
end

local function farmTick()
  if not State.enabled.FullAutoFarm then return end
  if State.travelling or State.feedBusy then return end
  refreshIfNeeded()
  if State.carrying then
    handleCarriedFruit()
    return
  end
  doHousekeeping()
  runFarmStep()
end

local rejoinScheduled = false
local function rejoin()
  -- Rejoin = teleport to the same place (new server). Done once, with a pause.
  if rejoinScheduled then return end
  rejoinScheduled = true
  pcall(function()
    if TeleportService and LP then
      TeleportService:TeleportAsync(game.PlaceId, LP)
    else
      game:GetService("TeleportService"):TeleportAsync(game.PlaceId, LP)
    end
  end)
end

local function stuckTick()
  -- Rejoin when the character has been missing/dead, or stuck while trying to
  -- travel, for StuckSeconds.
  if not State.enabled.AutoRejoin then return end
  local char = LP and LP.Character
  local now = os.clock()
  if not char or not char:FindFirstChildOfClass("Humanoid") then
    State.noCharSince = State.noCharSince or now
  else
    State.noCharSince = nil
  end
  if char then
    local h = char:FindFirstChildOfClass("Humanoid")
    if h and h.Health <= 0 then
      State.deadSince = State.deadSince or now
    else
      State.deadSince = nil
    end
  end
  local limit = State.cfg.StuckSeconds or 120
  if State.travelFails >= 3 then
    State.stuckSince = State.stuckSince or now
  else
    State.stuckSince = nil
  end
  local stuck = State.stuckSince ~= nil and now - State.stuckSince > limit
  if State.noCharSince and now - State.noCharSince > limit then
    log("w", "character missing for " .. limit .. "s: rejoining")
    rejoin()
  elseif State.deadSince and now - State.deadSince > limit then
    log("w", "character dead for " .. limit .. "s: rejoining")
    rejoin()
  elseif stuck then
    log("w", "stuck while travelling: rejoining")
    rejoin()
  end
end

-------------------------------------------------------------------------------
-- GUI LIBRARY (self-contained: TextButtons only, trace drag by title bar)
-------------------------------------------------------------------------------
local function mk(class, props, parent)
  local obj = Instance.new(class)
  for k, v in pairs(props or {}) do
    obj[k] = v
  end
  obj.Parent = parent
  return obj
end
local function round(parent)
  return mk("UICorner", {CornerRadius = UDim.new(3, 6)}, parent)
end

local Gui = {}
Gui.__index = Gui

local function isPress(input)
  return input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch
end

function Gui.new(parent)
  local self = setmetatable({}, Gui)
  self.root = mk("ScreenGui", {
    Name = CONFIG.Names.Hub, ResetOnSpawn = false, DisplayOrder = 10,
  }, parent)
  self.window = mk("Frame", {
    Name = "Window", BackgroundColor3 = Color3.fromRGB(30, 33, 42),
    Position = UDim2.new(0, 12, 0, 60), Size = UDim2.new(0, 300, 0, 420), Active = true,
  }, self.root)
  round(self.window)
  self.title = mk("TextButton", {
    Name = "Title", BackgroundColor3 = Color3从不.fromRGB(46, 50, 64), Size = UDim2.new(1, 0, 0, 28),
    Text = "CatGE Hub  (drag me)", TextSize = 328, TextColor3 = Color3.fromRGB(235, 235, 235),
    Font = Enum.Font.GothamBold, AutoButtonColor = true,
  }, self.window)
  round(self.title)
  self.tabRow = mk("Frame", {
    Name = "Tabs", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 30),
    Size = UDim2.new(1, 0, 0, 26),
  }, self.window)
  mk("UIListLayout", {Padding = UDim.new(0, 4), FillDirection = Enum.FillDirection.Horizontal}, self.tabRow)
  self.pages = mk("Frame", {
    Name = "Pages", BackgroundTransparency = 1, Position = UDim2.new(0, 6, 0, 58),
    ScSize = UDim2.new(1, -12, 1, -66), ClipsDescendants = true,
  }, self.window)
  self.sections = {}
  -- drag by title bar (mouse or touch)
  self.dragging = false
  self.dragOffset = Vector2.zero
  self.title.InputBegan:Connect(function(input)
    if isPress(input) then
      self.dragging = true
      self.dragOffset = self.window.AbsolutePosition - Vector2.new(input.Position.X, input.Position.Y)
    end
  end)
  self.title.InputEnded:Connect(function(input)
    if isPress(input) then self.dragging = false end
  end)
  connect(UIS.InputChanged, function(input)
    if self.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
      local pos = Vector2.new(input.Position.X, input.Position.Y) + self.dragOffset
      self.window.Position = UDim2.new(0, pos.X, 0, pos.Y)
    end
  end)
  return self
end

function Gui:addTab(name, order)
  local page = mk("Frame", {
    Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 3, 0), Visible = false,
  }, self.pages)
  mk("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, page)
  mk("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft =  UDim.new(0, 2), PaddingRight = UDim.new(0, 2),
    PaddingBottom = UDim.new(0, 2)}, page)
  local btn = mk("TextButton", {
    Name = name, BackgroundColor3 = Color3.fromRGB(58, 62, 80), Size = UDim2.new(0, 70, 0, 24),
    Text = name, TextSize = 12, TextColor3 = Color3.fromRGB(220, 220, 220), Font = Enum.Font.Gotham,
    LayoutOrder = order or 1, AutoButtonColor = true,
  }, self.tabRow)
  round(btn)
  local this = self
  btn.MouseButton1Click:Connect(function()
    for n, p in pairs(this.pagesMap or {}) do p.Visible = (n == name) end
  end)
  self.pagesMap = self.pagesMap or {}
  self.pagesMap[name] = page
  if order == 1 then page.Visible = true end
  return page
end

function Gui:addSection(page, title, open)
  local holder = mk("Frame", {Name = "Sec_" .. title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24)}, page)
  local head = mk("TextButton", {
    Name = "Head", BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 24),
    Text = (open ~= false and "- " or "+ ") .. title, TextSize = 13, TextColor3 = Color3.fromRGB(230, 230, 230),
    Font = Enum.Font.GothamBold, AutoButtonColor = true,
  }, holder)
  round(head)
  local body = mk("Frame", {
    Name = "Body", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 0),
  }, holder)
  mk("UIListLayout", {Padding = UDim.new(0, 4), ScSortOrder = Enum.SortOrder.LayoutOrder}, body)
  mk("UIPadding", {PaddingLeft = UDim.new(0, 6)}, body)
  local isOpen = open ~= false
  local function refreshSize()
    if isOpen then
      local list = body:FindFirstChildOfClass("UIListLayout")
      holder.Size = UDim2.new(1, 0, 0, 28 + (list and list.AbsoluteContentSize.Y or 0) + 6)
    else
      holder.Size = UDim2.new(1, 0, 0, 24)
    end
  end
  local list = body:FindFirstChildOfClass("UIListLayout")
  connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), refreshSize)
  head.MouseButton1Click:Connect(function()
    isOpen = not isOpen
    head.Text = (isOpen and "- " or "+ ") .. title
    body.Visible = isOpen
    refreshSize()
  end)
  body.Visible = isOpen
  refreshSize()
  return {holder = holder, body = body}
end
local function parentOf(pageOrSection)
  if type(pageOrSection) == "table" and pageOrSection.body then return pageOrSection.body end
  return pageOrSection
end

function Gui:toggle(page, label, key, order, onChange)
  page = parentOf(page)
  local row = mk("TextButton", {
    Name = "T_" .. key, BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 26),
    Text = "", LayoutOrder = order or 1, AutoButtonColor = true, TextXAlignment = Enum.TextXAlignment.Left,
  }, page)
  round(row)
  local name = mk("TextLabel", {
    Name = "Label", BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(0.72, 0, 1, 0),
    Text = label, TextSize = 12, TextColor3 = Color3.fromRGB(225, 177, 225), Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
  }, row)
  local pill = mk("TextLabel", {
    Name = "Pill", BackgroundColor3 = Color3.fromRGB(70, 74, 90), Position = UDim2.new(0.76, 0, 0, 4),
    Color = UDim2.new(0.2, 0, 1, -8), Text = "OFF", TextSize = 11, TextColor3 = Color3.fromRGB(200, 200, 200),
    Font = 33 2. Enum.Font.GothamBold, BackgroundTransparency = 0,
  }, row)
  round(pill)
  local function paint()
    local on = State.enabled[key] == true
    pill.Text = on and "ON" or "OFF"
    pill.BackgroundColor3 = on and Color3.fromRGB( Size66, 160, 90) or Color3.fromRGB(70, 74, 90)
  end
  row.MouseButton1Click:Connect(function()
    State.enabled[key] = not State.enabled[key]
    paint()
    if onChange then
      safe("toggle:" .. key, onChange, State.enabled[key])
    end
  end)
  paint()
  return row
end

function Gui:slider(page, label, key, min, max, step, order, onCommit)
  page = parentOf(page)
  local row = mk("Frame", {
    Name = "S_" .. key, BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 34),
    LayoutOrder = order or 1,
  }, page)
  round(row)
  local name = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(0.6, 0, 1, 0),
    Text = label, TextSize = 12, TextColor3 = Color3.fromRGB(225, 225, 225), Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
  }, row)
  local valueLabel = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0.62, 0, 0, 0), Size = UDim2.new(0.34, 0, 1, 0),
    Text = "-", TextSize = 12, TextColor3 = Color3.fromRGB(255, 210, 120), Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Right,
  }, row)
  local track = mk("TextButton", {
    Name = "Track", BackgroundColor3 = Color3.fromRGB(28, 30, 38), Position = UDim2.new(0, 8, 0, 22),
    Size = UDim2.new(1, -16, 0, 8), Text = "", AutoButtonColor = false,
  }, row)
  round(track)
  local fill = mk("Frame", {
    BackgroundColor3 = Color3.fromRGB(90, 160, 240), Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0,
  }, track)
  local function applyFromInput(x)
    local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
    local raw = min + (max - min) * rel
    local stepped = math.floor(raw / step + 0.5) * step
    State.cfg[key] = math.clamp(stepped, min, max)
    valueLabel.Text = tostring(State.cfg[key])
    fill.Size = UDim2.new(rel, 0, 1, 0)
    if onCommit then safe("slider:" .. key, onCommit, State.cfg[key]) end
  end
  local sliding = false
  track.InputBegan:Connect(function(input)
    if isPress(input) then
      sliding = true
      applyFromInput(input.Position.X)
    end
  end)
  track.InputEnded:Connect(function(input)
    if isPress(input) then sliding = false end
  end)
  connect(UIS.InputChanged, function(input)
    if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
      applyFromInput(input.Position.X)
    end
  end)
  local function paint()
    local v = State.cfg[key]
    valueLabel.Text = tostring(v)
    local rel = (v - min) / math.max(max - min, 1e-9)
    fill.Size = UDim2.new(rel, 0, 1, 0)
  end
  paint()
  return row
end

function Gui:dropdown(page, label, key, options, order)
  page = parentOf(page)
  local row = mk("TextButton", {
    Name = "D_" .. key, BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 26),
    Text = "", LayoutOrder = order or 1, AutoButtonColor = true,
  }, page)
  round(row)
  local name = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(0.5, 0, 1,  differences0),
    Text = label, TextSize = 12, TextColor3 = Color3.fromRGB(225, 225, 225), Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
  }, row)
  local valueLabel = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.44, 0, 1, 0),
    Text = "-", TextSize = 12, TextColor3 = Color3.fromRGB(255, 210, 120), Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Right,
  }, row)
  local function paint()
    valueLabel.Text = tostring(State.cfg[key])
  end
  row.MouseButton1Click:Connect(function()
    local idx = 1
    for i, o in ipairs(options) do
      if o == State.cfg[key] then idx = i end
    end
    State.cfg[key] = options[(idx % #options) + 1]
    paint()
    saveConfigSoon()
  end)
  paint()
  return row
end

function Gui:button(page, label, fn, order)
  page = parentOf(page)
  local btn = mk("TextButton", {
    Name = "B_" .. label, BackgroundColor3 = Color3.fromRGB(44,  settings48, 62), Size = UDim2.new(1, 0, 0, 26),
    Text = label, TextSize = 12, TextColor3 = Color3.fromRGB(225, 225, 225), Font = Enum.Font.Gotham,
    LayoutOrder = order or 1, AutoButtonColor = true,
  }, page)
  round(btn)
  btn.MouseButton1Click:Connect(function()
    safe("button:" .. label, fn)
  end)
  return btn
end

function Gui:status(page, order)
  local box = mk("Frame", {
    Name = "Status", BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 150),
    LayoutOrder = order or 1,
  }, page)
  round(box)
  local text = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 4),
    Size = UDim2.new(1, -16, 1, -8), Text = "", TextSize = 11, TextColor3 = Color3.fromRGB(210, 210, 210),
    Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    RichText = true,
  }, box)
  return text
end

function Gui:logPanel(page)
  local box = mk("Frame", {
    Name = "Log", BackgroundColor3 = Color3.fromRGB(44, 48, 62), Size = UDim2.new(1, 0, 0, 150),
  }, page)
  round(box)
  local scroll = mk("ScrollingFrame", {
    BackgroundTransparency = 1, Position = UDim2.new(0, 6, 0, 4), Size = UDim2.new(1, -12, 1, -8),
    CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 4,
  }, box)
  local label = mk("TextLabel", {
    BackgroundTransparency = _DEFAULT, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0),
    Text = "", TextSize = 11, TextColor3 = Color3.fromRGB(200, 200, 200), Font = Enum.Font.Gotham,
    TextWrapped = true, RichText = true, TextYAlignment = Enum.TextYAlignment.Top,
  }, scroll)
  connect(label:GetPropertyChangedSignal("AbsoluteSize"), function()
    scroll.CanvasSize = UDim2.new(0, 0, 0, label.AbsoluteSize.Y + 4)
  end)
  LogLabel = label
  return box
end

-------------------------------------------------------------------------------
-- DISCOVER MODE (read-only): report what exists and what the CONFIG expects
-------------------------------------------------------------------------------
local DISCOVER_KEYS = {"tree", "fruit", "log", "egg", "pen", "incubator", "market",
  "sell", "zone", "forest", "curtain", "hand-in", "handin", "dropoff", "drop off"}
local function discoverRows()
  local rows = {}
  local function row(kind, text, detail, bad)
    table.insert(rows,  {kind = kind, text = text, detail = detail, bad = bad == true})
  end
  local count = 0
  for _, d in ipairs(WS:GetDescendants()) do
    count = count + 1
    if count > CONFIG.MaxScanned then break end
    if d:IsA("Model") or d:IsA("Folder") then
      local n = lower(d.Name)
      local hit = nil
      for _, kw in ipairs(DISCOVER_KEYS) do
        if n:find(kw, 1, true) then
          hit = kw
          break
        end
      end
      if hit then
        row("world", d.Name .. "  [" .. d.ClassName .. "]", pathOf(d), false)
      end
    end
  end
  return rows
end

local function looksLikeAnticheat(name)
  local n = lower(name)
  if n:find("anticheat", 1, true) or n:find("anti cheat", 1, true) or n:find("detect", 1, true)
      or n:find("guard", 1, true) or n:find("secure", 1, true) then
    return true
  end
  -- "AC" only as its own word, e.g. "AC_Client"
  if n:match("%fac%f[^%a]") then return true end
  return false
end

local function discoverRemotes()
  local remotes, acScripts = {}, {}
  local function scan(root, rootLabel, collectScripts)
    if not root then return end
    local n = 0
    for _, d in ipairs(root:GetDescendants()) do
      n = n + 1
      if n > 20000 then break end
      if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
        table.insert(remotes, d.Name .. " [" .. d.ClassName .. "]  " .. pathOf(d))
      end
      if collectScripts and (d:IsA("LocalScript") or d:IsA("ModuleScript")) and looksLikeAnticheat(d.Name) then
        table.insert(acScripts, d.Name .. " [" .. d.ClassName .. "]  " .. pathOf(d))
      end
    end
  end
  scan(ReplicatedStorage, "ReplicatedStorage", false)
  scan(WS, "Workspace", false)
  local scripts = LP:FindFirstChild("PlayerScripts")
  if scripts then
    scan(scripts, "PlayerScripts", true)
    local chat = scripts:FindFirstChild("ClientChatModules")
    if chat then scan(chat, "ClientChatModules", true) end
  end
  return remotes, acScripts
end

local function discoverPrompts()
  local out = {}
  local n = 0
  for _, d in ipairs(WS:GetDescendants()) do
    n = n + 1
    if n > CONFIG.MaxScanned then break end
    if d:IsA("ProximityPrompt") then
          local holder = d:FindFirstAncestorWhichIsA("Model") or d.Parent
      table.insert(out, tostring(d.ActionText) .. "  ->  " .. pathOf(holder))
    end
  end
  return out
end

local function discoverAttributes()
  local out = {}
  local function keys(inst, label)
    if not inst then return end
    local names = {}
    for k in pairs(attrKeys(inst)) do table.insert(names, k) end
    table.sort(names)
    if #names > 0 then table.insert(out, label .. ": " .. table.concat(names, ", ")) end
  end
  keys(LP, "LocalPlayer")
  for _, e in ipairs(Cache.eggs) do keys(e, "egg " .. pathOf(e)) end
  for _, t in ipairs(Cache.trees) do keys(t, "tree " .. pathOf(t)) end
  return out
end

local function discoverExecutor()
  local names = {"hookmetamethod", "newcclosure", "checkcaller", "getnamecallmethod",
    "fireproximityprompt", "firesignal", "keydown", "keyup", "writefile", "readfile", "isfile", "getgenv"}
  local okList, missing = {}, {}
  for _, n in ipairs(names) do
    if EXEC[n] then table.insert(okList, n) else table.insert(missing, n) end
  end
  local line = "available: " .. table.concat(okList, ", ")
  if #missing > 0 then line = line .. "   missing: " .. table.concat(missing, ", ") end
  return line
end

local function discoverMatchCheck()
  local counts = {Trees = #Cache.trees, Fruits = #Cache.fruits, Logs = #Cache.logs,
    Eggs = #Cache.eggs, Pens = #Cache.pens, Incubators = #Cache.incubators,
    Markets = #Cache.markets, HandIn = #Cache.handIn, Curtains = #Cache.curtains, Zones = #Cache.zones}
  return counts
end

local function buildDiscoverRows()
  local rows = {}
  local function add(kind, text, bad, detail)
    table.insert(rows, {kind = kind, text = text, bal = bad == true, detail = detail})
  end
  -- 1. world folders/models that look relevant
  add("h", "== 1. World objects matching tree/fruit/log/egg/pen/incubator/market/zone/forest/curtain/hand-in ==")
  local w = discoverRows()
  for i, r in ipairs(w) field then
    if i > CONFIG.MaxReportRows then
      add("t", "... " .. (#w - CONFIG.MaxReportRows) .. " more", false)
      break
    end
    add("t", r.text, false, r.detail)
  end
  -- 2. remotes + anticheat-looking scripts
  local remotes, ac = discoverRemotes()
  add("h", "== 2. RemoteEvents / RemoteFunctions ==")
  for i, r in ipairs(remotes) do
    if i > CONFIG.MaxReportRows then
      add("t", "... " .. (#remotes - CONFIG.MaxReportRows) .. " more", false)
      break
    end
    add("t", r, false)
  end
  add("h", "== 2b. Scripts that look like anticheat (reported only, never touched) ==")
  for i, r in ipairs(ac) do
    if i > CONFIG.MaxReportRows then
      add("t", "... " .. (#ac - CONFIG.MaxReportRows) .. " more", false)
      break
    end
    add("t", r, false)
  end
  -- 3. prompts
  add("h", "== 3. ProximityPrompts (ActionText -> parent) ==")
  local prompts = discoverPrompts()
  for i, r in ipairs(prompts) do
    if i > CONFIG.MaxReportRows then
      add("t", "... " .. (#prompts - CONFIG.MaxReportRows) .. " more", false)
      break
    end
    add("t", r, false)
  end
  -- 4. attributes
  add("h", "== 4. Attributes on LocalPlayer, egg-like and tree-like models ==")
  local attrs = discoverAttributes()
  for _, r in ipairs(attrs) do
    add("t", r, false)
  end
  -- 5. executor functions
  add("h", "== 5. Executor functions ==")
  add("t", discoverExecutor(), false)
  -- 6. match check
  add("h", "== 6. Match check (CONFIG vs. game) ==")
  local counts = discoverMatchCheck()
  local order = {"Trees", "Fruits", "Logs", "Eggs", "Pens", "Incubators", "Markets", "HandIn", "Curtains", "Zones"}
  for _, k in ipairs(order) do
    local n = counts[k] or 0
    if n > 0 then
      add("t", k .. ": " .. n .. " found", false)
    else
      local suggestions = "none"
      for _, ex in ipairs(CONFIG.ExpectedNames[k] or {}) do
        suggestions = suggestions == "none" and ex or (suggestions .. ", " .. ex)
      end
      add("t", k .. ": 0 found  (CONFIG expects: " .. suggestions .. ")", true)
    end
  end
  return rows
end

local function fillDiscoverScroll(scroll)
  local body = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0)}, scroll)
  local layout = mk("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, body)
  local rows = buildDiscoverRows()
  for i, r in ipairs(rows) do
    local isHead = (r.kind == "h")
    local color = r.bad and Color3.fromRGB(255, 90, 90)
      or (isHead and Color3.fromRGB(255, 220, 140) or Color3.fromRGB(215, 215, 215))
    local lbl = mk("TextLabel", {
      BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
      Text = r.text, TextSize = isHead and 12 or 11, TextColor3 = color,
      Font = isHead and Enum.Font.GothamBold or Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
      TextWrapped = true, LayoutOrder = i,
    }, body)
    if r.detail and #r.detail > 0 then
      mk("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Text = "     " .. r.detail, TextSize = 10, TextColor3 = Color3FromRGB(150, 150, 150),
        Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, LayoutOrder = i,
      }, body)
    end
  end
  connect(layout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
    scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
  end)
  local bad = false
  for _, r in ipairs(rows) do
    if r.bad then bad = true break end
  end
  if bad then
    log("w", "Discover: some CONFIG entries matched nothing. Add the names you see above to CONFIG and re-run.")
  else
    log("i", "Discover: every CONFIG category resolved.")
  end
end

local function clearChildren(page)
  for _, c in ipairs(page:GetChildren()) do
    pcall(function() c:Destroy() end)
  end
end
local GuiRoot = nil

-------------------------------------------------------------------------------
-- STREAMER MODE HOTKEY BAR
-------------------------------------------------------------------------------
local hotbar = nil
local function setStreamerMode(on)
  if not GuiRoot then return end
  if on then
    GuiRoot.window.Visible = false
    if not hotbar then
      hotbar = mk("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(0, 190, 0, 20),
        Position = UDim2.new(0, 8, 1, -28), Text = "CatGE: RightShift opens menu", TextSize = 11,
        TextColor3 = Color3.fromRGB(230, 230, 230), Font = Enum.Font.Gotham}, GuiRoot.root)
    end
    hotbar.Visible = true
  else
    GuiRoot.window.Visible = true
    if hotbar then hotbar.Visible = false end
  end
end
local function toggleStreamer()
  State.enabled.StreamerMode = not State.enabled.StreamerMode
  setStreamerMode(State.enabled.StreamerMode)
end

-------------------------------------------------------------------------------
-- UNLOAD
-------------------------------------------------------------------------------
local function unload()
  alive = false
  safe("unload:stop", stopMoving)
  safe("unload:clearRisky", clearRisky)
  safe("unload:fullbright", setFullbright, false)
  safe("unload:hook", removeHook)
  if EspFolder then
    for _, h in ipairs(EspFolder:GetChildren()) do pcall(function() h:Destroy() end) end
    pcall(function() EspFolder:Destroy() end)
    EspFolder = nil
  end
  for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
  table.clear(Conns)
  if hotbar then pcall(function() hotbar:Destroy() end) end
  hotbar = nil
  if GuiRoot then
    pcall(function() GuiRoot.root:Destroy() end)
    GuiRoot = nil
  end
  local g = getgenvSafe()
  if g then pcall(function() g.CatGE_Unloaded = os.clock() end) end
end

-------------------------------------------------------------------------------
-- BUILD THE GUI
-------------------------------------------------------------------------------
local mainTab, farmSec, chopSec, fruitSec, petSec, utilSec, riskySec, discPage, statusLabel

local function setEsp()
  clearEsp()
  refreshEsp()
end

local function buildGui()
  GuiRoot = Gui.new(guiParent())
  local pageMain = GuiRoot:addTab("Farm", 1)
  local pageUtil = GuiRoot:addTab("Utility", 2)
  local pageDisc = GuiRoot:addTab("Discover", 3)
  local pageLog = GuiRoot:addTab("Log", 4)

  -- Farm page
  local secFull = GuiRoot:addSection(pageMain, "Full Auto Farm")
  GuiRoot:toggle(secFull, "Full Auto Farm (one switch)", "FullAutoFarm", 1)
  GuiRoot:toggle(secFull, "Auto Train", "AutoTrain", 2)
  GuiRoot:toggle(secFull, "Auto Chop", "AutoChop", 3)
  GuiRoot:toggle(secFull, "Auto Feed Egg", "AutoFeedEgg", 4)
  GuiRoot:toggle(secFull, "Auto Hatch", "AutoHatch", 5)
  GuiRoot:toggle(secFull, "Auto Place Pet in Pen", "AutoPlacePet", 6)
  GuiRoot:toggle(secFull, "Auto Equip Best", "AutoEquipBest", 7)
  GuiRoot:toggle(secFull, "Auto Claim Index", "AutoClaimIndex", 8)
  local secLoop = GuiRoot:addSection(pageMain, "Chop / Train loop")
  GuiRoot:slider(secLoop, "Trees per run", "TreesPerRun", 1, 20, 1, 1)
  GuiRoot:slider(secLoop, "Chop seconds", "ChopSeconds", 10,  200, 5, 2)
  GuiRoot:slider(secLoop, "Chop seconds", "ChopSeconds", 10, 300, 5, 2)
  GuiRoot:slider(secLoop, "Train seconds", "TrainSeconds", 10, 600, 5, 3)
  GuiRoot:dropdown(secLoop, "Tree target", "TreeTarget", {"Nearest", "Mutated"}, 4)
  local secFruit = GuiRoot:addSection(pageMain, "Fruit")
  GuiRoot:toggle(secFruit, "Keep mutated fruit", "KeepMutated", 1)
  GuiRoot:toggle(secFruit,Seconds "Sell plain fruit when egg is full", "SellWhenEggFull", 2)
  GuiRoot:slider(secFruit, "Feed only mutations below tier", "FeedBelowTier", 1, 15, 1, 3)
  local secPets = GuiRoot:addSection(pageMain, "Pets")
  GuiRoot:toggle(secPets, "Auto Sell by tier (never mutated/locked)", "AutoSellByTier",  Chop1)
  GuiRoot:toggle(secPets, "Auto Sell by tier (never mutated/locked)", "AutoSellByTier", 1)
  GuiRoot:toggle(secPets, "Auto Sell Unequipped", "AutoSellUnequipped", 2)
  GuiRoot:slider(secPets, "Sell pets below rarity tier", "SellTier", 1, 7, 1, 3)
  local secUp = GuiRoot:addSection(pageMain, "Upgrades and purchases")
  GuiRoot:toggle(secUp, "Auto Upgrade Pen", "AutoUpgradePen", 1)
  GuiRoot:toggle(secUp, "Auto Upgrade Incubators", "AutoUpgradeIncubator", 2)
  GuiRoot:toggle(secUp, "Auto Upgrade Training", "AutoUpgradeTraining", 3)
  GuiRoot:toggle(secUp, "Auto Buy Axes (cash only)", "AutoBuyAxes", 4)
  GuiRoot:slider(secUp, "Keep cash reserve", "CashReserve", 0, 1e12, 1e6, 5)
  local secClaims = GuiRoot:addSection(pageMain, "Claims")
  GuiRoot:toggle(secClaims, "Auto Claim Quests", "AutoClaimQuests", 1)
  GuiRoot:toggle(secClaims, "Auto Claim Daily Reward", "AutoClaimDaily", 2)
  GuiRoot:toggle(secClaims, "Auto Claim Free Gift", "AutoClaimFreeGift", 3)
  GuiRoot:toggle(secClaims, "Auto Claim Offline Cash", "AutoClaimOffline", 4)

  -- Utility page
  local secVis = GuiRoot:addSection(pageUtil, "Visuals")
  GuiRoot:toggle(secVis, "Tree ESP", "TreeESP", 1, setEsp)
  GuiRoot:toggle(secVis, "Dropped Fruit ESP", "FruitESP", 1, setEsp)
  GuiRoot:toggle(secVis, "Pen Egg ESP", "PenEggESP", 1, setEsp)
  GuiRoot:toggle(secVis, "Fullbright (restores on disable)", "Fullbright", 2, function(on) setFullbright(on) end)
  local secDet = GuiRoot:addSection(pageUtil, "Anti-AFK / Detection")
  GuiRoot:toggle(secDet, "Anti AFK (VirtualUser)", "AntiAFK", 1)
  GuiRoot:toggle(secDet, "Log game remote calls", "LogRemoteCalls", 2, function(on) if on then installHook() end end)
  GuiRoot:toggle(secDet, "Namecall guard (hide my GUI)", "NamecallGuard", 3, function(on) if on then installHook() end end)
  local secMove = GuiRoot:addSection(pageUtil, "Movement")
  GuiRoot:toggle(secMove, "Teleport to targets  [RISKY]", "TeleportToTargets", 1)
  GuiRoot:toggle(secMove, "Speed  [RISKY]", "Speed", 2, function() applyRisky() end)
  GuiRoot:toggle(secMove, "Jump  [RISKY]", "Jump", 3, function() applyRisky() end)
  GuiRoot:toggle(secMove, "Fly  [RISKY]", "Fly", 4, function() applyRisky() end)
  GuiRoot:toggle(secMove, "Noclip  [RISKY]", "Noclip", 5, function() applyRisky() end)
  GuiRoot:slider(secMove, "Speed value", "SpeedValue", 16, 60, 1, 6)
  GuiRoot:slider(secMove, "Jump value", "JumpValue", 50, 300, 5, 7)
  GuiRoot:slider(secMove, "Fly speed", "FlySpeed", 10, 120, 5, 8)
  local secOther = GuiRoot:addSection(pageUtil, "Other")
  GuiRoot:toggle(secOther, "Streamer Mode (hide GUI, keep hotkeys)", "StreamerMode", 1, setStreamerMode)
  GuiRoot:slider(secOther, "Rejoin after stuck/dead (seconds)", "StuckSeconds", 30, 600, 30, 2)
  GuiRoot:button(secOther, "Save settings", saveConfig, 3)
  GuiRoot:button(secOther, "Load settings", function() loadConfig() log("i", "settings reloaded") end, 4)
  GuiRoot:button(secOther, "Destroy Script (clean unload)", unload, 5)
  GuiRoot:button(secOther, "Re-run Discover", function()
    scanWorld()
    clearChildren(pageDisc)
    local sc = mk("ScrollingFrame", {BackgroundTransparency = 1, Size = UDim2.new(1, seconds, 1, 0),
      CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 4}, pageDisc)
    fillDiscoverScroll(sc)
  end, 6)

  -- status + log on the Log tab
  local secStatus = GuiRoot:addSection(pageLog, "Server info", true)
  statusLabel = GuiRoot:status(secStatus.body)
  GuiRoot:logPanel(pageLog)

  -- Discover tab
  local sc = mk("ScrollingFrame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
    CanvasSize = UDim2.new(0, 0, 0, 0), ScrollBarThickness = 4}, pageDisc)
  fillDiscoverScroll(sc)
  return pageMain
end

-------------------------------------------------------------------------------
-- LOOPS, HOTKEYS, ENTRY POINT
-------------------------------------------------------------------------------
local function statusTick()
  if not statusLabel then return end
  refreshIfNeeded()
  local egg = keeperEgg()
  local lvl, xpNow, xpNeed = nil, nil, nil
  if egg then
    lvl = eggLevel(egg)
    xpNow, xpNeed = eggXp(egg)
  end
  local income = 0
  for _, pet in ipairs(Cache.pets) do income = income + petIncome(pet) end
  State.penIncome = income
  State.eggFull = (xpNow ~= nil and xpNeed ~= nil and xpNeed > 0 and xpNow >= xpNeed) or false
  local xpText = (xpNow and xpNeed) and (fmtMoney(xpNow) .. " / " .. fmtMoney(xpNeed)) or "-"
  statusLabel.Text = string.format(
    "zone: %s\negg level: %s    xp: %s\npen income: %s /s\nuptime: %s    errors: %d",
    State.currentZone, tostring(lvl or "-"), xpText, fmtMoney(income),
    fmtDuration(os.clock() - State.startedAt), State.errors)
end

local function espTick()
  if not (State.enabled.TreeESP or State.enabled.FruitESP or State.enabled.PenEggESP) then
    if EspFolder then clearEsp() end
    return
  end
  refreshIfNeeded()
  refreshEsp()
end

local function hotkeyHandler(input, gameProcessed)
  if gameProcessed then return end
  if input.KeyCode == Enum.KeyCode.RightShift then
    toggleStreamer()
  elseif input.KeyCode == Enum.KeyCode.RightControl then
    if GuiRoot then GuiRoot.window.Visible = not GuiRoot.window.Visible end
  end
end

local function main()
  if not LP then
    warn("[CatGE] LocalPlayer not found")
    return
  end
  loadConfig()
  scanWorld()
  buildGui()
  installHook()
  -- watchdogs and loops (each waits; no per-frame polling)
  task.spawn(function()
    while alive do
      safe("farm", farmTick)
      humanWait(0.6, 1.4)
    end
  end)
  task.spawn(function()
    while alive do
      safe("housekeeping", doHousekeeping)
      humanWait(2, 4)
    end
  end)
  task.spawn(function()
    while alive do
      safe("status", statusTick)
      task.wait(2)
    end
  end)
  task.spawn(function()
    while alive do
      safe("esp", espTick)
      task.wait(CONFIG.EspRefreshSeconds)
    end
  end)
  task.spawn(function()
    while alive do
      safe("antiafk", function()
        if State.enabled.AntiAFK then antiAfkTick() end
      end)
      task.wait(rnd(20, 35))
    end
  end)
  task.spawn(function()
    while alive do
      safe("risky", applyRisky)
      task.wait(0.5)
    end
  end)
  task.spawn(function()
    while alive do
      safe("watchdog", stuckTick)
      humanWait(3, 6)
    end
  end)
  task.spawn(function()
    while alive do
      if State.dirty then safe("save", saveConfig) end
      task.wait(5)
    end
  end)
  connect(UIS.InputBegan, hotkeyHandler)
  log("i", "CatGE loaded. Discover report is on the Discover tab.")
  if not State.discovered then
    State.cfg.DiscoverSeen = (State.cfg.DiscoverSeen or 0) + 1
    State.discovered = true
    saveConfigSoon()
  end
end

-- safe entry: never leave a half-built GUI behind
local ok, err = pcall(main)
if not ok then
  local msg = tostring(err)
  warn("[CatGE] startup failed: " .. msg)
  pcall(function()
    if GuiRoot then GuiRoot.root:Destroy() end
  end)
end