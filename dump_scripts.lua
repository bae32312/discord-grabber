-- dump_scripts.lua | r1
-- 게임 클라이언트 스크립트를 실행기 workspace 에 덤프한다. 패킷을 보내지 않는다. 킥 위험 없음.
-- 목적: UpgradeTower:FireServer 의 실제 인자와 "Macro detected" 판정 규칙을 직접 읽는다.
-- 사용: 매치 안에서든 로비에서든 한 번 실행. 끝나면 workspace 의 sd_*.lua 를 확인.
--
-- 동작
--   1) 모든 LuaSourceContainer 를 모은다.
--   2) getscriptbytecode 가 있으면 바이트코드에서 "Macro detected" / "UpgradeTower" /
--      "namecallInstance" 를 먼저 찾는다. 문자열 상수는 바이트코드에 그대로 남는다.
--   3) 히트한 스크립트 + 큰 LocalScript 를 decompile 해서 파일로 저장한다. 최대 12개.

local function out(...)
	local t = {}
	for i = 1, select("#", ...) do
		t[#t + 1] = tostring(select(i, ...))
	end
	print("[DUMP] " .. table.concat(t, " "))
end

if type(decompile) ~= "function" then
	out("이 실행기에는 decompile 이 없다. 덤프 불가.")
	return
end
if type(writefile) ~= "function" then
	out("writefile 이 없다. 덤프 불가.")
	return
end

local containers = {}
for _, d in ipairs(game:GetDescendants()) do
	local ok, isC = pcall(function()
		return d:IsA("LuaSourceContainer")
	end)
	if ok and isC then
		containers[#containers + 1] = d
	end
end
out("containers", #containers)

local hits, bigs = {}, {}
for _, s in ipairs(containers) do
	local full = tostring(s:GetFullName())
	local bc
	if type(getscriptbytecode) == "function" then
		local ok, res = pcall(getscriptbytecode, s)
		if ok and type(res) == "string" then
			bc = res
		end
	end
	if bc then
		local hit = false
		for _, needle in ipairs({ "Macro detected", "UpgradeTower", "namecallInstance", "Macros aren" }) do
			if string.find(bc, needle, 1, true) then
				out("HIT", needle, full)
				hit = true
				break
			end
		end
		if hit then
			hits[#hits + 1] = s
		elseif s:IsA("LocalScript") and #bc > 30000 then
			bigs[#bigs + 1] = s
		end
	elseif s:IsA("LocalScript") then
		bigs[#bigs + 1] = s
	end
end

local queue = {}
for _, s in ipairs(hits) do
	queue[#queue + 1] = s
end
for _, s in ipairs(bigs) do
	if #queue >= 12 then
		break
	end
	queue[#queue + 1] = s
end

local n, bytes = 0, 0
for _, s in ipairs(queue) do
	local full = tostring(s:GetFullName())
	local ok, src = pcall(decompile, s)
	if ok and type(src) == "string" and #src > 0 then
		n = n + 1
		bytes = bytes + #src
		local fname = string.format("sd_%03d_%s.lua", n, (s.Name:gsub("[^%w_%-]", "_")))
		pcall(writefile, fname, "-- " .. full .. "\n" .. src)
		out("saved", fname, #src, full)
	else
		out("skip", full, tostring(src):sub(1, 100))
	end
	task.wait()
end

out("done", n, "scripts", bytes, "bytes")
