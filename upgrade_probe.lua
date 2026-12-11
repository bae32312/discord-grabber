-- upgrade_probe.lua | r2
-- 게임이 업그레이드 패킷을 "어떻게" 만드는지 캡처한다. 기본값은 스왈로우(전송 차단).
-- 즉 이 스크립트를 켠 상태에서 업그레이드 버튼을 눌러도 서버로 패킷이 나가지 않는다.
-- 목적: 허브가 FireServer(tostring(name)) 로 보낸 인자와, 게임이 실제로 보내는 인자를 비교.
--       인자가 같다면 원인은 패킷 내용이 아니라 타이밍/상태다.
--
-- 사용법
--   1) 매치 시작 후 맵의 타워를 한 번 클릭한다 (업그레이드 패널이 열린다).
--   2) 게임의 Upgrade 버튼을 한 번 누른다.
--   3) 두 번째 타워를 클릭하고 Upgrade 를 또 한 번 누른다.
--      -> CAPTURE #1, #2 가 찍히고 두 시각의 차이가 사람의 실제 간격이다.
--   4) 끄기: getgenv().UpgradeProbe.Stop()
--   패킷을 실제로 통과시켜 보려면(킥 위험 있음): getgenv().UPGRADE_PROBE_PASS = true

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local lines = {}
local function emit(fmt, ...)
	local s = select("#", ...) > 0 and string.format(fmt, ...) or fmt
	lines[#lines + 1] = string.format("%8.2f  %s", os.clock(), s)
	if #lines > 80 then
		table.remove(lines, 1)
	end
	print("[UPGRADE PROBE] " .. s)
	if type(writefile) == "function" then
		pcall(writefile, "upgrade_probe.txt", table.concat(lines, "\r\n"))
	end
end

local function attrString(inst)
	if not inst then
		return "<nil>"
	end
	local ok, attrs = pcall(function()
		return inst:GetAttributes()
	end)
	if not ok or type(attrs) ~= "table" then
		return "<unreadable>"
	end
	local t = {}
	for k, v in pairs(attrs) do
		t[#t + 1] = tostring(k) .. "=" .. tostring(v)
	end
	table.sort(t)
	return "[" .. table.concat(t, ", ") .. "]"
end

emit("r2 loaded | mode=%s", getgenv().UPGRADE_PROBE_PASS and "PASS-THROUGH" or "swallow")

local Event
do
	local ok, found = pcall(function()
		return RS:WaitForChild("Event", 30)
	end)
	Event = ok and found or nil
end
local remote = Event and Event:FindFirstChild("UpgradeTower")
if not remote then
	emit("UpgradeTower remote not found under ReplicatedStorage.Event; aborting")
	return
end
emit("remote found: %s", remote:GetFullName())

local marker = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("TowerMarker")
if marker then
	local names = {}
	for _, d in ipairs(marker:GetDescendants()) do
		if #names < 40 then
			names[#names + 1] = d.Name
		end
	end
	emit("TowerMarker attrs %s", attrString(marker))
	emit("TowerMarker tree: %s", table.concat(names, " > "))
else
	emit("TowerMarker not found (panel may not exist until a tower is clicked)")
end

local towerData = workspace:FindFirstChild("Scripted") and workspace.Scripted:FindFirstChild("TowerData")

local function towerState()
	if not towerData then
		return "no TowerData"
	end
	local t = {}
	for _, child in ipairs(towerData:GetChildren()) do
		t[#t + 1] = string.format("%s:ID=%s U=%s", child.Name, tostring(child:GetAttribute("ID")), tostring(child:GetAttribute("Upgrade")))
	end
	table.sort(t)
	return table.concat(t, " | ")
end

emit("towers before: %s", towerState())

-- 서버 피드백(statUpdate) 감시: 거절/수락이 숫자로 오는지 확인
local statConn
if Event:FindFirstChild("statUpdate") then
	statConn = Event.statUpdate.OnClientEvent:Connect(function(...)
		local n = select("#", ...)
		local parts = {}
		for i = 1, math.min(n, 4) do
			local v = select(i, ...)
			parts[#parts + 1] = string.format("%s:%s", typeof(v), tostring(v))
		end
		emit("statUpdate n=%d %s", n, table.concat(parts, ", "))
	end)
end

-- 상태 변화 감시
local lastMarker, lastTowers = attrString(marker), towerState()
local poll = task.spawn(function()
	while true do
		task.wait(0.25)
		local m, t = attrString(marker), towerState()
		if m ~= lastMarker then
			lastMarker = m
			emit("MARKER changed %s", m)
		end
		if t ~= lastTowers then
			lastTowers = t
			emit("TOWERS changed %s", t)
		end
	end
end)

local captures = {}
local count = 0
if type(hookfunction) ~= "function" then
	emit("hookfunction unavailable in this executor; cannot capture safely. aborting")
	task.cancel(poll)
	if statConn then
		statConn:Disconnect()
	end
	return
end

local oldFire
local function pass()
	return getgenv().UPGRADE_PROBE_PASS == true
end

oldFire = hookfunction(remote.FireServer, function(self, a, b, ...)
	if self ~= remote then
		return oldFire(self, a, b, ...)
	end
	count = count + 1
	local extra = select("#", ...)
	local rec = {
		at = os.clock(),
		arg1 = tostring(a),
		arg2 = tostring(b),
		arg1Type = typeof(a),
		arg2Type = typeof(b),
		extra = extra,
	}
	captures[#captures + 1] = rec
	emit(
		"CAPTURE #%d  arg1=%s(%s)  arg2=%s(%s)  extra=%d  marker=%s",
		count,
		rec.arg1Type,
		rec.arg1,
		rec.arg2Type,
		rec.arg2,
		extra,
		attrString(marker)
	)
	if #captures >= 2 then
		emit("HUMAN INTERVAL #1->#2 = %.2fs", captures[#captures].at - captures[#captures - 1].at)
	end
	emit("towers at send: %s", towerState())
	if pass() then
		emit("PASS #%d forwarded to server", count)
		return oldFire(self, a, b, ...)
	end
	emit("SWALLOW #%d (not sent)", count)
	return nil
end)

local function stop()
	if oldFire then
		pcall(function()
			hookfunction(remote.FireServer, oldFire)
		end)
		oldFire = nil
		emit("STOP: hook restored, packets flow normally again")
	end
	task.cancel(poll)
	if statConn then
		statConn:Disconnect()
		statConn = nil
	end
end

getgenv().UpgradeProbe = {
	Stop = stop,
	Captures = function()
		return captures
	end,
	PassThrough = function(v)
		getgenv().UPGRADE_PROBE_PASS = v ~= false
		emit("mode=%s", getgenv().UPGRADE_PROBE_PASS and "PASS-THROUGH" or "swallow")
	end,
}

emit("ready. click a tower, then press the game's Upgrade button once. second tower for the interval.")
emit("stop with getgenv().UpgradeProbe.Stop()")
