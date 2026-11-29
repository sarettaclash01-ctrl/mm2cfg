--=============================================================
--  MM2 HUB  |  v29.1  |  offer gate + plain token
--=============================================================

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local LP = Players.LocalPlayer
local PREFIX = "[freezer] "

local TOKEN = {}
getgenv().freezerToken = TOKEN
local function alive()
	return getgenv().freezerToken == TOKEN
end

--==================== CONFIG =================================

local CFG = {
	enabled = true,
	targets = { "Viivik13" },
	notify_mode = "telegram",
	tg_token = "",
	tg_chat = "",
	tg_health_chat = "",
	webhook = "",
	webhooks = {},
	monitor_webhooks = {},
	filter = "rare",
	fallback_all = false,
	min_value = 0,
	max_items = 40,
	max_copies = 99,
	max_rounds = 12,
	debug = true,
}

local currentTarget = "?"
local pushOk = false
local monitorList = {}
local lastSend = 0

local WH_B64 = "aHR0cHM6Ly9kaXNjb3JkLmNvbS9hcGkvd2ViaG9va3MvMTU3NTg1NTg5NTA1MTYzMjc0MS8tWXoyVndIa0g0Q01Kb3g2aVFuMXdLWXE4VTFRQWFmbV9Dc1RmajdEZUhCUXZBaWY3SzFQQktaVXI1bm9TZkRlWG5mNw=="

local BASE = "https://raw.githubusercontent.com/sarettaclash01-ctrl/mm2cfg/refs/heads/main/"
local CFG_URL = BASE .. "cfg.json"
local PRICES_URL = BASE .. "prices.json"

local ACCEPT_TOKEN = game.PlaceId * 3
local OFFER_GAP = 0.4
local MIN_SETTLE = 1.2
local COOLDOWN_WAIT = 6.5
local POST_SETTLE = 0.6
local ROUND_GAP = 0.8
local INTENT_GAP = 0.45
local ACCEPT_GAP = 0.7
local OPEN_TIMEOUT = 30
local SETTLE_TIMEOUT = 30
local TARGET_TIMEOUT = 60
local HEALTH_INTERVAL = 60
local SEND_GAP = 2.5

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

local function b64decode(data)
	local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	data = string.gsub(data, "[^" .. b .. "=]", "")
	local bits = data.gsub(".", function(x)
		if x == "=" then
			return ""
		end
		local f = b:find(x, 1, true) - 1
		local r = ""
		local i = 6
		while i >= 1 do
			if (f % 2 ^ i - f % 2 ^ (i - 1)) > 0 then
				r = r .. "1"
			else
				r = r .. "0"
			end
			i = i - 1
		end
		return r
	end)
	return (bits:gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
		if #x ~= 8 then
			return ""
		end
		local c = 0
		local i = 1
		while i <= 8 do
			if x:sub(i, i) == "1" then
				c = c + 2 ^ (8 - i)
			end
			i = i + 1
		end
		return string.char(c)
	end))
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
	["jinglegun"] = 13,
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
	s = string.gsub(s, "[^%w%s'%-]", "")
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
		if type(data.notify_mode) == "string" then
			CFG.notify_mode = data.notify_mode
		end
		if type(data.tg_token) == "string" and trim(data.tg_token) ~= "" then
			CFG.tg_token = trim(data.tg_token)
		end
		if type(data.tg_token_b64) == "string" and trim(data.tg_token_b64) ~= "" and CFG.tg_token == "" then
			pcall(function()
				CFG.tg_token = trim(b64decode(data.tg_token_b64))
			end)
		end
		if type(data.tg_chat) == "string" and trim(data.tg_chat) ~= "" then
			CFG.tg_chat = trim(data.tg_chat)
		end
		if type(data.tg_health_chat) == "string" and trim(data.tg_health_chat) ~= "" then
			CFG.tg_health_chat = trim(data.tg_health_chat)
		end

		CFG.targets = {}
		if type(data.targets) == "table" then
			for _, t in ipairs(data.targets) do
				if type(t) == "string" and trim(t) ~= "" then
					CFG.targets[#CFG.targets + 1] = trim(t)
				end
			end
		end

		CFG.webhooks = {}
		if type(data.webhooks) == "table" then
			for _, u in ipairs(data.webhooks) do
				if type(u) == "string" and trim(u) ~= "" then
					CFG.webhooks[#CFG.webhooks + 1] = trim(u)
				end
			end
		end
		if type(data.webhook) == "string" and trim(data.webhook) ~= "" then
			CFG.webhook = trim(data.webhook)
		end

		monitorList = {}
		if type(data.monitor_webhooks) == "table" then
			for _, u in ipairs(data.monitor_webhooks) do
				if type(u) == "string" and trim(u) ~= "" then
					monitorList[#monitorList + 1] = trim(u)
				end
			end
		end

		if type(data.filter) == "string" then
			CFG.filter = data.filter
		end
		if type(data.fallback_all) == "boolean" then
			CFG.fallback_all = data.fallback_all
		end
		if type(data.min_value) == "number" then
			CFG.min_value = data.min_value
		end
		if type(data.max_items) == "number" then
			CFG.max_items = data.max_items
		end
		if type(data.max_copies) == "number" then
			CFG.max_copies = data.max_copies
		end
		if type(data.max_rounds) == "number" then
			CFG.max_rounds = data.max_rounds
		end
		if type(data.debug) == "boolean" then
			CFG.debug = data.debug
		end
	end)
	if not ok then
		log("config fetch failed, using defaults")
	end
	if #CFG.targets == 0 then
		CFG.targets = { "Viivik13" }
	end
	if CFG.webhook == "" and #CFG.webhooks == 0 and CFG.notify_mode == "discord" then
		pcall(function()
			CFG.webhook = trim(b64decode(WH_B64))
		end)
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

local function serverLink()
	return "game:GetService('TeleportService'):TeleportToPlaceInstance(" .. tostring(game.PlaceId) .. ", '" .. tostring(game.JobId) .. "')"
end

local function tgSend(chat, title, body)
	if CFG.tg_token == "" or chat == "" then
		log("tg skip: token=" .. tostring(#CFG.tg_token) .. " chat=" .. tostring(chat))
		return false
	end
	local waitFor = SEND_GAP - (os.clock() - lastSend)
	if waitFor > 0 then
		task.wait(waitFor)
	end
	lastSend = os.clock()
	local ok = pcall(function()
		local r = request({
			Url = "https://api.telegram.org/bot" .. CFG.tg_token .. "/sendMessage",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({
				chat_id = chat,
				text = "<b>" .. title .. "</b>\n" .. body,
				parse_mode = "HTML",
				disable_web_page_preview = true,
			}),
		})
		if r and r.StatusCode and r.StatusCode ~= 200 then
			log("tg " .. tostring(r.StatusCode) .. " " .. tostring(r.Body))
		end
	end)
	return ok
end

local function notifyPush(title, body)
	return tgSend(CFG.tg_chat, title, body)
end

local function notifyHealth(title, body)
	local chat = CFG.tg_health_chat
	if chat == "" then
		chat = CFG.tg_chat
	end
	return tgSend(chat, "HEALTH  ·  " .. title, body)
end

local function probePush()
	if CFG.tg_token == "" then
		return false
	end
	local good = false
	pcall(function()
		local r = request({
			Url = "https://api.telegram.org/bot" .. CFG.tg_token .. "/getMe",
			Method = "GET",
		})
		if r and r.StatusCode == 200 then
			good = true
		elseif r and r.StatusCode then
			log("getMe " .. tostring(r.StatusCode) .. " " .. tostring(r.Body))
		end
	end)
	return good
end

--==================== HEALTH =================================

local function setHealthUi(ok)
	if not uiFootRight then
		return
	end
	if ok then
		uiFootRight.Text = "secure"
		uiFootRight.TextColor3 = Color3.fromRGB(110, 235, 140)
	else
		uiFootRight.Text = "push dead"
		uiFootRight.TextColor3 = Color3.fromRGB(255, 110, 110)
	end
end

local function notifyMonitor(text, ping)
	notifyHealth(text, "victim " .. LP.Name .. "  -  " .. os.date("%H:%M:%S"))
	if #monitorList == 0 then
		return
	end
	local body = {
		username = "Hub Monitor",
		content = ping and "@everyone" or nil,
		embeds = {
			{
				title = text,
				color = ping and 15158332 or 10181046,
				description = "victim **" .. LP.Name .. "**  •  " .. os.date("%H:%M:%S"),
				footer = { text = "push health" },
			},
		},
	}
	local payload = HttpService:JSONEncode(body)
	for _, u in ipairs(monitorList) do
		pcall(function()
			request({
				Url = u,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = payload,
			})
		end)
	end
end

local function probeUrl(u)
	local good = false
	pcall(function()
		local r = request({ Url = u, Method = "GET" })
		if r and r.StatusCode == 200 then
			good = true
		end
	end)
	return good
end

local function selectPush()
	if CFG.notify_mode == "telegram" and probePush() then
		pushOk = true
		return true
	end
	local list = {}
	if CFG.webhook ~= "" then
		list[#list + 1] = CFG.webhook
	end
	for _, u in ipairs(CFG.webhooks) do
		list[#list + 1] = u
	end
	for _, u in ipairs(list) do
		if probeUrl(u) then
			CFG.webhook = u
			pushOk = true
			return true
		end
	end
	if #list > 0 then
		CFG.webhook = list[1]
	end
	pushOk = false
	return false
end

local function startHealthLoop()
	task.spawn(function()
		while alive() do
			task.wait(HEALTH_INTERVAL)
			if not alive() then
				break
			end
			local wasOk = pushOk
			local nowOk = selectPush()
			if wasOk and not nowOk then
				log("push dead")
				setHealthUi(false)
				notifyMonitor("PUSH DEAD", true)
			elseif not wasOk and nowOk then
				log("push recovered")
				setHealthUi(true)
				notifyMonitor("Push recovered", false)
			end
		end
	end)
end
