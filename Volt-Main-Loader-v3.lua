--[[
	Volt Main Loader  v2.3.0

	What's in the boot screen
	  * Custom lightning-bolt logo drawn from UI pieces (no image asset needed).
	    The bolt CHARGES UP from the bottom as loading progresses.
	  * Big loading bar: glowing fill, moving stripes, shimmer, spark head,
	    live percentage, and a 5-step checklist (Connect / Download / Verify /
	    Compile / Launch) that lights up as each stage completes.
	  * Seasonal themes chosen from the current month:
	        Jan  New Year (fireworks)     Feb      Valentine's
	        Mar-May  Spring               Jun-Aug  Summer (sun)
	        Sep, Nov  Autumn              Oct      Halloween (moon, witch hat, spider)
	        Dec  Christmas (santa hat, snow cap, lights)

	Preview a theme by running this BEFORE the loader:
		getgenv().VOLT_THEME = "halloween"
	Options: volt, newyear, valentine, spring, summer, autumn, halloween, christmas
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local C3 = Color3.fromRGB
local WHITE = C3(255, 255, 255)
local rng = Random.new()

local function mk(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end

local function attach(gui)
	local hosts = {}
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then hosts[#hosts + 1] = h end
	end
	local okc, cg = pcall(function() return game:GetService("CoreGui") end)
	if okc and cg then hosts[#hosts + 1] = cg end
	local okp, pg = pcall(function()
		return game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end)
	if okp and pg then hosts[#hosts + 1] = pg end
	for _, h in ipairs(hosts) do
		local ok = pcall(function() gui.Parent = h end)
		if ok and gui.Parent ~= nil then return true end
	end
	return false
end

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local function smooth(k) return k * k * (3 - 2 * k) end
local function backOut(k)
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end
local function hash(n) return (math.sin(n * 12.9898) * 43758.5453) % 1 end

-- per-frame visibility helpers (curT / curOut are set every frame)
local curT, curOut = 0, 1
local function V(delay, dur)
	return smooth(clamp((curT - delay) / dur, 0, 1)) * curOut
end
local function T(base, v)
	return 1 - v * (1 - clamp(base, 0, 1))
end

-- CanvasGroup gives clean rounded clipping + whole-group fading
local hasCanvas = pcall(function() Instance.new("CanvasGroup"):Destroy() end)
local function mkGroup(props, parent)
	local i = Instance.new(hasCanvas and "CanvasGroup" or "Frame")
	for k, v in pairs(props) do i[k] = v end
	if hasCanvas then i.GroupTransparency = 1 end
	i.Parent = parent
	return i
end

-- scanline polygon fill: draws any shape out of thin Frames (this is how
-- the bolt logo and the seasonal hats are made without image assets)
local function fillPoly(group, pts, W, H, rows, colorFn)
	local slices = {}
	local rowH = H / rows
	local n = #pts
	for r = 0, rows - 1 do
		local y0 = r * rowH
		local sy = y0 + rowH / 2
		local xs = {}
		for i = 1, n do
			local a, b = pts[i], pts[i % n + 1]
			if (a[2] <= sy and b[2] > sy) or (b[2] <= sy and a[2] > sy) then
				xs[#xs + 1] = a[1] + (sy - a[2]) * (b[1] - a[1]) / (b[2] - a[2])
			end
		end
		table.sort(xs)
		for k = 1, #xs - 1, 2 do
			local x1, x2 = xs[k], xs[k + 1]
			if x2 - x1 > 0.05 then
				local f = mk("Frame", {
					Position = UDim2.new(x1 / W, 0, y0 / H, 0),
					Size = UDim2.new((x2 - x1) / W, 0, (rowH * 1.4) / H, 0),
					BackgroundColor3 = colorFn((x1 + x2) / 2, sy),
					BorderSizePixel = 0,
				}, group)
				slices[#slices + 1] = { f = f, cx = (x1 + x2) / 2 / W, cy = sy / H }
			end
		end
	end
	return slices
end

local function circle(parent, props)
	props.AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5)
	props.BorderSizePixel = 0
	local c = mk("Frame", props, parent)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
	return c
end

----------------------------------------------------------------------
-- themes
----------------------------------------------------------------------
local THEMES = {
	volt = {
		tag = "Power up your game", edition = "Core Edition",
		accent = C3(160, 120, 255), accent2 = C3(224, 204, 255),
		bg = C3(8, 6, 12), card = C3(18, 14, 28),
		particles = { glyphs = { "•", "✦", "•" }, dir = -1, count = 18, speed = { 0.03, 0.08 },
			size = { 8, 14 }, sway = 14, spin = 0, alpha = { 0.55, 0.85 }, color = C3(190, 160, 255) },
	},
	christmas = {
		tag = "Happy Holidays", edition = "Holiday Edition",
		accent = C3(255, 82, 96), accent2 = C3(110, 231, 150),
		bg = C3(5, 10, 14), card = C3(13, 20, 26),
		ornament = "🎄",
		hat = { kind = "santa", ox = -30, rot = -16 },
		snowcap = true,
		lights = { C3(255, 80, 90), C3(110, 231, 150), C3(255, 214, 90), C3(110, 180, 255) },
		particles = { glyphs = { "❄", "❅", "❆", "•" }, dir = 1, count = 38, speed = { 0.05, 0.13 },
			size = { 10, 22 }, sway = 24, spin = 40, alpha = { 0.1, 0.5 }, color = C3(235, 245, 255) },
	},
	halloween = {
		tag = "Happy Halloween", edition = "Spooky Edition",
		accent = C3(255, 122, 24), accent2 = C3(168, 85, 247),
		bg = C3(8, 4, 10), card = C3(22, 13, 24),
		ornament = "🎃",
		hat = { kind = "witch", ox = 10, rot = 9 },
		spider = true, scene = "moon", flicker = true,
		particles = { glyphs = { "🦇", "•", "•", "✦" }, dir = -1, count = 24, speed = { 0.04, 0.12 },
			size = { 9, 20 }, sway = 18, spin = 14, alpha = { 0.15, 0.55 },
			palette = { C3(255, 140, 40), C3(190, 110, 255), C3(255, 190, 90) } },
	},
	valentine = {
		tag = "Spread the love", edition = "Love Edition",
		accent = C3(255, 92, 150), accent2 = C3(255, 186, 210),
		bg = C3(14, 6, 10), card = C3(30, 14, 22),
		ornament = "💖", beat = true,
		particles = { glyphs = { "♥", "♡", "💗" }, dir = -1, count = 26, speed = { 0.04, 0.1 },
			size = { 10, 24 }, sway = 20, spin = 10, alpha = { 0.2, 0.6 },
			palette = { C3(255, 92, 150), C3(255, 150, 190), C3(255, 210, 225) } },
	},
	newyear = {
		tag = "Happy New Year", edition = "New Year Edition",
		accent = C3(255, 196, 64), accent2 = C3(110, 180, 255),
		bg = C3(5, 6, 14), card = C3(14, 16, 30),
		ornament = "🎆", scene = "fireworks",
		particles = { glyphs = { "✦", "★", "•", "●" }, dir = 1, count = 34, speed = { 0.07, 0.18 },
			size = { 7, 14 }, sway = 16, spin = 140, alpha = { 0.1, 0.5 },
			palette = { C3(255, 196, 64), C3(110, 180, 255), C3(255, 120, 190), C3(255, 255, 255) } },
	},
	spring = {
		tag = "Spring has sprung", edition = "Spring Edition",
		accent = C3(255, 142, 190), accent2 = C3(144, 230, 150),
		bg = C3(7, 12, 10), card = C3(16, 25, 21),
		ornament = "🌸",
		particles = { glyphs = { "✿", "❀", "🌸", "•" }, dir = 1, count = 24, speed = { 0.04, 0.1 },
			size = { 10, 20 }, sway = 30, spin = 60, alpha = { 0.15, 0.55 },
			palette = { C3(255, 160, 200), C3(255, 210, 225), C3(160, 235, 165) } },
	},
	summer = {
		tag = "Summer vibes", edition = "Summer Edition",
		accent = C3(255, 170, 50), accent2 = C3(70, 210, 255),
		bg = C3(6, 12, 18), card = C3(14, 25, 35),
		ornament = "😎", scene = "sun",
		particles = { glyphs = { "○", "◦", "●" }, dir = -1, count = 22, speed = { 0.04, 0.1 },
			size = { 8, 20 }, sway = 16, spin = 0, alpha = { 0.4, 0.8 },
			palette = { C3(110, 225, 255), C3(200, 245, 255), C3(255, 200, 100) } },
	},
	autumn = {
		tag = "Cozy season", edition = "Autumn Edition",
		accent = C3(240, 140, 50), accent2 = C3(220, 90, 60),
		bg = C3(12, 8, 6), card = C3(28, 19, 13),
		ornament = "🍂",
		particles = { glyphs = { "🍂", "🍁", "•" }, dir = 1, count = 22, speed = { 0.05, 0.11 },
			size = { 12, 22 }, sway = 32, spin = 90, alpha = { 0.1, 0.5 },
			palette = { C3(240, 140, 50), C3(220, 90, 60), C3(250, 190, 80) } },
	},
}

local MONTH_THEME = {
	[1] = "newyear", [2] = "valentine", [3] = "spring", [4] = "spring", [5] = "spring",
	[6] = "summer", [7] = "summer", [8] = "summer", [9] = "autumn", [10] = "halloween",
	[11] = "autumn", [12] = "christmas",
}

local function pickTheme()
	local override
	pcall(function()
		local env = (type(getgenv) == "function" and getgenv()) or _G
		override = env.VOLT_THEME
	end)
	if type(override) == "string" and THEMES[override:lower()] then
		return THEMES[override:lower()]
	end
	local month = 1
	pcall(function() month = os.date("*t").month end)
	return THEMES[MONTH_THEME[month]] or THEMES.volt
end

local THEME = pickTheme()

----------------------------------------------------------------------
-- seasonal hats (drawn with fillPoly)
----------------------------------------------------------------------
local function buildHat(kind, parent)
	local g
	if kind == "santa" then
		local W, H = 58, 52
		g = mkGroup({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, W, 0, H),
			BackgroundTransparency = 1, BorderSizePixel = 0 }, parent)
		fillPoly(g, { { 6, 44 }, { 14, 16 }, { 28, 4 }, { 44, 2 }, { 50, 10 }, { 40, 12 }, { 32, 18 }, { 52, 44 } },
			W, H, 52, function(_, y) return C3(240, 58, 68):Lerp(C3(168, 24, 40), y / H) end)
		local brim = mk("Frame", { Position = UDim2.new(0, 2, 0, 38), Size = UDim2.new(0, 54, 0, 13),
			BackgroundColor3 = C3(250, 250, 255), BorderSizePixel = 0 }, g)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, brim)
		circle(g, { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 40, 0, 0),
			Size = UDim2.new(0, 14, 0, 14), BackgroundColor3 = C3(250, 250, 255) })
	else
		local W, H = 64, 54
		g = mkGroup({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, W, 0, H),
			BackgroundTransparency = 1, BorderSizePixel = 0 }, parent)
		fillPoly(g, { { 8, 46 }, { 22, 24 }, { 28, 8 }, { 36, 0 }, { 40, 14 }, { 44, 26 }, { 56, 46 } },
			W, H, 54, function(_, y) return C3(96, 52, 150):Lerp(C3(44, 22, 72), y / H) end)
		fillPoly(g, { { 14.4, 36 }, { 49, 36 }, { 52, 42 }, { 10.5, 42 } },
			W, H, 8, function() return C3(255, 138, 40) end)
		local brim = mk("Frame", { Position = UDim2.new(0, 0, 0, 41), Size = UDim2.new(0, 64, 0, 12),
			BackgroundColor3 = C3(58, 30, 92), BorderSizePixel = 0 }, g)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, brim)
		local buckle = mk("Frame", { Position = UDim2.new(0, 27, 0, 34), Size = UDim2.new(0, 10, 0, 9),
			BackgroundColor3 = C3(250, 205, 70), BorderSizePixel = 0 }, g)
		mk("UICorner", { CornerRadius = UDim.new(0, 2) }, buckle)
	end
	return g
end

----------------------------------------------------------------------
-- boot screen
----------------------------------------------------------------------
local boot, bootConn, bootT = nil, nil, 0
local Boot = { target = 0, stageT = 0, status = "Starting", step = 1, finishing = false }

local function stopBootAnim()
	if bootConn then
		pcall(function() bootConn:Disconnect() end)
		bootConn = nil
	end
end

local function clearBoot()
	stopBootAnim()
	if boot then pcall(function() boot:Destroy() end) end
end

local function setStage(p, text, step)
	if p > Boot.target then Boot.target = p end
	Boot.stageT = bootT
	if text then Boot.status = text end
	if step and step > Boot.step then Boot.step = step end
end

local function finishBoot()
	Boot.finishing = true
	Boot.target = 1
	Boot.status = "Ready"
	if boot then
		-- safety net in case RenderStepped stops firing
		pcall(function() task.delay(3.5, clearBoot) end)
	end
end

local STEPS = { "Connect", "Download", "Verify", "Compile", "Launch" }

pcall(function()
	boot = Instance.new("ScreenGui")
	boot.Name = "VoltBoot"
	boot.ResetOnSpawn = false
	boot.DisplayOrder = 1000
	boot.IgnoreGuiInset = true
	boot.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local theme = THEME
	local shift = (theme.hat or theme.lights) and 22 or 0
	local CARD_W, CARD_H = 420, 326 + shift
	local EMB = 92
	local EY = 90 + shift
	local WORD_Y, TAG_Y = 150 + shift, 182 + shift
	local STATUS_Y, BAR_Y, PIP_Y, FOOT_Y = 216 + shift, 244 + shift, 266 + shift, 304 + shift
	local BAR_H = 10
	local TRACK_W = CARD_W - 88
	local FULL = UDim2.new(1, 0, 1, 0)
	local ANCH = Vector2.new(0.5, 0.5)

	local fit = 1
	pcall(function()
		local vp = workspace.CurrentCamera.ViewportSize
		if vp.X > 300 and vp.Y > 200 then
			fit = math.max(0.45, math.min(1, (vp.X - 24) / CARD_W, (vp.Y - 24) / CARD_H))
		end
	end)

	local PS = theme.particles
	local sceneUpdate = function() end

	-- backdrop ---------------------------------------------------------
	local dim = mk("Frame", { Size = FULL, BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0 }, boot)
	mk("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(theme.bg, theme.bg:Lerp(theme.accent, 0.16)),
	}, dim)

	local scene = mk("Frame", { Size = FULL, BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true }, boot)

	-- slow drifting colour orbs for depth (stacked circles = soft edges)
	local orbs = {}
	for i = 1, 3 do
		local S = 380 + i * 70
		local box = mk("Frame", { AnchorPoint = ANCH, Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, S, 0, S), BackgroundTransparency = 1 }, scene)
		local col = (i == 2) and theme.accent2 or theme.accent
		local kids = {}
		for j, k in ipairs({ { 1, 0.978 }, { 0.72, 0.972 }, { 0.46, 0.966 } }) do
			kids[j] = { f = circle(box, { Position = UDim2.new(0.5, 0, 0.5, 0),
				Size = UDim2.new(k[1], 0, k[1], 0), BackgroundColor3 = col, BackgroundTransparency = 1 }), base = k[2] }
		end
		orbs[i] = { box = box, kids = kids }
	end

	if theme.scene == "moon" then
		local parts = {}
		local function moonCircle(sz, col, base, parent, pos)
			local c = circle(parent or scene, { Position = pos or UDim2.new(0.84, 0, 0.22, 0),
				Size = UDim2.new(0, sz, 0, sz), BackgroundColor3 = col, BackgroundTransparency = 1 })
			parts[#parts + 1] = { f = c, base = base }
			return c
		end
		moonCircle(280, C3(255, 205, 140), 0.965)
		moonCircle(200, C3(255, 215, 150), 0.94)
		moonCircle(145, C3(255, 225, 170), 0.9)
		local disk = moonCircle(96, C3(255, 240, 205), 0.02)
		moonCircle(20, C3(234, 212, 168), 0.05, disk, UDim2.new(0.32, 0, 0.36, 0))
		moonCircle(13, C3(234, 212, 168), 0.05, disk, UDim2.new(0.66, 0, 0.55, 0))
		moonCircle(9, C3(234, 212, 168), 0.05, disk, UDim2.new(0.42, 0, 0.74, 0))
		sceneUpdate = function()
			local sv = V(0.2, 1.0)
			for i, p in ipairs(parts) do
				p.f.BackgroundTransparency = T(p.base + (p.base > 0.5 and 0.01 * math.sin(curT * 1.5 + i) or 0), sv)
			end
		end
	elseif theme.scene == "sun" then
		local parts, rays = {}, {}
		local SUNPOS = UDim2.new(0.15, 0, 0.2, 0)
		local rayBox = mk("Frame", { AnchorPoint = ANCH, Position = SUNPOS, Size = UDim2.new(0, 300, 0, 300), BackgroundTransparency = 1 }, scene)
		for i = 1, 12 do
			local r = mk("Frame", {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, 0),
				Size = UDim2.new(0, 5, 0, 150), Rotation = (i - 1) * 30,
				BackgroundColor3 = theme.accent, BackgroundTransparency = 1, BorderSizePixel = 0,
			}, rayBox)
			mk("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.45) }, r)
			rays[i] = r
		end
		local function sunCircle(sz, col, base)
			local c = circle(scene, { Position = SUNPOS, Size = UDim2.new(0, sz, 0, sz),
				BackgroundColor3 = col, BackgroundTransparency = 1 })
			parts[#parts + 1] = { f = c, base = base }
			return c
		end
		sunCircle(260, C3(255, 190, 90), 0.96)
		sunCircle(180, C3(255, 200, 100), 0.93)
		local disk = sunCircle(98, WHITE, 0.02)
		mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(C3(255, 226, 130), C3(255, 160, 50)) }, disk)
		sceneUpdate = function()
			local sv = V(0.2, 1.0)
			rayBox.Rotation = curT * 6
			for _, r in ipairs(rays) do r.BackgroundTransparency = 1 - 0.8 * sv end
			for i, p in ipairs(parts) do
				p.f.BackgroundTransparency = T(p.base + (p.base > 0.5 and 0.012 * math.sin(curT * 1.7 + i) or 0), sv)
			end
		end
	elseif theme.scene == "fireworks" then
		local PAL = PS.palette
		local bursts = {}
		for b = 1, 3 do
			local dots = {}
			for j = 1, 18 do
				dots[j] = circle(scene, { Size = UDim2.new(0, 4, 0, 4), BackgroundColor3 = WHITE, BackgroundTransparency = 1 })
			end
			bursts[b] = { dots = dots, last = -1, ox = 0.5, oy = 0.2, col = WHITE }
		end
		sceneUpdate = function()
			local sv = V(0.3, 0.8)
			for b, bu in ipairs(bursts) do
				local cyc = (curT + b * 1.13) / 3.4
				local idx = math.floor(cyc)
				local ph = cyc - idx
				if idx ~= bu.last then
					bu.last = idx
					bu.ox = 0.1 + 0.8 * hash(idx * 3.7 + b)
					bu.oy = 0.08 + 0.36 * hash(idx * 5.3 + b * 2)
					bu.col = PAL[math.floor(hash(idx * 9.1 + b) * #PAL) + 1]
					for _, d in ipairs(bu.dots) do d.BackgroundColor3 = bu.col end
				end
				local e = 1 - (1 - ph) ^ 3
				local r = 20 + 115 * e
				local sz = math.max(1, math.floor(5 * (1 - ph)))
				for j, d in ipairs(bu.dots) do
					local a = (j - 1) / #bu.dots * math.pi * 2 + b
					d.Position = UDim2.new(bu.ox, math.cos(a) * r, bu.oy, math.sin(a) * r + ph * ph * 40)
					d.Size = UDim2.new(0, sz, 0, sz)
					d.BackgroundTransparency = (ph < 0.03) and 1 or T(0.1 + ph * 0.9, sv)
				end
			end
		end
	end

	-- themed particles ---------------------------------------------------
	local layer = mk("Frame", { Size = FULL, BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true }, boot)
	local parts = {}
	local avgSize = (PS.size[1] + PS.size[2]) / 2
	for i = 1, PS.count do
		local size = rng:NextInteger(PS.size[1], PS.size[2])
		local depth = size / avgSize -- bigger = closer = faster + brighter
		local col = PS.palette and PS.palette[rng:NextInteger(1, #PS.palette)] or PS.color or theme.accent2
		local lbl = mk("TextLabel", {
			AnchorPoint = ANCH,
			Size = UDim2.new(0, size * 2, 0, size * 2),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Text = PS.glyphs[rng:NextInteger(1, #PS.glyphs)],
			TextSize = size,
			TextColor3 = col,
			TextTransparency = 1,
		}, layer)
		parts[i] = {
			lbl = lbl,
			x = rng:NextNumber(), y = rng:NextNumber(),
			speed = rng:NextNumber(PS.speed[1], PS.speed[2]) * (0.7 + 0.5 * depth),
			phase = rng:NextNumber(0, 6.28),
			sway = rng:NextNumber(0.4, 1) * PS.sway,
			spin = (rng:NextNumber() * 2 - 1) * PS.spin,
			rot = rng:NextNumber(0, 360),
			a = clamp(rng:NextNumber(PS.alpha[1], PS.alpha[2]) + (1 - depth) * 0.25, 0, 0.95),
		}
	end

	-- card holder -----------------------------------------------------------
	local holder = mk("Frame", {
		AnchorPoint = ANCH, Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, CARD_W, 0, CARD_H), BackgroundTransparency = 1,
	}, boot)
	local cardScale = mk("UIScale", { Scale = 0.84 * fit }, holder)

	local glows = {}
	for i = 1, 3 do
		local pad = i * 22
		local g = mk("Frame", {
			AnchorPoint = ANCH, Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(1, pad, 1, pad), BackgroundColor3 = theme.accent,
			BackgroundTransparency = 1, BorderSizePixel = 0,
		}, holder)
		mk("UICorner", { CornerRadius = UDim.new(0, 20 + pad / 2) }, g)
		glows[i] = { f = g, base = 0.915 + i * 0.027 }
	end

	local card = mkGroup({
		Size = FULL, BackgroundColor3 = theme.card, BackgroundTransparency = 0.04,
		BorderSizePixel = 0, ClipsDescendants = true,
	}, holder)
	mk("UICorner", { CornerRadius = UDim.new(0, 20) }, card)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, C3(178, 178, 192)) }, card)
	local cardStroke = mk("UIStroke", { Color = WHITE, Thickness = 1.5, Transparency = 0.1 }, card)
	local strokeGrad = mk("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, theme.accent),
			ColorSequenceKeypoint.new(0.5, theme.accent2),
			ColorSequenceKeypoint.new(1, theme.accent),
		}),
	}, cardStroke)

	local tint = mk("Frame", {
		Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = theme.accent,
		BackgroundTransparency = 0.12, BorderSizePixel = 0,
	}, card)
	mk("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.78, 1) }, tint)

	-- christmas: snow cap + string lights -------------------------------------
	local lightObjs = {}
	if theme.snowcap then
		local SNOW = C3(240, 248, 255)
		mk("Frame", { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = SNOW, BorderSizePixel = 0 }, card)
		local n = 16
		for i = 1, n do
			local r = 6 + math.floor(hash(i * 3.3) * 7)
			circle(card, { Position = UDim2.new((i - 0.5) / n, 0, 0, 2),
				Size = UDim2.new(0, r * 2, 0, r * 2), BackgroundColor3 = SNOW })
		end
	end
	if theme.lights then
		local function wireY(f) return 6 + 8 * math.sin(f * math.pi) end
		for i = 0, 40 do
			local f = i / 40
			mk("Frame", { AnchorPoint = ANCH, Position = UDim2.new(f, 0, 0, wireY(f) + 6),
				Size = UDim2.new(0, 3, 0, 2), BackgroundColor3 = C3(22, 34, 30), BorderSizePixel = 0 }, card)
		end
		local n = 12
		for i = 1, n do
			local f = (i - 0.5) / n
			local col = theme.lights[(i - 1) % #theme.lights + 1]
			local aura = circle(card, { Position = UDim2.new(f, 0, 0, wireY(f) + 17),
				Size = UDim2.new(0, 18, 0, 18), BackgroundColor3 = col, BackgroundTransparency = 0.85 })
			local bulb = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(f, 0, 0, wireY(f) + 7),
				Size = UDim2.new(0, 7, 0, 10), BackgroundColor3 = col, BorderSizePixel = 0 }, card)
			mk("UICorner", { CornerRadius = UDim.new(1, 0) }, bulb)
			lightObjs[i] = { bulb = bulb, aura = aura }
		end
	end

	-- halloween: dangling spider ------------------------------------------------
	local thread, spiderLbl
	if theme.spider then
		thread = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.11, 0, 0, 0),
			Size = UDim2.new(0, 1, 0, 24), BackgroundColor3 = C3(200, 190, 215),
			BackgroundTransparency = 0.4, BorderSizePixel = 0 }, card)
		spiderLbl = mk("TextLabel", { AnchorPoint = ANCH, Position = UDim2.new(0.11, 0, 0, 28),
			Size = UDim2.new(0, 24, 0, 24), BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold, TextSize = 16, Text = "🕷️", TextColor3 = WHITE }, card)
	end

	-- emblem (custom bolt logo) -------------------------------------------------
	local ECX = UDim2.new(0.5, 0, 0, EY)

	local auras = {}
	for i = 1, 3 do
		local s = 110 + i * 34
		auras[i] = { f = circle(card, { Position = ECX, Size = UDim2.new(0, s, 0, s),
			BackgroundColor3 = theme.accent, BackgroundTransparency = 1 }), base = 0.88 + i * 0.035 }
	end

	local pulses, pulseStrokes = {}, {}
	for i = 1, 2 do
		local p = mk("Frame", { AnchorPoint = ANCH, Position = ECX, Size = UDim2.new(0, EMB, 0, EMB),
			BackgroundTransparency = 1, BorderSizePixel = 0 }, card)
		mk("UICorner", { CornerRadius = UDim.new(0.28, 0) }, p)
		pulseStrokes[i] = mk("UIStroke", { Color = theme.accent, Thickness = 1.5, Transparency = 1 }, p)
		pulses[i] = p
	end

	local emblem = mk("Frame", {
		AnchorPoint = ANCH, Position = ECX, Size = UDim2.new(0, EMB, 0, EMB),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, card)
	mk("UICorner", { CornerRadius = UDim.new(0.28, 0) }, emblem)
	mk("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(theme.card:Lerp(theme.accent, 0.34), theme.card:Lerp(C3(0, 0, 0), 0.4)),
	}, emblem)
	local embStroke = mk("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 1 }, emblem)
	local embStrokeGrad = mk("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, theme.accent),
			ColorSequenceKeypoint.new(0.5, theme.accent2),
			ColorSequenceKeypoint.new(1, theme.accent),
		}),
	}, embStroke)
	local embScale = mk("UIScale", { Scale = 0.6 }, emblem)

	local bevel = mk("Frame", { AnchorPoint = ANCH, Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, -9, 1, -9), BackgroundTransparency = 1, BorderSizePixel = 0 }, emblem)
	mk("UICorner", { CornerRadius = UDim.new(0.26, 0) }, bevel)
	local bevelStroke = mk("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 1 }, bevel)
	mk("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }, bevelStroke)

	local boltGlow = circle(emblem, { Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 72, 0, 72),
		BackgroundColor3 = theme.accent, BackgroundTransparency = 1 })

	-- the bolt itself (charges up from the bottom as loading progresses)
	local BW, BH = 44, 60
	local boltGroup = mkGroup({ AnchorPoint = ANCH, Position = UDim2.new(0.5, 0, 0.5, 1),
		Size = UDim2.new(0, BW, 0, BH), BackgroundTransparency = 1, BorderSizePixel = 0 }, emblem)
	local boltPts = {}
	for _, p in ipairs({ { .60, 0 }, { .05, .58 }, { .46, .58 }, { .36, 1 }, { .95, .38 }, { .54, .38 }, { .72, 0 } }) do
		boltPts[#boltPts + 1] = { p[1] * BW, p[2] * BH }
	end
	local boltSlices = fillPoly(boltGroup, boltPts, BW, BH, 100, function() return WHITE end)
	local boltTop = theme.accent2:Lerp(WHITE, 0.4)
	local boltBot = theme.accent
	local boltDim = theme.accent2:Lerp(theme.card, 0.55)

	local flash = mk("Frame", { Size = FULL, BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0 }, emblem)
	mk("UICorner", { CornerRadius = UDim.new(0.28, 0) }, flash)

	-- sparks flying off the bolt tips
	local ORIG = {
		{ x = -BW / 2 + 0.66 * BW, y = EY - BH / 2, a = -1.3 },
		{ x = -BW / 2 + 0.36 * BW, y = EY + BH / 2, a = 1.7 },
		{ x = -BW / 2 + 0.95 * BW, y = EY - BH / 2 + 0.38 * BH, a = -0.3 },
		{ x = -BW / 2 + 0.05 * BW, y = EY - BH / 2 + 0.58 * BH, a = 3.0 },
	}
	local sparks = {}
	for i = 1, 8 do
		sparks[i] = circle(card, { Position = ECX, Size = UDim2.new(0, 3, 0, 3),
			BackgroundColor3 = theme.accent2:Lerp(WHITE, 0.4), BackgroundTransparency = 1 })
	end

	-- seasonal topper: hat or ornament
	local hatGroup
	if theme.hat then
		hatGroup = buildHat(theme.hat.kind, card)
	end
	local ornament
	if theme.ornament and not theme.hat then
		ornament = mk("TextLabel", {
			AnchorPoint = ANCH, Position = UDim2.new(0.5, 40, 0, EY - 40),
			Size = UDim2.new(0, 40, 0, 40), BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold, TextSize = 1, TextTransparency = 1, Text = theme.ornament,
		}, card)
	end

	-- wordmark -----------------------------------------------------------------
	local WORD = { "V", "O", "L", "T" }
	local letters = {}
	for i, ch in ipairs(WORD) do
		local lbl = mk("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (i - 2.5) * 32, 0, WORD_Y),
			Size = UDim2.new(0, 30, 0, 30), BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack, TextSize = 26, TextColor3 = WHITE,
			TextTransparency = 1, Text = ch,
		}, card)
		local g = mk("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, theme.accent2),
				ColorSequenceKeypoint.new(0.5, WHITE),
				ColorSequenceKeypoint.new(1, theme.accent2),
			}),
		}, lbl)
		letters[i] = { lbl = lbl, grad = g }
	end

	local tagLabel = mk("TextLabel", {
		Position = UDim2.new(0, 0, 0, TAG_Y), Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 11,
		TextColor3 = theme.accent2, TextTransparency = 1, Text = string.upper(theme.tag),
	}, card)

	-- status row ---------------------------------------------------------------------
	local statusLabel = mk("TextLabel", {
		Position = UDim2.new(0, 44, 0, STATUS_Y), Size = UDim2.new(0, 270, 0, 24),
		BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 13,
		TextColor3 = C3(196, 190, 216), TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		Text = "Starting",
	}, card)
	local percentLabel = mk("TextLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, STATUS_Y),
		Size = UDim2.new(0, 100, 0, 24), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack, TextSize = 22, TextColor3 = WHITE,
		TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center, Text = "0%",
	}, card)
	local percentGrad = mk("UIGradient", {
		Color = ColorSequence.new(theme.accent2, WHITE),
	}, percentLabel)

	-- LOADING BAR ----------------------------------------------------------------------
	local bloom = mk("Frame", {
		Position = UDim2.new(0, 38, 0, BAR_Y - 7), Size = UDim2.new(0, 8, 0, BAR_H + 14),
		BackgroundColor3 = theme.accent, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, card)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, bloom)

	local track = mk("Frame", {
		Position = UDim2.new(0, 44, 0, BAR_Y), Size = UDim2.new(0, TRACK_W, 0, BAR_H),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, card)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	local trackStroke = mk("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 1 }, track)

	local fill = mk("Frame", {
		Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE,
		BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
	}, track)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	mk("UIGradient", { Color = ColorSequence.new(theme.accent, theme.accent2) }, fill)

	local stripes = {}
	for i = 1, 32 do
		stripes[i] = mk("Frame", {
			AnchorPoint = ANCH, Size = UDim2.new(0, 6, 0, 30), Rotation = 30,
			Position = UDim2.new(0, i * 14, 0.5, 0), BackgroundColor3 = WHITE,
			BackgroundTransparency = 1, BorderSizePixel = 0,
		}, fill)
	end
	local shimmer = mk("Frame", {
		Size = UDim2.new(0, 80, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	}, fill)
	mk("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, shimmer)

	local headAura = circle(track, { Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 28, 0, 28),
		BackgroundColor3 = theme.accent, BackgroundTransparency = 1 })
	local head = circle(track, { Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 12, 0, 12),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1 })
	local headSparks = {}
	for i = 1, 4 do
		headSparks[i] = circle(track, { Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 3, 0, 3),
			BackgroundColor3 = WHITE, BackgroundTransparency = 1 })
	end

	-- STEP CHECKLIST (Connect / Download / Verify / Compile / Launch) -------------------
	local PIP_OFF, PIP_TXT = C3(92, 88, 112), C3(130, 125, 150)
	local pips = {}
	for i, name in ipairs(STEPS) do
		local x = 44 + (i - 1) / (#STEPS - 1) * TRACK_W
		local halo = circle(card, { Position = UDim2.new(0, x, 0, PIP_Y + 4), Size = UDim2.new(0, 20, 0, 20),
			BackgroundColor3 = theme.accent, BackgroundTransparency = 1 })
		local dot = circle(card, { Position = UDim2.new(0, x, 0, PIP_Y + 4), Size = UDim2.new(0, 8, 0, 8),
			BackgroundColor3 = PIP_OFF, BackgroundTransparency = 1 })
		local lbl = mk("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0, x, 0, PIP_Y + 16),
			Size = UDim2.new(0, 70, 0, 12), BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = PIP_TXT,
			TextTransparency = 1, Text = name,
		}, card)
		pips[i] = { halo = halo, dot = dot, lbl = lbl, lit = 0, act = 0 }
	end

	local footer = mk("TextLabel", {
		Position = UDim2.new(0, 0, 0, FOOT_Y), Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10,
		TextColor3 = C3(120, 114, 142), TextTransparency = 1,
		Text = "v2.3.0  •  " .. theme.edition,
	}, card)

	attach(boot)

	-- animation loop ------------------------------------------------------------------
	local shown, outro, outroStart = 0, 0, nil
	local shownBase, statusA = Boot.status, 0

	bootT = 0
	bootConn = RunService.RenderStepped:Connect(function(dt)
		if not boot or not boot.Parent then
			return stopBootAnim()
		end
		dt = math.min(dt, 0.1)
		bootT = bootT + dt
		local t = bootT

		-- progress easing (real stages + slow creep so it never looks frozen)
		local creep = 0.05 * (1 - math.exp(-(t - Boot.stageT) * 0.5))
		local goal = Boot.finishing and 1 or math.min(Boot.target + creep, 0.97)
		shown = shown + (goal - shown) * math.min(1, dt * (Boot.finishing and 7 or 4))

		-- outro: hold on "Ready", then fade away
		if Boot.finishing and not outroStart and shown > 0.985 then outroStart = t end
		if outroStart then
			outro = clamp((t - outroStart - 0.45) / 0.5, 0, 1)
			if outro >= 1 then return clearBoot() end
		end

		curT = t
		curOut = 1 - smooth(outro)

		-- backdrop, orbs, scene, particles
		dim.BackgroundTransparency = 1 - 0.7 * V(0, 0.5)
		local ov = V(0, 1.2)
		for i, o in ipairs(orbs) do
			o.box.Position = UDim2.new(0.5 + 0.28 * math.sin(t * 0.11 + i * 2.1), 0,
				0.5 + 0.22 * math.cos(t * 0.09 + i * 1.7), 0)
			for _, k in ipairs(o.kids) do k.f.BackgroundTransparency = T(k.base, ov) end
		end
		sceneUpdate()
		local pv = V(0.1, 0.9)
		for _, p in ipairs(parts) do
			p.y = p.y + PS.dir * p.speed * dt
			if PS.dir > 0 and p.y > 1.06 then
				p.y = -0.06; p.x = rng:NextNumber()
			elseif PS.dir < 0 and p.y < -0.06 then
				p.y = 1.06; p.x = rng:NextNumber()
			end
			p.lbl.Position = UDim2.new(p.x, math.sin(t * 0.9 + p.phase) * p.sway, p.y, 0)
			p.lbl.Rotation = p.rot + t * p.spin
			p.lbl.TextTransparency = T(p.a + 0.15 * math.sin(t * 2 + p.phase), pv)
		end

		-- card entrance / exit
		local vc = V(0, 0.45)
		cardScale.Scale = fit * (0.84 + 0.16 * backOut(clamp(t / 0.65, 0, 1))) * (1 + 0.06 * smooth(outro))
		holder.Position = UDim2.new(0.5, 0, 0.5,
			(1 - smooth(clamp(t / 0.5, 0, 1))) * 26 - 12 * smooth(outro))
		if hasCanvas then card.GroupTransparency = 1 - vc end
		strokeGrad.Rotation = (t * 70) % 360
		cardStroke.Transparency = 0.1 + 0.08 * math.sin(t * 2)
		for i, g in ipairs(glows) do
			g.f.BackgroundTransparency = T(g.base + 0.015 * math.sin(t * 1.8 + i), vc)
		end

		-- christmas lights chase
		for i, l in ipairs(lightObjs) do
			local tw = 0.5 + 0.5 * math.sin(t * 3.2 + i * 1.1)
			l.bulb.BackgroundTransparency = 0.05 + 0.5 * (1 - tw)
			l.aura.BackgroundTransparency = 0.75 + 0.2 * (1 - tw)
		end
		-- halloween spider
		if thread then
			local len = 20 + 14 * (0.5 + 0.5 * math.sin(t * 1.1))
			thread.Size = UDim2.new(0, 1, 0, len)
			spiderLbl.Position = UDim2.new(0.11, 0, 0, len + 4)
		end

		-- emblem
		local ve = V(0.05, 0.4)
		local beat
		if theme.beat then
			beat = (math.sin(t * 5.5) ^ 10) * 0.1
		else
			beat = 0.03 * math.sin(t * 3.5)
		end
		local flick = 1
		if theme.flicker then
			flick = clamp(0.6 + math.noise(t * 9, 1.7) * 1.6, 0, 1)
		end
		embScale.Scale = (0.6 + 0.4 * backOut(clamp((t - 0.05) / 0.55, 0, 1))) * (1 + beat)
		emblem.BackgroundTransparency = T(0, ve)
		embStroke.Transparency = T(0.1 + (1 - flick) * 0.5, ve)
		embStrokeGrad.Rotation = (t * 80) % 360
		bevelStroke.Transparency = T(0.45, ve)
		for i, a in ipairs(auras) do
			a.f.BackgroundTransparency = T(a.base - 0.03 * shown + 0.02 * math.sin(t * 2 + i), ve)
		end
		local pulseV = ve * smooth(clamp((t - 0.7) / 0.4, 0, 1))
		for i = 1, 2 do
			local phase = (t * (0.5 + 0.5 * shown) + (i - 1) * 0.5) % 1
			local s = EMB + phase * 80
			pulses[i].Size = UDim2.new(0, s, 0, s)
			pulseStrokes[i].Transparency = T(0.2 + phase * 0.85, pulseV)
		end
		boltGlow.BackgroundTransparency = T(0.9 - 0.1 * shown + 0.05 * math.sin(t * 3), V(0.3, 0.5))

		-- bolt: draws in top to bottom, then CHARGES from the bottom with progress
		local reveal = clamp((t - 0.25) / 0.4, 0, 1)
		local sweep = ((t * 0.5) % 2.0) - 0.4
		local pulseB = 0.5 + 0.5 * math.sin(t * 3)
		local level = shown * 1.04
		for _, s in ipairs(boltSlices) do
			local f = s.f
			if s.cy <= reveal then
				f.Visible = true
				local h = 1 - s.cy
				local lit = clamp((level - h) / 0.07, 0, 1)
				local col = boltDim:Lerp(boltTop:Lerp(boltBot, s.cy), lit)
				if lit > 0 then
					local u = s.cy * 0.75 + s.cx * 0.25
					local k = clamp(1 - math.abs(u - sweep) / 0.13, 0, 1)
					local edge = clamp(1 - math.abs(h - level) / 0.05, 0, 1)
					col = col:Lerp(WHITE, clamp((k * 0.75 + edge * 0.6 + pulseB * 0.05) * lit, 0, 1))
				end
				f.BackgroundColor3 = col
			else
				f.Visible = false
			end
		end
		if hasCanvas then boltGroup.GroupTransparency = 1 - V(0.2, 0.3) end

		local fa = 0
		if t > 0.62 then fa = 0.5 * math.exp(-(t - 0.62) * 7) end
		if outroStart then fa = math.max(fa, 0.7 * math.exp(-(t - outroStart) * 5)) end
		flash.BackgroundTransparency = 1 - fa * curOut

		-- sparks off the bolt tips (more energetic as it charges)
		local spv = V(0.9, 0.3)
		for i, sp in ipairs(sparks) do
			local period = (1.3 + (i % 3) * 0.3) * (1.15 - 0.45 * shown)
			local cyc = (t + i * 0.37) / period
			local idx = math.floor(cyc)
			local ph = cyc - idx
			local o = ORIG[(i - 1) % #ORIG + 1]
			local ang = o.a + (hash(idx * 7.1 + i) - 0.5) * 1.2
			local dist = 4 + 28 * (1 - (1 - ph) ^ 2)
			sp.Position = UDim2.new(0.5, o.x + math.cos(ang) * dist, 0, o.y + math.sin(ang) * dist)
			local sz = math.max(1, math.floor(3.5 * (1 - ph)))
			sp.Size = UDim2.new(0, sz, 0, sz)
			sp.BackgroundTransparency = T(0.05 + ph * 0.95, spv)
		end

		-- seasonal topper
		if hatGroup then
			if hasCanvas then hatGroup.GroupTransparency = 1 - V(0.45, 0.4) end
			local slide = 1 - smooth(clamp((t - 0.45) / 0.4, 0, 1))
			hatGroup.Rotation = theme.hat.rot + 2 * math.sin(t * 1.6)
			hatGroup.Position = UDim2.new(0.5, theme.hat.ox, 0, EY - 64 - slide * 14 + math.sin(t * 2) * 0.8)
		end
		if ornament then
			ornament.TextTransparency = T(0, V(0.4, 0.4))
			ornament.TextSize = math.max(1, math.floor(26 * backOut(clamp((t - 0.4) / 0.5, 0, 1))))
			ornament.Rotation = 14 + 6 * math.sin(t * 2)
			ornament.Position = UDim2.new(0.5, 40, 0, EY - 40 + 2 * math.sin(t * 2.2))
		end

		-- wordmark + tagline
		for i, l in ipairs(letters) do
			local d = 0.5 + i * 0.07
			local v = V(d, 0.35)
			local slide = 1 - smooth(clamp((t - d) / 0.35, 0, 1))
			l.lbl.TextTransparency = T(0, v)
			l.lbl.Position = UDim2.new(0.5, (i - 2.5) * 32, 0, WORD_Y + slide * 10)
			l.grad.Offset = Vector2.new(-1 + ((t * 0.6 - i * 0.12) % 2), 0)
		end
		tagLabel.TextTransparency = T(0.15, V(0.85, 0.4))

		-- status text (cross-fades when the stage changes)
		if shownBase ~= Boot.status then
			statusA = statusA - dt * 9
			if statusA <= 0 then statusA = 0; shownBase = Boot.status end
		else
			statusA = math.min(1, statusA + dt * 9)
		end
		local dots = Boot.finishing and "" or string.rep(".", math.floor(t * 2.5) % 4)
		statusLabel.Text = shownBase .. dots
		local vs = V(0.75, 0.4)
		statusLabel.TextTransparency = T(0.02, vs * statusA)
		percentLabel.Text = math.floor(shown * 100 + 0.5) .. "%"
		percentLabel.TextTransparency = T(0, vs)
		percentGrad.Offset = Vector2.new(-0.3 + 0.3 * math.sin(t * 2), 0)

		-- loading bar
		local fw = TRACK_W * shown
		track.BackgroundTransparency = T(0.9, vs)
		trackStroke.Transparency = T(0.88, vs)
		fill.BackgroundTransparency = T(0, vs)
		fill.Size = UDim2.new(shown, 0, 1, 0)
		local off = (t * 22) % 14
		for i, s in ipairs(stripes) do
			s.Position = UDim2.new(0, i * 14 - 14 + off, 0.5, 0)
			s.BackgroundTransparency = T(0.84, vs)
		end
		shimmer.Position = UDim2.new(0, -80 + ((t * 0.8) % 1.3) / 1.3 * (fw + 80), 0, 0)
		local bloomBase = 0.86
		if outroStart then bloomBase = bloomBase - 0.5 * math.exp(-(t - outroStart) * 4) end
		bloom.Size = UDim2.new(0, math.max(8, fw + 12), 0, BAR_H + 14)
		bloom.BackgroundTransparency = T(bloomBase + 0.04 * math.sin(t * 3), vs)
		head.Position = UDim2.new(shown, 0, 0.5, 0)
		headAura.Position = head.Position
		head.BackgroundTransparency = T(0.02, vs)
		headAura.BackgroundTransparency = T(0.72 + 0.08 * math.sin(t * 6), vs)
		local step10 = math.floor(t * 10)
		for i, hs in ipairs(headSparks) do
			local hx = (hash(step10 * 3.1 + i) - 0.5) * 22
			local hy = (hash(step10 * 5.7 + i * 2) - 0.5) * 22
			hs.Position = UDim2.new(shown, hx, 0.5, hy)
			hs.BackgroundTransparency = (shown > 0.01) and T(0.25 + 0.6 * hash(step10 + i * 9), vs) or 1
		end

		-- step checklist
		local vp = V(0.85, 0.4)
		local active = Boot.finishing and (#STEPS + 1) or Boot.step
		local pulse = 0.5 + 0.5 * math.sin(t * 5)
		for i, p in ipairs(pips) do
			local lerpK = math.min(1, dt * 8)
			p.lit = p.lit + (((i < active) and 1 or 0) - p.lit) * lerpK
			p.act = p.act + (((i == active) and 1 or 0) - p.act) * lerpK
			p.dot.BackgroundColor3 = PIP_OFF:Lerp(theme.accent2, p.lit):Lerp(WHITE, p.act)
			p.dot.BackgroundTransparency = T(0, vp)
			local sz = math.floor(8 + 2 * p.act * pulse + 0.5)
			p.dot.Size = UDim2.new(0, sz, 0, sz)
			p.halo.BackgroundTransparency = T(0.7 + 0.2 * (1 - pulse), vp * p.act)
			local strong = math.max(p.lit * 0.7, p.act)
			p.lbl.TextColor3 = PIP_TXT:Lerp(WHITE, strong)
			p.lbl.TextTransparency = T(0.5 - 0.45 * strong, vp)
		end
		footer.TextTransparency = T(0.1, V(0.9, 0.4))
	end)
end)

----------------------------------------------------------------------
-- notice window (errors)
----------------------------------------------------------------------
local function showNotice(title, message)
	message = tostring(message)
	clearBoot()
	pcall(warn, "[Volt] " .. title .. ": " .. message)
	pcall(function()
		local theme = THEME
		local gui = Instance.new("ScreenGui")
		gui.Name = "VoltNotice"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 1000
		gui.IgnoreGuiInset = true
		local frame = mk("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 18),
			Size = UDim2.new(0, 440, 0, 230),
			BackgroundColor3 = theme.card,
			BorderSizePixel = 0,
		}, gui)
		mk("UICorner", { CornerRadius = UDim.new(0, 14) }, frame)
		mk("UIStroke", { Color = theme.accent, Thickness = 1.5 }, frame)
		local cam = workspace.CurrentCamera
		local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
		if vp.X < 300 or vp.Y < 200 then vp = Vector2.new(1280, 720) end
		mk("UIScale", { Scale = math.max(0.4, math.min(1, (vp.X - 20) / 440, (vp.Y - 20) / 230)) }, frame)
		mk("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 8),
			Size = UDim2.new(1, -28, 0, 22),
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextColor3 = theme.accent2,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = (theme.ornament and (theme.ornament .. " ") or "") .. "Volt notice - " .. title,
		}, frame)
		local box = mk("TextBox", {
			Position = UDim2.new(0, 14, 0, 36),
			Size = UDim2.new(1, -28, 1, -88),
			BackgroundColor3 = C3(10, 9, 16),
			BorderSizePixel = 0,
			Font = Enum.Font.Code,
			TextSize = 11,
			TextColor3 = C3(235, 235, 245),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			MultiLine = true,
			ClearTextOnFocus = false,
			TextEditable = false,
			Text = message,
		}, frame)
		mk("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
		local function btn(text, x)
			local b = mk("TextButton", {
				Position = UDim2.new(1, x, 1, -42),
				Size = UDim2.new(0, 90, 0, 30),
				BackgroundColor3 = theme.accent,
				BorderSizePixel = 0,
				Font = Enum.Font.GothamBold,
				TextSize = 13,
				TextColor3 = Color3.new(1, 1, 1),
				Text = text,
			}, frame)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			return b
		end
		local copyBtn, closeBtn = btn("Copy", -200), btn("Close", -104)
		copyBtn.MouseButton1Click:Connect(function()
			if type(setclipboard) == "function" then
				pcall(setclipboard, message)
				copyBtn.Text = "Copied"
			else
				copyBtn.Text = "No clipboard"
			end
		end)
		closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)
		attach(gui)
		pcall(function()
			TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 0.5, 0),
			}):Play()
		end)
	end)
end

----------------------------------------------------------------------
-- loader
----------------------------------------------------------------------
local BASE = "https://raw.githubusercontent.com/ladomirkout-wq/volt-larp/refs/heads/main/"
local URLS = {
	BASE .. "Volt-Loader-v1-obf.lua",
	BASE .. "Volt-Loader-v2-obf.lua",
	BASE .. "Volt-Loader-v3-obf.lua",
}

local function download(url)
	local errs = {}
	local req = request or http_request or (syn and syn.request) or (http and http.request) or (fluxus and fluxus.request)
	if type(req) == "function" then
		local ok, r = pcall(req, { Url = url, Method = "GET" })
		if ok and type(r) == "table" and (r.StatusCode == nil or r.StatusCode == 200)
			and type(r.Body) == "string" and #r.Body > 0 then
			return r.Body
		end
		errs[#errs + 1] = ok and ("HTTP " .. tostring(type(r) == "table" and r.StatusCode or "?")) or string.sub(tostring(r), 1, 60)
	end
	local ok, res = pcall(function() return game:HttpGet(url) end)
	if ok and type(res) == "string" and #res > 0 then return res end
	errs[#errs + 1] = string.sub(tostring(res), 1, 60)
	return nil, table.concat(errs, " | ")
end

-- lets the boot screen paint a frame before a heavy step blocks the thread
local function paint()
	pcall(function() task.wait() end)
end

setStage(0.06, "Initializing", 1)
paint()

if type(loadstring) ~= "function" then
	return showNotice("loadstring missing", "This executor does not provide loadstring, which Volt needs in order to start.")
end

local failures = {}
for idx, url in ipairs(URLS) do
	local label = (url:match("([^/?]+%.lua)") or url) .. (url:find("?token=", 1, true) and " (token link)" or " (plain link)")
	setStage(0.2, idx == 1 and "Downloading" or ("Primary unreachable, trying mirror " .. idx), 2)
	local body, why = download(url)
	if not body then
		failures[#failures + 1] = label .. ": " .. tostring(why)
	elseif body:sub(1, 1) == "<" or body:sub(1, 4) == "404:" then
		failures[#failures + 1] = label .. ": not found or not the raw script"
	else
		setStage(0.45, "Verifying package", 3)
		paint()
		setStage(0.7, "Compiling", 4)
		paint()
		local fn, err = loadstring(body, "Volt")
		if not fn then
			failures[#failures + 1] = label .. ": compile error: " .. string.sub(tostring(err), 1, 80)
		else
			setStage(0.88, "Launching", 5)
			paint()
			local ok, e = xpcall(fn, function(m) return debug.traceback(tostring(m), 2) end)
			if ok then
				finishBoot()
			else
				showNotice("runtime error", e)
			end
			return
		end
	end
end

showNotice("Volt couldn't load", table.concat(failures, "\n") ..
	"\n\nTip: check that the GitHub links are reachable from your executor and point at raw .lua files.")
