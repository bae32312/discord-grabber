-- ui_probe.lua | r1
-- 목적 1: 게임에 내장된 AutoUpgrade UI 구조를 읽는다 (패킷 없음, 킥 위험 없음).
-- 목적 2: AutoUpgrade 스크립트만 골라서 decompile 한다 (작아서 빠르다).
-- 목적 3: VerityClient(안티치트) 바이트코드에서 문자열 상수만 뽑는다 (decompile 없이).
-- 결과는 전부 실행기 workspace 파일로 저장된다.

local function out(...)
	local t = {}
	for i = 1, select("#", ...) do
		t[#t + 1] = tostring(select(i, ...))
	end
	print("[UIP] " .. table.concat(t, " "))
end

local function save(name, text)
	if type(writefile) == "function" then
		local ok, err = pcall(writefile, name, text)
		out(ok and "saved" or "save-fail", name, #text, err or "")
	else
		out("no writefile", name)
	end
end

local players = game:GetService("Players")
local lp = players.LocalPlayer
local pg = lp and lp:FindFirstChild("PlayerGui")

-- 1) UnitManager 트리
local lines = {}
local um = pg and pg:FindFirstChild("UnitManager")
if not um then
	out("UnitManager 없음")
else
	local n = 0
	for _, d in ipairs(um:GetDescendants()) do
		n = n + 1
		if n <= 150 then
			local extra = ""
			if d:IsA("TextButton") or d:IsA("TextLabel") then
				extra = string.format(" | text=%q visible=%s", tostring(d.Text), tostring(d.Visible))
				if d:IsA("GuiObject") then
					extra = extra .. string.format(" | pos=%.0f,%.0f size=%.0fx%.0f", d.AbsolutePosition.X, d.AbsolutePosition.Y, d.AbsoluteSize.X, d.AbsoluteSize.Y)
				end
			end
			lines[#lines + 1] = string.format("%s :: %s%s", d.Name, d.ClassName, extra)
		end
	end
	lines[#lines + 1] = "total descendants: " .. n
	save("ui_unitmanager.txt", table.concat(lines, "\n"))
	out("UnitManager", n, "descendants")
	for i = 1, math.min(#lines, 40) do
		out("TREE", lines[i]:sub(1, 150))
	end
end

-- 2) AutoUpgrade / Handler 소스
local function grab(inst, fname)
	if not inst then
		out("missing", fname)
		return
	end
	out("start", fname, inst:GetFullName())
	local ok, src = pcall(decompile, inst)
	if ok and type(src) == "string" and #src > 0 then
		save(fname, "-- " .. inst:GetFullName() .. "\n" .. src)
		out("decompiled", fname, #src)
		-- 파일이 안 생기는 환경이어도 콘솔만으로 답이 나오게, 호출부를 직접 찍는다.
		local lines = {}
		for l in (src .. "\n"):gmatch("(.-)\n") do
			lines[#lines + 1] = l
		end
		for _, needle in ipairs({ "UpgradeTower", "FireServer", "InvokeServer", "Macro", "Detected" }) do
			local printed = 0
			for i, l in ipairs(lines) do
				if printed < 4 and string.find(l, needle, 1, true) then
					printed = printed + 1
					out("  CTX", fname, needle, i, (lines[i - 1] or ""):sub(1, 120))
					out("  >>", l:sub(1, 180))
					out("  <<", (lines[i + 1] or ""):sub(1, 120))
				end
			end
		end
	else
		out("decompile-fail", fname, tostring(src):sub(1, 120))
	end
end

if um then
	grab(um:FindFirstChild("AutoUpgrade", true), "dump_AutoUpgrade.lua")
	grab(um:FindFirstChild("Handler", true), "dump_Handler.lua")
end

-- 3) VerityClient 문자열 상수
local vc
for _, d in ipairs(game:GetDescendants()) do
	if d.Name == "VerityClient" and d:IsA("LuaSourceContainer") then
		vc = d
		break
	end
end
if vc and type(getscriptbytecode) == "function" then
	local ok, bc = pcall(getscriptbytecode, vc)
	if ok and type(bc) == "string" then
		local seen, list, cur = {}, {}, {}
		for i = 1, #bc do
			local b = string.byte(bc, i)
			if b >= 32 and b <= 126 then
				cur[#cur + 1] = string.char(b)
			else
				if #cur >= 4 then
					local s = table.concat(cur)
					if not seen[s] then
						seen[s] = true
						list[#list + 1] = s
					end
				end
				cur = {}
			end
		end
		table.sort(list)
		save("strings_verity.txt", table.concat(list, "\n"))
		out("verity strings", #list, "bytecode", #bc)
	else
		out("verity bytecode fail", tostring(bc):sub(1, 80))
	end
else
	out("VerityClient 없음 또는 getscriptbytecode 없음")
end

out("done")
