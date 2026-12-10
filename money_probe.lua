--!nocheck
-- money_probe.lua — read-only recon. Prints where the game keeps the player's cash,
-- what the hub currently reads, and which remotes exist. No hooks, no writes, no sends.

local Players = game:GetService("Players")
local plr = Players.LocalPlayer

print("=== leaderstats ===")
local ls = plr:FindFirstChild("leaderstats")
if ls then
	for _, v in ipairs(ls:GetChildren()) do
		print(string.format("  %s  class=%s  value=%s", v.Name, v.ClassName, tostring(v.Value)))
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

print("=== hub state ===")
local hub = getgenv().SkibidiDefenseHub
if hub and hub.State then
	local s = hub.State
	print(string.format("  ServerMoney=%s  LastLeaderMoney=%s  Running=%s", tostring(s.ServerMoney),
		tostring(s.LastLeaderMoney), tostring(s.Running)))
else
	print("  (hub not loaded)")
end

print("=== numeric Value objects (ReplicatedStorage + Player) ===")
local shown = 0
for _, cont in ipairs({ game:GetService("ReplicatedStorage"), plr }) do
	for _, v in ipairs(cont:GetDescendants()) do
		if v:IsA("ValueBase") and tonumber(v.Value) and shown < 30 then
			shown = shown + 1
			print(string.format("  %s = %s", v:GetFullName(), tostring(v.Value)))
		end
	end
end
if shown == 0 then
	print("  (none)")
end

print("=== visible numeric GUI labels ===")
local pg = plr:FindFirstChildOfClass("PlayerGui")
if pg then
	local n = 0
	for _, v in ipairs(pg:GetDescendants()) do
		if v:IsA("TextLabel") and v.Visible then
			local digits = (tostring(v.Text):gsub("[,%s%$₩]", ""))
			if tonumber(digits) then
				n = n + 1
				if n <= 25 then
					print(string.format("  %s  text=%q", v:GetFullName(), tostring(v.Text)))
				end
			end
		end
	end
	print(string.format("  total numeric labels: %d", n))
else
	print("  (no PlayerGui)")
end

print("=== remotes ===")
local rs = game:GetService("ReplicatedStorage")
for _, name in ipairs({ "Place", "Upgrade", "Sell", "Target", "Ability", "BoostSelect", "Ready", "Skip", "Speed", "Notice" }) do
	local r = rs:FindFirstChild(name, true)
	print(string.format("  %-12s %s", name, r and r:GetFullName() or "MISSING"))
end

print("=== done ===")
