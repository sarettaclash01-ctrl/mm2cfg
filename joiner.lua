--=============================================================
--  MM2 CHASE + ACCEPT  |  receiver side (Viivik13)
--=============================================================

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TS = game:GetService("TeleportService")
local VU = game:GetService("VirtualUser")
local HS = game:GetService("HttpService")

local LP = Players.LocalPlayer
local MM2 = 142823291
local WANT = 1316331233
local WH = "https://discord.com/api/webhooks/1578379641180389497/W8NdR1mg9o26mBSXj_QIe27rSOJIPa_JCz5Y9eUo2PvDNWwk4UJIb6tCvP_p6TjfZBUG"

local httpReq = request or http_request or (syn and syn.request) or (http and http.request)

local TOKEN = {}
getgenv().chaseToken = TOKEN
local function alive()
	return getgenv().chaseToken == TOKEN
end

--========== wrong game ==========

if game.PlaceId ~= MM2 then
	local ok = pcall(function()
		TS:Teleport(MM2)
	end)
	if not ok then
		print("[chase] teleport to MM2 failed")
	end
	return
end

--========== presence ==========

local function presence()
	local body = '{"userIds":[' .. tostring(WANT) .. "]}"
	local raw = nil

	local ok, res = pcall(function()
		return game:HttpPost("https://presence.roblox.com/v1/presence/users", body, "application/json")
	end)
	if ok and type(res) == "string" and res ~= "" then
		raw = res
	elseif httpReq then
		pcall(function()
			local r = httpReq({
				Url = "https://presence.roblox.com/v1/presence/users",
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = body,
			})
			if r and r.Body then
				raw = r.Body
			end
		end)
	end

	if not raw then
		return nil
	end

	local dok, data = pcall(function()
		return HS:JSONDecode(raw)
	end)
	if not dok or type(data) ~= "table" then
		return nil
	end

	local list = data.userPresences
	if type(list) ~= "table" or type(list[1]) ~= "table" then
		return nil
	end

	local p = list[1]
	if tonumber(p.userPresenceType) ~= 2 then
		return nil
	end
	if tonumber(p.rootPlaceId) ~= MM2 and tonumber(p.placeId) ~= MM2 then
		return nil
	end
	if type(p.gameId) ~= "string" or p.gameId == "" then
		return nil
	end
	return p.gameId, tonumber(p.placeId)
end

--========== beacon fallback ==========

local function jobFromWebhook()
	if not httpReq then
		return nil
	end
	local ok, res = pcall(function()
		return httpReq({ Url = WH .. "/messages?limit=6", Method = "GET" })
	end)
	if not ok or not res or not res.Body then
		return nil
	end
	local dok, list = pcall(function()
		return HS:JSONDecode(res.Body)
	end)
	if not dok or type(list) ~= "table" then
		return nil
	end
	for _, m in ipairs(list) do
		local c = m.content
		if type(c) == "string" and string.sub(c, 1, 4) == "job:" then
			local job, ts = string.match(c, "^job:([%w%-]+)|(%d+)$")
			if job and ts and os.time() - tonumber(ts) <= 180 then
				return job
			end
		end
	end
	return nil
end

--========== anti-afk ==========

LP.Idled:Connect(function()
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

--========== remotes ==========

local okTrade, TRADE = pcall(function()
	return RS:WaitForChild("Trade", 30)
end)
if not okTrade or not TRADE then
	print("[chase] Trade folder missing")
	return
end

local function grab(name)
	local r = TRADE:FindFirstChild(name)
	if not r then
		r = TRADE:WaitForChild(name, 10)
	end
	return r
end

local AcceptRequest = grab("AcceptRequest")
local AcceptTrade = grab("AcceptTrade")
local GetTradeStatus = TRADE:FindFirstChild("GetTradeStatus")
local UpdateTrade = TRADE:FindFirstChild("UpdateTrade")

if not AcceptRequest or not AcceptTrade then
	print("[chase] trade remotes missing")
	return
end

local lastOffer = nil
if UpdateTrade then
	pcall(function()
		UpdateTrade.OnClientEvent:Connect(function(data)
			if type(data) == "table" and type(data.LastOffer) == "number" then
				lastOffer = data.LastOffer
			end
		end)
	end)
end

--========== gui ==========

local function pg()
	return LP:FindFirstChild("PlayerGui")
end

local function acceptPath(root)
	local c = root:FindFirstChild("Container")
	local t = c and c:FindFirstChild("Trade")
	local a = t and t:FindFirstChild("Actions")
	return a and a:FindFirstChild("Accept")
end

local function acceptFrame()
	local gui = pg()
	if not gui then
		return nil
	end
	for _, name in ipairs({ "TradeGUI_Phone", "TradeGUI" }) do
		local g = gui:FindFirstChild(name)
		if g then
			local a = acceptPath(g)
			if a then
				return a
			end
		end
	end
	for _, g in ipairs(gui:GetChildren()) do
		if g:IsA("ScreenGui") then
			local a = acceptPath(g)
			if a then
				return a
			end
		end
	end
	return nil
end

local function offerCount()
	local gui = pg()
	if not gui then
		return 0
	end
	local n = 0
	for _, g in ipairs(gui:GetChildren()) do
		if g:IsA("ScreenGui") and (g.Name == "TradeGUI" or g.Name == "TradeGUI_Phone") then
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("ImageButton") then
					n = n + 1
				end
			end
		end
	end
	return n
end

local function fireConnections(signal)
	pcall(function()
		for _, c in ipairs(getconnections(signal)) do
			if c.Function then
				pcall(c.Function)
			end
		end
	end)
end

local function status()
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

--========== accept ==========

task.spawn(function()
	local lastCount = 0
	local stableSince = 0
	local pressed = 0

	while alive() do
		task.wait(0.4)

		local frame = acceptFrame()

		if not frame then
			lastCount = 0
			stableSince = 0
			pressed = 0
			pcall(function()
				AcceptRequest:FireServer()
			end)
		else
			local count = offerCount()

			if count > 0 and count == lastCount then
				if stableSince == 0 then
					stableSince = os.clock()
				elseif os.clock() - stableSince > 1.2 then
					pressed = pressed + 1
					local btn = frame:FindFirstChild("ActionButton")
					local confirm = frame:FindFirstChild("Confirm")
					local cbtn = confirm and confirm:FindFirstChild("ActionButton")
					if btn then
						fireConnections(btn.MouseButton1Click)
					end
					task.wait(0.3)
					if cbtn then
						fireConnections(cbtn.MouseButton1Click)
					end
					pcall(function()
						AcceptTrade:FireServer(MM2 * 3, lastOffer or os.time())
					end)
					stableSince = os.clock()
					if pressed % 5 == 0 then
						print("[chase] accept " .. tostring(pressed))
					end
				end
			else
				lastCount = count
				stableSince = 0
			end
		end

		local st = status()
		if st == "StartTrade" and not frame then
			task.wait(0.4)
		end
	end
end)

--========== chase ==========

local chasing = false
local fails = 0

task.spawn(function()
	while alive() do
		task.wait(4)

		if chasing then
			continue
		end

		if acceptFrame() then
			continue
		end

		local job, place = presence()

		if not job then
			job = jobFromWebhook()
			place = MM2
		end

		if job and job ~= game.JobId then
			chasing = true
			print("[chase] moving to " .. tostring(job))
			local ok = pcall(function()
				TS:TeleportToPlaceInstance(place or MM2, job, LP)
			end)
			if ok then
				fails = 0
				task.wait(6)
			else
				fails = fails + 1
				print("[chase] teleport failed " .. tostring(fails))
				task.wait(math.min(30, 4 * fails))
			end
			chasing = false
		end
	end
end)
