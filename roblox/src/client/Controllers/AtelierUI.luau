--!strict
-- L'écran de l'atelier. Il ne décide de rien : il montre l'état envoyé par le serveur et lui
-- envoie des demandes (acheter, frotter, vendre…). Version de travail de la semaine 1 :
-- tout fonctionne, la direction artistique (Paris 1958) vient en semaine 3.
--
-- Gabarit : colonne gauche (argent, revenu, Vautrin, lieux), barre haute (outils), centre
-- (l'étal ou le chevalet), colonne droite (la galerie), boutons d'action en bas.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared.Rules.Balance)
local Paintings = require(Shared.Content.Paintings)
local Net = require(Shared.Net)

local AtelierUI = {}

-- Palette : bordeaux, crème, noir, or ; bleu pour avancer, rouge pour refuser.
local C = {
	ink = Color3.fromRGB(21, 17, 15),
	panel = Color3.fromRGB(38, 28, 26),
	bordeaux = Color3.fromRGB(107, 30, 42),
	cream = Color3.fromRGB(242, 230, 207),
	gold = Color3.fromRGB(201, 162, 74),
	blue = Color3.fromRGB(46, 90, 136),
	red = Color3.fromRGB(158, 43, 37),
	muted = Color3.fromRGB(160, 145, 125),
	dust = Color3.fromRGB(112, 96, 76),
	varnish = Color3.fromRGB(160, 118, 40),
	overpaint = Color3.fromRGB(78, 86, 66),
}
local TITLE = Enum.Font.Garamond
local BODY = Enum.Font.GothamMedium

local TIER_NAMES = { [0] = "Une croûte", [1] = "Une belle toile", [2] = "Un chef-d'œuvre !" }
local REASONS: { [string]: string } = {
	pas_assez_d_argent = "Pas assez d'argent.",
	chevalet_occupe = "Finis d'abord la toile du chevalet.",
	il_faut_un_outil = "Il te faut le scalpel pour gratter ce repeint.",
	mur_plein = "Ton mur est plein. Revends une toile de ta galerie.",
	trop_tot = "Le marchand déballe… patiente un peu.",
	deja_la = "Tu l'as déjà.",
}

-- --- Petits outils d'interface ------------------------------------------------------------

local function make(class: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function label(text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	return make("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		Font = font or BODY,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, size + 6),
	})
end

local function button(text: string, color: Color3, onClick: () -> ()): TextButton
	local b: TextButton = make("TextButton", {
		Text = text,
		TextSize = 18,
		Font = BODY,
		TextColor3 = C.cream,
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Size = UDim2.new(1, 0, 0, 44),
	}, { corner(8) })
	b.Activated:Connect(function()
		onClick()
	end)
	return b
end

local function francs(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", "")) .. " F"
end

local function vlist(parent: Instance, pad: number)
	make("UIListLayout", {
		Parent = parent,
		Padding = UDim.new(0, pad),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
end

local function send(action: { [string]: any })
	Net.action():FireServer(action)
end

-- Couleur d'attente d'une toile sans image : tirée de sa graine, toujours la même.
local function placeholderColor(seed: number): Color3
	local h = (seed % 360) / 360
	return Color3.fromHSV(h, 0.35, 0.75)
end

-- --- État ---------------------------------------------------------------------------------

local view: { [string]: any } = {}
local ui: { [string]: any } = {}

-- --- Construction de l'écran --------------------------------------------------------------

local function buildLeft(root: Instance)
	local col = make("Frame", {
		Parent = root,
		BackgroundColor3 = C.panel,
		Size = UDim2.new(0.2, 0, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
	}, {
		corner(10),
		make(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }
		),
	})
	vlist(col, 6)

	ui.money = label("", 30, C.gold, TITLE)
	ui.money.Parent = col
	ui.income = label("", 14, C.muted)
	ui.income.Parent = col

	local v = make("Frame", { Parent = col, BackgroundColor3 = C.bordeaux, Size = UDim2.new(1, 0, 0, 150) }, {
		corner(8),
		make(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }
		),
	})
	vlist(v, 4)
	label("VAUTRIN", 16, C.cream, TITLE).Parent = v
	ui.debtAmount = label("", 22, C.cream, TITLE)
	ui.debtAmount.Parent = v
	ui.debtClock = label("", 14, C.cream)
	ui.debtClock.Parent = v
	ui.payButton = button("Payer d'avance", C.ink, function()
		send({ type = "pay_vautrin" })
	end)
	ui.payButton.Parent = v

	label("OÙ CHINER", 14, C.muted, BODY).Parent = col
	ui.places = {}
	for i, place in Balance.PLACES do
		local b = button(place.name, C.ink, function()
			send({ type = "choose_place", i = i })
		end)
		b.TextSize = 15
		b.Parent = col
		ui.places[i] = b
	end
end

local function buildTop(root: Instance)
	local bar = make("Frame", {
		Parent = root,
		BackgroundTransparency = 1,
		Size = UDim2.new(0.56, 0, 0, 52),
		Position = UDim2.new(0.22, 0, 0, 8),
	})
	make("UIListLayout", {
		Parent = bar,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	ui.tools = {}
	for _, tool in Balance.TOOLS do
		local b = button("", C.panel, function()
			send({ type = "buy_tool", id = tool.id })
		end)
		b.Size = UDim2.new(0.25, -5, 1, 0)
		b.TextSize = 14
		b.TextWrapped = true
		b.Parent = bar
		ui.tools[tool.id] = b
	end
end

local function buildRight(root: Instance)
	local col = make("Frame", {
		Parent = root,
		BackgroundColor3 = C.panel,
		Size = UDim2.new(0.2, 0, 1, -16),
		Position = UDim2.new(0.8, -8, 0, 8),
	}, {
		corner(10),
		make(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }
		),
	})
	vlist(col, 6)
	ui.wallTitle = label("MA GALERIE", 16, C.gold, TITLE)
	ui.wallTitle.Parent = col
	ui.wall = make("ScrollingFrame", {
		Parent = col,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -40),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
	})
	vlist(ui.wall, 6)
end

local function buildCenter(root: Instance)
	local center = make("Frame", {
		Parent = root,
		BackgroundTransparency = 1,
		Size = UDim2.new(0.56, 0, 1, -140),
		Position = UDim2.new(0.22, 0, 0, 68),
	})
	ui.center = center

	-- L'étal : trois toiles encrassées.
	ui.etal = make("Frame", { Parent = center, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	make("UIListLayout", {
		Parent = ui.etal,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})

	-- Le chevalet : la toile et sa grille de crasse.
	ui.easel = make(
		"Frame",
		{ Parent = center, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }
	)
	local canvas = make("Frame", {
		Parent = ui.easel,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromScale(0.9, 0.9),
		BackgroundColor3 = C.ink,
		ClipsDescendants = true,
		Active = true,
	}, {
		make("UIAspectRatioConstraint", { AspectRatio = Balance.GRID_W / Balance.GRID_H }),
		make("UIStroke", { Color = C.gold, Thickness = 6 }),
	})
	ui.canvas = canvas
	ui.art = make("ImageLabel", {
		Parent = canvas,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.muted,
		ScaleType = Enum.ScaleType.Crop,
	})
	ui.artNote = make("TextLabel", {
		Parent = canvas,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		TextColor3 = C.ink,
		TextTransparency = 0.6,
		Font = TITLE,
		TextScaled = true,
		Text = "",
	})
	ui.cells = {}
	for y = 0, Balance.GRID_H - 1 do
		for x = 0, Balance.GRID_W - 1 do
			ui.cells[y * Balance.GRID_W + x + 1] = make("Frame", {
				Parent = canvas,
				BorderSizePixel = 0,
				Size = UDim2.new(1 / Balance.GRID_W, 1, 1 / Balance.GRID_H, 1),
				Position = UDim2.fromScale(x / Balance.GRID_W, y / Balance.GRID_H),
				BackgroundColor3 = C.dust,
			})
		end
	end
	ui.progress = label("", 16, C.cream)
	ui.progress.Position = UDim2.new(0, 0, 1, -22)
	ui.progress.Parent = ui.easel
end

local function buildBottom(root: Instance)
	ui.blue = button("", C.blue, function() end)
	ui.blue.Size = UDim2.new(0.27, 0, 0, 56)
	ui.blue.Position = UDim2.new(0.22, 0, 1, -68)
	ui.blue.TextSize = 20
	ui.blue.Parent = root
	ui.red = button("", C.red, function() end)
	ui.red.Size = UDim2.new(0.27, 0, 0, 56)
	ui.red.Position = UDim2.new(0.51, 0, 1, -68)
	ui.red.TextSize = 20
	ui.red.Parent = root
	ui.blueAction = nil :: (() -> ())?
	ui.redAction = nil :: (() -> ())?
	ui.blue.Activated:Connect(function()
		local fn = ui.blueAction :: (() -> ())?
		if fn then
			fn()
		end
	end)
	ui.red.Activated:Connect(function()
		local fn = ui.redAction :: (() -> ())?
		if fn then
			fn()
		end
	end)

	ui.toast = make("TextLabel", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.new(0.5, 0, 0, 44),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.1,
		TextColor3 = C.cream,
		Font = BODY,
		TextSize = 18,
		TextWrapped = true,
		Visible = false,
		ZIndex = 10,
	}, { corner(8) })
end

-- --- Affichage ----------------------------------------------------------------------------

local toastToken = 0
local function toast(text: string, color: Color3?)
	toastToken += 1
	local my = toastToken
	ui.toast.Text = text
	ui.toast.BackgroundColor3 = color or C.ink
	ui.toast.Visible = true
	task.delay(2.6, function()
		if toastToken == my then
			ui.toast.Visible = false
		end
	end)
end

local function setButtons(blueText: string?, blueFn: (() -> ())?, redText: string?, redFn: (() -> ())?)
	ui.blue.Visible = blueText ~= nil
	ui.blue.Text = blueText or ""
	ui.blueAction = blueFn
	ui.red.Visible = redText ~= nil
	ui.red.Text = redText or ""
	ui.redAction = redFn
end

local function layerColor(k: number): (Color3, number)
	if k == 1 then
		return C.dust, 0.05
	elseif k == 2 then
		return C.varnish, 0.3
	end
	return C.overpaint, 0
end

local function paintCell(i: number, done: number, layers: number)
	local cell = ui.cells[i]
	if done >= layers then
		cell.BackgroundTransparency = 1
		return
	end
	-- La crasse visible est la couche du dessus qui reste : n° done + 1.
	local color, transparency = layerColor(done + 1)
	cell.BackgroundColor3 = color
	cell.BackgroundTransparency = transparency
end

local function renderEtal()
	for _, child in ui.etal:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, lot in view.etal or {} do
		local card = make("Frame", {
			Parent = ui.etal,
			BackgroundColor3 = C.panel,
			Size = UDim2.new(0.31, 0, 0.92, 0),
		}, {
			corner(10),
			make("UIPadding", {
				PaddingTop = UDim.new(0, 10),
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
			}),
		})
		vlist(card, 6)
		make("Frame", {
			Parent = card,
			BackgroundColor3 = placeholderColor(lot.artSeed),
			Size = UDim2.new(1, 0, 0.42, 0),
		}, {
			corner(4),
			make("UIStroke", {
				Color = if lot.frame == "nu" then C.ink else C.gold,
				Thickness = if lot.frame == "baroque" then 6 else 3,
			}),
			make(
				"Frame",
				{ BackgroundColor3 = C.dust, BackgroundTransparency = 0.15, Size = UDim2.fromScale(1, 1) }
			),
		})
		label("Cadre " .. lot.frame, 14, C.muted).Parent = card
		label(lot.prov, 16, C.cream, TITLE).Parent = card
		local layers = {}
		for k = 1, lot.layers do
			table.insert(layers, Balance.LAYERS[k].name)
		end
		label(table.concat(layers, " + "), 13, C.muted).Parent = card
		if lot.est then
			label("Estimation " .. francs(lot.est[1]) .. " – " .. francs(lot.est[2]), 13, C.gold).Parent =
				card
		end
		local canBuy = lot.missingTool == "" and (view.money or 0) >= lot.price
		local b = button(
			if lot.missingTool ~= "" then "Il faut le scalpel" else "Acheter " .. francs(lot.price),
			if canBuy then C.blue else C.ink,
			function()
				send({ type = "buy_lot", i = i })
			end
		)
		b.Parent = card
	end
end

local function renderEasel()
	local e = view.easel
	if e == nil then
		return
	end
	local p = if e.art ~= "" then Paintings.byId[e.art] else nil
	if p and p.image ~= "" then
		ui.art.Image = p.image
		ui.art.BackgroundColor3 = C.ink
		ui.artNote.Text = ""
	else
		ui.art.Image = ""
		ui.art.BackgroundColor3 = if p
			then Color3.fromRGB(p.tint[1], p.tint[2], p.tint[3])
			else placeholderColor(e.lot.artSeed)
		ui.artNote.Text = if p then p.title else ""
	end
	for i = 1, #ui.cells do
		paintCell(i, e.layer[i] or 0, e.lot.layers)
	end
	local share = e.clean / #ui.cells
	ui.progress.Text = string.format("Propre à %d %%", math.floor(share * 100))
end

local function revealTitle(e: { [string]: any }): string
	if e.tier == 2 then
		local p = Paintings.byId[e.pid or e.art]
		return if p then string.format("%s — %s (%d)", p.title, p.artist, p.year) else TIER_NAMES[2]
	elseif e.tier == 1 then
		return "Une belle toile de " .. tostring(e.minor)
	end
	return TIER_NAMES[0]
end

local function render()
	ui.money.Text = francs(view.money or 0)
	ui.income.Text = if (view.income or 0) > 0
		then string.format("Ta galerie rapporte %s / min", francs(view.income * 60))
		else "Accroche des toiles pour gagner en continu."

	local d = view.debt
	if d then
		if d.free then
			ui.debtAmount.Text = "Tu ne lui dois plus rien."
			ui.debtClock.Text = ""
			ui.payButton.Visible = false
		else
			ui.debtAmount.Text = "Te réclame " .. francs(d.amount)
			ui.debtClock.Text = if d.started
				then string.format("Passe dans %d:%02d", math.floor(d.left / 60), math.floor(d.left % 60))
				else "Il viendra après ta première vente."
			ui.payButton.Visible = d.started
		end
	end

	for i, b in ui.places do
		local place = Balance.PLACES[i]
		local open = view.unlocked and view.unlocked[i]
		b.Text = if open then place.name else place.name .. " — " .. francs(place.unlock)
		b.BackgroundColor3 = if view.place == i then C.bordeaux else C.ink
	end
	for _, tool in Balance.TOOLS do
		local b = ui.tools[tool.id]
		local has = view.tools and view.tools[tool.id]
		b.Text = if has then tool.name .. " ✓" else tool.name .. "\n" .. francs(tool.price)
		b.BackgroundColor3 = if has then C.bordeaux else C.panel
	end

	ui.wallTitle.Text = string.format("MA GALERIE %d/%d", #(view.wall or {}), view.wallSlots or 0)
	for _, child in ui.wall:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, f in view.wall or {} do
		local row = make(
			"Frame",
			{ Parent = ui.wall, BackgroundColor3 = C.ink, Size = UDim2.new(1, 0, 0, 74) },
			{ corner(6) }
		)
		local t = label(revealTitle(f), 13, C.cream, TITLE)
		t.Size = UDim2.new(1, -8, 0, 34)
		t.Position = UDim2.new(0, 4, 0, 2)
		t.Parent = row
		local b = button("Revendre " .. francs(f.val * Balance.DEALER_SHARE), C.panel, function()
			send({ type = "unhang", i = i })
		end)
		b.Size = UDim2.new(1, -8, 0, 32)
		b.Position = UDim2.new(0, 4, 0, 38)
		b.TextSize = 13
		b.Parent = row
	end

	local e = view.easel
	ui.etal.Visible = e == nil
	ui.easel.Visible = e ~= nil
	if e == nil then
		renderEtal()
		setButtons("Nouvel étal", function()
			send({ type = "refresh_etal" })
		end, nil, nil)
	else
		renderEasel()
		if e.revealed then
			setButtons(
				"Vendre " .. francs(e.dealer),
				function()
					send({ type = "sell" })
				end,
				"Accrocher au mur",
				function()
					send({ type = "hang" })
				end
			)
		else
			setButtons(nil, nil, nil, nil)
		end
	end
end

-- --- Frotter ------------------------------------------------------------------------------

local scrubbing = false
local pending: { [number]: boolean } = {}
local pendingCount = 0

-- `pos` vient d'un InputObject, qui ne compte pas la barre du haut de Roblox ; l'écran, lui,
-- l'ignore (IgnoreGuiInset) : on la rajoute.
local function cellsUnder(pos: Vector2): { number }
	local canvas: Frame = ui.canvas
	pos += GuiService:GetGuiInset()
	local rel = (pos - canvas.AbsolutePosition) / canvas.AbsoluteSize
	if rel.X < 0 or rel.Y < 0 or rel.X >= 1 or rel.Y >= 1 then
		return {}
	end
	local cx, cy = rel.X * Balance.GRID_W, rel.Y * Balance.GRID_H
	local r = (view.brush or Balance.BRUSH_RADIUS[1]) :: number
	local out = {}
	for y = math.max(0, math.floor(cy - r)), math.min(Balance.GRID_H - 1, math.floor(cy + r)) do
		for x = math.max(0, math.floor(cx - r)), math.min(Balance.GRID_W - 1, math.floor(cx + r)) do
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			if dx * dx + dy * dy <= r * r then
				table.insert(out, y * Balance.GRID_W + x + 1)
			end
		end
	end
	return out
end

local function addStroke(pos: Vector2)
	for _, c in cellsUnder(pos) do
		if not pending[c] then
			pending[c] = true
			pendingCount += 1
		end
	end
end

-- Envoie les cases frottées par paquets, dix fois par seconde au plus.
local function flushLoop()
	while true do
		task.wait(0.1)
		if pendingCount > 0 then
			local batch = {}
			for c in pending do
				table.insert(batch, c)
				if #batch >= 60 then
					break
				end
			end
			for _, c in batch do
				pending[c] = nil
			end
			pendingCount -= #batch
			send({ type = "scrub", cells = batch })
		end
	end
end

local function bindScrub()
	local canvas: Frame = ui.canvas
	canvas.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			scrubbing = true
			addStroke(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not scrubbing or not ui.easel.Visible then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			addStroke(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			scrubbing = false
		end
	end)
end

-- --- Événements du serveur ----------------------------------------------------------------

local function pulse(inst: GuiObject)
	local base = inst.Size
	inst.Size = UDim2.new(base.X.Scale * 1.04, base.X.Offset, base.Y.Scale * 1.04, base.Y.Offset)
	TweenService:Create(inst, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = base }):Play()
end

local function onEvent(e: { [string]: any })
	local t = e.type
	if t == "rejected" then
		local msg = REASONS[e.reason]
		if msg then
			toast(msg, C.red)
		end
	elseif t == "scrubbed" then
		local easel = view.easel
		if easel then
			local changed = e.changed
			for k = 1, #changed, 2 do
				local c, layer = changed[k], changed[k + 1]
				easel.layer[c] = layer
				if layer >= easel.lot.layers then
					easel.clean += 1
				end
				paintCell(c, layer, easel.lot.layers)
			end
			ui.progress.Text = string.format("Propre à %d %%", math.floor(e.share * 100))
		end
	elseif t == "revealed" then
		toast(revealTitle(e) .. " — " .. francs(e.value), if e.tier == 2 then C.gold else C.bordeaux)
		pulse(ui.canvas)
	elseif t == "damaged" then
		toast("Attention : le solvant abîme la peinture (−" .. e.dmg .. " %)", C.red)
	elseif t == "sold" then
		toast("Vendu " .. francs(e.price), C.blue)
	elseif t == "hung" then
		toast("Accrochée dans ta galerie", C.bordeaux)
	elseif t == "vautrin_arrives" then
		toast("Vautrin a appris que tu vends. Il veut " .. francs(e.amount) .. ".", C.bordeaux)
	elseif t == "vautrin_near" then
		toast("Vautrin arrive dans " .. math.floor(e.left) .. " s…", C.bordeaux)
	elseif t == "vautrin_paid" then
		toast("Vautrin empoche " .. francs(e.amount) .. ".", C.bordeaux)
	elseif t == "vautrin_seizes" then
		toast("Vautrin décroche « " .. revealTitle(e.item) .. " ».", C.red)
	elseif t == "vautrin_takes" then
		toast("Vautrin vide tes poches et reviendra vite.", C.red)
	elseif t == "free" then
		toast("Tu as remboursé Vautrin. Tu es libre !", C.gold)
	elseif t == "offline_income" then
		toast("Pendant ton absence, ta galerie a rapporté " .. francs(e.gain) .. ".", C.gold)
	elseif t == "money" then
		view.money = e.money
		ui.money.Text = francs(e.money)
	elseif t == "tool_bought" then
		toast("Nouvel outil !", C.blue)
	elseif t == "place_unlocked" then
		toast("Nouveau lieu ouvert : " .. Balance.PLACES[e.i].name, C.gold)
	end
end

local function onUpdate(events: { { [string]: any } }, state: { [string]: any }?)
	if state then
		view = state
	end
	for _, e in events do
		onEvent(e)
	end
	if state then
		render()
	elseif view.debt and view.debt.started and not view.debt.free then
		-- Entre deux états complets, l'horloge avance d'elle-même à l'écran.
		for _, e in events do
			if e.type == "money" then
				view.debt.left = math.max(0, view.debt.left - 1)
				ui.debtClock.Text = string.format(
					"Passe dans %d:%02d",
					math.floor(view.debt.left / 60),
					math.floor(view.debt.left % 60)
				)
			end
		end
	end
end

function AtelierUI.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = make("ScreenGui", {
		Name = "Atelier",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	make("Frame", { Parent = root, BackgroundColor3 = C.ink, Size = UDim2.fromScale(1, 1) })
	buildLeft(root)
	buildTop(root)
	buildCenter(root)
	buildRight(root)
	buildBottom(root)
	setButtons(nil, nil, nil, nil)
	ui.money.Text = "Chargement…"
	root.Parent = playerGui
	bindScrub()
	task.spawn(flushLoop)
	Net.update().OnClientEvent:Connect(onUpdate)
end

return AtelierUI
