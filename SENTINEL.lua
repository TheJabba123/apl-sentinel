--[[=====================================================================
  APL SENTINEL  v1.0.0  —  Anime Pixel Legends (FairsGames)
  Author: Sentinel Dev Team  ·  Watermark: "APL SENTINEL"
  Supported executors: Delta, Codex, Hydrogen, Krnl, Arceus X, Solara, Xeno
  ---------------------------------------------------------------------
  OPTIONAL SELF-UPDATE LOADER — uncomment and point at your own CDN:

  local SENTINEL_URL = "https://raw.githubusercontent.com/YOUR-ORG/apl-sentinel/main/sentinel.lua"
  if type(game) == "userdata" and type(game.HttpGet) == "function" then
      local okSrc, src = pcall(function() return game:HttpGet(SENTINEL_URL .. "?t=" .. os.time()) end)
      if okSrc and type(src) == "string" and #src > 2048 and not src:find("^{") then
          return loadstring(src)()
      end
  end
  ---------------------------------------------------------------------
  RISK DISCLAIMER (PLAIN ENGLISH):
  Automation violates the game's rules. Accounts can be kicked, rolled back
  or banned. There is NO such thing as "undetectable". Alt first. The risk
  is non-zero and yours. Nothing in here writes stats or grants currency.
=====================================================================]]

-- ═══════════════════════════════════════════════════════════════════════
-- 01 · ENVIRONMENT
-- ═══════════════════════════════════════════════════════════════════════
local Sentinel = {}
Sentinel.Name = "APL SENTINEL"
Sentinel.Version = "1.0.0"

-- forward declarations: these tables are filled in further down but are
-- referenced by helpers defined above their own section (Lua scoping rule).
local Config, State, Discovery, Diagnostics, SelfTest

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TPS = game:GetService("TeleportService")
local LPS = game:GetService("LocalizationService")
local LP = Players.LocalPlayer
local typeof = typeof or type

local ENV = {}
do
	ENV.hasWritefile = type(writefile) == "function"
	ENV.hasReadfile = type(readfile) == "function"
	ENV.hasIsfile = type(isfile) == "function"
	ENV.hasGetHui = type(gethui) == "function"
	ENV.hasClipboard = type(setclipboard) == "function"
	ENV.hasIdentify = type(identifyexecutor) == "function"
	ENV.hasRequest = type(request) == "function" or type(http_request) == "function"
	ENV.hasFiresignal = type(firesignal) == "function"
	ENV.hasTouchInterest = type(firetouchinterest) == "function"
	ENV.hasHook = type(hookmetamethod) == "function" and type(setreadonly) == "function"
	ENV.hasVim = true
	ENV.hasInvoke = true
	ENV.executor = "unknown"
	if ENV.hasIdentify then
		local okId, id = pcall(identifyexecutor)
		if okId and type(id) == "string" then ENV.executor = id end
	end
	ENV.genv = (type(getgenv) == "function" and (pcall(getgenv) and getgenv())) or _G
end
Sentinel.ENV = ENV

-- ═══════════════════════════════════════════════════════════════════════
-- 02 · UTIL
-- ═══════════════════════════════════════════════════════════════════════
local Util = {}
Sentinel.Util = Util

function Util.jit(base, pct)
	if type(base) ~= "number" then return 1 end
	if pct == nil then pct = 0.2 end
	if pct <= 0 then return base end
	local r = (math.random() * 2 - 1) * pct
	local v = base * (1 + r)
	if v < 0 then v = 0 end
	return v
end

function Util.clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function Util.clean(t)
	if type(t) ~= "string" then return "" end
	local out = (t:gsub("<.->", ""))
	out = (out:gsub("%s+", " "))
	return out
end

function Util.deepcopy(orig, seen)
	if type(orig) ~= "table" then return orig end
	seen = seen or {}
	if seen[orig] then return seen[orig] end
	local t = {}
	seen[orig] = t
	for k, v in pairs(orig) do t[Util.deepcopy(k, seen)] = Util.deepcopy(v, seen) end
	return t
end

function Util.roundTo(v, step)
	if step <= 0 then return v end
	return math.floor(v / step + 0.5) * step
end

local function jsonEsc(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		if c == '"' then return '\\"'
		elseif c == '\\' then return '\\\\'
		elseif c == '\n' then return '\\n'
		elseif c == '\r' then return '\\r'
		elseif c == '\t' then return '\\t'
		else return string.format('\\u%04x', string.byte(c)) end
	end) .. '"'
end

local function jsonEnc(v)
	local tv = type(v)
	if tv == "nil" then return "null"
	elseif tv == "boolean" or tv == "number" then return tostring(v)
	elseif tv == "string" then return jsonEsc(v)
	elseif tv == "table" then
		local n, isArr = 0, true
		for k in pairs(v) do
			n = n + 1
			if type(k) ~= "number" then isArr = false break end
		end
		local parts = {}
		if isArr and n == #v then
			for i = 1, #v do parts[#parts + 1] = jsonEnc(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		for k, val in pairs(v) do
			if type(k) == "string" or type(k) == "number" then
				parts[#parts + 1] = jsonEsc(tostring(k)) .. ":" .. jsonEnc(val)
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

function Util.jsonEncode(v) return jsonEnc(v) end

function Util.jsonDecode(s)
	if type(s) ~= "string" then return nil end
	local pos = 1
	local parseValue
	local function skip()
		while true do
			local c = s:sub(pos, pos)
			if c == " " or c == "\n" or c == "\r" or c == "\t" then pos = pos + 1 else break end
		end
	end
	local function fail(msg) error("json@" .. pos .. " " .. msg, 0) end
	local function parseString()
		pos = pos + 1
		local out = {}
		while true do
			local c = s:sub(pos, pos)
			if c == "" then fail("unterminated string") end
			if c == '"' then pos = pos + 1 break end
			if c == "\\" then
				local n = s:sub(pos + 1, pos + 1)
				pos = pos + 2
				if n == "n" then out[#out + 1] = "\n"
				elseif n == "t" then out[#out + 1] = "\t"
				elseif n == "r" then out[#out + 1] = "\r"
				elseif n == "u" then
					local hex = s:sub(pos, pos + 3)
					pos = pos + 4
					local cp = tonumber(hex, 16) or 63
					out[#out + 1] = utf8.char(cp)
				elseif n == "b" then out[#out + 1] = "\b"
				elseif n == "f" then out[#out + 1] = "\f"
				else out[#out + 1] = n end
			else
				out[#out + 1] = c
				pos = pos + 1
			end
		end
		return table.concat(out)
	end
	local function parseArray()
		pos = pos + 1
		local arr = {}
		skip()
		if s:sub(pos, pos) == "]" then pos = pos + 1 return arr end
		while true do
			skip()
			arr[#arr + 1] = parseValue()
			skip()
			local c = s:sub(pos, pos)
			if c == "," then pos = pos + 1
			elseif c == "]" then pos = pos + 1 break
			else fail("array") end
		end
		return arr
	end
	local function parseObject()
		pos = pos + 1
		local obj = {}
		skip()
		if s:sub(pos, pos) == "}" then pos = pos + 1 return obj end
		while true do
			skip()
			if s:sub(pos, pos) ~= '"' then fail("key") end
			local k = parseString()
			skip()
			if s:sub(pos, pos) ~= ":" then fail("colon") end
			pos = pos + 1
			skip()
			obj[k] = parseValue()
			skip()
			local c = s:sub(pos, pos)
			if c == "," then pos = pos + 1
			elseif c == "}" then pos = pos + 1 break
			else fail("object") end
		end
		return obj
	end
	parseValue = function()
		skip()
		local c = s:sub(pos, pos)
		if c == '"' then return parseString()
		elseif c == "{" then return parseObject()
		elseif c == "[" then return parseArray()
		elseif c == "t" then pos = pos + 4 return true
		elseif c == "f" then pos = pos + 5 return false
		elseif c == "n" then pos = pos + 4 return nil
		else
			local num = s:match("^-?%d+%.?%d*[eE]?[%+%-]?%d*", pos)
			if not num or num == "" then fail("value") end
			pos = pos + #num
			return tonumber(num)
		end
	end
	local ok, res = pcall(parseValue)
	if ok then return res end
	return nil
end

function Util.click(btn)
	if not btn or not btn.Parent then return false end
	if Config.clickMode ~= "signal" then
		local okVim = pcall(function()
			local p, sz = btn.AbsolutePosition, btn.AbsoluteSize
			local x, y = p.X + sz.X * 0.5, p.Y + sz.Y * 0.5
			local VIM = game:GetService("VirtualInputManager")
			VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.05)
			VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		if okVim then return true end
	end
	if ENV.hasFiresignal then
		if pcall(function() firesignal(btn.Activated) end) then return true end
		if pcall(function() firesignal(btn.MouseButton1Click) end) then return true end
	end
	if ENV.hasTouchInterest then
		if pcall(function()
			firetouchinterest(btn, btn, 0)
			task.wait(0.05)
			firetouchinterest(btn, btn, 1)
		end) then return true end
	end
	return false
end

function Util.copy(str)
	if type(str) ~= "string" then return false end
	if ENV.hasClipboard then
		if pcall(function() setclipboard(str) end) then return true end
	end
	if pcall(function() toclipboard(str) end) then return true end
	return false
end

function Util.log(msg)
	local line = "[" .. Sentinel.Name .. "] " .. tostring(msg)
	State:log(line)
	if Config.debug then pcall(function() print(line) end) end
end

-- currency: attributes -> ValueObjects -> leaderstats -> on-screen labels
local CUR_PATS = {
	gems = { "gem", "gems" },
	ore = { "ore" },
	tokens = { "cresttoken", "crest token", "crest_tokens", "tokens" },
	stones = { "awakeningstone", "awakening stone", "awakenstone", "stones" },
	level = { "level", "lvl" },
	shards = { "shard" },
	mytokens = { "mythictoken", "mythic token" },
}

function Util.currency(kind)
	local pats = CUR_PATS[kind] or { string.lower(kind) }
	local okAttr, attrs = pcall(function() return LP:GetAttributes() end)
	if okAttr and type(attrs) == "table" then
		for an, av in pairs(attrs) do
			local l = string.lower(an)
			for _, p in ipairs(pats) do
				if l:find(p, 1, true) then
					local n = tonumber(av)
					if n then return n end
				end
			end
		end
	end
	local okCh, kids = pcall(function() return LP:GetChildren() end)
	if okCh and kids then
		for _, d in ipairs(kids) do
			if d:IsA("ValueBase") then
				local l = string.lower(d.Name)
				for _, p in ipairs(pats) do
					if l:find(p, 1, true) then
						local n = tonumber(d.Value)
						if n then return n end
					end
				end
			end
		end
		local ls = LP:FindFirstChild("leaderstats")
		if ls then
			for _, d in ipairs(ls:GetChildren()) do
				local l = string.lower(d.Name)
				for _, p in ipairs(pats) do
					if l:find(p, 1, true) then
						local n = tonumber(d.Value)
						if n then return n end
					end
				end
			end
		end
	end
	local labels = Discovery:labels(0.6)
	for _, raw in ipairs(labels) do
		local t = string.lower(Util.clean(raw))
		for _, p in ipairs(pats) do
			if t:find(p, 1, true) then
				local num = t:match("([%d,]+%.?%d*)")
				if num then
					local n = tonumber((num:gsub(",", "")))
					if n and (kind == "level" and n < 5000 or kind ~= "level") then return n end
				end
			end
		end
	end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- 03 · CONFIG (single source of defaults)
-- ═══════════════════════════════════════════════════════════════════════
Config = {
	version = "1.0.0",
	debug = false,
	master = true,
	safeMode = false,
	learnShapes = false,
	clickMode = "auto",
	keybind = "RightShift",
	profile = "Grinder",

	ui = { x = 40, y = 60, collapsed = false, tab = "Farm", alpha = 1 },

	farm = {
		enabled = false,
		mode = "Story",
		difficulty = "Normal",
		stage = "Auto",
		retryDelay = 3,
		maxFailures = 3,
		autoUlt = true,
		maxSpeed = true,
		autoRetry = true,
		autoResume = true,
		placeUnits = true,
		respectLoadout = true,
		useRemotes = false,
	},

	summon = {
		enabled = false,
		banner = "Normal",
		batch = 10,
		cadence = 1.6,
		jitter = 0.35,
		gemReserve = 1200,
		maxPerMinute = 24,
		stopOnMythic = true,
		stopOnNew = false,
		dismissTrash = true,
		minRarity = "Mythic",
		pity = 5000,
		stopPityRemaining = 0,
	},

	manage = {
		enabled = false,
		upgradeHeroes = true,
		awaken = true,
		autoTeam = false,
		craftGear = false,
		upgradeGear = false,
		rollCrests = false,
		crestStopOnTarget = true,
		crestTarget = "S",
		crestTokenReserve = 0,
		stoneReserve = 6000,
		oreReserve = 5000,
	},

	rewards = {
		enabled = false,
		intervalMin = 15,
		chests = true,
		offline = true,
		events = true,
		guild = true,
		arena = true,
		tavern = true,
	},

	codes = {
		enabled = true,
		autoRedeem = true,
		redeemed = {},
		list = {
			{ code = "PIXELMAS", level = 25 },
			{ code = "CONTRACTQUEEN", level = 25 },
			{ code = "310KCCU", level = 55 },
			{ code = "200KCCU", level = 50 },
			{ code = "150KCCU", level = 50 },
			{ code = "100KCCU", level = 40 },
			{ code = "50KCCU", level = 30 },
		},
	},

	teleport = { bookmarks = {} },

	auction = {
		enabled = false,
		undercutPct = 3,
		slots = 3,
		tradeGuard = true,
		autoConfirm = false,
		guardText = "",
		guardWindow = 2.5,
		priceGuide = {},
	},

	team = {
		optIn = false,
		mode = "Boss",
		lightBackline = true,
		enemyElement = "Auto",
		preferAwakened = true,
	},

	notify = {
		toast = true,
		webhook = false,
		url = "",
		onRarePull = true,
		onBoss = true,
		onDisconnect = true,
		onComplete = false,
	},

	journal = { enabled = true },

	net = {
		maxPerMinute = 40,
		perRemotePerMinute = 14,
		retries = 2,
		microPause = true,
		adaptive = true,
	},

	antiAfk = { enabled = true, rejoinOnDisconnect = true, rejoinDelay = 12, restoreSession = true },

	arena = { enabled = false, surrenderOnLoss = true, maxRuns = 5 },

	pets = { enabled = false, useBeastEggs = false, minGrade = 110, shinyOnly = false },

	watch = { enabled = true, worldBoss = true, guildBoss = true, bossRushEgg = true },
}
Sentinel.Config = Config

local ConfigIO = {}
Sentinel.ConfigIO = ConfigIO
ConfigIO.path = "APL_SENTINEL_config.json"
ConfigIO.dirty = false
ConfigIO.inMemory = false

function ConfigIO.merge(dst, src)
	if type(src) ~= "table" then return dst end
	for k, v in pairs(src) do
		if type(v) == "table" and type(dst[k]) == "table" and k ~= "list" and k ~= "bookmarks" then
			ConfigIO.merge(dst[k], v)
		else
			dst[k] = v
		end
	end
	return dst
end

function ConfigIO.save()
	if not ENV.hasWritefile or not ENV.hasReadfile then
		ConfigIO.inMemory = true
		return false
	end
	local payload = Util.deepcopy(Config)
	payload._savedAt = os.time()
	local ok = pcall(function() writefile(ConfigIO.path, Util.jsonEncode(payload)) end)
	if ok then ConfigIO.dirty = false else ConfigIO.inMemory = true end
	return ok
end

function ConfigIO.load()
	if not (ENV.hasReadfile and (not ENV.hasIsfile or isfile(ConfigIO.path))) then
		ConfigIO.inMemory = true
		return false
	end
	local ok, raw = pcall(function() return readfile(ConfigIO.path) end)
	if not ok or type(raw) ~= "string" or #raw < 4 then return false end
	local data = Util.jsonDecode(raw)
	if type(data) ~= "table" then return false end
	ConfigIO.merge(Config, data)
	return true
end

-- ═══════════════════════════════════════════════════════════════════════
-- 04 · STATE + UNKNOWN LOG
-- ═══════════════════════════════════════════════════════════════════════
State = {
	startedAt = os.time(),
	master = true,
	status = { mode = "-", task = "-" },
	net = { cpm = 0, total = 0, fail = 0, lastErr = "" },
	health = {},
	tasks = {},
	unknown = {},
	logs = {},
	discovery = { remotes = 0, missing = {}, buttons = 0 },
	summon = { pulls = 0, best = "-", bestRank = 0, spent = 0, blocked = "", bannerName = "Normal", batch = 10 },
	farm = { runs = 0, fails = 0, streak = 0, phase = "off", waves = 0 },
	codes = { pending = nil, last = "-", done = 0 },
	watch = { worldBoss = "?", guildBoss = "?", bossRushEgg = "?" },
	currency = {},
	battle = { slot = 1 },
	config = { inMemory = false },
}
Sentinel.State = State

function State:log(line)
	State.logs[#State.logs + 1] = { t = os.time(), m = line }
	if #State.logs > 120 then table.remove(State.logs, 1) end
end

function State.setHealth(id, status, note)
	State.health[id] = { status = status, note = tostring(note or ""), at = os.time() }
end

function State.uptime()
	return math.max(0, os.time() - State.startedAt)
end

local Unknown = {}
Sentinel.Unknown = Unknown
Unknown.seen = {}

function Unknown:add(kind, raw)
	if raw == nil then return end
	local s = tostring(raw)
	if #s == 0 or #s > 60 then return end
	local key = tostring(kind) .. ":" .. s
	if Unknown.seen[key] then return end
	Unknown.seen[key] = true
	State.unknown[#State.unknown + 1] = { kind = kind, raw = s }
	if #State.unknown > 200 then table.remove(State.unknown, 1) end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 05 · CLASSIFIER
-- ═══════════════════════════════════════════════════════════════════════
local Classifier = {}
Sentinel.Classifier = Classifier

Classifier.RARITIES = {
	{ id = "Rare", rank = 1, pats = { "rare" } },
	{ id = "Epic", rank = 2, pats = { "epic" } },
	{ id = "Legendary", rank = 3, pats = { "legendary", "legend" } },
	{ id = "Mythic", rank = 4, pats = { "mythic", "mythical", "mytical" } },
	{ id = "Secret", rank = 5, pats = { "secret", "hidden" } },
	{ id = "Divine", rank = 6, pats = { "divine", "godly", "celestial" } },
}
Classifier.UNKNOWN_RARITY = { id = "Unknown", rank = 0 }

Classifier.TRAITS = {
	{ id = "Shiny", pats = { "shiny" } },
	{ id = "Awakened", pats = { "awakened", "awaken" } },
	{ id = "Divine", pats = { "divine" } },
	{ id = "Golden", pats = { "golden", "gold" } },
	{ id = "Rainbow", pats = { "rainbow" } },
	{ id = "Locked", pats = { "locked", "lock" } },
	{ id = "Cursed", pats = { "cursed" } },
	{ id = "Elite", pats = { "elite" } },
}

Classifier.ELEMENTS = {
	{ id = "Fire", pats = { "fire", "flame" } },
	{ id = "Water", pats = { "water", "tide" } },
	{ id = "Nature", pats = { "nature", "leaf", "forest" } },
	{ id = "Light", pats = { "light", "holy", "radiant" } },
	{ id = "Dark", pats = { "dark", "shadow", "void" } },
	{ id = "Neutral", pats = { "neutral", "none" } },
}

Classifier.ROLES = {
	{ id = "Tank", pats = { "tank", "guardian", "knight" } },
	{ id = "Healer", pats = { "healer", "heal", "medic" } },
	{ id = "Support", pats = { "support", "buffer", "caster" } },
	{ id = "Ranged", pats = { "ranged", "archer", "marksman" } },
	{ id = "Fighter", pats = { "fighter", "melee", "bruiser" } },
}

Classifier.MODES = {
	"Story", "Infinite", "Elemental Rush", "Boss Rush",
	"ABYSS Raid", "World Boss", "Guild Boss", "Owl Empress", "Krampus",
}

function Classifier.matchList(list, str)
	if type(str) ~= "string" then return nil end
	local s = string.lower(Util.clean(str))
	for _, e in ipairs(list) do
		for _, p in ipairs(e.pats) do
			if s == p then return e end
		end
	end
	for _, e in ipairs(list) do
		for _, p in ipairs(e.pats) do
			if s:find(p, 1, true) then return e end
		end
	end
	return nil
end

function Classifier.rarity(str)
	local r = Classifier.matchList(Classifier.RARITIES, str)
	if r then return r end
	if type(str) == "string" and #str > 0 then Unknown:add("rarity", str) end
	return Classifier.UNKNOWN_RARITY
end

function Classifier.rarityRaw(str)
	return Classifier.matchList(Classifier.RARITIES, str)
end

function Classifier.trait(str)
	local t = Classifier.matchList(Classifier.TRAITS, str)
	if t then return t end
	if type(str) == "string" and #str > 0 and #str < 24 then Unknown:add("trait", str) end
	return { id = "None" }
end

function Classifier.element(str) return Classifier.matchList(Classifier.ELEMENTS, str) or { id = "Neutral" } end
function Classifier.role(str) return Classifier.matchList(Classifier.ROLES, str) or { id = "Fighter" } end

function Classifier.mode(str)
	if type(str) ~= "string" then return nil end
	local s = string.lower(Util.clean(str))
	for _, m in ipairs(Classifier.MODES) do
		if string.lower(m) == s then return m end
	end
	for _, m in ipairs(Classifier.MODES) do
		local first = string.lower(m:match("%a+") or m)
		if s:find(first, 1, true) then return m end
	end
	Unknown:add("mode", str)
	return nil
end

-- highest rarity token found inside a blob of on-screen text
function Classifier.bestIn(text)
	if type(text) ~= "string" then return nil end
	local s = string.lower(text)
	local best = nil
	for _, r in ipairs(Classifier.RARITIES) do
		for _, p in ipairs(r.pats) do
			if s:find(p, 1, true) then
				if not best or r.rank > best.rank then best = r end
				break
			end
		end
	end
	if best then
		local name = text:match("([%w%s'%-]-)%s*" .. best.pats[1])
		return best, (name and Util.clean(name):sub(1, 40) or best.id)
	end
	return nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- 06 · DISCOVERY (fuzzy, cached, retryable)
-- ═══════════════════════════════════════════════════════════════════════
Discovery = {}
Sentinel.Discovery = Discovery

local UI_PATTERNS = {
	Play = { "play", "battle", "fight", "start", "enter" },
	AutoPick = { "autopick", "auto pick", "best party", "bestparty", "auto party", "autoparty" },
	Claim = { "claim", "collect", "receive", "take reward" },
	ClaimAll = { "claim all", "claimall", "collect all", "collectall" },
	Continue = { "continue", "next", "ok", "confirm", "yes", "proceed" },
	Skip = { "skip", "fast forward", "fastforward", "dismiss", "close", "x" },
	Speed = { "speed", "x2", "x3", "2x", "3x", "fast" },
	Auto = { "auto", "autobattle", "auto battle", "autoplay" },
	Summon = { "summon", "pull", "x10", "x1" },
	Summon10 = { "x10", "10x", "summon x10", "x 10", "pull 10" },
	Summon50 = { "x50", "50x", "summon x50", "x 50", "pull 50" },
	NormalLuck = { "normal", "standard", "luck normal" },
	Redeem = { "redeem", "claim code", "submit" },
	Exit = { "exit", "leave", "back", "return" },
	Menu = { "more", "menu", "shop", "hamburger" },
	Rewards = { "reward", "rewards", "mail", "gift" },
	Codes = { "code", "codes", "promo" },
	Guild = { "guild" },
	Arena = { "arena", "ranked" },
	Tavern = { "tavern", "quest board" },
	Blacksmith = { "blacksmith", "smith", "forge" },
	Heroes = { "hero", "heroes", "unit", "units" },
	SummonPanel = { "summon", "banner", "portal", "gacha" },
	Trade = { "trade", "plaza", "market" },
	Auction = { "auction", "house" },
	Story = { "story", "campaign", "adventure", "chapter" },
	Infinite = { "infinite", "endless" },
	Raid = { "raid", "abyss", "co-op", "coop" },
	BossRush = { "boss rush", "bossrush", "gauntlet" },
	ElementalRush = { "elemental rush", "elementalrush", "elemental" },
	WorldBoss = { "world boss", "worldboss", "global boss" },
	GuildBoss = { "guild boss", "guildboss" },
	OwlEmpress = { "owl empress", "owl", "empress" },
	Krampus = { "krampus" },
	Place = { "place", "deploy", "add unit", "formation" },
	Surrender = { "surrender", "forfeit", "give up" },
	Awaken = { "awaken", "ascend", "evolve" },
	Upgrade = { "upgrade", "level up", "enhance", "+" },
	Equip = { "equip", "use", "set" },
	RollCrest = { "roll", "reroll", "crest" },
	Craft = { "craft", "forge", "make" },
	Offline = { "offline", "afk reward", "idle reward" },
	CheckIn = { "check in", "checkin", "daily check" },
	Quest = { "quest", "mission", "dispatch" },
	Accept = { "accept", "offer", "trade", "confirm trade" },
	Boss = { "boss" },
	Dungeon = { "dungeon", "board" },
}
Discovery.UI_PATTERNS = UI_PATTERNS

-- canonical remote keys + fuzzy name patterns
local REMOTE_KEYS = {
	Summon = { pats = { "summon", "pull", "gacha", "rollhero" }, kind = "RemoteEvent" },
	Awaken = { pats = { "awaken", "ascend" }, kind = "RemoteEvent" },
	UpgradeHero = { pats = { "upgradehero", "herolevel", "levelup", "upgrade" }, kind = "RemoteEvent" },
	Craft = { pats = { "craft", "forge" }, kind = "RemoteEvent" },
	UpgradeGear = { pats = { "upgradegear", "refine", "limitbreak", "enhancegear" }, kind = "RemoteEvent" },
	Crest = { pats = { "crest", "crestroll" }, kind = "RemoteEvent" },
	RedeemCode = { pats = { "code", "redeem", "promo" }, kind = "RemoteFunction" },
	Claim = { pats = { "claim", "reward", "collect" }, kind = "RemoteEvent" },
	Offline = { pats = { "offline", "idle" }, kind = "RemoteFunction" },
	EquipTeam = { pats = { "equip", "party", "team", "loadout" }, kind = "RemoteEvent" },
	StartBattle = { pats = { "startbattle", "start", "battle", "enter", "play" }, kind = "RemoteEvent" },
	Place = { pats = { "place", "deploy", "formation" }, kind = "RemoteEvent" },
	AutoBattle = { pats = { "autobattle", "auto", "toggleauto" }, kind = "RemoteEvent" },
	Ultimate = { pats = { "ultimate", "ult", "castskill", "skill" }, kind = "RemoteEvent" },
	Speed = { pats = { "speed", "battlespeed" }, kind = "RemoteEvent" },
	BattleResult = { pats = { "result", "victory", "defeat", "finishbattle" }, kind = "RemoteEvent" },
	Auction = { pats = { "auction", "bid", "listing" }, kind = "RemoteEvent" },
	Trade = { pats = { "trade", "offer" }, kind = "RemoteEvent" },
	Guild = { pats = { "guild", "checkin", "donate" }, kind = "RemoteEvent" },
	PetRoll = { pats = { "hatch", "egg", "petroll" }, kind = "RemoteEvent" },
	Arena = { pats = { "arena", "ranked" }, kind = "RemoteEvent" },
	Teleport = { pats = { "teleport", "warp" }, kind = "RemoteEvent" },
}
Discovery.REMOTE_KEYS = REMOTE_KEYS

Discovery.KEYLIST = {}
do
	local keys = {}
	for k in pairs(REMOTE_KEYS) do keys[#keys + 1] = k end
	table.sort(keys)
	Discovery.KEYLIST = keys
end

Discovery.remotes = {}
Discovery._lastScan = 0

function Discovery:rescanRemotes()
	local list = {}
	local ok, descs = pcall(function() return RS:GetDescendants() end)
	if ok and descs then
		for _, d in ipairs(descs) do
			local cn = d.ClassName
			if cn == "RemoteEvent" or cn == "RemoteFunction" or cn == "UnreliableRemoteEvent" then
				list[#list + 1] = d
			end
		end
	end
	Discovery.remotes = {}
	for key, spec in pairs(REMOTE_KEYS) do
		local best, bestScore = nil, 0
		for _, inst in ipairs(list) do
			local nm = string.lower(inst.Name)
			local sc = 0
			for _, p in ipairs(spec.pats) do
				if nm == p then sc = math.max(sc, 100)
				elseif nm:sub(1, #p) == p then sc = math.max(sc, 72)
				elseif nm:find(p, 1, true) then sc = math.max(sc, 46) end
			end
			if sc > 0 then
				if spec.kind and inst.ClassName ~= spec.kind then sc = sc - 10 end
				if inst.ClassName == "UnreliableRemoteEvent" then sc = sc - 6 end
				if sc > bestScore then best, bestScore = inst, sc end
			end
		end
		if best and bestScore >= 44 then
			Discovery.remotes[key] = { inst = best, score = bestScore, kind = best.ClassName, key = key }
		end
	end
	Discovery._lastScan = os.clock()
end

function Discovery:Remote(key)
	local e = Discovery.remotes[key]
	if e and e.inst and e.inst.Parent then return e end
	if os.clock() - (Discovery._lastScan or 0) > 15 then
		pcall(Discovery.rescanRemotes, Discovery)
		return Discovery.remotes[key]
	end
	return nil
end

function Discovery:allButtons()
	local out = {}
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return out end
	local ok, descs = pcall(function() return pg:GetDescendants() end)
	if not ok or not descs then return out end
	for _, d in ipairs(descs) do
		if d:IsA("GuiButton") and d.Visible then out[#out + 1] = d end
	end
	State.discovery.buttons = #out
	return out
end

function Discovery:buttonText(b)
	local parts = { string.lower(b.Name) }
	if b:IsA("TextButton") or b:IsA("TextLabel") then
		parts[#parts + 1] = string.lower(Util.clean(b.Text))
	end
	local ok, kids = pcall(function() return b:GetChildren() end)
	if ok and kids then
		for _, t in ipairs(kids) do
			if t:IsA("TextLabel") then parts[#parts + 1] = string.lower(Util.clean(t.Text)) end
		end
	end
	return table.concat(parts, " ")
end

function Discovery:findButton(pats, opts)
	if type(pats) ~= "table" or #pats == 0 then return nil end
	opts = opts or {}
	local now = os.clock()
	if not Discovery._btnCache or now - (Discovery._btnAt or 0) > (opts.ttl or 0.3) then
		Discovery._btnCache = Discovery:allButtons()
		Discovery._btnAt = now
	end
	local best, bestScore = nil, 0
	for _, b in ipairs(Discovery._btnCache) do
		if b.Parent then
			local full = Discovery:buttonText(b)
			local sz = b.AbsoluteSize
			local sizeOk = (sz.X > 16 and sz.Y > 10)
			for _, p in ipairs(pats) do
				local sc = 0
				if full:find(p, 1, true) then sc = 40 + #p end
				if string.lower(b.Name):find(p, 1, true) then sc = sc + 22 end
				if sizeOk then sc = sc + 4 end
				if opts.exclude and full:find(opts.exclude, 1, true) then sc = 0 end
				if opts.parent and not b:IsDescendantOf(opts.parent) then sc = 0 end
				if sc > bestScore then best, bestScore = b, sc end
			end
		end
	end
	if bestScore > 0 then return best end
	return nil
end

function Discovery:labels(ttl)
	local now = os.clock()
	ttl = ttl or 0.5
	if Discovery._lbls and now - (Discovery._lblAt or 0) < ttl then return Discovery._lbls end
	local out = {}
	local pg = LP:FindFirstChild("PlayerGui")
	if pg then
		local ok, descs = pcall(function() return pg:GetDescendants() end)
		if ok and descs then
			for _, d in ipairs(descs) do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
					local t = d.Text
					if type(t) == "string" and #t > 0 then
						out[#out + 1] = t
						if #out > 900 then break end
					end
				end
			end
		end
	end
	Discovery._lbls = out
	Discovery._lblAt = now
	return out
end

function Discovery:joinTexts(ttl)
	local parts = Discovery:labels(ttl or 0.4)
	return string.lower(table.concat(parts, " "))
end

function Discovery:textScan(pats, ttl)
	local txt = Discovery:joinTexts(ttl)
	for _, p in ipairs(pats) do
		if txt:find(p, 1, true) then return true end
	end
	return false
end

function Discovery:findTextBox(pats)
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return nil end
	local ok, descs = pcall(function() return pg:GetDescendants() end)
	if not ok or not descs then return nil end
	for _, d in ipairs(descs) do
		if d:IsA("TextBox") and d.Visible then
			local nm = string.lower(d.Name .. " " .. tostring(d.PlaceholderText or "") .. " " .. tostring(d.Text))
			for _, p in ipairs(pats) do
				if nm:find(p, 1, true) then return d end
			end
		end
	end
	return nil
end

-- raw scrape; superseded by Signals (section 22b) which debounces it
function Discovery:InBattle()
	local playBtn = Discovery:findButton(UI_PATTERNS.Play)
	local surrBtn = Discovery:findButton(UI_PATTERNS.Surrender, { ttl = 0.5 })
	if surrBtn then return true end
	if playBtn and not surrBtn then return false end
	local custom = Config.farm.battleText
	if type(custom) == "string" and #custom > 2 then return Discovery:textScan({ string.lower(custom) }) end
	if Discovery:textScan({ "wave ", "turn ", "round ", "enemy hp", "energy:" }) then return true end
	return false
end

function Discovery:ResultScreen()
	local txt = Discovery:joinTexts(0.4)
	local verdict = nil
	if txt:find("victory", 1, true) or txt:find("cleared", 1, true) or txt:find("stage clear", 1, true) then verdict = "victory" end
	if txt:find("defeat", 1, true) or txt:find("you lost", 1, true) or txt:find("failed", 1, true) then verdict = "defeat" end
	local btn = Discovery:findButton({ "continue", "next stage", "next", "replay", "retry", "again", "claim", "ok" }, { ttl = 0.4 })
	if verdict then return { verdict = verdict, btn = btn } end
	if btn and (txt:find("reward", 1, true) or txt:find("obtained", 1, true)) then
		return { verdict = "victory", btn = btn }
	end
	return nil
end

-- hero metadata (multi-source, tolerant)
function Discovery:Heroes()
	local now = os.clock()
	if Discovery._heroes and now - (Discovery._heroAt or 0) < 5 then return Discovery._heroes end
	local list = {}
	local function gather(container)
		local ok, kids = pcall(function() return container:GetChildren() end)
		if not ok or not kids then return end
		for _, h in ipairs(kids) do
			local entry = { name = h.Name, inst = h, level = 0 }
			local attrs = nil
			pcall(function() attrs = h:GetAttributes() end)
			if type(attrs) == "table" then
				for an, av in pairs(attrs) do
					local l = string.lower(an)
					if l:find("rarit") or l:find("tier") then entry.rarity = Classifier.rarity(tostring(av))
					elseif l:find("role") then entry.role = Classifier.role(tostring(av))
					elseif l:find("element") or l == "elem" then entry.element = Classifier.element(tostring(av))
					elseif l:find("level") then entry.level = tonumber(av) or 0
					elseif l:find("awaken") then entry.awakened = (av == true) end
				end
			end
			local okc, hk = pcall(function() return h:GetDescendants() end)
			if okc and hk then
				for _, v in ipairs(hk) do
					if v:IsA("ValueBase") or v:IsA("StringValue") then
						local n = string.lower(v.Name)
						local val = v.Value
						if n:find("rarit") or n:find("tier") then entry.rarity = Classifier.rarity(tostring(val))
						elseif n:find("role") then entry.role = Classifier.role(tostring(val))
						elseif n:find("element") then entry.element = Classifier.element(tostring(val))
						elseif n:find("level") then entry.level = tonumber(val) or entry.level
						elseif n:find("awaken") then entry.awakened = (val == true or val == "true")
						end
					end
				end
			end
			if entry.rarity then
				entry.rarityId = entry.rarity.id
				entry.rarityRank = entry.rarity.rank
				entry.roleId = (entry.role and entry.role.id) or "Fighter"
				entry.elementId = (entry.element and entry.element.id) or "Neutral"
				list[#list + 1] = entry
			end
		end
	end
	local okCh, kids = pcall(function() return LP:GetChildren() end)
	if okCh and kids then
		for _, c in ipairs(kids) do
			local l = string.lower(c.Name)
			if l:find("hero") or l:find("unit") or l:find("squad") or l:find("roster") then gather(c) end
		end
	end
	local okRs, rsk = pcall(function() return RS:GetChildren() end)
	if okRs and rsk and #list == 0 then
		for _, c in ipairs(rsk) do
			local l = string.lower(c.Name)
			if l:find("hero") or l:find("unit") then gather(c) end
		end
	end
	Discovery._heroes = list
	Discovery._heroAt = now
	return list
end

-- ═══════════════════════════════════════════════════════════════════════
-- 07 · NET — the single remote choke point
-- ═══════════════════════════════════════════════════════════════════════
local Net = {}
Sentinel.Net = Net

Net.global = {}
Net.perKey = {}
Net.recent = {}
Net.backoff = {}
Net.cooldown = {}
Net.shapeIdx = {}
Net.failStreak = {}
Net.pauseUntil = 0
Net.nextPauseAt = os.clock() + math.random(25, 60)
Net.stats = { total = 0, ok = 0, fail = 0, lastErr = "" }
Net.Shapes = {}

local function trimWindow(list, now, window)
	local cut = now - window
	while #list > 0 and list[1] < cut do table.remove(list, 1) end
end

function Net.globalBudget()
	local b = Config.net.maxPerMinute
	if Config.safeMode then b = math.max(6, math.floor(b * 0.4)) end
	return b
end

function Net.keyBudget(key)
	local b = Config.net.perRemotePerMinute
	if key == "Summon" then b = Config.summon.maxPerMinute end
	if Config.safeMode then b = math.max(4, math.floor(b * 0.4)) end
	return b
end

function Net:ready(key)
	local now = os.clock()
	if now < Net.pauseUntil then return false, "micro-pause" end
	trimWindow(Net.global, now, 60)
	if #Net.global >= Net.globalBudget() then return false, "global budget" end
	local k = Net.perKey[key]
	if not k then k = {} Net.perKey[key] = k end
	trimWindow(k, now, 60)
	if #k >= Net.keyBudget(key) then return false, "remote budget" end
	local burst = 0
	for i = #k, 1, -1 do
		if now - k[i] < 2 then burst = burst + 1 else break end
	end
	if burst >= 3 then return false, "burst cap" end
	if now < (Net.cooldown[key] or 0) then return false, "backoff" end
	return true
end

function Net:waitSlot(key, timeout)
	local t0 = os.clock()
	while not Net:ready(key) do
		if os.clock() - t0 > (timeout or 8) then return false end
		task.wait(0.1)
	end
	return true
end

function Net:record(key, ok, ms)
	local now = os.clock()
	Net.global[#Net.global + 1] = now
	local k = Net.perKey[key]
	if not k then k = {} Net.perKey[key] = k end
	k[#k + 1] = now
	Net.stats.total = Net.stats.total + 1
	if ok then Net.stats.ok = Net.stats.ok + 1 else Net.stats.fail = Net.stats.fail + 1 end
	Net.recent[#Net.recent + 1] = { t = now, key = key, ok = ok, ms = ms or 0 }
	if #Net.recent > 400 then table.remove(Net.recent, 1) end
end

-- for click-path actions: meter the click so budgets stay honest
function Net:Acquire(key, timeout)
	if not Net:waitSlot(key, timeout or 8) then return false end
	Net:record(key, true, 0)
	return true
end

function Net:penalize(key)
	if not Config.net.adaptive then return end
	local b = (Net.backoff[key] or 1) * 1.4
	if b > 4 then b = 4 end
	Net.backoff[key] = b
	Net.cooldown[key] = os.clock() + Util.jit(2.0 * b, 0.3)
end

function Net:relax(key)
	local b = (Net.backoff[key] or 1) * 0.97
	if b < 1 then b = 1 end
	Net.backoff[key] = b
	if (Net.cooldown[key] or 0) < os.clock() then Net.cooldown[key] = 0 end
end

function Net:PenalizeAll(reason)
	for key in pairs(REMOTE_KEYS) do
		local b = (Net.backoff[key] or 1) * 1.6
		if b > 4 then b = 4 end
		Net.backoff[key] = b
		Net.cooldown[key] = os.clock() + Util.jit(1.5 * b, 0.3)
	end
	Net.stats.lastErr = "rollback suspected: " .. tostring(reason)
	Util.log("adaptive throttle: " .. tostring(reason))
end

function Net:buildArgs(key, si)
	local shapes = Net.Shapes[key]
	if not shapes then return nil end
	local f = shapes[si]
	if type(f) ~= "function" then return nil end
	local ok, res = pcall(f)
	if ok and type(res) == "table" then return table.pack(table.unpack(res)) end
	return nil
end

function Net:raw(key, entry, args)
	local inst = entry.inst
	local t0 = os.clock()
	local ok, res
	if entry.kind == "RemoteFunction" then
		ok, res = pcall(function() return inst:InvokeServer(table.unpack(args, 1, args.n)) end)
		if ok and (res == nil or res == false) then ok = false res = "empty invoke result" end
	else
		ok, res = pcall(function() return inst:FireServer(table.unpack(args, 1, args.n)) end)
	end
	local ms = (os.clock() - t0) * 1000
	Net:record(key, ok and true or false, ms)
	if ok then
		Net:relax(key)
		Net.failStreak[key] = 0
	else
		Net.failStreak[key] = (Net.failStreak[key] or 0) + 1
	end
	return ok, res
end

-- THE choke point. Everything remote goes through here.
function Net:Call(key, ...)
	local userArgs = table.pack(...)
	local retries = math.max(0, Config.net.retries or 0)
	local lastErr = "not attempted"
	for attempt = 0, retries do
		local entry = Discovery:Remote(key)
		if not entry then
			pcall(Discovery.rescanRemotes, Discovery)
			entry = Discovery:Remote(key)
		end
		if not entry then
			Net.stats.lastErr = tostring(key) .. ": unresolved remote"
			State.net.lastErr = Net.stats.lastErr
			State.setHealth("Net", "Degraded", "unresolved " .. tostring(key))
			return false, "unresolved"
		end
		local shapes = Net.Shapes[key] or {}
		local startIdx = Net.shapeIdx[key] or 0
		for off = 0, #shapes do
			local si = startIdx + off
			if si > #shapes then si = si - (#shapes + 1) end
			local args = nil
			if si == 0 then args = userArgs else args = Net:buildArgs(key, si) end
			if args then
				if not Net:waitSlot(key, 10) then lastErr = "throttled" break end
				local ok, res = Net:raw(key, entry, args)
				if ok then
					Net.shapeIdx[key] = si
					State.net.lastErr = ""
					return true, res
				end
				lastErr = tostring(res)
			end
		end
		if attempt < retries then task.wait(Util.jit(0.45 + attempt * 0.3, 0.4)) end
	end
	Net:penalize(key)
	Net.stats.lastErr = tostring(key) .. ": " .. tostring(lastErr)
	State.net.lastErr = Net.stats.lastErr
	return false, lastErr
end

function Net:tick()
	local now = os.clock()
	State.net.cpm = 0
	for i = #Net.recent, 1, -1 do
		local e = Net.recent[i]
		if now - e.t <= 60 then State.net.cpm = State.net.cpm + 1 else break end
	end
	State.net.total = Net.stats.total
	State.net.fail = Net.stats.fail
	if Config.net.microPause and now >= Net.nextPauseAt then
		Net.pauseUntil = now + Util.jit(2.4, 0.4)
		Net.nextPauseAt = now + math.random(45, 95)
	end
	for key, b in pairs(Net.backoff) do
		if b > 1 and (Net.cooldown[key] or 0) < now then
			local nb = b * 0.99
			if nb < 1 then nb = 1 end
			Net.backoff[key] = nb
		end
	end
end

-- arg-shape fallbacks (auto-tried on failure, winner cached)
Net.Shapes = {
	Summon = {
		function() return { State.summon.bannerName or "Normal", State.summon.batch or 10 } end,
		function() return { "Normal", 10 } end,
		function() return { 10 } end,
		function() return { "Normal" } end,
		function() return {} end,
	},
	RedeemCode = {
		function() return { State.codes.pending or "" } end,
		function() return { { code = State.codes.pending or "" } } end,
		function() return { "codes", State.codes.pending or "" } end,
		function() return {} end,
	},
	StartBattle = {
		function() return { State.farm.modeIndex or 1, State.farm.stageIndex or 1, State.farm.diffIndex or 1 } end,
		function() return { State.farm.modeIndex or 1, State.farm.stageIndex or 1 } end,
		function() return {} end,
	},
	Place = {
		function() return { State.farm.formation or 1 } end,
		function() return {} end,
	},
	Ultimate = {
		function() return { State.battle.slot or 1 } end,
		function() return {} end,
	},
	Claim = {
		function() return { "all" } end,
		function() return { "daily" } end,
		function() return {} end,
	},
	Awaken = {
		function() return { State.manage.heroId or "" } end,
		function() return {} end,
	},
	UpgradeHero = {
		function() return { State.manage.heroId or "", 1 } end,
		function() return { State.manage.heroId or "" } end,
		function() return {} end,
	},
	Craft = {
		function() return { "weapon" } end,
		function() return {} end,
	},
	UpgradeGear = {
		function() return { State.manage.gearSlot or 1 } end,
		function() return {} end,
	},
	Crest = {
		function() return { State.manage.crestSlot or 1 } end,
		function() return {} end,
	},
	EquipTeam = {
		function() return { "auto" } end,
		function() return {} end,
	},
	AutoBattle = {
		function() return { true } end,
		function() return {} end,
	},
	Speed = {
		function() return { 3 } end,
		function() return {} end,
	},
	Guild = {
		function() return { "checkin" } end,
		function() return {} end,
	},
	PetRoll = {
		function() return { Config.pets.useBeastEggs and "beast" or "pet", 1 } end,
		function() return { 1 } end,
		function() return {} end,
	},
	Arena = {
		function() return { "fight" } end,
		function() return {} end,
	},
}

-- optional Learn mode: record real button-press arg shapes (off by default)
function Net:enableLearn()
	if not Config.learnShapes then return end
	if not ENV.hasHook then
		Util.log("learnShapes: hookmetamethod unavailable")
		return
	end
	if Net._learning then return end
	Net._learning = true
	task.spawn(function()
		pcall(function()
			local mt = getrawmetatable(game)
			local old = mt.__namecall
			setreadonly(mt, false)
			mt.__namecall = newcclosure(function(self, ...)
				local method = getnamecallmethod()
				if method == "FireServer" or method == "InvokeServer" then
					if Config.learnShapes then
						local ok, nm = pcall(function() return string.lower(self.Name) end)
						if ok and nm then
							for key, spec in pairs(REMOTE_KEYS) do
								for _, p in ipairs(spec.pats) do
									if nm:find(p, 1, true) then
										local args = table.pack(...)
										local sample = {}
										for i = 1, math.min(args.n, 4) do
											sample[i] = type(args[i]) == "table" and "<table>" or args[i]
										end
										Net.learned = Net.learned or {}
										Net.learned[key] = sample
										break
									end
								end
							end
						end
					end
				end
				return old(self, ...)
			end)
			setreadonly(mt, true)
		end)
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 08 · NOTIFY
-- ═══════════════════════════════════════════════════════════════════════
local Notify = {}
Sentinel.Notify = Notify

function Notify:webhook(text)
	if not Config.notify.webhook then return end
	if type(Config.notify.url) ~= "string" or #Config.notify.url < 12 then return end
	if not ENV.hasRequest then return end
	task.spawn(function()
		pcall(function()
			local opts = {
				Url = Config.notify.url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = Util.jsonEncode({ content = "**APL SENTINEL** · " .. tostring(text) }),
			}
			if type(request) == "function" then request(opts) else http_request(opts) end
		end)
	end)
end

function Notify:push(text, kind)
	State.lastNotify = tostring(text)
	if Config.notify.toast and Sentinel.UI and Sentinel.UI.toast then
		pcall(Sentinel.UI.toast, Sentinel.UI, tostring(text), kind)
	end
end

function Notify:event(text)
	Notify:push(text)
	Notify:webhook(text)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 09 · SERVICE · JOURNAL
-- ═══════════════════════════════════════════════════════════════════════
local Journal = {}
Sentinel.Journal = Journal

Journal.first = nil
Journal.last = nil
Journal.stats = { pulls = 0, best = "-", bestRank = 0, runs = 0, fails = 0, waves = 0 }

function Journal:sample()
	if not Config.journal.enabled then return end
	local snap = {
		t = os.time(),
		gems = Util.currency("gems"),
		ore = Util.currency("ore"),
		tokens = Util.currency("tokens"),
		stones = Util.currency("stones"),
		level = Util.currency("level"),
	}
	State.currency = snap
	if not Journal.first or not Journal.first.gems then Journal.first = snap end
	-- rollback detection: gems dropped > 40% with no summon in the last 20s
	if Journal.last and Journal.last.gems and snap.gems and not Config.safeMode then
		local drop = Journal.last.gems - snap.gems
		if drop > 0 and drop > Journal.last.gems * 0.4 and drop > 5000 then
			local refTime = Sentinel.Summon and Sentinel.Summon.lastAt or 0
			if os.clock() - refTime > 20 then
				Net:PenalizeAll("gems dropped " .. tostring(math.floor(drop)))
			end
		end
	end
	Journal.last = snap
	-- wave tracking
	local txt = Discovery:joinTexts(0.2)
	local wave = tonumber(txt:match("wave%s+(%d+)"))
	if wave and wave > (Journal.stats.waves or 0) then
		Journal.stats.waves = wave
		State.farm.waves = wave
	end
end

function Journal:hours()
	local f = Journal.first
	if not f then return 0 end
	local dt = math.max(1, os.time() - f.t)
	return dt / 3600
end

function Journal:rate(field)
	local f = Journal.first
	local l = Journal.last
	if not f or not l or not f[field] or not l[field] then return nil end
	local dt = Journal:hours()
	if dt <= 0 then return nil end
	return (l[field] - f[field]) / dt
end

function Journal:summary()
	local lines = {}
	lines[#lines + 1] = "APL SENTINEL v" .. Sentinel.Version .. " · session " .. Diagnostics:clock(State.uptime())
	local function rateLine(name, field)
		local r = Journal:rate(field)
		if r then lines[#lines + 1] = string.format("%-10s %s/hr", name, tostring(math.floor(r))) end
	end
	rateLine("gems", "gems")
	rateLine("ore", "ore")
	rateLine("tokens", "tokens")
	rateLine("stones", "stones")
	lines[#lines + 1] = "pulls: " .. tostring(Journal.stats.pulls) .. " · best: " .. tostring(Journal.stats.best)
	lines[#lines + 1] = "runs: " .. tostring(Journal.stats.runs) .. " · fails: " .. tostring(Journal.stats.fails)
	lines[#lines + 1] = "highest wave seen: " .. tostring(Journal.stats.waves)
	return table.concat(lines, "\n")
end

function Journal:copy()
	local ok = Util.copy(Journal:summary())
	Notify:push(ok and "Session summary copied" or "Clipboard unavailable")
	return ok
end

-- ═══════════════════════════════════════════════════════════════════════

-- 10 · SERVICE · TELEPORT (panel navigation + bookmarks)
-- ═══════════════════════════════════════════════════════════════════════
local Teleport = {}
Sentinel.Teleport = Teleport

Teleport.routes = {
	Summon = { "Menu", "SummonPanel" },
	Rewards = { "Menu", "Rewards" },
	Codes = { "Menu", "Rewards", "Codes" },
	Guild = { "Menu", "Guild" },
	Arena = { "Menu", "Arena" },
	Tavern = { "Menu", "Tavern" },
	Blacksmith = { "Menu", "Blacksmith" },
	Heroes = { "Menu", "Heroes" },
	Trade = { "Menu", "Trade" },
	Auction = { "Menu", "Auction" },
	Boss = { "Play", "Raid" },
	Dungeon = { "Play", "BossRush" },
	Story = { "Play", "Story" },
	Infinite = { "Play", "Infinite" },
	ElementalRush = { "Play", "ElementalRush" },
	BossRush = { "Play", "BossRush" },
	Raid = { "Play", "Raid" },
	WorldBoss = { "Play", "WorldBoss" },
	GuildBoss = { "Play", "GuildBoss" },
	OwlEmpress = { "Play", "Raid", "OwlEmpress" },
	Krampus = { "Play", "Raid", "Krampus" },
}

Teleport.modeRoutes = {
	["Story"] = "Story",
	["Infinite"] = "Infinite",
	["Elemental Rush"] = "ElementalRush",
	["Boss Rush"] = "BossRush",
	["ABYSS Raid"] = "Raid",
	["World Boss"] = "WorldBoss",
	["Guild Boss"] = "GuildBoss",
	["Owl Empress"] = "OwlEmpress",
	["Krampus"] = "Krampus",
}

function Teleport:Go(name)
	local route = Teleport.routes[name]
	if not route then return false, "unknown route " .. tostring(name) end
	for i, stepKey in ipairs(route) do
		local pats = UI_PATTERNS[stepKey]
		local btn = Discovery:findButton(pats, { ttl = 0.25 })
		if btn then
			if not Net:Acquire("Teleport", 4) then return false, "throttled" end
			Util.click(btn)
			task.wait(Util.jit(0.34, 0.25))
		elseif not (i == 1 and (stepKey == "Menu" or stepKey == "Play")) then
			State.setHealth("Teleport", "Needs setup", "missing " .. stepKey)
			return false, "no button for " .. stepKey
		end
	end
	State.setHealth("Teleport", "OK", name)
	return true
end

function Teleport:GoMode(modeName)
	local routeKey = Teleport.modeRoutes[modeName]
	if not routeKey then
		Unknown:add("mode", modeName)
		return false, "unknown mode"
	end
	return Teleport:Go(routeKey)
end

function Teleport:SaveBookmark(i)
	local char = LP.Character
	if not char then return false, "no character" end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false, "no root part" end
	local ok, cf = pcall(function() return hrp.CFrame end)
	if not ok or not cf then return false, "no pivot" end
	Config.teleport.bookmarks[i] = { x = cf.Position.X, y = cf.Position.Y, z = cf.Position.Z }
	ConfigIO.dirty = true
	return true
end

function Teleport:GoBookmark(i)
	local b = Config.teleport.bookmarks[i]
	if not b then return false, "empty bookmark" end
	local char = LP.Character
	if not char then return false, "no character" end
	local ok = pcall(function()
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local cf = CFrame.new(b.x, b.y + 3, b.z)
		if hrp then hrp.CFrame = cf else char:PivotTo(cf) end
	end)
	return ok
end

-- ═══════════════════════════════════════════════════════════════════════
-- 11 · SERVICE · FARM (auto battle + mode loop)
-- ═══════════════════════════════════════════════════════════════════════
local Farm = {}
Sentinel.Farm = Farm

Farm.phase = "off"
Farm.phaseAt = 0
Farm.timeout = 8
Farm.nextTry = 0
Farm.nextAssist = 0

local function setPhase(p)
	Farm.phase = p
	Farm.phaseAt = os.clock()
	State.farm.phase = p
end

function Farm:ensureAuto()
	if not Config.farm.autoUlt then return end
	local btn = Discovery:findButton({ "auto battle", "auto-battle", "autobattle", "auto" }, { exclude = "autopick", ttl = 0.4 })
	if not btn then return end
	local t = Discovery:buttonText(btn)
	if t:find("manual", 1, true) or t:find("off", 1, true) then
		Net:Acquire("AutoBattle", 3)
		Util.click(btn)
	end
end

function Farm:ensureSpeed()
	if not Config.farm.maxSpeed then return end
	local btn = Discovery:findButton({ "speed", "x1", "x2", "x3", "1x", "2x" }, { ttl = 0.4 })
	if not btn then return end
	local t = Discovery:buttonText(btn)
	if t:find("x3", 1, true) or t:find("3x", 1, true) then return end
	for _ = 1, 3 do
		Net:Acquire("Speed", 3)
		Util.click(btn)
		task.wait(Util.jit(0.15, 0.3))
		btn = Discovery:findButton({ "speed", "x1", "x2", "x3", "1x", "2x" }, { ttl = 0.15 })
		if not btn then break end
		local nt = Discovery:buttonText(btn)
		if nt:find("x3", 1, true) or nt:find("3x", 1, true) then break end
	end
end

function Farm:CombatAssist()
	local now = os.clock()
	if now < Farm.nextAssist then return end
	Farm.nextAssist = now + Util.jit(1.8, 0.3)
	Farm:ensureAuto()
	Farm:ensureSpeed()
end

function Farm:PlaceUnits()
	local c = Config.farm
	if not c.placeUnits then return end
	if c.respectLoadout then
		-- never overwrite a manual loadout: only use the game's own QoL button
		local ap = Discovery:findButton(UI_PATTERNS.AutoPick, { ttl = 0.3 })
		if ap then
			Net:Acquire("EquipTeam", 3)
			Util.click(ap)
			task.wait(Util.jit(0.3, 0.3))
		end
		return
	end
	for _ = 1, 4 do
		local pb = Discovery:findButton(UI_PATTERNS.Place, { ttl = 0.25 })
		if not pb then break end
		Net:Acquire("Place", 3)
		Util.click(pb)
		task.wait(Util.jit(0.18, 0.3))
	end
end

function Farm:Enter(force)
	local c = Config.farm
	State.status.task = "entering " .. tostring(c.mode)
	local ok, err = Teleport:GoMode(c.mode)
	if not ok then
		State.setHealth("Farm", "Needs setup", tostring(err))
		setPhase("idle")
		Farm.nextTry = os.clock() + Util.jit(c.retryDelay, 0.3)
		return false
	end
	local db = Discovery:findButton({ string.lower(c.difficulty), string.lower(c.difficulty):sub(1, 1) .. "iff" }, { ttl = 0.3 })
	if db then
		Net:Acquire("StartBattle", 3)
		Util.click(db)
		task.wait(Util.jit(0.25, 0.3))
	end
	if c.stage ~= "Auto" then
		local sb = Discovery:findButton({ "stage " .. tostring(c.stage), "chapter", tostring(c.stage) }, { ttl = 0.3 })
		if sb then
			Util.click(sb)
			task.wait(Util.jit(0.22, 0.3))
		end
	end
	local play = Discovery:findButton(UI_PATTERNS.Play, { ttl = 0.3 })
	if not play then
		if not force then State.setHealth("Farm", "Needs setup", "Play button not found") end
		return false
	end
	Net:Acquire("StartBattle", 4)
	Util.click(play)
	task.wait(Util.jit(0.7, 0.3))
	Farm:PlaceUnits()
	Farm:CombatAssist()
	State.setHealth("Farm", "OK", tostring(c.mode))
	setPhase("battle")
	return true
end

-- NOTE: this version is superseded by the one in section 22b (Hardening
-- Pass 1), which reads the debounced Signals snapshot and checks the result
-- screen BEFORE the in-battle state. Kept here for reference only.

function Farm:Tick()
	local c = Config.farm
	if not c.enabled or not Config.master then
		State.status.mode = "idle"
		State.status.task = "off"
		return
	end
	State.status.mode = c.mode .. " · " .. c.difficulty
	local now = os.clock()
	if now - Farm.phaseAt > Farm.timeout then setPhase("idle") end
	if Discovery:InBattle() then
		State.status.task = "in battle"
		State.farm.phase = "battle"
		Farm:CombatAssist()
		State.setHealth("Farm", "OK", "fighting " .. tostring(c.mode))
		return
	end
	local res = Discovery:ResultScreen()
	if res then
		State.status.task = "result: " .. tostring(res.verdict)
		State.farm.phase = "result"
		if res.verdict == "defeat" then
			State.farm.streak = (State.farm.streak or 0) + 1
			State.farm.fails = (State.farm.fails or 0) + 1
			Journal.stats.fails = (Journal.stats.fails or 0) + 1
		else
			State.farm.streak = 0
			State.farm.runs = (State.farm.runs or 0) + 1
			Journal.stats.runs = (Journal.stats.runs or 0) + 1
		end
		if res.btn then
			Net:Acquire("Claim", 3)
			Util.click(res.btn)
			task.wait(Util.jit(0.4, 0.3))
		end
		if res.verdict == "defeat" then
			if not c.autoRetry then return end
			if State.farm.streak >= (c.maxFailures or 3) then
				local exitBtn = Discovery:findButton(UI_PATTERNS.Exit, { ttl = 0.3 })
				if exitBtn then Util.click(exitBtn) end
				State.farm.streak = 0
				Farm.nextTry = os.clock() + Util.jit(c.retryDelay, 0.3)
				setPhase("idle")
				State.setHealth("Farm", "Degraded", "defeat streak, retrying")
				Notify:push("Defeat streak — retrying " .. tostring(c.mode))
			end
		end
		return
	end
	if os.clock() < Farm.nextTry then
		State.status.task = "waiting to retry"
		return
	end
	if c.autoResume or Farm.phase == "off" then
		Farm:Enter()
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 12 · SERVICE · SUMMON
-- ═══════════════════════════════════════════════════════════════════════
local Summon = {}
Sentinel.Summon = Summon

Summon.lastAt = 0
Summon.scanAt = 0
Summon.dismissAt = 0
Summon.dismissLeft = 0
Summon.stopFlag = false

local BATCH_COST = { [1] = 60, [10] = 600, [50] = 3000 }

function Summon:batchPatterns()
	local b = Config.summon.batch
	if b >= 50 then return UI_PATTERNS.Summon50 end
	if b >= 10 then return UI_PATTERNS.Summon10 end
	return { "summon x1", "summon", "pull", "x1" }
end

function Summon:scanReveal()
	local txt = Discovery:joinTexts(0.2)
	if type(txt) ~= "string" or #txt < 4 then return end
	local r, name = Classifier.bestIn(txt)
	if not r then return end
	Journal.stats.pulls = Journal.stats.pulls + 1
	State.summon.pulls = (State.summon.pulls or 0) + 1
	if r.rank > (State.summon.bestRank or 0) then
		State.summon.bestRank = r.rank
		State.summon.best = (name or r.id) .. " (" .. r.id .. ")"
		Journal.stats.best = State.summon.best
		if Config.notify.onRarePull and r.rank >= 4 then
			Notify:event("Pull: " .. State.summon.best)
		end
		if Config.summon.stopOnMythic and r.rank >= 4 then
			Summon.stopFlag = true
			State.summon.blocked = "stop-on-mythic hit"
		end
	end
end

function Summon:Tick()
	local c = Config.summon
	if not c.enabled or not Config.master then return end
	local now = os.clock()
	State.status.mode = "summon " .. tostring(c.banner) .. " x" .. tostring(c.batch)
	-- reveal handling first (cheap, bounded)
	if now < Summon.scanAt and Summon.dismissLeft > 0 and now >= Summon.dismissAt then
		local skip = Discovery:findButton(UI_PATTERNS.Skip, { exclude = "autopick", ttl = 0.2 })
		if skip then
			Util.click(skip)
			Summon.dismissLeft = Summon.dismissLeft - 1
			Summon.dismissAt = os.clock() + Util.jit(0.35, 0.3)
		else
			Summon.dismissLeft = 0
		end
	end
	if Summon.scanAt > 0 and now >= Summon.scanAt then
		Summon.scanAt = 0
		Summon:scanReveal()
		if c.dismissTrash then Summon.dismissLeft = 8 else Summon.dismissLeft = 0 end
		Summon.dismissAt = os.clock() + Util.jit(0.3, 0.3)
	end
	if Summon.stopFlag then
		State.status.task = "stopped: " .. tostring(State.summon.blocked)
		return
	end
	local gap = Util.jit(c.cadence, c.jitter)
	if now - (Summon.lastAt or 0) < gap then return end
	local cost = BATCH_COST[c.batch] or 600
	if c.banner ~= "Normal" then cost = cost * 10 end
	local gems = Util.currency("gems")
	if gems and gems < (c.gemReserve + cost) then
		State.summon.blocked = "gem reserve (" .. tostring(gems) .. ")"
		State.status.task = "reserve met, idling"
		State.setHealth("Summon", "OK", "waiting on gems")
		return
	end
	if not Discovery:findButton(Summon:batchPatterns(), { ttl = 0.3 }) then
		local okNav = Teleport:Go("Summon")
		if not okNav then
			State.setHealth("Summon", "Needs setup", "summon panel")
			if not Discovery:Remote("Summon") then return end
		end
	end
	local btn = Discovery:findButton(Summon:batchPatterns(), { ttl = 0.25 })
	State.summon.bannerName = c.banner
	State.summon.batch = c.batch
	if btn then
		if not Net:Acquire("Summon", 6) then return end
		Summon.lastAt = os.clock()
		Util.click(btn)
		State.summon.spent = (State.summon.spent or 0) + cost
		Summon.scanAt = os.clock() + Util.jit(0.95, 0.3)
		State.status.task = "pulled x" .. tostring(c.batch)
		State.setHealth("Summon", "OK", "human cadence")
		State.summon.blocked = ""
	else
		local ok = Net:Call("Summon", c.banner, c.batch)
		Summon.lastAt = os.clock()
		if ok then
			Summon.scanAt = os.clock() + Util.jit(0.95, 0.3)
			State.setHealth("Summon", "OK", "remote path")
		else
			State.setHealth("Summon", "Degraded", "summon call failed")
		end
	end
	if State.summon.pulls > 0 and c.pity > 0 then
		State.summon.pityLeft = c.pity - (State.summon.pulls % c.pity)
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 13 · SERVICE · MANAGE (heroes, gear, crests)
-- ═══════════════════════════════════════════════════════════════════════
local Manage = {}
Sentinel.Manage = Manage

Manage.cursor = 0
Manage.crestDone = false
Manage.actions = {
	{
		id = "upgradeHeroes",
		on = function() return Config.manage.upgradeHeroes end,
		fn = function()
			if not Discovery:findButton(UI_PATTERNS.Upgrade, { ttl = 0.3 }) then Teleport:Go("Heroes") end
			for _ = 1, 5 do
				local b = Discovery:findButton(UI_PATTERNS.Upgrade, { ttl = 0.2 })
				if not b then break end
				if not Net:Acquire("UpgradeHero", 4) then break end
				Util.click(b)
				task.wait(Util.jit(0.22, 0.3))
			end
		end,
	},
	{
		id = "awaken",
		on = function() return Config.manage.awaken end,
		fn = function()
			local stones = Util.currency("stones")
			if stones and stones < (Config.manage.stoneReserve or 6000) then return end
			local b = Discovery:findButton(UI_PATTERNS.Awaken, { ttl = 0.3 })
			if not b then
				Teleport:Go("Heroes")
				b = Discovery:findButton(UI_PATTERNS.Awaken, { ttl = 0.2 })
			end
			if b then
				Net:Acquire("Awaken", 4)
				Util.click(b)
				task.wait(Util.jit(0.3, 0.3))
			end
		end,
	},
	{
		id = "autoTeam",
		on = function() return Config.manage.autoTeam end,
		fn = function()
			local b = Discovery:findButton(UI_PATTERNS.AutoPick, { ttl = 0.3 })
			if b then
				Net:Acquire("EquipTeam", 4)
				Util.click(b)
				task.wait(Util.jit(0.3, 0.3))
			end
		end,
	},
	{
		id = "craftGear",
		on = function() return Config.manage.craftGear end,
		fn = function()
			local ore = Util.currency("ore")
			if ore and ore < (Config.manage.oreReserve or 0) then return end
			if not Discovery:findButton(UI_PATTERNS.Craft, { ttl = 0.3 }) then Teleport:Go("Blacksmith") end
			local b = Discovery:findButton(UI_PATTERNS.Craft, { ttl = 0.2 })
			if b then
				Net:Acquire("Craft", 4)
				Util.click(b)
				task.wait(Util.jit(0.35, 0.3))
			end
		end,
	},
	{
		id = "upgradeGear",
		on = function() return Config.manage.upgradeGear end,
		fn = function()
			if not Discovery:findButton(UI_PATTERNS.Upgrade, { ttl = 0.3 }) then Teleport:Go("Blacksmith") end
			for _ = 1, 4 do
				local b = Discovery:findButton({ "upgrade", "limit break", "limitbreak", "refine" }, { ttl = 0.2 })
				if not b then break end
				if not Net:Acquire("UpgradeGear", 4) then break end
				Util.click(b)
				task.wait(Util.jit(0.25, 0.3))
			end
		end,
	},
	{
		id = "rollCrests",
		on = function() return Config.manage.rollCrests end,
		fn = function()
			if Manage.crestDone then return end
			local tokens = Util.currency("tokens")
			if tokens and tokens < (Config.manage.crestTokenReserve or 0) then return end
			local txt = Discovery:joinTexts(0.3)
			local target = string.upper(tostring(Config.manage.crestTarget or "S"))
			local gradeNow = txt:match("grade%s*([%a])") or txt:match("([DSABC])%s*grade")
			if Config.manage.crestStopOnTarget and gradeNow and string.upper(gradeNow) == target then
				Manage.crestDone = true
				Notify:push("Crest target " .. target .. " reached — stopping")
				return
			end
			if not Discovery:findButton(UI_PATTERNS.RollCrest, { ttl = 0.3 }) then Teleport:Go("Blacksmith") end
			local b = Discovery:findButton(UI_PATTERNS.RollCrest, { ttl = 0.2 })
			if b then
				Net:Acquire("Crest", 4)
				Util.click(b)
				task.wait(Util.jit(0.4, 0.3))
			end
		end,
	},
}

function Manage:Tick()
	local c = Config.manage
	if not c.enabled or not Config.master then return end
	local count = #Manage.actions
	for _ = 1, count do
		Manage.cursor = (Manage.cursor % count) + 1
		local act = Manage.actions[Manage.cursor]
		local okOn = false
		pcall(function() okOn = act.on() end)
		if okOn then
			State.status.task = "manage: " .. act.id
			local ok, err = pcall(act.fn)
			if ok then State.setHealth("Manage", "OK", act.id)
			else State.setHealth("Manage", "Degraded", tostring(err)) end
			break
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 14 · SERVICE · REWARDS
-- ═══════════════════════════════════════════════════════════════════════
local Rewards = {}
Sentinel.Rewards = Rewards

Rewards.queue = nil
Rewards.idx = 0
Rewards.stepAt = 0
Rewards.nextRun = 0
Rewards.fails = 0

local function stepClick(pats, opts)
	return function()
		local b = Discovery:findButton(pats, opts)
		if not b then return false end
		Net:Acquire("Claim", 3)
		Util.click(b)
		task.wait(Util.jit(0.25, 0.3))
		return true
	end
end

local function stepNav(name)
	return function()
		local ok = Teleport:Go(name)
		if not ok then return false end
		task.wait(Util.jit(0.3, 0.3))
		return true
	end
end

function Rewards:build()
	local c = Config.rewards
	local steps = {}
	if c.offline then
		steps[#steps + 1] = { d = 0.5, f = stepClick({ "claim", "collect" }, { ttl = 0.25 }) }
	end
	if c.chests then
		steps[#steps + 1] = { d = 0.6, f = stepNav("Rewards") }
		for _ = 1, 4 do steps[#steps + 1] = { d = 0.5, f = stepClick(UI_PATTERNS.ClaimAll, { ttl = 0.25 }) } end
		steps[#steps + 1] = { d = 0.5, f = stepClick({ "daily", "weekly", "chest" }, { ttl = 0.25 }) }
	end
	if c.events then
		steps[#steps + 1] = { d = 0.6, f = stepNav("Rewards") }
		steps[#steps + 1] = { d = 0.5, f = stepClick({ "present", "12 days", "bingo", "event", "seasonal" }, { ttl = 0.25 }) }
		steps[#steps + 1] = { d = 0.5, f = stepClick(UI_PATTERNS.ClaimAll, { ttl = 0.25 }) }
	end
	if c.guild then
		steps[#steps + 1] = { d = 0.7, f = stepNav("Guild") }
		steps[#steps + 1] = { d = 0.6, f = stepClick(UI_PATTERNS.CheckIn, { ttl = 0.25 }) }
		steps[#steps + 1] = { d = 0.6, f = stepClick({ "guild quest", "daily quest", "quest" }, { ttl = 0.25 }) }
		steps[#steps + 1] = { d = 0.5, f = stepClick(UI_PATTERNS.ClaimAll, { ttl = 0.25 }) }
	end
	if c.arena then
		steps[#steps + 1] = { d = 0.7, f = stepNav("Arena") }
		steps[#steps + 1] = { d = 0.6, f = stepClick({ "milestone", "rank reward", "claim" }, { ttl = 0.25 }) }
	end
	if c.tavern then
		steps[#steps + 1] = { d = 0.7, f = stepNav("Tavern") }
		steps[#steps + 1] = { d = 0.6, f = stepClick({ "dispatch", "send all", "send", "start quest" }, { ttl = 0.25 }) }
		steps[#steps + 1] = { d = 0.6, f = stepClick({ "claim", "collect" }, { ttl = 0.25 }) }
	end
	steps[#steps + 1] = { d = 0.6, f = stepClick(UI_PATTERNS.Exit, { ttl = 0.25 }) }
	return steps
end

function Rewards:Tick()
	local c = Config.rewards
	if not c.enabled or not Config.master then return end
	if not Rewards.queue then
		if os.clock() < Rewards.nextRun then return end
		Rewards.queue = Rewards:build()
		Rewards.idx = 1
		Rewards.fails = 0
		Rewards.stepAt = 0
		State.status.task = "rewards run"
	end
	local step = Rewards.queue[Rewards.idx]
	if not step then
		Rewards.queue = nil
		Rewards.nextRun = os.clock() + Util.jit(math.max(60, c.intervalMin * 60), 0.12)
		State.setHealth("Rewards", "OK", "claimed")
		if Config.notify.onComplete then Notify:event("Rewards pass complete") end
		return
	end
	if os.clock() < Rewards.stepAt then return end
	local ok, res = pcall(step.f)
	Rewards.stepAt = os.clock() + (step.d or 0.6)
	if ok and res then
		Rewards.idx = Rewards.idx + 1
		Rewards.fails = 0
	else
		Rewards.fails = Rewards.fails + 1
		if Rewards.fails > 30 then
			Rewards.queue = nil
			Rewards.nextRun = os.clock() + Util.jit(math.max(120, c.intervalMin * 60), 0.12)
			State.setHealth("Rewards", "Degraded", "step stalled, re-queued")
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 15 · SERVICE · CODES
-- ═══════════════════════════════════════════════════════════════════════
local Codes = {}
Sentinel.Codes = Codes

Codes.due = os.time() + 6
Codes.force = false
Codes.navAt = 0
Codes.busy = false

function Codes:eligible()
	local c = Config.codes
	local lvl = Util.currency("level") or 0
	for _, e in ipairs(c.list) do
		if not c.redeemed[e.code] and lvl >= (e.level or 0) then return e, lvl end
	end
	return nil, lvl
end

function Codes:pump()
	local c = Config.codes
	State.codes.pending = Codes.pendingCode
	local btn = Discovery:findButton(UI_PATTERNS.Redeem, { ttl = 0.4 })
	local box = Discovery:findTextBox({ "code", "promo" })
	if not btn or not box then
		State.setHealth("Codes", "Needs setup", "codes panel")
		Codes.due = os.time() + 1
		Codes.busy = false
		return
	end
	State.status.task = "redeeming " .. tostring(Codes.pendingCode)
	local okSet = pcall(function() box.Text = Codes.pendingCode end)
	if not okSet then
		State.setHealth("Codes", "Needs setup", "code textbox locked")
		Codes.due = os.time() + 30
		Codes.busy = false
		return
	end
	task.wait(Util.jit(0.2, 0.3))
	if not Net:Acquire("RedeemCode", 5) then
		Codes.due = os.time() + 4
		Codes.busy = false
		return
	end
	Util.click(btn)
	task.wait(Util.jit(0.55, 0.3))
	local txt = Discovery:joinTexts(0.2)
	local verdict = "attempted"
	if txt:find("invalid", 1, true) or txt:find("expired", 1, true) then
		verdict = "invalid/expired"
	elseif txt:find("already", 1, true) then
		verdict = "already redeemed"
	elseif txt:find("success", 1, true) or txt:find("claimed", 1, true) or txt:find("reward", 1, true) then
		verdict = "success"
	end
	c.redeemed[Codes.pendingCode] = verdict
	State.codes.last = tostring(Codes.pendingCode) .. " → " .. verdict
	State.codes.done = (State.codes.done or 0) + 1
	ConfigIO.dirty = true
	ConfigIO.save()
	State.setHealth("Codes", "OK", verdict)
	Codes.due = os.time() + Util.jit(2.2, 0.3)
	Codes.busy = false
end

function Codes:Tick()
	if Codes.busy then return end
	local c = Config.codes
	if not c.enabled or not Config.master then return end
	if not c.autoRedeem and not Codes.force then return end
	if os.time() < Codes.due then return end
	local entry, lvl = Codes:eligible()
	if not entry then
		State.setHealth("Codes", "OK", "nothing eligible (lvl " .. tostring(lvl) .. ")")
		Codes.force = false
		Codes.due = os.time() + 1800
		return
	end
	local btn = Discovery:findButton(UI_PATTERNS.Redeem, { ttl = 0.4 })
	local box = Discovery:findTextBox({ "code", "promo" })
	if not btn or not box then
		if os.clock() >= (Codes.navAt or 0) then
			Codes.navAt = os.clock() + 2.5
			Teleport:Go("Codes")
		end
		State.setHealth("Codes", "Needs setup", "codes panel")
		Codes.due = os.time() + 1
		return
	end
	Codes.busy = true
	Codes.pendingCode = entry.code
	task.spawn(function()
		local ok, err = pcall(Codes.pump, Codes)
		if not ok then
			Codes.busy = false
			State.setHealth("Codes", "Degraded", tostring(err))
			Codes.due = os.time() + 15
		end
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 16 · SERVICE · AUCTION + TRADE GUARD
-- ═══════════════════════════════════════════════════════════════════════
local Auction = {}
Sentinel.Auction = Auction

Auction.offers = {}
Auction.lastScan = 0
Auction.guardTxt = ""
Auction.guardStableSince = 0

function Auction:Scan()
	local out = {}
	local labels = Discovery:labels(0.3)
	for _, raw in ipairs(labels) do
		local t = Util.clean(raw)
		local price = t:match("([%d,]+)%s*[Gg]ems?")
		if price then
			local n = tonumber((price:gsub(",", "")))
			if n and n > 0 then
				local name = t:gsub("([%d,]+)%s*[Gg]ems?", ""):gsub("^%s+", ""):gsub("%s+$", "")
				if #name > 1 then
					out[#out + 1] = { name = name, price = n }
				end
			end
		end
	end
	Auction.offers = out
	Auction.lastScan = os.time()
	return out
end

function Auction:Guide(name)
	local g = Config.auction.priceGuide
	if g[name] then return g[name], "guide" end
	local prices = {}
	for _, o in ipairs(Auction.offers) do
		if string.lower(o.name):find(string.lower(name), 1, true) then prices[#prices + 1] = o.price end
	end
	if #prices == 0 then return nil, "no data" end
	table.sort(prices)
	local mid = prices[math.max(1, math.floor(#prices / 2) + 1)]
	return mid, "median"
end

function Auction:Undercut(price)
	local pct = Util.clamp(Config.auction.undercutPct or 0, 0, 50)
	return math.max(1, math.floor(price * (1 - pct / 100)))
end

function Auction:TradeGuard()
	if not Config.auction.tradeGuard then return true, "guard off" end
	local txt = Discovery:joinTexts(0.12)
	local isTrade = txt:find("trade", 1, true) or txt:find("offer", 1, true)
	if not isTrade then
		Auction.guardTxt = ""
		return true, "not trading"
	end
	if txt ~= Auction.guardTxt then
		Auction.guardTxt = txt
		Auction.guardStableSince = os.clock()
		return false, "trade text changed (possible swap)"
	end
	local want = Config.auction.guardText
	if type(want) == "string" and #want > 1 then
		for token in string.gmatch(string.lower(want), "[^,]+") do
			local tk = token:gsub("^%s+", ""):gsub("%s+$", "")
			if #tk > 1 and not txt:find(tk, 1, true) then
				return false, "missing: " .. tk
			end
		end
	end
	if os.clock() - Auction.guardStableSince < (Config.auction.guardWindow or 2.5) then
		return false, "waiting for stability"
	end
	return true, "verified"
end

function Auction:Tick()
	if not Config.auction.enabled or not Config.master then return end
	if os.clock() - (Auction.scanClk or 0) > 5 then
		Auction.scanClk = os.clock()
		pcall(Auction.Scan, Auction)
	end
	if Config.auction.autoConfirm then
		State.status.task = "trade guard"
		local accept = Discovery:findButton(UI_PATTERNS.Accept, { ttl = 0.2 })
		if accept then
			local ok, why = Auction:TradeGuard()
			State.setHealth("Auction", ok and "OK" or "Degraded", why)
			if ok then
				Net:Acquire("Trade", 4)
				Util.click(accept)
				Auction.guardStableSince = os.clock()
			end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 17 · SERVICE · SMART TEAM BUILDER (opt-in)
-- ═══════════════════════════════════════════════════════════════════════
local Team = {}
Sentinel.Team = Team

Team.counters = {
	Fire = "Nature", Water = "Fire", Nature = "Water", Light = "Dark", Dark = "Light",
}

Team.modeWeights = {
	["Story"] = { Tank = 8, Support = 6, Healer = 5, Fighter = 5, Ranged = 4 },
	["Infinite"] = { Tank = 4, Support = 6, Healer = 4, Fighter = 7, Ranged = 7 },
	["Elemental Rush"] = { Tank = 5, Support = 6, Healer = 5, Fighter = 6, Ranged = 6 },
	["Boss Rush"] = { Tank = 7, Support = 6, Healer = 5, Fighter = 6, Ranged = 5 },
	["ABYSS Raid"] = { Tank = 3, Support = 8, Healer = 3, Fighter = 9, Ranged = 8 },
	["World Boss"] = { Tank = 3, Support = 8, Healer = 3, Fighter = 9, Ranged = 8 },
	["Guild Boss"] = { Tank = 4, Support = 8, Healer = 4, Fighter = 8, Ranged = 7 },
	["Owl Empress"] = { Tank = 6, Support = 9, Healer = 7, Fighter = 6, Ranged = 6 },
	["Krampus"] = { Tank = 7, Support = 7, Healer = 6, Fighter = 6, Ranged = 6 },
}

function Team:Recommend(modeKey)
	modeKey = modeKey or Config.team.mode or "Boss"
	local heroes = Discovery:Heroes()
	if #heroes == 0 then return nil, "no hero metadata found" end
	local weights = Team.modeWeights[modeKey] or Team.modeWeights["Story"]
	local enemyElem = Config.team.enemyElement
	local targetElem = nil
	if enemyElem and enemyElem ~= "Auto" and Team.counters[enemyElem] then targetElem = Team.counters[enemyElem] end
	local scored = {}
	for _, h in ipairs(heroes) do
		local score = (h.rarityRank or 0) * 10 + (h.level or 0) * 0.1
		score = score + (weights[h.roleId] or 4)
		if targetElem and h.elementId == targetElem then score = score + 12 end
		if Config.team.preferAwakened and h.awakened then score = score + 6 end
		-- Owl Empress: Light units are best kept in the backline as supports
		if modeKey == "Owl Empress" and Config.team.lightBackline then
			if h.elementId == "Light" and (h.roleId == "Support" or h.roleId == "Healer") then score = score + 10
			elseif h.roleId == "Tank" then score = score + 4 end
		end
		scored[#scored + 1] = { h = h, score = score }
	end
	table.sort(scored, function(a, b) return a.score > b.score end)
	local picked, roles = {}, {}
	local function tryRole(role)
		for _, s in ipairs(scored) do
			if not roles[s.h.name] and s.h.roleId == role then
				roles[s.h.name] = true
				picked[#picked + 1] = s
				return true
			end
		end
		return false
	end
	tryRole("Tank")
	tryRole("Support")
	tryRole("Healer")
	while #picked < 4 do
		local added = false
		for _, s in ipairs(scored) do
			if not roles[s.h.name] then
				roles[s.h.name] = true
				picked[#picked + 1] = s
				added = true
				break
			end
		end
		if not added then break end
	end
	local out = {}
	for i = 1, math.min(4, #picked) do
		local h = picked[i].h
		out[#out + 1] = {
			name = h.name,
			rarity = h.rarityId,
			role = h.roleId,
			element = h.elementId,
			score = math.floor(picked[i].score),
		}
	end
	return out, nil
end

function Team:Summary()
	local rec, err = Team:Recommend()
	if not rec then return "Team: " .. tostring(err) end
	local parts = {}
	for _, h in ipairs(rec) do
		parts[#parts + 1] = string.format("%s [%s/%s/%s]", h.name, h.rarity, h.role, h.element)
	end
	return "Recommended: " .. table.concat(parts, ", ")
end

function Team:Equip()
	local b = Discovery:findButton(UI_PATTERNS.AutoPick, { ttl = 0.3 })
	if b then
		Net:Acquire("EquipTeam", 4)
		Util.click(b)
		task.wait(Util.jit(0.3, 0.3))
		return true
	end
	return false
end

function Team:Tick()
	if not Config.team.optIn or not Config.master then return end
	State.status.task = "team builder"
	local ok, err = pcall(function()
		local rec, e = Team:Recommend()
		if rec then State.setHealth("Team", "OK", #rec .. " heroes") else State.setHealth("Team", "Needs setup", tostring(e)) end
	end)
	if not ok then State.setHealth("Team", "Degraded", tostring(err)) end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 18 · SERVICE · ARENA / PETS / WATCH (tier 2)
-- ═══════════════════════════════════════════════════════════════════════
local Arena = {}
Sentinel.Arena = Arena
Arena.runs = 0

function Arena:Tick()
	if not Config.arena.enabled or not Config.master then return end
	if Arena.runs >= (Config.arena.maxRuns or 5) then return end
	local txt = Discovery:joinTexts(0.3)
	local defeat = txt:find("defeat", 1, true) or txt:find("you lost", 1, true)
	if defeat and Config.arena.surrenderOnLoss then
		local s = Discovery:findButton(UI_PATTERNS.Surrender, { ttl = 0.2 })
		if s then
			Net:Acquire("Arena", 4)
			Util.click(s)
			Arena.runs = Arena.runs + 1
			task.wait(Util.jit(1.0, 0.3))
			return
		end
	end
	local fight = Discovery:findButton({ "fight", "battle", "challenge", "arena" }, { ttl = 0.3 })
	if fight and not Discovery:InBattle() then
		Net:Acquire("Arena", 4)
		Util.click(fight)
		Arena.runs = Arena.runs + 1
		task.wait(Util.jit(1.2, 0.3))
	end
end

local Pets = {}
Sentinel.Pets = Pets

function Pets:Tick()
	if not Config.pets.enabled or not Config.master then return end
	local txt = Discovery:joinTexts(0.3)
	local grade = tonumber(txt:match("(%d+)%%"))
	if grade and grade >= (Config.pets.minGrade or 110) then
		State.setHealth("Pets", "OK", "keeper grade " .. tostring(grade))
		return
	end
	local b = Discovery:findButton({ "hatch", "open egg", "hatch all", "beast egg", "pet egg" }, { ttl = 0.3 })
	if b then
		Net:Acquire("PetRoll", 4)
		Util.click(b)
		task.wait(Util.jit(0.6, 0.3))
		State.setHealth("Pets", "OK", "rolling")
	else
		State.setHealth("Pets", "Needs setup", "egg panel")
	end
end

local Watch = {}
Sentinel.Watch = Watch

function Watch:Tick()
	if not Config.watch.enabled then return end
	local txt = Discovery:joinTexts(0.4)
	local function timerAfter(word)
		local s, e = txt:find(word, 1, true)
		if not s then return nil end
		local chunk = txt:sub(e, e + 40)
		local h, m = chunk:match("(%d+)h%s*(%d+)m")
		if h then return tonumber(h) * 3600 + tonumber(m) * 60 end
		local mm, ss = chunk:match("(%d+)m%s*(%d+)s")
		if mm then return tonumber(mm) * 60 + tonumber(ss) end
		local s2 = chunk:match("(%d+)s")
		if s2 then return tonumber(s2) end
		return nil
	end
	local wb = timerAfter("world boss")
	if wb then State.watch.worldBoss = Diagnostics:clock(wb) end
	local gb = timerAfter("guild boss")
	if gb then State.watch.guildBoss = Diagnostics:clock(gb) end
	local br = timerAfter("boss rush")
	if br then State.watch.bossRushEgg = Diagnostics:clock(br) end
end

-- ═══════════════════════════════════════════════════════════════════════
-- 19 · DIAGNOSTICS
-- ═══════════════════════════════════════════════════════════════════════
Diagnostics = {}
Sentinel.Diagnostics = Diagnostics

function Diagnostics:clock(sec)
	sec = math.floor(math.max(0, sec or 0))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then return string.format("%dh%02dm", h, m) end
	return string.format("%dm%02ds", m, s)
end

function Diagnostics:probe()
	pcall(function()
		local resolved, missing = 0, {}
		for _, key in ipairs(Discovery.KEYLIST) do
			if Discovery:Remote(key) then resolved = resolved + 1 else missing[#missing + 1] = key end
		end
		State.discovery.remotes = resolved
		State.discovery.missing = missing
		State.setHealth("Discovery", resolved > 0 and "OK" or "Needs setup", resolved .. "/" .. #Discovery.KEYLIST .. " remotes")
		State.setHealth("Net", (Net.stats.fail > Net.stats.total * 0.5 and Net.stats.total > 6) and "Degraded" or "OK",
			string.format("%d calls, %d fail", Net.stats.total, Net.stats.fail))
		State.setHealth("Farm", Discovery:findButton(UI_PATTERNS.Play, { ttl = 1 }) and "OK" or "Needs setup", "play button probe")
		State.setHealth("Summon", Discovery:findButton(Summon:batchPatterns(), { ttl = 1 }) and "OK" or "Needs setup", "summon button probe")
		State.setHealth("Codes", Discovery:findButton(UI_PATTERNS.Redeem, { ttl = 1 }) and "OK" or "Needs setup", "codes panel probe")
		State.setHealth("Teleport", Discovery:findButton(UI_PATTERNS.Menu, { ttl = 1 }) and "OK" or "Needs setup", "menu probe")
		if Config.journal.enabled then State.setHealth("Journal", "OK", "sampling") end
	end)
end

function Diagnostics:panelText()
	local lines = {}
	lines[#lines + 1] = "EXECUTOR " .. tostring(ENV.executor)
	lines[#lines + 1] = string.format("writefile %s | gethui %s | clipboard %s | request %s | firesignal %s",
		ENV.hasWritefile and "yes" or "NO", ENV.hasGetHui and "yes" or "NO",
		ENV.hasClipboard and "yes" or "NO", ENV.hasRequest and "yes" or "NO",
		ENV.hasFiresignal and "yes" or "NO")
	lines[#lines + 1] = string.format("uptime %s | calls/min %d | total %d | fail %d",
		Diagnostics:clock(State.uptime()), State.net.cpm or 0, Net.stats.total, Net.stats.fail)
	lines[#lines + 1] = string.format("remotes %d/%d | missing: %s",
		State.discovery.remotes or 0, #Discovery.KEYLIST,
		(#(State.discovery.missing or {}) > 0) and table.concat(State.discovery.missing, ",") or "-")
	local order = { "Net", "Discovery", "Farm", "Summon", "Manage", "Rewards", "Codes", "Teleport", "Auction", "Team", "Journal" }
	for _, id in ipairs(order) do
		local h = State.health[id]
		if h then
			lines[#lines + 1] = string.format("%-10s %-12s %s", id, h.status, h.note)
		end
	end
	lines[#lines + 1] = "unknown strings: " .. tostring(#State.unknown)
	for i = 1, math.min(#State.unknown, 6) do
		lines[#lines + 1] = "  ? " .. State.unknown[i].kind .. " = " .. State.unknown[i].raw
	end
	lines[#lines + 1] = "last err: " .. (Net.stats.lastErr ~= "" and Net.stats.lastErr or "-")
	if State.lastNotify then lines[#lines + 1] = "last notify: " .. tostring(State.lastNotify) end
	return table.concat(lines, "\n")
end

function Diagnostics:report()
	local lines = {}
	lines[#lines + 1] = "APL SENTINEL v" .. Sentinel.Version .. " · diagnostics report"
	lines[#lines + 1] = "place " .. tostring(game.PlaceId) .. " · job " .. tostring(game.JobId)
	lines[#lines + 1] = "executor " .. tostring(ENV.executor) .. " · safeMode " .. tostring(Config.safeMode)
	lines[#lines + 1] = Diagnostics:panelText()
	lines[#lines + 1] = ""
	lines[#lines + 1] = Journal:summary()
	local extra = {}
	for key in pairs(Discovery.remotes) do extra[#extra + 1] = key end
	table.sort(extra)
	lines[#lines + 1] = "resolved remotes: " .. table.concat(extra, ",")
	if Net.learned then
		local parts = {}
		for k, v in pairs(Net.learned) do
			local a = {}
			for i = 1, #v do a[#a + 1] = tostring(v[i]) end
			parts[#parts + 1] = k .. "(" .. table.concat(a, ",") .. ")"
		end
		lines[#lines + 1] = "learned shapes: " .. table.concat(parts, " ")
	end
	return table.concat(lines, "\n")
end

function Diagnostics:copyReport()
	local ok = Util.copy(Diagnostics:report())
	Notify:push(ok and "Diagnostics report copied" or "Clipboard unavailable")
	return ok
end

-- ═══════════════════════════════════════════════════════════════════════
-- 20 · SCHEDULER — one loop, priority queue, self-healing
-- ═══════════════════════════════════════════════════════════════════════
local Scheduler = {}
Sentinel.Scheduler = Scheduler

Scheduler.tasks = {}
Scheduler.tickRate = 0.2
Scheduler.running = false
Scheduler.tickCount = 0

function Scheduler:add(spec)
	spec.priority = spec.priority or 50
	spec.interval = spec.interval or 1
	spec.jitter = spec.jitter or 0.15
	spec.errs = 0
	spec.quarantineUntil = 0
	spec.next = os.clock() + (spec.delay or (math.random() * 0.6))
	Scheduler.tasks[#Scheduler.tasks + 1] = spec
	return spec
end

function Scheduler:run(task)
	if os.clock() < task.quarantineUntil then return end
	if task.enabled == false then return end
	local ok, err = pcall(task.fn)
	if ok then
		task.errs = 0
		State.tasks[task.id] = { status = "OK", note = "" }
	else
		task.errs = task.errs + 1
		State.tasks[task.id] = { status = "Degraded", note = tostring(err) }
		Util.log("task " .. tostring(task.id) .. " error: " .. tostring(err))
		if task.errs >= 5 then
			task.quarantineUntil = os.clock() + 20
			task.errs = 0
			State.setHealth("Scheduler", "Degraded", "quarantined " .. tostring(task.id))
		end
	end
	local base = task.interval
	if type(base) == "function" then
		local okI, v = pcall(base)
		base = okI and v or 1
	end
	if type(base) ~= "number" or base <= 0 then base = 1 end
	task.next = os.clock() + Util.jit(base, task.jitter)
end

function Scheduler:step()
	local now = os.clock()
	local due = {}
	for _, t in ipairs(Scheduler.tasks) do
		if t.enabled ~= false and t.next <= now then due[#due + 1] = t end
	end
	if #due > 1 then
		table.sort(due, function(a, b) return a.priority > b.priority end)
	end
	for _, t in ipairs(due) do
		Scheduler:run(t)
	end
	Scheduler.tickCount = Scheduler.tickCount + 1
end

function Scheduler:start()
	if Scheduler.running then return end
	Scheduler.running = true
	task.spawn(function()
		while Scheduler.running do
			local t0 = os.clock()
			pcall(Scheduler.step, Scheduler)
			local spent = os.clock() - t0
			local waitT = Scheduler.tickRate - spent
			if waitT < 0.05 then waitT = 0.05 end
			task.wait(waitT)
		end
	end)
end

-- ═══════════════════════════════════════════════════════════════════════

-- 21 · UI (embedded minimal library — built once, 2 Hz text refresh)
-- ═══════════════════════════════════════════════════════════════════════
local UI = {}
Sentinel.UI = UI

local T = {
	bg = Color3.fromRGB(15, 17, 23),
	panel = Color3.fromRGB(24, 27, 36),
	row = Color3.fromRGB(32, 36, 48),
	text = Color3.fromRGB(232, 235, 243),
	muted = Color3.fromRGB(150, 158, 175),
	accent = Color3.fromRGB(96, 165, 250),
	good = Color3.fromRGB(74, 222, 128),
	warn = Color3.fromRGB(251, 191, 36),
	bad = Color3.fromRGB(248, 113, 113),
}

UI.alive = true
UI.tabs = { "Farm", "Summon", "Manage", "Rewards", "Auction", "Teleport", "Config", "Diagnostics" }
UI.tabButtons = {}
UI.tabFrames = {}
UI.dyn = {}
UI.order = 0
UI._paintLast = setmetatable({}, { __mode = "k" })

local function new(class, props, parent)
	local o = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then o[k] = v end
		end
	end
	if parent then o.Parent = parent end
	return o
end

local function cfgGet(path)
	local t = Config
	for i = 1, #path do t = t[path[i]] end
	return t
end

local function cfgSet(path, v)
	local t = Config
	for i = 1, #path - 1 do t = t[path[i]] end
	t[path[#path]] = v
	ConfigIO.dirty = true
end

UI.cfgGet = cfgGet
UI.cfgSet = cfgSet

function UI:dynText(obj, fn)
	UI.dyn[#UI.dyn + 1] = { obj = obj, fn = fn, last = nil }
end

function UI:toast(msg, kind)
	if not UI.toastLabel then return end
	UI.toastLabel.Text = tostring(msg)
	UI.toastLabel.TextColor3 = (kind == "bad" and T.bad) or (kind == "good" and T.good) or T.text
	UI.toastLabel.Visible = true
	UI.toastUntil = os.clock() + 3.2
end

function UI:drag(frame, handle)
	local dragging, startInput, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startInput = input.Position
			startPos = frame.Position
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if conn then conn:Disconnect() end
					if frame == UI.win then
						Config.ui.x = math.floor(frame.Position.X.Offset)
						Config.ui.y = math.floor(frame.Position.Y.Offset)
					end
					ConfigIO.dirty = true
				end
			end)
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - startInput
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

function UI:row(parent, height)
	local f = new("Frame", {
		Size = UDim2.new(1, -8, 0, height or 30),
		BackgroundColor3 = T.row,
		BorderSizePixel = 0,
		LayoutOrder = UI.order,
	}, parent)
	UI.order = UI.order + 1
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
	return f
end

function UI:toggle(parent, label, get, set)
	local f = UI:row(parent, 30)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -62, 1, 0),
		Text = label,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local sw = new("Frame", {
		Size = UDim2.fromOffset(40, 20),
		Position = UDim2.new(1, -48, 0.5, -10),
		BackgroundColor3 = T.muted,
		BorderSizePixel = 0,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, sw)
	local knob = new("Frame", {
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
	}, sw)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
	local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, sw)

	local function value()
		local ok, v = pcall(get)
		return (ok and v) and true or false
	end
	local function paint()
		local v = value()
		sw.BackgroundColor3 = v and T.accent or T.muted
		knob.Position = v and UDim2.new(1, -18, 0, 2) or UDim2.fromOffset(2, 2)
		return v
	end
	paint()

	-- returns a BOOLEAN: this widget is a Frame, so it must never hand a
	-- string back to the refresh loop (which would assign .Text and throw)
	UI.dyn[#UI.dyn + 1] = {
		obj = sw,
		fn = function()
			local v = value()
			if (sw.BackgroundColor3 == T.accent) ~= v then paint() end
			return v
		end,
		last = nil,
	}

	btn.Activated:Connect(function()
		local ok, err = pcall(function() set(not value()) end)
		if not ok then UI:toast("Error: " .. tostring(err)) end
		paint()
	end)
	return f
end

function UI:slider(parent, label, min, max, step, get, set, fmt)
	local f = UI:row(parent, 46)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 2),
		Size = UDim2.new(1, -70, 0, 18),
		Text = label,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local valLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -66, 0, 2),
		Size = UDim2.fromOffset(58, 18),
		Text = "",
		TextColor3 = T.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 12,
		Font = Enum.Font.Gotham,
	}, f)
	local track = new("Frame", {
		Size = UDim2.new(1, -16, 0, 8),
		Position = UDim2.new(0, 8, 0, 28),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = T.accent, BorderSizePixel = 0 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

	local function current()
		local ok, v = pcall(get)
		v = ok and tonumber(v) or min
		if v < min then v = min end
		if v > max then v = max end
		return v
	end
	local function paint()
		local v = current()
		local rel = (max == min) and 0 or (v - min) / (max - min)
		if rel < 0 then rel = 0 end
		if rel > 1 then rel = 1 end
		fill.Size = UDim2.new(rel, 0, 1, 0)
		valLabel.Text = string.format(fmt or "%.2f", v)
		return valLabel.Text
	end
	local function apply(px)
		local rel = (px - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		if rel < 0 then rel = 0 end
		if rel > 1 then rel = 1 end
		local v = min + (max - min) * rel
		v = Util.roundTo(v, step or 1)
		v = Util.clamp(v, min, max)
		local ok = pcall(function() set(v) end)
		if not ok then return end
		UI._paintLast[valLabel] = nil
		paint()
	end
	paint()

	local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, track)
	hit.Activated:Connect(function() paint() end)
	local function begin(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			apply(input.Position.X)
			local moveConn, endConn
			moveConn = UIS.InputChanged:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
					apply(i.Position.X)
				end
			end)
			endConn = UIS.InputEnded:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
					if moveConn then moveConn:Disconnect() end
					if endConn then endConn:Disconnect() end
				end
			end)
		end
	end
	track.InputBegan:Connect(begin)
	hit.InputBegan:Connect(begin)

	-- keeps the fill in sync when config changes from outside (profile
	-- apply, JSON import) without re-setting properties twice a second
	UI.dyn[#UI.dyn + 1] = {
		obj = valLabel,
		fn = function()
			local key = string.format("%.4f", current())
			if UI._paintLast[valLabel] ~= key then
				UI._paintLast[valLabel] = key
				paint()
			end
			return valLabel.Text
		end,
		last = nil,
	}
	return f
end

function UI:dropdown(parent, label, options, get, set)
	local f = UI:row(parent, 30)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(0.55, -8, 1, 0),
		Text = label,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local valLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0.55, 0, 0, 0),
		Size = UDim2.new(0.45, -10, 1, 0),
		Text = "",
		TextColor3 = T.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
	}, f)
	local function paint()
		valLabel.Text = tostring(get()) .. "  ▸"
	end
	btn.Activated:Connect(function()
		local cur = get()
		local idx = 1
		for i, o in ipairs(options) do
			if tostring(o) == tostring(cur) then idx = i break end
		end
		local nxt = options[(idx % #options) + 1]
		local ok, err = pcall(function() set(nxt) end)
		if not ok then UI:toast("Error: " .. tostring(err)) end
		paint()
	end)
	paint()
	UI.dyn[#UI.dyn + 1] = { obj = valLabel, fn = function()
		local want = tostring(get()) .. "  ▸"
		if valLabel.Text ~= want then return want end
		return nil
	end, last = nil }
	return f
end

function UI:button(parent, label, action)
	local f = UI:row(parent, 32)
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.accent,
		BorderSizePixel = 0,
		Text = label,
		TextColor3 = Color3.fromRGB(10, 12, 16),
		TextSize = 13,
		Font = Enum.Font.Gotham,
		AutoButtonColor = true,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
	btn.Activated:Connect(function()
		local ok, err = pcall(action)
		if not ok then UI:toast("Error: " .. tostring(err)) end
	end)
	return f
end

function UI:readout(parent, height, textFn)
	local f = UI:row(parent, height or 110)
	local lbl = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 1, -8),
		Text = "",
		TextColor3 = T.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 11,
		Font = Enum.Font.Code,
		TextWrapped = true,
	}, f)
	UI:dynText(lbl, textFn)
	return f
end

function UI:keybind(parent)
	local f = UI:row(parent, 32)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(0.55, -8, 1, 0),
		Text = "Toggle-all keybind",
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local valLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0.55, 0, 0, 0),
		Size = UDim2.new(0.45, -10, 1, 0),
		Text = Config.keybind,
		TextColor3 = T.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, f)
	local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, f)
	local listening = false
	btn.Activated:Connect(function()
		listening = true
		valLabel.Text = "press a key..."
		local conn
		conn = UIS.InputBegan:Connect(function(input)
			if not listening then return end
			if input.UserInputType == Enum.UserInputType.Keyboard then
				Config.keybind = input.KeyCode.Name
				valLabel.Text = Config.keybind
				listening = false
				ConfigIO.dirty = true
				if conn then conn:Disconnect() end
			end
		end)
		task.delay(6, function()
			if listening then
				listening = false
				valLabel.Text = Config.keybind
				if conn then conn:Disconnect() end
			end
		end)
	end)
	return f
end

-- declarative widget spec (single pass, built once per tab)
local MODES = Classifier.MODES
local STAGES = { "Auto", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }
local BATCHES = { 1, 10, 50 }
local RARITY_OPTS = { "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine" }
local GRADES = { "D", "C", "B", "A", "S", "X" }

local SPEC = {
	-- FARM
	{ tab = "Farm", kind = "toggle", label = "Auto Farm", path = { "farm", "enabled" } },
	{ tab = "Farm", kind = "dropdown", label = "Mode", path = { "farm", "mode" }, options = MODES },
	{ tab = "Farm", kind = "dropdown", label = "Difficulty", path = { "farm", "difficulty" }, options = { "Normal", "Nightmare", "ABYSS" } },
	{ tab = "Farm", kind = "dropdown", label = "Stage", path = { "farm", "stage" }, options = STAGES },
	{ tab = "Farm", kind = "toggle", label = "Auto ult / auto cast", path = { "farm", "autoUlt" } },
	{ tab = "Farm", kind = "toggle", label = "Max battle speed", path = { "farm", "maxSpeed" } },
	{ tab = "Farm", kind = "toggle", label = "Auto-retry on defeat", path = { "farm", "autoRetry" } },
	{ tab = "Farm", kind = "toggle", label = "Auto-resume selected mode", path = { "farm", "autoResume" } },
	{ tab = "Farm", kind = "toggle", label = "Auto-place units", path = { "farm", "placeUnits" } },
	{ tab = "Farm", kind = "toggle", label = "Respect manual loadout", path = { "farm", "respectLoadout" } },
	{ tab = "Farm", kind = "slider", label = "Retry delay", path = { "farm", "retryDelay" }, min = 1, max = 10, step = 0.5, fmt = "%.1fs" },
	{ tab = "Farm", kind = "slider", label = "Max defeat streak", path = { "farm", "maxFailures" }, min = 1, max = 8, step = 1, fmt = "%d" },
	{ tab = "Farm", kind = "button", label = "Run one cycle now", action = function() Farm:Enter(true) end },
	{ tab = "Farm", kind = "readout", height = 46, fn = function()
		return string.format("phase %s | runs %s | fails %s | streak %s | wave %s",
			tostring(State.farm.phase), tostring(State.farm.runs), tostring(State.farm.fails),
			tostring(State.farm.streak), tostring(State.farm.waves))
	end },

	-- SUMMON
	{ tab = "Summon", kind = "toggle", label = "Auto Summon", path = { "summon", "enabled" } },
	{ tab = "Summon", kind = "dropdown", label = "Banner / luck", path = { "summon", "banner" }, options = { "Normal", "Gold", "Diamond", "Auto" } },
	{ tab = "Summon", kind = "dropdown", label = "Batch", path = { "summon", "batch" }, options = BATCHES },
	{ tab = "Summon", kind = "dropdown", label = "Keep from rarity", path = { "summon", "minRarity" }, options = RARITY_OPTS },
	{ tab = "Summon", kind = "slider", label = "Human cadence", path = { "summon", "cadence" }, min = 0.6, max = 3.2, step = 0.1, fmt = "%.1fs" },
	{ tab = "Summon", kind = "slider", label = "Jitter", path = { "summon", "jitter" }, min = 0, max = 0.6, step = 0.05, fmt = "±%.2f" },
	{ tab = "Summon", kind = "slider", label = "Gem reserve", path = { "summon", "gemReserve" }, min = 0, max = 100000, step = 1000, fmt = "%d" },
	{ tab = "Summon", kind = "slider", label = "Max calls / min", path = { "summon", "maxPerMinute" }, min = 4, max = 40, step = 2, fmt = "%d" },
	{ tab = "Summon", kind = "toggle", label = "Stop on Mythic+", path = { "summon", "stopOnMythic" } },
	{ tab = "Summon", kind = "toggle", label = "Auto-dismiss trash pulls", path = { "summon", "dismissTrash" } },
	{ tab = "Summon", kind = "button", label = "Reset stop flag / clear block", action = function()
		Summon.stopFlag = false
		State.summon.blocked = ""
		UI:toast("Summon block cleared")
	end },
	{ tab = "Summon", kind = "readout", height = 60, fn = function()
		local g = Util.currency("gems")
		return string.format("pulls %s | best %s\npity %s/%s | gems %s | blocked: %s",
			tostring(State.summon.pulls), tostring(State.summon.best),
			tostring(Config.summon.pity - ((State.summon.pulls or 0) % math.max(1, Config.summon.pity))),
			tostring(Config.summon.pity), tostring(g or "?"), tostring(State.summon.blocked))
	end },

	-- MANAGE
	{ tab = "Manage", kind = "toggle", label = "Auto Management", path = { "manage", "enabled" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-upgrade heroes", path = { "manage", "upgradeHeroes" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-awaken at Lv60", path = { "manage", "awaken" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-equip best team", path = { "manage", "autoTeam" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-craft gear", path = { "manage", "craftGear" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-upgrade / limit break gear", path = { "manage", "upgradeGear" } },
	{ tab = "Manage", kind = "toggle", label = "Auto-roll crests", path = { "manage", "rollCrests" } },
	{ tab = "Manage", kind = "toggle", label = "Stop crest roll on target", path = { "manage", "crestStopOnTarget" } },
	{ tab = "Manage", kind = "dropdown", label = "Crest target grade", path = { "manage", "crestTarget" }, options = GRADES },
	{ tab = "Manage", kind = "slider", label = "Stone reserve", path = { "manage", "stoneReserve" }, min = 0, max = 20000, step = 500, fmt = "%d" },
	{ tab = "Manage", kind = "slider", label = "Ore reserve", path = { "manage", "oreReserve" }, min = 0, max = 100000, step = 1000, fmt = "%d" },
	{ tab = "Manage", kind = "button", label = "Reset crest stop flag", action = function()
		Manage.crestDone = false
		UI:toast("Crest stop flag reset")
	end },
	{ tab = "Manage", kind = "readout", height = 46, fn = function()
		return string.format("stones %s | ore %s | tokens %s\n%s",
			tostring(Util.currency("stones") or "?"), tostring(Util.currency("ore") or "?"),
			tostring(Util.currency("tokens") or "?"), Team:Summary())
	end },

	-- REWARDS
	{ tab = "Rewards", kind = "toggle", label = "Auto Rewards", path = { "rewards", "enabled" } },
	{ tab = "Rewards", kind = "slider", label = "Pass interval (min)", path = { "rewards", "intervalMin" }, min = 5, max = 60, step = 5, fmt = "%d min" },
	{ tab = "Rewards", kind = "toggle", label = "Daily / weekly chests", path = { "rewards", "chests" } },
	{ tab = "Rewards", kind = "toggle", label = "Offline rewards", path = { "rewards", "offline" } },
	{ tab = "Rewards", kind = "toggle", label = "Event presents & bingo", path = { "rewards", "events" } },
	{ tab = "Rewards", kind = "toggle", label = "Guild check-in & quests", path = { "rewards", "guild" } },
	{ tab = "Rewards", kind = "toggle", label = "Arena milestone claims", path = { "rewards", "arena" } },
	{ tab = "Rewards", kind = "toggle", label = "Tavern idle dispatch", path = { "rewards", "tavern" } },
	{ tab = "Rewards", kind = "button", label = "Force a rewards pass now", action = function()
		Rewards.queue = nil
		Rewards.nextRun = 0
		Rewards.idx = 1
		UI:toast("Rewards pass queued")
	end },
	{ tab = "Rewards", kind = "toggle", label = "Auto codes", path = { "codes", "enabled" } },
	{ tab = "Rewards", kind = "toggle", label = "Redeem codes on start", path = { "codes", "autoRedeem" } },
	{ tab = "Rewards", kind = "button", label = "Redeem eligible codes now", action = function()
		Codes.force = true
		Codes.due = 0
		UI:toast("Code pass armed")
	end },
	{ tab = "Rewards", kind = "readout", height = 60, fn = function()
		local lvl = Util.currency("level")
		local done, list = 0, {}
		for _, e in ipairs(Config.codes.list) do
			if Config.codes.redeemed[e.code] then done = done + 1 else list[#list + 1] = e.code .. "(Lv" .. e.level .. ")" end
		end
		return string.format("level %s | redeemed %d/%d | last: %s\npending: %s",
			tostring(lvl or "?"), done, #Config.codes.list, tostring(State.codes.last),
			#list > 0 and table.concat(list, " ") or "-")
	end },

	-- AUCTION
	{ tab = "Auction", kind = "toggle", label = "Auction assistant", path = { "auction", "enabled" } },
	{ tab = "Auction", kind = "toggle", label = "Trade guard (block + swap detect)", path = { "auction", "tradeGuard" } },
	{ tab = "Auction", kind = "toggle", label = "Auto-confirm guarded trades", path = { "auction", "autoConfirm" } },
	{ tab = "Auction", kind = "slider", label = "Undercut %", path = { "auction", "undercutPct" }, min = 0, max = 25, step = 1, fmt = "%d%%" },
	{ tab = "Auction", kind = "slider", label = "Guard stability window", path = { "auction", "guardWindow" }, min = 0.5, max = 6, step = 0.5, fmt = "%.1fs" },
	{ tab = "Auction", kind = "dropdown", label = "Offer slots", path = { "auction", "slots" }, options = { 3, 8 } },
	{ tab = "Auction", kind = "button", label = "Scan offers now", action = function()
		local n = #Auction:Scan()
		UI:toast("Scanned " .. n .. " priced entries", "good")
	end },
	{ tab = "Auction", kind = "readout", height = 86, fn = function()
		local lines = { "offers scanned: " .. tostring(#Auction.offers) .. " · guard tokens: " .. tostring(Config.auction.guardText ~= "" and "set" or "none") }
		for i = 1, math.min(#Auction.offers, 4) do
			local o = Auction.offers[i]
			lines[#lines + 1] = string.format("%s — %d (undercut %d)", o.name:sub(1, 22), o.price, Auction:Undercut(o.price))
		end
		local g, why = Auction:TradeGuard()
		lines[#lines + 1] = "guard: " .. tostring(g) .. " (" .. tostring(why) .. ") · slots " .. tostring(Config.auction.slots)
		return table.concat(lines, "\n")
	end },
	{ tab = "Auction", kind = "readout", height = 46, fn = function()
		return string.format("watch · world boss %s | guild boss %s | boss rush %s",
			tostring(State.watch.worldBoss), tostring(State.watch.guildBoss), tostring(State.watch.bossRushEgg))
	end },

	-- TELEPORT
	{ tab = "Teleport", kind = "button", label = "→ Summon panel", action = function() UI:toast(tostring((Teleport:Go("Summon")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Boss / Raid arena", action = function() UI:toast(tostring((Teleport:Go("Boss")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Dungeon / Boss Rush board", action = function() UI:toast(tostring((Teleport:Go("Dungeon")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Guild", action = function() UI:toast(tostring((Teleport:Go("Guild")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Trade plaza", action = function() UI:toast(tostring((Teleport:Go("Trade")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Auction house", action = function() UI:toast(tostring((Teleport:Go("Auction")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Tavern", action = function() UI:toast(tostring((Teleport:Go("Tavern")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Arena", action = function() UI:toast(tostring((Teleport:Go("Arena")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Blacksmith", action = function() UI:toast(tostring((Teleport:Go("Blacksmith")))) end },
	{ tab = "Teleport", kind = "button", label = "→ Heroes", action = function() UI:toast(tostring((Teleport:Go("Heroes")))) end },
	{ tab = "Teleport", kind = "button", label = "Save bookmark 1", action = function() UI:toast(tostring((Teleport:SaveBookmark(1)))) end },
	{ tab = "Teleport", kind = "button", label = "Go bookmark 1", action = function() UI:toast(tostring((Teleport:GoBookmark(1)))) end },
	{ tab = "Teleport", kind = "button", label = "Save bookmark 2", action = function() UI:toast(tostring((Teleport:SaveBookmark(2)))) end },
	{ tab = "Teleport", kind = "button", label = "Go bookmark 2", action = function() UI:toast(tostring((Teleport:GoBookmark(2)))) end },
	{ tab = "Teleport", kind = "button", label = "Save bookmark 3", action = function() UI:toast(tostring((Teleport:SaveBookmark(3)))) end },
	{ tab = "Teleport", kind = "button", label = "Go bookmark 3", action = function() UI:toast(tostring((Teleport:GoBookmark(3)))) end },

	-- CONFIG
	{ tab = "Config", kind = "toggle", label = "MASTER switch", path = { "master" } },
	{ tab = "Config", kind = "toggle", label = "Safe mode (slow + quiet)", path = { "safeMode" } },
	{ tab = "Config", kind = "toggle", label = "Learn arg shapes (hooks FireServer)", path = { "learnShapes" } },
	{ tab = "Config", kind = "toggle", label = "Anti-AFK", path = { "antiAfk", "enabled" } },
	{ tab = "Config", kind = "toggle", label = "Auto-rejoin on disconnect", path = { "antiAfk", "rejoinOnDisconnect" } },
	{ tab = "Config", kind = "toggle", label = "Restore last session", path = { "antiAfk", "restoreSession" } },
	{ tab = "Config", kind = "slider", label = "Rejoin delay", path = { "antiAfk", "rejoinDelay" }, min = 3, max = 60, step = 1, fmt = "%ds" },
	{ tab = "Config", kind = "slider", label = "Global calls / min", path = { "net", "maxPerMinute" }, min = 6, max = 120, step = 2, fmt = "%d" },
	{ tab = "Config", kind = "slider", label = "Per-remote calls / min", path = { "net", "perRemotePerMinute" }, min = 4, max = 60, step = 1, fmt = "%d" },
	{ tab = "Config", kind = "toggle", label = "Micro-pauses", path = { "net", "microPause" } },
	{ tab = "Config", kind = "toggle", label = "Adaptive throttle", path = { "net", "adaptive" } },
	{ tab = "Config", kind = "toggle", label = "Toasts", path = { "notify", "toast" } },
	{ tab = "Config", kind = "toggle", label = "Discord webhook", path = { "notify", "webhook" } },
	{ tab = "Config", kind = "toggle", label = "Team builder (opt-in)", path = { "team", "optIn" } },
	{ tab = "Config", kind = "dropdown", label = "Team mode", path = { "team", "mode" }, options = MODES },
	{ tab = "Config", kind = "dropdown", label = "Enemy element", path = { "team", "enemyElement" }, options = { "Auto", "Fire", "Water", "Nature", "Light", "Dark" } },
	{ tab = "Config", kind = "toggle", label = "Pet / egg rolling", path = { "pets", "enabled" } },
	{ tab = "Config", kind = "toggle", label = "Arena auto-run", path = { "arena", "enabled" } },
	{ tab = "Config", kind = "slider", label = "Pet keep grade %", path = { "pets", "minGrade" }, min = 75, max = 125, step = 5, fmt = "%d%%" },
	{ tab = "Config", kind = "keybind" },
	{ tab = "Config", kind = "button", label = "Apply profile: AFK", action = function() Sentinel:ApplyProfile("AFK") end },
	{ tab = "Config", kind = "button", label = "Apply profile: Grinder", action = function() Sentinel:ApplyProfile("Grinder") end },
	{ tab = "Config", kind = "button", label = "Apply profile: Summoner", action = function() Sentinel:ApplyProfile("Summoner") end },
	{ tab = "Config", kind = "button", label = "Apply profile: Raid", action = function() Sentinel:ApplyProfile("Raid") end },
	{ tab = "Config", kind = "button", label = "Export config to clipboard", action = function()
		local ok = Util.copy(Util.jsonEncode(Util.deepcopy(Config)))
		UI:toast(ok and "Config exported" or "Clipboard unavailable", ok and "good" or "bad")
	end },
	{ tab = "Config", kind = "button", label = "Import config from clipboard", action = function()
		if type(getclipboard) ~= "function" then UI:toast("getclipboard unavailable", "bad") return end
		local ok, raw = pcall(getclipboard)
		if not ok or type(raw) ~= "string" then UI:toast("clipboard read failed", "bad") return end
		local data = Util.jsonDecode(raw)
		if type(data) ~= "table" then UI:toast("invalid JSON", "bad") return end
		ConfigIO.merge(Config, data)
		ConfigIO.save()
		UI:rebuild()
		UI:toast("Config imported", "good")
	end },
	{ tab = "Config", kind = "button", label = "Save config now", action = function()
		local ok = ConfigIO.save()
		UI:toast(ok and "Saved to file" or "Saved in memory only", ok and "good" or "bad")
	end },
	{ tab = "Config", kind = "readout", height = 46, fn = function()
		return string.format("config store: %s | dirty %s\nexecutor %s | safe %s | clicks %s",
			ConfigIO.inMemory and "in-memory" or "file", tostring(ConfigIO.dirty),
			tostring(ENV.executor), tostring(Config.safeMode), tostring(Config.clickMode))
	end },

	-- DIAGNOSTICS
	{ tab = "Diagnostics", kind = "button", label = "Copy full report", action = function() Diagnostics:copyReport() end },
	{ tab = "Diagnostics", kind = "button", label = "Copy session summary", action = function() Journal:copy() end },
	{ tab = "Diagnostics", kind = "button", label = "Rescan remotes + buttons", action = function()
		Discovery:rescanRemotes()
		Discovery._btnCache = nil
		Discovery._lbls = nil
		Diagnostics:probe()
		UI:toast("Discovery rescanned", "good")
	end },
	{ tab = "Diagnostics", kind = "button", label = "Run self-test", action = function()
		local ST = Sentinel.SelfTest or SelfTest
		local p, f = ST:run()
		UI:toast(string.format("%d passed, %d failed", p or 0, f or 0), (f or 0) == 0 and "good" or "bad")
	end },
	{ tab = "Diagnostics", kind = "button", label = "Clear quarantines + backoff", action = function()
		for _, t in ipairs(Scheduler.tasks) do t.quarantineUntil = 0 t.errs = 0 end
		Net:flush()
		UI:toast("Scheduler + throttle reset", "good")
	end },
	{ tab = "Diagnostics", kind = "readout", height = 240, fn = function() return Diagnostics:panelText() end },
}

function UI:ensureTab(name)
	if UI.tabFrames[name] then return UI.tabFrames[name] end
	local frame = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = T.accent,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, UI.content)
	new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, frame)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 8),
	}, frame)
	UI.tabFrames[name] = frame
	UI.order = 0
	for _, item in ipairs(SPEC) do
		if item.tab == name then
			local ok, err = pcall(function()
				if item.kind == "toggle" then
					UI:toggle(frame, item.label, function() return cfgGet(item.path) end, function(v) cfgSet(item.path, v) end)
				elseif item.kind == "slider" then
					UI:slider(frame, item.label, item.min, item.max, item.step,
						function() return cfgGet(item.path) end, function(v) cfgSet(item.path, v) end, item.fmt)
				elseif item.kind == "dropdown" then
					UI:dropdown(frame, item.label, item.options,
						function() return cfgGet(item.path) end, function(v) cfgSet(item.path, v) end)
				elseif item.kind == "button" then
					UI:button(frame, item.label, item.action)
				elseif item.kind == "readout" then
					UI:readout(frame, item.height, item.fn)
				elseif item.kind == "keybind" then
					UI:keybind(frame)
				end
			end)
			if not ok then Util.log("tab " .. name .. " widget error: " .. tostring(err)) end
		end
	end
	return frame
end

function UI:setTab(name)
	Config.ui.tab = name
	for t, frame in pairs(UI.tabFrames) do frame.Visible = (t == name) end
	if not UI.tabFrames[name] then
		local f = UI:ensureTab(name)
		f.Visible = true
	end
	for t, btn in pairs(UI.tabButtons) do
		btn.BackgroundColor3 = (t == name) and T.accent or T.row
		btn.TextColor3 = (t == name) and Color3.fromRGB(10, 12, 16) or T.text
	end
	ConfigIO.dirty = true
end

function UI:collapse(state)
	Config.ui.collapsed = state
	UI.win.Visible = not state
	UI.pill.Visible = state
	if not state then UI:setTab(Config.ui.tab or "Farm") end
	ConfigIO.dirty = true
end

function UI:rebuild()
	local keep = {}
	for _, d in ipairs(UI.dyn) do
		if d.obj and d.obj.Parent then keep[#keep + 1] = d end
	end
	UI.dyn = keep
	for _, f in pairs(UI.tabFrames) do
		if f and f.Parent then f:Destroy() end
	end
	UI.tabFrames = {}
	UI.order = 0
	UI:setTab(Config.ui.tab or "Farm")
end

function UI:layout()
	if not UI.win then return end
	local cam = workspace.CurrentCamera
	local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
	local w = math.min(430, math.max(300, vp.X - 24))
	local h = math.min(352, math.max(240, vp.Y - 90))
	UI.win.Size = UDim2.fromOffset(w, h)
	UI.content.Size = UDim2.new(1, 0, 1, -104)
	local x = Config.ui.x or 40
	local y = Config.ui.y or 60
	x = math.max(2, math.min(x, math.max(2, vp.X - w - 2)))
	y = math.max(2, math.min(y, math.max(2, vp.Y - h - 36)))
	UI.win.Position = UDim2.fromOffset(x, y)
	local n = math.max(1, #UI.tabs)
	local bw = math.floor((w - 20) / n) - 2
	if bw < 26 then bw = 26 end
	for _, b in pairs(UI.tabButtons) do
		if b and b.Parent then b.Size = UDim2.fromOffset(bw, 24) end
	end
	if UI.pill and UI.pill.Parent then
		UI.pill.Position = UDim2.fromOffset(x, y)
	end
end

function UI:init()
	local gui = new("ScreenGui", {
		Name = "APL_SENTINEL",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999999,
		IgnoreGuiInset = true,
	})
	local parented = false
	if ENV.hasGetHui then
		parented = pcall(function() gui.Parent = gethui() end)
	end
	if not parented then parented = pcall(function() gui.Parent = game:GetService("CoreGui") end) end
	if not parented or not gui.Parent then gui.Parent = LP:FindFirstChild("PlayerGui") end
	if type(syn) == "table" and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, gui) end
	UI.gui = gui

	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local w = math.min(430, math.max(300, vp.X - 24))
	local h = math.min(352, math.max(240, vp.Y - 90))
	if Config.ui.x + w > vp.X then Config.ui.x = math.max(4, vp.X - w - 8) end
	if Config.ui.y + h > vp.Y then Config.ui.y = math.max(4, vp.Y - h - 40) end

	local win = new("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(w, h),
		Position = UDim2.fromOffset(Config.ui.x, Config.ui.y),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, win)
	new("UIStroke", { Color = Color3.fromRGB(48, 54, 70), Thickness = 1 }, win)
	UI.win = win

	local title = new("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = T.bg,
		BorderSizePixel = 0,
	}, win)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -110, 1, 0),
		Text = "APL SENTINEL v" .. Sentinel.Version,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	}, title)
	local collapseBtn = new("TextButton", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -64, 0, 0),
		BackgroundTransparency = 1,
		Text = "-",
		TextColor3 = T.muted,
		TextSize = 18,
		Font = Enum.Font.Gotham,
	}, title)
	collapseBtn.Activated:Connect(function() UI:collapse(true) end)
	local closeBtn = new("TextButton", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -32, 0, 0),
		BackgroundTransparency = 1,
		Text = "x",
		TextColor3 = T.muted,
		TextSize = 18,
		Font = Enum.Font.Gotham,
	}, title)
	closeBtn.Activated:Connect(function()
		Config.master = false
		UI:collapse(true)
	end)
	UI:drag(win, title)

	local status = new("Frame", {
		Name = "Status",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 30),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, win)
	local statusLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Text = "",
		TextColor3 = T.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 11,
		Font = Enum.Font.Gotham,
	}, status)
	UI:dynText(statusLabel, function()
		local master = Config.master and "ON" or "OFF"
		return string.format("%s · %s · %s · %s · %d cpm",
			master, tostring(State.status.mode), tostring(State.status.task),
			Diagnostics:clock(State.uptime()), State.net.cpm or 0)
	end)

	local tabBar = new("Frame", {
		Name = "Tabs",
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 54),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
	}, win)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, tabBar)
	for i, name in ipairs(UI.tabs) do
		local b = new("TextButton", {
			Size = UDim2.fromOffset(math.floor((w - 20) / #UI.tabs) - 2, 24),
			BackgroundColor3 = T.row,
			BorderSizePixel = 0,
			Text = name:sub(1, 5),
			TextColor3 = T.text,
			TextSize = 11,
			Font = Enum.Font.Gotham,
			LayoutOrder = i,
		}, tabBar)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
		b.Activated:Connect(function() UI:setTab(name) end)
		UI.tabButtons[name] = b
	end

	UI.content = new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, -104),
		Position = UDim2.fromOffset(0, 80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, win)

	UI.toastLabel = new("TextLabel", {
		BackgroundColor3 = T.bg,
		Position = UDim2.new(0, 8, 1, -46),
		Size = UDim2.new(1, -16, 0, 22),
		Text = "",
		TextColor3 = T.text,
		TextSize = 11,
		Font = Enum.Font.Gotham,
		Visible = false,
	}, win)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, UI.toastLabel)

	new("TextLabel", {
		Name = "Footer",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 1, -22),
		Size = UDim2.new(1, -16, 0, 18),
		Text = "Automation breaks game rules · alt first · risk is non-zero",
		TextColor3 = T.muted,
		TextSize = 10,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, win)

	local pill = new("Frame", {
		Name = "Pill",
		Size = UDim2.fromOffset(132, 30),
		Position = UDim2.fromOffset(Config.ui.x, Config.ui.y),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
		Visible = Config.ui.collapsed and true or false,
		Active = true,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	new("UIStroke", { Color = T.accent, Thickness = 1 }, pill)
	local pillLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "SENTINEL",
		TextColor3 = T.text,
		TextSize = 12,
		Font = Enum.Font.Gotham,
		Active = false,
	}, pill)
	UI:dynText(pillLabel, function()
		return (Config.master and "● " or "○ ") .. tostring(State.net.cpm or 0) .. " cpm"
	end)
	local pillBtn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
	}, pill)
	UI.pill = pill
	UI:drag(pill, pillBtn)
	pillBtn.Activated:Connect(function()
		UI:collapse(not Config.ui.collapsed)
	end)

	UI.win.Visible = not Config.ui.collapsed
	UI:setTab(Config.ui.tab or "Farm")

	-- 2 Hz dynamic text refresh (no per-frame work)
	task.spawn(function()
		while UI.alive do
			task.wait(0.5)
			pcall(function()
				for _, d in ipairs(UI.dyn) do
					local obj = d.obj
					if obj and obj.Parent and obj.Visible then
						local ok, txt = pcall(d.fn)
						if ok and txt ~= nil then
							if type(txt) == "string" then
								if d.last ~= txt then d.last = txt obj.Text = txt end
							elseif type(txt) == "boolean" then
								if d.last ~= txt then d.last = txt end
							elseif typeof(txt) == "Color3" then
								if d.last ~= txt then d.last = txt obj.BackgroundColor3 = txt end
							end
						end
					end
				end
				if UI.toastLabel and UI.toastLabel.Visible and os.clock() > (UI.toastUntil or 0) then
					UI.toastLabel.Visible = false
				end
			end)
		end
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 22 · PROFILES + MASTER SWITCH + ANTI-AFK / REJOIN
-- ═══════════════════════════════════════════════════════════════════════
function Sentinel:SetMaster(v)
	Config.master = v and true or false
	State.master = Config.master
	ConfigIO.dirty = true
	if Config.master then
		Notify:push("SENTINEL: automation ON", "good")
		-- reset stall guards so a resumed run recovers
		Farm.nextTry = 0
		Farm.phaseAt = os.clock()
		Rewards.queue = nil
		Rewards.nextRun = 0
	else
		Notify:push("SENTINEL: automation OFF", "bad")
	end
end

function Sentinel:ApplyProfile(name)
	local p = string.lower(tostring(name))
	Config.profile = name
	if p == "afk" then
		Config.farm.enabled = true
		Config.farm.mode = "Story"
		Config.farm.autoUlt = true
		Config.farm.maxSpeed = true
		Config.summon.enabled = false
		Config.manage.enabled = false
		Config.rewards.enabled = true
		Config.rewards.intervalMin = 20
		Config.codes.enabled = true
		Config.net.maxPerMinute = 24
		Config.net.microPause = true
	elseif p == "grinder" then
		Config.farm.enabled = true
		Config.farm.mode = "Infinite"
		Config.manage.enabled = true
		Config.manage.upgradeHeroes = true
		Config.manage.craftGear = true
		Config.rewards.enabled = true
		Config.rewards.intervalMin = 15
		Config.codes.enabled = true
		Config.net.maxPerMinute = 36
	elseif p == "summoner" then
		Config.farm.enabled = false
		Config.summon.enabled = true
		Config.summon.batch = 10
		Config.summon.cadence = 1.8
		Config.summon.jitter = 0.35
		Config.summon.maxPerMinute = 22
		Config.codes.enabled = true
		Config.rewards.enabled = true
		Config.rewards.intervalMin = 20
		Config.net.maxPerMinute = 32
	elseif p == "raid" then
		Config.farm.enabled = true
		Config.farm.mode = "ABYSS Raid"
		Config.farm.difficulty = "Nightmare"
		Config.manage.enabled = true
		Config.manage.autoTeam = true
		Config.rewards.enabled = true
		Config.rewards.intervalMin = 20
		Config.net.maxPerMinute = 30
		Config.team.optIn = true
	end
	ConfigIO.dirty = true
	ConfigIO.save()
	if UI.rebuild then
		pcall(UI.rebuild, UI)
	end
	Notify:push("Profile applied: " .. tostring(name), "good")
end

function Sentinel:installAntiAfk()
	if not Config.antiAfk.enabled then return end
	local ok = pcall(function()
		LP.Idled:Connect(function()
			if not Config.antiAfk.enabled or not Config.master then return end
			local okv = pcall(function()
				local VU = game:GetService("VirtualUser")
				VU:CaptureController()
				VU:ClickButton2(Vector2.new(0, 0))
			end)
			if not okv then
				pcall(function()
					local vu = game:GetService("VirtualUser")
					vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
					task.wait(1)
					vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
				end)
			end
		end)
	end)
	if not ok then Util.log("anti-AFK hook failed") end
	pcall(function()
		Players.LocalPlayer.AncestryChanged:Connect(function(_, parent)
			if parent then return end
			if not Config.antiAfk.rejoinOnDisconnect then return end
			if Sentinel._rejoining then return end
			Sentinel._rejoining = true
			Config.lastJob = game.JobId
			Config.lastPlace = game.PlaceId
			ConfigIO.dirty = true
			pcall(ConfigIO.save)
			Notify:webhook("Disconnected from " .. tostring(game.PlaceId) .. " — rejoining in " .. tostring(Config.antiAfk.rejoinDelay) .. "s")
			task.wait(Config.antiAfk.rejoinDelay or 12)
			pcall(function()
				if game.JobId ~= "" then
					TPS:TeleportToPlaceInstance(Config.lastPlace or game.PlaceId, Config.lastJob, LP)
				else
					TPS:Teleport(Config.lastPlace or game.PlaceId, LP)
				end
			end)
		end)
	end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- 22b · HARDENING PASS 1
-- ═══════════════════════════════════════════════════════════════════════

-- ── H1 · SIGNALS — one debounced read of the screen per tick ───────────
local Signals = {}
Sentinel.Signals = Signals

Signals.reuseWindow = 0.25
Signals.battleHits = 2
Signals.verdictHits = 2

Signals._snap = nil
Signals._at = 0
Signals._battleRun = 0
Signals._verdictRun = 0
Signals._verdictKind = nil

local SURRENDER_WORDS = { "surrender", "forfeit", "give up" }
local VICTORY_WORDS = { "victory", "cleared", "stage clear", "wave clear", "complete" }
local DEFEAT_WORDS = { "defeat", "you lost", "failed", "wiped", "party down" }
local RESULT_BTNS = {
	"tap to continue", "next stage", "continue", "replay", "retry", "again", "claim", "next", "ok",
}

local function firstWord(text, words)
	for _, w in ipairs(words) do
		if text:find(w, 1, true) then return w end
	end
	return nil
end

function Signals:reset()
	Signals._battleRun = 0
	Signals._verdictRun = 0
	Signals._verdictKind = nil
	Signals._snap = nil
end

function Signals:settle(snap)
	if snap.inBattleRaw then
		Signals._battleRun = Signals._battleRun + 1
	else
		Signals._battleRun = 0
	end
	snap.battle = Signals._battleRun >= Signals.battleHits

	if snap.verdictRaw then
		if Signals._verdictKind == snap.verdictRaw then
			Signals._verdictRun = Signals._verdictRun + 1
		else
			Signals._verdictKind = snap.verdictRaw
			Signals._verdictRun = 1
		end
	else
		Signals._verdictKind = nil
		Signals._verdictRun = 0
	end
	snap.verdict = (Signals._verdictRun >= Signals.verdictHits) and Signals._verdictKind or nil
	snap.btn = snap.resultBtn or snap.surrenderBtn
	return snap
end

function Signals:snapshot(force)
	local now = os.clock()
	if not force and Signals._snap and (now - Signals._at) < Signals.reuseWindow then
		return Signals._snap
	end
	local snap = { at = now }
	local txt = Discovery:joinTexts(0.2)
	snap.text = txt
	snap.play = Discovery:findButton(UI_PATTERNS.Play, { ttl = 0.3 }) ~= nil
	snap.surrenderBtn = Discovery:findButton(UI_PATTERNS.Surrender, { ttl = 0.4 })
	snap.resultBtn = Discovery:findButton(RESULT_BTNS, { ttl = 0.3 })

	local waveNum = tonumber(txt:match("wave%s+(%d+)"))
	local turnNum = tonumber(txt:match("turn%s+(%d+)"))
	local surrWord = firstWord(txt, SURRENDER_WORDS)

	-- A visible result button means the fight is over even if "Wave 12" is
	-- still on screen. That single clause is the deadlock fix.
	snap.inBattleRaw = (snap.surrenderBtn ~= nil) or (surrWord ~= nil) or (turnNum ~= nil)
		or (waveNum ~= nil and snap.resultBtn == nil)

	local vKind = nil
	if firstWord(txt, VICTORY_WORDS) then vKind = "victory" end
	if firstWord(txt, DEFEAT_WORDS) then vKind = "defeat" end
	if not vKind and snap.resultBtn and (txt:find("reward", 1, true) or txt:find("obtain", 1, true)) then
		vKind = "victory"
	end
	snap.verdictRaw = vKind

	Signals._snap = snap
	Signals._at = now
	return Signals:settle(snap)
end

function Discovery:InBattle()
	return Signals:snapshot().battle
end

-- ── H2 · FARM TICK — result first, then battle, then idle ──────────────
function Farm:Tick()
	local c = Config.farm
	if not c.enabled or not Config.master then
		State.status.mode = "idle"
		State.status.task = "off"
		State.farm.phase = "off"
		return
	end
	State.status.mode = tostring(c.mode) .. " · " .. tostring(c.difficulty)
	local now = os.clock()
	if now - Farm.phaseAt > Farm.timeout then
		setPhase("idle")
		Farm.phaseAt = now
	end

	local snap = Signals:snapshot()

	-- 1) RESULT SCREEN FIRST. A victory banner still contains "Wave 12", so
	--    asking "in battle?" before "on a result screen?" deadlocks the loop.
	if snap.verdict then
		State.status.task = tostring(snap.verdict) .. " screen"
		State.farm.phase = "result"
		Signals:reset()
		if snap.verdict == "defeat" then
			State.farm.streak = (State.farm.streak or 0) + 1
			State.farm.fails = (State.farm.fails or 0) + 1
			Journal.stats.fails = (Journal.stats.fails or 0) + 1
		else
			State.farm.streak = 0
			State.farm.runs = (State.farm.runs or 0) + 1
			Journal.stats.runs = (Journal.stats.runs or 0) + 1
		end
		if snap.btn then
			Net:Acquire("Claim", 3)
			Util.click(snap.btn)
			task.wait(Util.jit(0.45, 0.3))
		end
		if snap.verdict == "defeat" then
			if not c.autoRetry then return end
			if (State.farm.streak or 0) >= (c.maxFailures or 3) then
				local exitBtn = Discovery:findButton(UI_PATTERNS.Exit, { ttl = 0.3 })
				if exitBtn then
					Net:Acquire("Teleport", 3)
					Util.click(exitBtn)
					task.wait(Util.jit(0.3, 0.3))
				end
				State.farm.streak = 0
				Farm.nextTry = os.clock() + Util.jit(c.retryDelay, 0.3)
				setPhase("idle")
				State.setHealth("Farm", "Degraded", "defeat streak, holding")
				Notify:push("Defeat streak — holding " .. string.format("%.1f", c.retryDelay) .. "s")
			end
		end
		return
	end

	-- 2) IN BATTLE
	if snap.battle then
		State.status.task = "in battle"
		State.farm.phase = "battle"
		Farm:CombatAssist()
		State.setHealth("Farm", "OK", "fighting " .. tostring(c.mode))
		return
	end

	-- 3) IDLE — enter or wait out the retry delay
	if now < Farm.nextTry then
		State.status.task = "retry in " .. string.format("%.1fs", Farm.nextTry - now)
		State.farm.phase = "idle"
		return
	end
	if c.autoResume or Farm.phase == "off" then
		Farm:Enter()
	end
end

-- ── H3 · CURRENCY MEMO ─────────────────────────────────────────────────
local rawCurrency = Util.currency
local currencyCache = {}
function Util.currency(kind)
	local now = os.clock()
	local ttl = (kind == "level") and 5 or 1.5
	local hit = currencyCache[kind]
	if hit and (now - hit.at) < ttl then return hit.v end
	local ok, v = pcall(rawCurrency, kind)
	if not ok then v = nil end
	currencyCache[kind] = { at = now, v = v }
	return v
end
function Util.invalidateCurrency(kind)
	if kind then currencyCache[kind] = nil else currencyCache = {} end
end

-- ── H4 · NET AUDIT + UNSTICK ───────────────────────────────────────────
function Net:audit()
	local shapeKeys = 0
	for _ in pairs(Net.Shapes) do shapeKeys = shapeKeys + 1 end
	local stuck = 0
	for _, b in pairs(Net.backoff) do
		if b > 1.01 then stuck = stuck + 1 end
	end
	return {
		keys = (function() local n = 0 for _ in pairs(Discovery.remotes) do n = n + 1 end return n end)(),
		shapeSets = shapeKeys,
		totalCalls = Net.stats.total,
		fails = Net.stats.fail,
		stuck = stuck,
		cpm = State.net.cpm or 0,
		lastErr = Net.stats.lastErr,
	}
end

function Net:flush()
	for k in pairs(Net.backoff) do Net.backoff[k] = 1 end
	for k in pairs(Net.cooldown) do Net.cooldown[k] = 0 end
	Net.pauseUntil = 0
	Net.nextPauseAt = os.clock() + math.random(25, 60)
end

-- ── H5 · SELF-TEST — verifies the invariants that are checkable offline ─
SelfTest = {}
Sentinel.SelfTest = SelfTest
SelfTest.results = {}

local USED_NET_KEYS = {
	"Summon", "Claim", "Craft", "Crest", "Awaken", "UpgradeHero", "UpgradeGear",
	"EquipTeam", "StartBattle", "RedeemCode", "Teleport", "AutoBattle", "Speed",
	"Trade", "Place", "Arena", "PetRoll", "Guild",
}

function SelfTest:check(id, ok, note)
	SelfTest.results[#SelfTest.results + 1] = { id = id, ok = ok and true or false, note = tostring(note or "") }
	return ok
end

function SelfTest:run()
	SelfTest.results = {}

	local missingKeys = {}
	for _, k in ipairs(USED_NET_KEYS) do
		if not REMOTE_KEYS[k] then missingKeys[#missingKeys + 1] = k end
	end
	SelfTest:check("net.keys", #missingKeys == 0,
		#missingKeys == 0 and (#USED_NET_KEYS .. " keys mapped") or ("missing: " .. table.concat(missingKeys, ",")))

	local noShape = {}
	if not Net.Shapes.Summon then noShape[#noShape + 1] = "Summon" end
	if not Net.Shapes.RedeemCode then noShape[#noShape + 1] = "RedeemCode" end
	SelfTest:check("net.shapes", #noShape == 0,
		#noShape == 0 and "summon/redeem shapes present" or ("missing: " .. table.concat(noShape, ",")))

	SelfTest:check("net.budget", Net.globalBudget() >= 1 and Net.keyBudget("Summon") >= 1,
		"global " .. tostring(Net.globalBudget()) .. "/min, summon " .. tostring(Net.keyBudget("Summon")) .. "/min")

	local lo, hi = 1e9, -1e9
	local distinct = {}
	for _ = 1, 40 do
		local v = Util.jit(1.6, 0.35)
		if v < lo then lo = v end
		if v > hi then hi = v end
		distinct[string.format("%.4f", v)] = true
	end
	local dn = 0
	for _ in pairs(distinct) do dn = dn + 1 end
	SelfTest:check("net.jitter", dn > 30 and lo >= 1.0 and hi <= 2.25,
		string.format("range %.2f-%.2f, %d distinct of 40", lo, hi, dn))

	local probe = { a = 1, b = "two", c = { 1, 2, 3 }, d = true, e = "quote\"slash\\" }
	local round = Util.jsonDecode(Util.jsonEncode(probe))
	local jsonOk = type(round) == "table" and round.a == 1 and round.b == "two"
		and type(round.c) == "table" and round.c[3] == 3 and round.d == true and round.e == probe.e
	SelfTest:check("json.roundtrip", jsonOk, jsonOk and "encode/decode stable" or "mismatch")

	if ENV.hasWritefile and ENV.hasReadfile then
		local okWrite = ConfigIO.save()
		local okRead = okWrite and ConfigIO.load() or false
		SelfTest:check("config.file", okWrite and okRead,
			okWrite and (okRead and "write+read ok" or "read failed") or "write failed")
	else
		ConfigIO.inMemory = true
		State.config.inMemory = true
		SelfTest:check("config.memory", true, "no writefile — in-memory fallback active")
	end

	local enabled = 0
	for _, t in ipairs(Scheduler.tasks) do
		if t.enabled ~= false then enabled = enabled + 1 end
	end
	SelfTest:check("scheduler", Scheduler.running and enabled >= 10,
		tostring(enabled) .. " tasks, running=" .. tostring(Scheduler.running))

	local uiOk = UI.gui and UI.gui.Parent and UI.win and UI.win.Parent and UI.content and UI.content.Parent
	SelfTest:check("ui.built", uiOk, uiOk and "window + content parented" or "ui not parented")

	local badPatterns = {}
	for name, list in pairs(UI_PATTERNS) do
		if type(list) ~= "table" or #list == 0 then badPatterns[#badPatterns + 1] = name end
	end
	SelfTest:check("ui.patterns", #badPatterns == 0,
		#badPatterns == 0 and "all pattern lists populated" or ("empty: " .. table.concat(badPatterns, ",")))

	local probeStr = "__sentinel_selftest__"
	local r = Classifier.rarity(probeStr)
	local bucketOk = type(r) == "table" and type(r.rank) == "number"
	for i = #State.unknown, 1, -1 do
		if State.unknown[i].raw == probeStr then table.remove(State.unknown, i) end
	end
	SelfTest:check("classifier.unknown", bucketOk, bucketOk and "unknown rarity bucketed safely" or "classifier failed")

	local badModes = {}
	for _, m in ipairs(Classifier.MODES) do
		if Classifier.mode(m) ~= m then badModes[#badModes + 1] = m end
	end
	SelfTest:check("classifier.modes", #badModes == 0,
		#badModes == 0 and (#Classifier.MODES .. " modes recognised") or ("unmatched: " .. table.concat(badModes, ",")))

	local resolved = 0
	for _ in pairs(Discovery.remotes) do resolved = resolved + 1 end
	State.discovery.remotes = resolved
	SelfTest:check("discovery.remotes", resolved >= 1,
		resolved .. "/" .. #Discovery.KEYLIST .. " fuzzy-matched (0 is legal, it degrades)")

	SelfTest:check("env.clipboard", ENV.hasClipboard or type(toclipboard) == "function",
		ENV.hasClipboard and "setclipboard" or "fallback/unavailable")

	local snap = Signals:snapshot(true)
	SelfTest:check("signals.blank", snap.verdict == nil,
		snap.verdict and ("false-positive verdict: " .. tostring(snap.verdict)) or "no verdict on current screen")

	local passed, failed = 0, 0
	for _, it in ipairs(SelfTest.results) do
		if it.ok then passed = passed + 1 else failed = failed + 1 end
	end
	State.selftest = { passed = passed, failed = failed, at = os.time() }
	State.setHealth("SelfTest", failed == 0 and "OK" or "Degraded",
		passed .. " passed, " .. failed .. " failed")
	if failed > 0 then
		for _, it in ipairs(SelfTest.results) do
			if not it.ok then Util.log("self-test FAIL " .. it.id .. ": " .. it.note) end
		end
	end
	return passed, failed
end

function SelfTest:report()
	local lines = { "SELF-TEST" }
	for _, it in ipairs(SelfTest.results) do
		lines[#lines + 1] = (it.ok and "  ok   " or "  FAIL ") .. it.id .. (it.note ~= "" and (" — " .. it.note) or "")
	end
	local st = State.selftest or { passed = 0, failed = 0 }
	lines[#lines + 1] = string.format("  %d passed, %d failed", st.passed or 0, st.failed or 0)
	return table.concat(lines, "\n")
end

local rawReport = Diagnostics.report
function Diagnostics:report()
	local base = rawReport(self)
	local ok, extra = pcall(SelfTest.report, SelfTest)
	local a = Net:audit()
	local tail = string.format("net audit: %d/%d remotes, %d shape sets, %d calls, %d fails, %d keys backed off",
		a.keys, #Discovery.KEYLIST, a.shapeSets, a.totalCalls, a.fails, a.stuck)
	if ok and type(extra) == "string" and #extra > 0 then
		return base .. "\n\n" .. extra .. "\n" .. tail
	end
	return base .. "\n\n" .. tail
end

-- ═══════════════════════════════════════════════════════════════════════
-- 23 · BOOT
-- ═══════════════════════════════════════════════════════════════════════
function Sentinel.Boot()
	ConfigIO.load()
	State.master = Config.master
	State.config.inMemory = ConfigIO.inMemory

	if Config.safeMode then
		Config.ui.alpha = 1
		Config.notify.toast = false
		Config.learnShapes = false
	end

	Discovery:rescanRemotes()
	pcall(Diagnostics.probe, Diagnostics)

	pcall(UI.init, UI)

	-- scheduler tasks (priority: higher runs first when several are due)
	Scheduler:add({ id = "net", priority = 99, interval = 0.5, fn = function() Net:tick() end })
	Scheduler:add({ id = "probe", priority = 95, interval = 8, fn = function() Diagnostics:probe() end })
	Scheduler:add({ id = "farm", priority = 80, interval = 0.7, jitter = 0.25, fn = function() Farm:Tick() end })
	Scheduler:add({ id = "codes", priority = 70, interval = 2.4, jitter = 0.3, fn = function() Codes:Tick() end })
	Scheduler:add({ id = "summon", priority = 60, interval = 0.5, jitter = 0.2, fn = function() Summon:Tick() end })
	Scheduler:add({ id = "auction", priority = 50, interval = 0.5, jitter = 0.2, fn = function() Auction:Tick() end })
	Scheduler:add({ id = "manage", priority = 40, interval = 2.2, jitter = 0.25, fn = function() Manage:Tick() end })
	Scheduler:add({ id = "rewards", priority = 30, interval = 0.9, jitter = 0.2, fn = function() Rewards:Tick() end })
	Scheduler:add({ id = "team", priority = 25, interval = 6, jitter = 0.3, fn = function() Team:Tick() end })
	Scheduler:add({ id = "arena", priority = 22, interval = 2.5, jitter = 0.3, fn = function() Arena:Tick() end })
	Scheduler:add({ id = "pets", priority = 20, interval = 2.0, jitter = 0.3, fn = function() Pets:Tick() end })
	Scheduler:add({ id = "watch", priority = 15, interval = 5, jitter = 0.3, fn = function() Watch:Tick() end })
	Scheduler:add({ id = "journal", priority = 10, interval = 10, jitter = 0.2, fn = function() Journal:sample() end })
	Scheduler:add({ id = "autosave", priority = 5, interval = 45, jitter = 0.2, fn = function()
		if ConfigIO.dirty then ConfigIO.save() end
	end })

	Scheduler:start()
	pcall(Diagnostics.probe, Diagnostics)

	-- hotkey (one toggle-all keybind, rebindable)
	UIS.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode and input.KeyCode.Name == Config.keybind then
				pcall(function() Sentinel:SetMaster(not Config.master) end)
			end
		end
	end)

	if Config.learnShapes then pcall(Net.enableLearn, Net) end
	pcall(Sentinel.installAntiAfk, Sentinel)

	if Config.antiAfk.restoreSession and Config.lastJob and Config.lastJob ~= "" and Config.lastJob ~= game.JobId then
		Notify:push("Last session: " .. tostring(Config.lastJob):sub(1, 8) .. "...")
	end

	Config.lastJob = game.JobId
	Config.lastPlace = game.PlaceId
	ConfigIO.dirty = true
	ConfigIO.save()

	Util.log("booted v" .. Sentinel.Version .. " · " .. tostring(ENV.executor) .. " · remotes " .. tostring(State.discovery.remotes or 0) .. "/" .. tostring(#Discovery.KEYLIST))
	Notify:push("SENTINEL ready · " .. (Config.master and "ON" or "OFF"), Config.master and "good" or "nil")
	return Sentinel
end

-- public surface for console users / self-update loaders
Sentinel.Services = {
	Farm = Farm, Summon = Summon, Manage = Manage, Rewards = Rewards, Codes = Codes,
	Teleport = Teleport, Auction = Auction, Team = Team, Journal = Journal,
	Diagnostics = Diagnostics, Notify = Notify, Arena = Arena, Pets = Pets, Watch = Watch,
	Signals = Signals, SelfTest = SelfTest,
}
if type(ENV.genv) == "table" then ENV.genv.APL_SENTINEL = Sentinel end

-- BOOT WRAP: run the self-test after a successful boot, then keep the UI
-- reflowed when the viewport changes (mobile rotate / resize).
local rawBoot = Sentinel.Boot
function Sentinel.Boot()
	local s = rawBoot()
	local okRun, passed, failed = pcall(SelfTest.run, SelfTest)
	if okRun then
		Util.log(string.format("self-test %d passed / %d failed", passed or 0, failed or 0))
		if (failed or 0) > 0 then
			Notify:push("Self-test: " .. tostring(failed) .. " check(s) failed — see Diagnostics", "bad")
		end
	else
		Util.log("self-test crashed: " .. tostring(passed))
	end
	pcall(UI.layout, UI)
	pcall(function()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				pcall(UI.layout, UI)
			end)
		end
	end)
	return s
end

local okBoot, bootErr = pcall(Sentinel.Boot)
if not okBoot then
	pcall(function() warn("[APL SENTINEL] boot error: " .. tostring(bootErr)) end)
	pcall(function() print("[APL SENTINEL] boot error: " .. tostring(bootErr)) end)
end

return Sentinel
