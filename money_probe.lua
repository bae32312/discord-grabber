--!nocheck
-- money_probe.lua v2 — read-only recon. Prints where the game keeps the player's cash,
-- which remotes the hub resolves, and what the hub's money resolver actually reads.
-- No hooks, no writes, no sends.
--
-- v2 fixes the remote section: v1 searched ReplicatedStorage recursively for names like
-- "Place"/"Upgrade", which never match. The hub resolves ReplicatedStorage.Event.placeTower
-- and friends, so v2 probes those exact paths.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer

local function path(inst)
	if not inst then
		return "MISSING"
	end
	return inst:GetFullName() .. " [" .. inst.ClassName .. "]"
end

local function at(container, ...)
	local cur = container
	for _, name in ipairs({ ... }) do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(name)
	end
	return cur
end

print("=== leaderstats ===")
local ls = plr:FindFirstChild("leaderstats")
if ls then
	for _, v in ipairs(ls:GetChildren()) do
		print(string.format("  %-16s class=%-12s value=%s", v.Name, v.ClassName, tostring(v.Value)))
	end
else
	print("  (no leaderstats folder)")
end

print("=== player attributes ===")
local attrs = plr:GetAttributes()
local keys = {}
for k in pairs(attrs) do
	keys[#keys + 1] = k
end
table.sort(keys)
if #keys == 0 then
	print("  (none)")
end
for _, k in ipairs(keys) do
	print(string.format("  %s = %s (%s)", k, tostring(attrs[k]), typeof(attrs[k])))
end

print("=== hub money resolver ===")
local hub = getgenv().SkibidiDefenseHub
if hub and type(hub.MoneyDebug) == "function" then
	local ok, dbg = pcall(hub.MoneyDebug)
	if ok and type(dbg) == "table" then
		print(string.format("  cash=%s source=%s trusted=%s", tostring(dbg.Cash), tostring(dbg.Source), tostring(dbg.Trusted)))
		print(string.format("  leaderstats.Money=%s serverMoney=%s guiLabel=%s",
			tostring(dbg.LastLeaderMoney), tostring(dbg.ServerMoney), tostring(dbg.GuiLabel)))
		for _, c in ipairs(dbg.Candidates or {}) do
			print(string.format("  candidate %-28s = %s", tostring(c.Name), tostring(c.Value)))
		end
	else
		print("  MoneyDebug failed: " .. tostring(dbg))
	end
elseif hub then
	print("  hub loaded but has no MoneyDebug (build older than v6.7)")
else
	print("  (hub not loaded)")
end

print("=== remotes the hub resolves ===")
print(string.format("  %-24s %s", "Event", path(RS:FindFirstChild("Event"))))
for _, name in ipairs({
	"placeTower",
	"UpgradeTower",
	"RemoveTower",
	"ChangeTowerTargetMode",
	"statUpdate",
	"waveSkip",
	"ReplayCore",
}) do
	print(string.format("  %-24s %s", "Event." .. name, path(at(RS, "Event", name))))
end
print(string.format("  %-24s %s", "Notification.server", path(at(RS, "Notification", "server"))))
print(string.format("  %-24s %s", "BoostSelect", path(RS:FindFirstChild("BoostSelect"))))
print(string.format("  %-24s %s", "TowerScript.spawnTowerAbility", path(at(RS, "TowerScript", "spawnTowerAbility"))))
print(string.format("  %-24s %s", "GAME_START.readyButton", path(at(RS, "GAME_START", "readyButton"))))
print(string.format("  %-24s %s", "Game.Speed.Change", path(at(RS, "Game", "Speed", "Change"))))
print(string.format("  %-24s %s", "Events.createServer", path(at(RS, "Events", "createServer"))))
print(string.format("  %-24s %s", "Events.start", path(at(RS, "Events", "start"))))
print(string.format("  %-24s %s", "ModifierState", path(RS:FindFirstChild("ModifierState"))))

print("=== workspace tower data ===")
local scripted = game:GetService("Workspace"):FindFirstChild("Scripted")
local towerData = scripted and scripted:FindFirstChild("TowerData")
local towers = scripted and scripted:FindFirstChild("Towers")
print(string.format("  Scripted            %s", path(scripted)))
print(string.format("  Scripted.TowerData  %s (%d children)", path(towerData), towerData and #towerData:GetChildren() or 0))
print(string.format("  Scripted.Towers     %s (%d children)", path(towers), towers and #towers:GetChildren() or 0))
if towers then
	local shown = 0
	for _, t in ipairs(towers:GetChildren()) do
		if shown >= 8 then
			break
		end
		shown = shown + 1
		print(string.format("    %-12s ID=%s Upgrade=%s BoostPos=%s", t.Name,
			tostring(t:GetAttribute("ID")), tostring(t:GetAttribute("Upgrade")), tostring(t:GetAttribute("BoostPos"))))
	end
end

print("=== money-labelled visible GUI ===")
local pg = plr:FindFirstChildOfClass("PlayerGui")
if pg then
	local hits = 0
	for _, v in ipairs(pg:GetDescendants()) do
		if v:IsA("TextLabel") and v.Visible then
			local lower = string.lower(v.Name)
			if lower:find("money", 1, true) or lower:find("cash", 1, true) or lower:find("coin", 1, true)
				or lower:find("credit", 1, true) or lower:find("balance", 1, true) then
				hits = hits + 1
				if hits <= 20 then
					print(string.format("  %s  text=%q", v:GetFullName(), tostring(v.Text)))
				end
			end
		end
	end
	print(string.format("  money-labelled labels: %d", hits))
else
	print("  (no PlayerGui)")
end

print("=== done ===")
