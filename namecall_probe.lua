--!nocheck
-- namecall_probe.lua — read-only. No hooks, no writes, no remote calls.
-- Run this on a fresh join BEFORE loading the hub, and again right after it.
-- It reports who currently owns game's __namecall, which is what the game's
-- "namecallInstance detector" is looking at.

local function describe(label, fn)
	local t_type = type(fn)
	local t_typeof = typeof(fn)
	local src, line, name = "?", 0, "?"
	pcall(function()
		src = debug.info(fn, "s") or "?"
		line = debug.info(fn, "l") or 0
		name = debug.info(fn, "n") or "?"
	end)
	print(string.format("%-14s type=%s typeof=%s src=%s line=%s name=%s", label, t_type, t_typeof, tostring(src), tostring(line), tostring(name)))
end

local ok, mt = pcall(getrawmetatable, game)
if not ok or type(mt) ~= "table" then
	print("[probe] getrawmetatable unavailable:", tostring(mt))
	return
end

print("[probe] ---- raw metatable of game ----")
describe("__index", mt.__index)
describe("__namecall", mt.__namecall)
describe("__newindex", mt.__newindex)

local done = false
pcall(function()
	local sr = getgenv().bae323123SkibidiSkillRouter
	if sr then
		print(string.format("[probe] skillRouter Installed=%s Namecall=%s Direct=%s",
			tostring(sr.Installed), tostring(sr.Namecall), tostring(sr.Direct)))
	else
		print("[probe] skillRouter: none")
	end
	local hub = getgenv().SkibidiDefenseHub
	print("[probe] hub global:", hub and "present" or "none")
	done = true
end)
if not done then
	print("[probe] getgenv probe failed")
end
