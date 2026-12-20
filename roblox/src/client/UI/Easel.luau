--!strict
-- Le chevalet : la toile, sa crasse, les outils en main, et la révélation.
--
-- La crasse est une image modifiable (EditableImage) de 320 × 256 pixels dessinée sur la toile.
-- Le serveur ne connaît que 20 × 16 cases ; à l'écran, l'avancement de chaque case est lissé
-- entre voisines et comparé à un bruit propre à chaque toile : la crasse part en traînées
-- irrégulières, pas en carrés. Le joueur voit le résultat de son geste tout de suite (prédiction
-- locale, mêmes règles que le serveur) ; le serveur confirme ou corrige ensuite.
-- Si l'image modifiable n'est pas disponible, une grille de cases la remplace.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared.Rules.Balance)
local Paintings = require(Shared.Content.Paintings)
local Theme = require(script.Parent.Theme)
local Sfx = require(script.Parent.Sfx)

local C = Theme.color
local make = Theme.make

local GW, GH = Balance.GRID_W, Balance.GRID_H
local CELL = 16 -- pixels par case
local W, H = GW * CELL, GH * CELL
local NCELLS = GW * GH

local LAYER_COLOR = { C.dust, C.varnish, C.overpaint }
local LAYER_ALPHA = { 0.94, 0.62, 1.0 }

local Easel = {}

export type Callbacks = {
	scrub: (cells: { number }, tool: string) -> (),
	buyTool: (id: string) -> (),
}

-- --- État local -------------------------------------------------------------------------

local ui: { [string]: any } = {}
local cb: Callbacks
local layers = 1 -- couches de la toile en cours
local layer: { number } = {} -- couches enlevées par case (miroir prédit)
local pass: { number } = {} -- passages dans la couche en cours
local revealed = false
local hand: { { [string]: any } } = {}
local tool = "chiffon"

local image: EditableImage? = nil
local noiseA: buffer = buffer.create(W * H) -- seuil de nettoyage par pixel
local noiseB: buffer = buffer.create(W * H) -- nuance de la crasse
local dirtyMin: Vector2? = nil
local dirtyMax: Vector2? = nil
local gridCells: { Frame } = {} -- repli sans image modifiable

-- --- Bruit et dessin de la crasse ----------------------------------------------------------

local function buildNoise(seed: number)
	local ox, oy = (seed % 997) * 0.37, (seed % 571) * 0.53
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			-- Grandes taches + grain fin : des traînées irrégulières, pas des carrés.
			local big = math.noise(x / 22 + ox, y / 22 + oy) * 0.65
			local fine = math.noise(x / 5 + oy, y / 5 + ox) * 0.35
			local v = math.clamp(0.5 + big + fine, 0, 1)
			buffer.writeu8(noiseA, y * W + x, math.floor(v * 255))
			local shade = math.clamp(0.5 + math.noise(x / 9 + 17 + ox, y / 9 - 5) * 0.8, 0, 1)
			buffer.writeu8(noiseB, y * W + x, math.floor(shade * 255))
		end
	end
end

local function toolNeed(k: number): number
	local n = Balance.PASSES[tool] and Balance.PASSES[tool][k] or 0
	if n == 0 then
		n = Balance.PASSES.chiffon[k]
		if n == 0 then
			n = Balance.PASSES.scalpel[k]
		end
	end
	return math.max(n, 1)
end

-- Avancement d'une case : couches enlevées + fraction de la couche en cours.
local function progressOf(cx: number, cy: number): number
	cx = math.clamp(cx, 0, GW - 1)
	cy = math.clamp(cy, 0, GH - 1)
	local c = cy * GW + cx + 1
	local done = layer[c] or 0
	if done >= layers then
		return layers
	end
	return done + math.min((pass[c] or 0) / toolNeed(done + 1), 0.95)
end

-- Couleur (r, v, b) et opacité de la crasse au pixel (x, y).
local function shadePixel(x: number, y: number): (number, number, number, number)
	local fx, fy = (x + 0.5) / CELL - 0.5, (y + 0.5) / CELL - 0.5
	local x0, y0 = math.floor(fx), math.floor(fy)
	local tx, ty = fx - x0, fy - y0
	local p = (progressOf(x0, y0) * (1 - tx) + progressOf(x0 + 1, y0) * tx) * (1 - ty)
		+ (progressOf(x0, y0 + 1) * (1 - tx) + progressOf(x0 + 1, y0 + 1) * tx) * ty
	if p >= layers - 0.001 then
		return 0, 0, 0, 0
	end
	local k = math.floor(p)
	local f = p - k
	local n = buffer.readu8(noiseA, y * W + x) / 255
	local top = if n < f then k + 2 else k + 1
	if top > layers then
		return 0, 0, 0, 0
	end
	local shade = 0.72 + buffer.readu8(noiseB, y * W + x) / 255 * 0.5
	-- Empile les couches restantes, de la plus profonde à celle du dessus.
	local r, g, b, a = 0, 0, 0, 0
	for j = layers, top, -1 do
		local col, al = LAYER_COLOR[j], LAYER_ALPHA[j]
		r = col.R * shade * al + r * (1 - al)
		g = col.G * shade * al + g * (1 - al)
		b = col.B * shade * al + b * (1 - al)
		a = al + a * (1 - al)
	end
	-- Bord doux là où la couche est en train de partir.
	local edge = math.abs(n - f)
	if top == layers and n < f + 0.08 and n >= f then
		a *= math.clamp(edge / 0.08, 0.35, 1)
	end
	if a > 0 then
		r, g, b = r / a, g / a, b / a
	end
	return r, g, b, a
end

local function markDirty(cx: number, cy: number)
	local lo = Vector2.new(math.max(cx - 1, 0) * CELL, math.max(cy - 1, 0) * CELL)
	local hi = Vector2.new(math.min(cx + 2, GW) * CELL, math.min(cy + 2, GH) * CELL)
	dirtyMin = if dirtyMin then dirtyMin:Min(lo) else lo
	dirtyMax = if dirtyMax then dirtyMax:Max(hi) else hi
end

local function paintGridCell(c: number)
	local f = gridCells[c]
	if f == nil then
		return
	end
	local done = layer[c] or 0
	if done >= layers then
		f.BackgroundTransparency = 1
	else
		f.BackgroundColor3 = LAYER_COLOR[done + 1]
		f.BackgroundTransparency = 1 - LAYER_ALPHA[done + 1] * (1 - 0.3 * (pass[c] or 0) / toolNeed(done + 1))
	end
end

local function flush()
	local lo, hi = dirtyMin, dirtyMax
	if lo == nil or hi == nil then
		return
	end
	dirtyMin, dirtyMax = nil, nil
	local img = image
	if img == nil then
		return
	end
	local w, h = hi.X - lo.X, hi.Y - lo.Y
	local region = buffer.create(w * h * 4)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local r, g, b, a = shadePixel(lo.X + x, lo.Y + y)
			local o = (y * w + x) * 4
			buffer.writeu8(region, o, math.floor(r * 255))
			buffer.writeu8(region, o + 1, math.floor(g * 255))
			buffer.writeu8(region, o + 2, math.floor(b * 255))
			buffer.writeu8(region, o + 3, math.floor(a * 255))
		end
	end
	img:WritePixelsBuffer(lo, Vector2.new(w, h), region)
end

local function redrawAll()
	if image then
		dirtyMin, dirtyMax = Vector2.zero, Vector2.new(W, H)
		flush()
	else
		for c = 1, NCELLS do
			paintGridCell(c)
		end
	end
end

-- --- Prédiction locale (mêmes règles que Atelier.scrub) -----------------------------------

-- Vrai si le passage a enlevé quelque chose de visible.
local function predict(c: number): boolean
	local done = layer[c]
	if done == nil or done >= layers then
		return false
	end
	local k = done + 1
	local need = Balance.PASSES[tool] and Balance.PASSES[tool][k] or 0
	if need == 0 then
		return false
	end
	pass[c] += 1
	if pass[c] >= need then
		layer[c] = k
		pass[c] = 0
	end
	return true
end

-- La couche qui domine encore, pour conseiller l'outil.
local function dominantLayer(): number
	local count = { 0, 0, 0 }
	for c = 1, NCELLS do
		local done = layer[c] or layers
		if done < layers then
			count[done + 1] += 1
		end
	end
	local best, bestN = 0, 0
	for k = 1, 3 do
		if count[k] > bestN then
			best, bestN = k, count[k]
		end
	end
	return best
end

local HINTS = {
	"Poussière : le chiffon suffit.",
	"Vernis jauni : le coton et le solvant le dissolvent vite.",
	"Repeint : gratte-le au scalpel, doucement.",
}

local function updateHint()
	local k = dominantLayer()
	ui.hint.Text = if k == 0 then "Propre." else HINTS[k]
end

-- --- Miettes qui tombent sous l'outil -----------------------------------------------------

local crumbPool: { Frame } = {}
local crumbIndex = 0
local lastCrumb = 0

local function crumb(at: Vector2, color: Color3)
	local now = os.clock()
	if now - lastCrumb < 0.03 then
		return
	end
	lastCrumb = now
	crumbIndex = crumbIndex % #crumbPool + 1
	local f = crumbPool[crumbIndex]
	local size = math.random(3, 7)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.1
	f.Position = UDim2.fromOffset(at.X + math.random(-6, 6), at.Y + math.random(-4, 4))
	f.Visible = true
	local fall = TweenService:Create(f, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = f.Position + UDim2.fromOffset(math.random(-14, 14), math.random(40, 70)),
		BackgroundTransparency = 1,
		Rotation = math.random(-90, 90),
	})
	fall:Play()
end

-- --- Frotter ------------------------------------------------------------------------------

local scrubbing = false
local pending: { [number]: boolean } = {}
local pendingList: { number } = {}
local lastRub = 0

local function currentRadius(): number
	for _, t in hand do
		if t.id == tool then
			return t.radius
		end
	end
	return Balance.BRUSH.chiffon
end

local function strokeAt(screen: Vector2)
	local canvas: Frame = ui.canvas
	local rel = (screen - canvas.AbsolutePosition) / canvas.AbsoluteSize
	if rel.X < 0 or rel.Y < 0 or rel.X >= 1 or rel.Y >= 1 then
		return
	end
	local cx, cy = rel.X * GW, rel.Y * GH
	local r = currentRadius()
	local removed = false
	local removedLayer = 1
	for y = math.max(0, math.floor(cy - r)), math.min(GH - 1, math.floor(cy + r)) do
		for x = math.max(0, math.floor(cx - r)), math.min(GW - 1, math.floor(cx + r)) do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			if dx * dx + dy * dy <= r * r then
				local c = y * GW + x + 1
				if not pending[c] then
					pending[c] = true
					table.insert(pendingList, c)
					local before = layer[c]
					if predict(c) then
						removed = true
						removedLayer = before + 1
						markDirty(x, y)
						if image == nil then
							paintGridCell(c)
						end
					end
				end
			end
		end
	end
	if removed then
		lastRub = os.clock()
		Sfx.play("rub_" .. tool)
		crumb(screen - canvas.AbsolutePosition, LAYER_COLOR[removedLayer])
	end
end

-- Envoie les cases frottées par paquets, dix fois par seconde au plus.
local function flushLoop()
	while true do
		task.wait(0.1)
		if #pendingList > 0 then
			local n = math.min(#pendingList, 60)
			local batch = table.move(pendingList, 1, n, 1, {})
			pendingList = table.move(pendingList, n + 1, #pendingList, 1, {})
			for _, c in batch do
				pending[c] = nil
			end
			cb.scrub(batch, tool)
		end
		if os.clock() - lastRub > 0.15 then
			for _, t in Balance.HAND_TOOLS do
				Sfx.stop("rub_" .. t.id)
			end
		end
	end
end

local function moveCursor(screen: Vector2)
	local canvas: Frame = ui.canvas
	local rel = screen - canvas.AbsolutePosition
	local inside = rel.X >= 0
		and rel.Y >= 0
		and rel.X <= canvas.AbsoluteSize.X
		and rel.Y <= canvas.AbsoluteSize.Y
	ui.cursor.Visible = inside and ui.root.Visible
	local px = currentRadius() * 2 * canvas.AbsoluteSize.X / GW
	ui.cursor.Size = UDim2.fromOffset(px, px)
	ui.cursor.Position = UDim2.fromOffset(rel.X, rel.Y)
	ui.cursor.Rotation = if scrubbing then math.sin(os.clock() * 30) * 8 else 0
end

local function bindInput()
	local canvas: Frame = ui.canvas
	-- InputObject.Position et AbsolutePosition sont tous deux mesurés sous la barre du haut.
	canvas.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			scrubbing = true
			local p = Vector2.new(input.Position.X, input.Position.Y)
			strokeAt(p)
			moveCursor(p)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then
			return
		end
		local p = Vector2.new(input.Position.X, input.Position.Y)
		moveCursor(p)
		if scrubbing and ui.root.Visible then
			strokeAt(p)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			scrubbing = false
		end
	end)
	-- Touches 1, 2, 3 : changer d'outil.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not ui.root.Visible then
			return
		end
		local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
		for i, key in keys do
			if input.KeyCode == key and hand[i] then
				Easel.selectTool(hand[i].id)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		if dirtyMin then
			flush()
		end
	end)
end

-- --- Les outils en main -------------------------------------------------------------------

local ICONS: { [string]: (Frame) -> () } = {
	chiffon = function(box)
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.62, 0.5),
			Rotation = -12,
			BackgroundColor3 = C.cream,
		}, { Theme.corner(6), Theme.stroke(C.muted, 2) })
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.56, 0.56),
			Size = UDim2.fromScale(0.4, 0.06),
			Rotation = -12,
			BackgroundColor3 = C.muted,
		})
	end,
	solvant = function(box)
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.42, 0.85),
			Size = UDim2.fromScale(0.3, 0.5),
			BackgroundColor3 = C.goldLight,
			BackgroundTransparency = 0.15,
		}, { Theme.corner(5), Theme.stroke(C.ink, 2) })
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.42, 0.37),
			Size = UDim2.fromScale(0.12, 0.14),
			BackgroundColor3 = C.ink,
		})
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.7, 0.45),
			Size = UDim2.fromScale(0.06, 0.55),
			Rotation = 20,
			BackgroundColor3 = C.cream,
		}, { Theme.corner(3) })
	end,
	scalpel = function(box)
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.45, 0.58),
			Size = UDim2.fromScale(0.1, 0.5),
			Rotation = 35,
			BackgroundColor3 = C.woodDark,
		}, { Theme.corner(3) })
		make("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.62, 0.32),
			Size = UDim2.fromScale(0.07, 0.28),
			Rotation = 35,
			BackgroundColor3 = Color3.fromRGB(200, 205, 210),
		}, { Theme.corner(2) })
	end,
}

local function renderTray()
	for _, child in ui.tray:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for i, t in hand do
		local selected = t.id == tool
		local b: TextButton = make("TextButton", {
			Parent = ui.tray,
			Name = t.id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = if selected then C.paper else C.woodDark,
			Size = UDim2.fromScale(0.3, 1),
			LayoutOrder = i,
		}, {
			Theme.corner(10),
			Theme.stroke(if selected then C.gold else C.ink, if selected then 3 else 2),
		})
		local icon = make("Frame", {
			Parent = b,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.42, 1),
		}, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		ICONS[t.id](icon)
		local label = Theme.text(t.name, Theme.font.label, if selected then C.ink else C.cream, {
			Position = UDim2.fromScale(0.42, 0.12),
			Size = UDim2.fromScale(0.55, 0.42),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		label.Parent = b
		local sub = if t.owned then "touche " .. i else "à acheter"
		Theme.text(sub, Theme.font.label, if t.owned then C.muted else C.red, {
			Position = UDim2.fromScale(0.42, 0.56),
			Size = UDim2.fromScale(0.55, 0.3),
			TextXAlignment = Enum.TextXAlignment.Left,
		}).Parent =
			b
		if not t.owned then
			b.BackgroundTransparency = 0.35
			icon.Visible = false
		end
		b.Activated:Connect(function()
			if t.owned then
				Easel.selectTool(t.id)
			else
				for _, ht in Balance.HAND_TOOLS do
					if ht.id == t.id then
						cb.buyTool(ht.owned)
					end
				end
			end
		end)
	end
end

function Easel.selectTool(id: string)
	if id == tool then
		return
	end
	for _, t in hand do
		if t.id == id and t.owned then
			tool = id
			Sfx.play("tool_pick")
			renderTray()
			local b = ui.tray:FindFirstChild(id)
			if b then
				b.Position = UDim2.fromOffset(0, 10)
				TweenService:Create(b, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.new() })
					:Play()
			end
			redrawAll()
		end
	end
end

local function shakeTool(id: string)
	local b = ui.tray:FindFirstChild(id)
	if b == nil then
		return
	end
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = C.gold
		stroke.Thickness = 4
	end
	for k = 1, 6 do
		task.delay(k * 0.05, function()
			if b.Parent then
				b.Rotation = if k % 2 == 0 then 4 else -4
			end
		end)
	end
	task.delay(0.35, function()
		if b.Parent then
			b.Rotation = 0
		end
	end)
end

-- --- Construction -------------------------------------------------------------------------

function Easel.build(parent: Instance, callbacks: Callbacks)
	cb = callbacks
	local root = make("Frame", {
		Parent = parent,
		Name = "Easel",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	ui.root = root

	-- Le chevalet : deux montants de bois derrière la toile.
	for _, x in { 0.3, 0.7 } do
		make("Frame", {
			Parent = root,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(x, 0.02),
			Size = UDim2.fromScale(0.025, 0.86),
			Rotation = if x < 0.5 then 4 else -4,
			BackgroundColor3 = C.wood,
		}, { Theme.corner(4), Theme.stroke(C.woodDark, 2) })
	end
	make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromScale(0.62, 0.03),
		BackgroundColor3 = C.wood,
	}, { Theme.corner(3), Theme.stroke(C.woodDark, 2) })

	-- La toile, dans son cadre.
	local frame = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromScale(0.86, 0.64),
		BackgroundColor3 = C.gold,
	}, {
		make("UIAspectRatioConstraint", { AspectRatio = GW / GH }),
		Theme.stroke(C.woodDark, 3),
		make("UIPadding", {
			PaddingTop = UDim.new(0.04, 0),
			PaddingBottom = UDim.new(0.04, 0),
			PaddingLeft = UDim.new(0.032, 0),
			PaddingRight = UDim.new(0.032, 0),
		}),
	})
	ui.frame = frame
	local canvas = make("Frame", {
		Parent = frame,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ink,
		ClipsDescendants = true,
		Active = true,
	})
	ui.canvas = canvas
	ui.art = make("ImageLabel", {
		Parent = canvas,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.muted,
		ScaleType = Enum.ScaleType.Crop,
	})
	ui.artNote = Theme.text("", Theme.font.title, C.ink, { TextTransparency = 0.55, Parent = canvas })

	local ok, img = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
	end)
	local dirt = make("ImageLabel", {
		Parent = canvas,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ResampleMode = Enum.ResamplerMode.Default,
	})
	if ok and img then
		image = img
		dirt.ImageContent = Content.fromObject(img)
	else
		warn("[Easel] Image modifiable indisponible, crasse en cases : " .. tostring(img))
		for y = 0, GH - 1 do
			for x = 0, GW - 1 do
				gridCells[y * GW + x + 1] = make("Frame", {
					Parent = canvas,
					BorderSizePixel = 0,
					Size = UDim2.new(1 / GW, 1, 1 / GH, 1),
					Position = UDim2.fromScale(x / GW, y / GH),
				})
			end
		end
	end

	-- Le reflet de la verrière sur le vernis.
	make("Frame", {
		Parent = canvas,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.88,
	}, {
		make("UIGradient", {
			Rotation = 35,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 0.4),
				NumberSequenceKeypoint.new(0.5, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local crumbs = make(
		"Frame",
		{ Parent = canvas, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }
	)
	for _ = 1, 40 do
		table.insert(crumbPool, make("Frame", { Parent = crumbs, Visible = false, BorderSizePixel = 0 }))
	end

	ui.cursor = make("Frame", {
		Parent = canvas,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.85,
		BackgroundColor3 = C.cream,
		Visible = false,
		ZIndex = 5,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), Theme.stroke(C.cream, 2, 0.2) })

	-- Sous la toile : l'étiquette de conseil et l'avancement, tapés à la machine.
	ui.hint = Theme.text("", Theme.font.label, C.cream, {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.755),
		Size = UDim2.fromScale(0.7, 0.04),
	})
	ui.share = Theme.text("", Theme.font.number, C.goldLight, {
		Parent = frame,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -6, 1, -4),
		Size = UDim2.fromScale(0.18, 0.08),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})
	make("UIStroke", { Parent = ui.share, Color = C.ink, Thickness = 2 })

	-- Les outils en main.
	ui.tray = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.81),
		Size = UDim2.fromScale(0.6, 0.11),
		BackgroundTransparency = 1,
	})
	make("UIListLayout", {
		Parent = ui.tray,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.02, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	-- Le cartel de la révélation.
	local cartel = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 1.2),
		Size = UDim2.fromScale(0.42, 0.17),
		BackgroundColor3 = C.cream,
		ZIndex = 8,
	}, { Theme.corner(4), Theme.stroke(C.ink, 2) })
	ui.cartel = cartel
	ui.cartelTitle = Theme.text("", Theme.font.title, C.ink, {
		Parent = cartel,
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.36),
		ZIndex = 9,
	})
	ui.cartelSub = Theme.text("", Theme.font.label, C.muted, {
		Parent = cartel,
		Position = UDim2.fromScale(0.05, 0.42),
		Size = UDim2.fromScale(0.9, 0.2),
		ZIndex = 9,
	})
	ui.cartelValue = Theme.text("", Theme.font.number, C.bordeaux, {
		Parent = cartel,
		Position = UDim2.fromScale(0.05, 0.64),
		Size = UDim2.fromScale(0.9, 0.3),
		ZIndex = 9,
	})
	ui.flash = make("Frame", {
		Parent = root,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.goldLight,
		BackgroundTransparency = 1,
		ZIndex = 7,
	})

	bindInput()
	task.spawn(flushLoop)
end

-- --- Ce que dit le serveur ----------------------------------------------------------------

function Easel.setVisible(v: boolean)
	ui.root.Visible = v
	if not v then
		ui.cursor.Visible = false
	end
end

function Easel.setHand(h: { { [string]: any } })
	hand = h
	local ok = false
	for _, t in hand do
		if t.id == tool and t.owned then
			ok = true
		end
	end
	if not ok then
		tool = "chiffon"
	end
	renderTray()
end

local currentSeed = -1

-- Une nouvelle toile arrive sur le chevalet (ou l'état complet est renvoyé).
function Easel.show(e: { [string]: any })
	local lot = e.lot
	local fresh = lot.artSeed ~= currentSeed
	currentSeed = lot.artSeed
	layers = lot.layers
	layer = table.clone(e.layer)
	pass = table.clone(e.pass)
	revealed = e.revealed
	local art: string = e.art or ""
	local p = if art ~= "" then Paintings.byId[art] else nil
	if p and p.image ~= "" then
		ui.art.Image = p.image
		ui.artNote.Text = ""
	else
		ui.art.Image = ""
		ui.art.BackgroundColor3 = if p
			then Color3.fromRGB(p.tint[1], p.tint[2], p.tint[3])
			else Color3.fromHSV((lot.artSeed % 360) / 360, 0.3, 0.7)
		ui.artNote.Text = if p then p.title else ""
	end
	if fresh then
		buildNoise(lot.artSeed)
		ui.cartel.Position = UDim2.fromScale(0.5, 1.2)
		-- La toile arrive sur le chevalet.
		ui.frame.Position = UDim2.fromScale(0.5, -0.4)
		TweenService:Create(ui.frame, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.38),
		}):Play()
	end
	redrawAll()
	ui.share.Text = string.format("%d %%", math.floor(e.clean / NCELLS * 100))
	updateHint()
	if revealed then
		Easel.showCartel(e, false)
	end
end

-- Le serveur confirme l'avancement des cases : il a toujours raison sur la prédiction.
function Easel.onScrubbed(ev: { [string]: any })
	local changed = ev.changed
	for k = 1, #changed, 3 do
		local c = changed[k]
		layer[c] = changed[k + 1]
		pass[c] = changed[k + 2]
		local x, y = (c - 1) % GW, (c - 1) // GW
		markDirty(x, y)
		if image == nil then
			paintGridCell(c)
		end
	end
	ui.share.Text = string.format("%d %%", math.floor(ev.share * 100))
	updateHint()
	if ev.value and revealed then
		ui.cartelValue.Text = Theme.francs(ev.value)
	end
end

function Easel.onWrongTool(ev: { [string]: any })
	Sfx.play("wrong_tool")
	if ev.best and ev.best ~= "" then
		shakeTool(ev.best)
	end
end

function Easel.onDamaged(_ev: { [string]: any })
	Sfx.play("damage")
	ui.flash.BackgroundColor3 = C.red
	ui.flash.BackgroundTransparency = 0.7
	TweenService:Create(ui.flash, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
end

local function countUp(label: TextLabel, to: number, seconds: number)
	local v = Instance.new("NumberValue")
	v.Value = 0
	v.Changed:Connect(function(x)
		label.Text = Theme.francs(x)
	end)
	local tw = TweenService:Create(
		v,
		TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Value = to }
	)
	tw.Completed:Connect(function()
		label.Text = Theme.francs(to)
		v:Destroy()
		Sfx.play("stamp")
	end)
	tw:Play()
end

-- Le cartel : titre, peintre, valeur. `animate` = la révélation se joue maintenant.
function Easel.showCartel(e: { [string]: any }, animate: boolean)
	local tier = e.tier or 0
	local pid = e.pid or e.art
	local p = if pid and pid ~= "" then Paintings.byId[pid] else nil
	if tier == 2 and p then
		ui.cartelTitle.Text = p.title
		ui.cartelSub.Text = string.format("%s, %d", p.artist, p.year)
	elseif tier == 1 then
		ui.cartelTitle.Text = "Une belle toile"
		ui.cartelSub.Text = "Attribuée à " .. tostring(e.minor)
	else
		ui.cartelTitle.Text = "Une croûte"
		ui.cartelSub.Text = "Anonyme, sans intérêt. Ça se vend quand même."
	end
	ui.cartel.BackgroundColor3 = if tier == 2 then C.goldLight else C.cream
	local target = UDim2.fromScale(0.5, 0.62)
	if not animate then
		ui.cartel.Position = target
		ui.cartelValue.Text = Theme.francs(e.value or 0)
		return
	end
	revealed = true
	Sfx.play(({ [0] = "reveal_croute", [1] = "reveal_belle", [2] = "reveal_chef" })[tier] or "reveal_croute")
	-- La lumière se lève sur la toile.
	ui.flash.BackgroundColor3 = if tier == 2 then C.goldLight else C.cream
	ui.flash.BackgroundTransparency = if tier == 2 then 0.2 else 0.6
	TweenService
		:Create(ui.flash, TweenInfo.new(if tier == 2 then 1.2 else 0.5), { BackgroundTransparency = 1 })
		:Play()
	local base = UDim2.fromScale(0.86, 0.64)
	ui.frame.Size = UDim2.fromScale(0.86 * 1.06, 0.64 * 1.06)
	TweenService:Create(ui.frame, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Size = base }):Play()
	if tier == 2 then
		-- Poussière d'or.
		for _ = 1, 24 do
			local f = make("Frame", {
				Parent = ui.canvas,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(math.random(4, 9), math.random(4, 9)),
				BackgroundColor3 = C.goldLight,
				Rotation = math.random(0, 90),
				ZIndex = 6,
			})
			local a = math.random() * math.pi * 2
			local d = 0.25 + math.random() * 0.35
			local tw =
				TweenService:Create(f, TweenInfo.new(0.9 + math.random() * 0.6, Enum.EasingStyle.Quad), {
					Position = UDim2.fromScale(0.5 + math.cos(a) * d, 0.5 + math.sin(a) * d * 0.8),
					BackgroundTransparency = 1,
					Rotation = math.random(90, 360),
				})
			tw.Completed:Connect(function()
				f:Destroy()
			end)
			tw:Play()
		end
	end
	task.delay(if tier == 2 then 0.6 else 0.25, function()
		ui.cartelValue.Text = Theme.francs(0)
		TweenService:Create(ui.cartel, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Position = target })
			:Play()
		task.delay(0.35, function()
			countUp(ui.cartelValue, e.value or 0, if tier == 2 then 1.6 else 0.8)
		end)
	end)
end

function Easel.toolHeld(): string
	return tool
end

return Easel
