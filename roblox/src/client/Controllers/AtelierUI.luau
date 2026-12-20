--!strict
-- L'écran de l'atelier, mis en scène comme une pièce et pas comme un tableau de bord : le billet
-- de Vautrin épinglé en haut à gauche, le carnet de comptes en haut à droite, au centre l'étal
-- ou le chevalet, les panneaux des lieux en bas à gauche, la galerie en bas à droite.
-- L'écran ne décide de rien : il envoie des demandes au serveur et rejoue ce qu'il répond.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared.Rules.Balance)
local Paintings = require(Shared.Content.Paintings)
local Net = require(Shared.Net)
local UI = script.Parent.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Sfx = require(UI:WaitForChild("Sfx"))
local Easel = require(UI:WaitForChild("Easel"))

local C = Theme.color
local F = Theme.font
local make = Theme.make
local francs = Theme.francs

local AtelierUI = {}

local REASONS: { [string]: string } = {
	pas_assez_d_argent = "Pas assez d'argent.",
	chevalet_occupe = "Finis d'abord la toile du chevalet.",
	il_faut_un_outil = "Ce repeint demande un scalpel.",
	mur_plein = "Ton mur est plein. Revends une toile de ta galerie.",
	trop_tot = "Le marchand déballe… patiente un peu.",
	deja_la = "Tu l'as déjà.",
	outil_absent = "Tu n'as pas encore cet outil.",
}

local view: { [string]: any } = {}
local ui: { [string]: any } = {}

local function send(action: { [string]: any })
	Net.action():FireServer(action)
end

-- --- Pièces de l'écran --------------------------------------------------------------------

-- Un morceau de papier légèrement de travers, comme posé à la main.
local function paper(parent: Instance, props: { [string]: any }): Frame
	local p = make("Frame", {
		Parent = parent,
		BackgroundColor3 = C.cream,
	}, {
		Theme.corner(3),
		Theme.stroke(C.ink, 1.5, 0.4),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.cream, C.paper) }),
	})
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function pushButton(parent: Instance, text: string, color: Color3, onClick: () -> ()): TextButton
	local b: TextButton = make("TextButton", {
		Parent = parent,
		Text = text,
		Font = F.title,
		TextScaled = true,
		TextColor3 = C.cream,
		BackgroundColor3 = color,
		AutoButtonColor = true,
	}, {
		Theme.corner(8),
		Theme.stroke(C.ink, 2),
		make("UIPadding", {
			PaddingTop = UDim.new(0.18, 0),
			PaddingBottom = UDim.new(0.18, 0),
			PaddingLeft = UDim.new(0.06, 0),
			PaddingRight = UDim.new(0.06, 0),
		}),
	})
	b.Activated:Connect(function()
		Sfx.play("click")
		onClick()
	end)
	return b
end

local function buildDecor(playerGui: Instance)
	local decor = make("ScreenGui", {
		Name = "Decor",
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 0,
		ResetOnSpawn = false,
	})
	-- Le mur, éclairé par la verrière d'en haut.
	make("Frame", { Parent = decor, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.wall }, {
		make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, C.wallLight),
				ColorSequenceKeypoint.new(0.55, C.wall),
				ColorSequenceKeypoint.new(1, C.ink),
			}),
		}),
	})
	-- Le rayon de lumière de la verrière.
	make("Frame", {
		Parent = decor,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, -0.1),
		Size = UDim2.fromScale(0.55, 1.1),
		Rotation = -8,
		BackgroundColor3 = C.goldLight,
		BackgroundTransparency = 0.82,
	}, {
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	-- Le plancher.
	make("Frame", {
		Parent = decor,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.14),
		BackgroundColor3 = C.woodDark,
	}, { make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.wood, C.ink) }) })
	decor.Parent = playerGui
end

local function buildVautrin(root: Instance)
	local note = paper(root, {
		Name = "Vautrin",
		Position = UDim2.fromScale(0.015, 0.03),
		Size = UDim2.fromScale(0.2, 0.2),
		Rotation = -4,
	})
	make("UIAspectRatioConstraint", { Parent = note, AspectRatio = 1.25 })
	-- L'épingle.
	make("Frame", {
		Parent = note,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.04),
		Size = UDim2.fromScale(0.07, 0.09),
		BackgroundColor3 = C.red,
		ZIndex = 3,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), Theme.stroke(C.ink, 1) })
	Theme.text("Vautrin", F.title, C.bordeaux, {
		Parent = note,
		Position = UDim2.fromScale(0.08, 0.1),
		Size = UDim2.fromScale(0.84, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	ui.debtText = Theme.text("", F.hand, C.ink, {
		Parent = note,
		Position = UDim2.fromScale(0.08, 0.32),
		Size = UDim2.fromScale(0.84, 0.38),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	ui.payButton = pushButton(note, "Payer maintenant", C.bordeaux, function()
		send({ type = "pay_vautrin" })
	end)
	ui.payButton.Position = UDim2.fromScale(0.08, 0.74)
	ui.payButton.Size = UDim2.fromScale(0.84, 0.2)
end

local function buildLedger(root: Instance)
	local ledger = paper(root, {
		Name = "Carnet",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(0.985, 0.03),
		Size = UDim2.fromScale(0.2, 0.13),
		Rotation = 2,
	})
	make("UIAspectRatioConstraint", { Parent = ledger, AspectRatio = 2.1 })
	Theme.text("Caisse", F.label, C.muted, {
		Parent = ledger,
		Position = UDim2.fromScale(0.07, 0.06),
		Size = UDim2.fromScale(0.5, 0.22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	ui.money = Theme.text("…", F.number, C.ink, {
		Parent = ledger,
		Position = UDim2.fromScale(0.07, 0.26),
		Size = UDim2.fromScale(0.86, 0.46),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	ui.income = Theme.text("", F.label, C.bordeaux, {
		Parent = ledger,
		Position = UDim2.fromScale(0.07, 0.74),
		Size = UDim2.fromScale(0.86, 0.2),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
end

local function buildPlaces(root: Instance)
	local box = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0.015, 0.97),
		Size = UDim2.fromScale(0.18, 0.3),
		BackgroundTransparency = 1,
	})
	make("UIListLayout", {
		Parent = box,
		Padding = UDim.new(0.04, 0),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	ui.places = {}
	for i, _ in Balance.PLACES do
		local b: TextButton = make("TextButton", {
			Parent = box,
			Text = "",
			LayoutOrder = i,
			Size = UDim2.fromScale(1, 0.28),
			BackgroundColor3 = C.wood,
			AutoButtonColor = true,
			Rotation = if i % 2 == 0 then 1.5 else -1.5,
		}, { Theme.corner(4), Theme.stroke(C.ink, 2) })
		local t = Theme.text("", F.title, C.cream, {
			Parent = b,
			Position = UDim2.fromScale(0.06, 0.08),
			Size = UDim2.fromScale(0.88, 0.84),
		})
		b.Activated:Connect(function()
			Sfx.play("click")
			send({ type = "choose_place", i = i })
		end)
		ui.places[i] = { button = b, label = t }
	end
end

local function buildGallery(root: Instance)
	ui.galleryButton = pushButton(root, "Ma galerie", C.bordeaux, function()
		ui.gallery.Visible = not ui.gallery.Visible
	end)
	ui.galleryButton.AnchorPoint = Vector2.new(1, 1)
	ui.galleryButton.Position = UDim2.fromScale(0.985, 0.97)
	ui.galleryButton.Size = UDim2.fromScale(0.17, 0.08)

	local panel = paper(root, {
		Name = "Galerie",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(0.985, 0.88),
		Size = UDim2.fromScale(0.3, 0.6),
		Visible = false,
		ZIndex = 10,
		Active = true,
	})
	Theme.text("Ma galerie", F.title, C.bordeaux, {
		Parent = panel,
		Position = UDim2.fromScale(0.05, 0.02),
		Size = UDim2.fromScale(0.9, 0.08),
		ZIndex = 11,
	})
	ui.galleryList = make("ScrollingFrame", {
		Parent = panel,
		Position = UDim2.fromScale(0.04, 0.12),
		Size = UDim2.fromScale(0.92, 0.85),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.muted,
		ZIndex = 11,
	})
	make(
		"UIListLayout",
		{ Parent = ui.galleryList, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }
	)
	ui.gallery = panel
end

local function buildEtal(root: Instance)
	local etal = make("Frame", {
		Parent = root,
		Name = "Etal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.56, 0.6),
		BackgroundTransparency = 1,
	})
	make("UIListLayout", {
		Parent = etal,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0.03, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	ui.etal = etal
	local placeTitle = Theme.text("", F.title, C.cream, {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.05),
		Size = UDim2.fromScale(0.5, 0.08),
	})
	local placeSub = Theme.text("", F.label, C.goldLight, {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.13),
		Size = UDim2.fromScale(0.5, 0.035),
	})
	ui.placeTitle, ui.placeSub = placeTitle, placeSub
	-- Chez le quincaillier : les améliorations qui ne se tiennent pas en main.
	local shop = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.86),
		Size = UDim2.fromScale(0.4, 0.065),
		BackgroundTransparency = 1,
	})
	make("UIListLayout", {
		Parent = shop,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.04, 0),
	})
	ui.upgrades = {}
	for _, id in { "eponge", "loupe" } do
		local b = pushButton(shop, "", C.woodDark, function()
			send({ type = "buy_tool", id = id })
		end)
		b.Size = UDim2.fromScale(0.48, 1)
		b.Font = F.label
		ui.upgrades[id] = b
	end
	ui.etalScreen = { etal, placeTitle, placeSub, shop }
end

local function buildActions(root: Instance)
	ui.blue = pushButton(root, "", C.blue, function()
		local fn = ui.blueAction :: (() -> ())?
		if fn then
			fn()
		end
	end)
	ui.blue.AnchorPoint = Vector2.new(1, 1)
	ui.blue.Position = UDim2.fromScale(0.49, 0.975)
	ui.blue.Size = UDim2.fromScale(0.2, 0.08)
	ui.gold = pushButton(root, "", C.gold, function()
		local fn = ui.goldAction :: (() -> ())?
		if fn then
			fn()
		end
	end)
	ui.gold.AnchorPoint = Vector2.new(0, 1)
	ui.gold.Position = UDim2.fromScale(0.51, 0.975)
	ui.gold.Size = UDim2.fromScale(0.2, 0.08)
	ui.gold.TextColor3 = C.ink

	ui.toast = paper(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.012),
		Size = UDim2.fromScale(0.42, 0.06),
		Visible = false,
		ZIndex = 20,
	})
	ui.toastText = Theme.text("", F.label, C.ink, {
		Parent = ui.toast,
		Position = UDim2.fromScale(0.04, 0.12),
		Size = UDim2.fromScale(0.92, 0.76),
		ZIndex = 21,
	})
end

-- --- Affichage ----------------------------------------------------------------------------

local toastToken = 0
local function toast(text: string, color: Color3?)
	toastToken += 1
	local my = toastToken
	ui.toastText.Text = text
	ui.toastText.TextColor3 = color or C.ink
	ui.toast.Visible = true
	ui.toast.Position = UDim2.fromScale(0.5, -0.08)
	TweenService:Create(ui.toast, TweenInfo.new(0.3, Enum.EasingStyle.Back), {
		Position = UDim2.fromScale(0.5, 0.012),
	}):Play()
	task.delay(2.8, function()
		if toastToken == my then
			ui.toast.Visible = false
		end
	end)
end

local function setActions(blueText: string?, blueFn: (() -> ())?, goldText: string?, goldFn: (() -> ())?)
	ui.blue.Visible = blueText ~= nil
	ui.blue.Text = blueText or ""
	ui.blueAction = blueFn
	ui.gold.Visible = goldText ~= nil
	ui.gold.Text = goldText or ""
	ui.goldAction = goldFn
end

local function titleOf(f: { [string]: any }): string
	if f.tier == 2 then
		local p = Paintings.byId[f.pid]
		return if p then p.title .. " — " .. p.artist else "Un chef-d'œuvre"
	elseif f.tier == 1 then
		return "Une belle toile de " .. tostring(f.minor)
	end
	return "Une croûte"
end

local function dealerOf(value: number): number
	local p = math.floor(value * Balance.DEALER_SHARE + 0.5)
	return if view.perks and view.perks.x2 then p * 2 else p
end

local function renderMoney()
	ui.money.Text = francs(view.money or 0)
	local inc = view.income or 0
	ui.income.Text = if inc > 0 then "+" .. francs(inc * 60) .. " / min" else ""
end

local function renderDebt()
	local d = view.debt
	if d == nil then
		return
	end
	if d.free then
		ui.debtText.Text = "Quittance. Tu ne me dois plus rien… pour l'instant."
		ui.payButton.Visible = false
	elseif not d.started then
		ui.debtText.Text = "Je repasserai quand tu auras vendu quelque chose."
		ui.payButton.Visible = false
	else
		ui.debtText.Text = string.format(
			"Je passe dans %d:%02d.\nPrépare %s.",
			math.floor(d.left / 60),
			math.floor(d.left % 60),
			francs(d.amount)
		)
		ui.payButton.Visible = true
	end
end

local function renderEtal()
	for _, child in ui.etal:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, lot in view.etal or {} do
		-- Une étiquette de lot attachée à une toile encrassée.
		local card = make("Frame", {
			Parent = ui.etal,
			LayoutOrder = i,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.3, 1),
		})
		local canvas = make("Frame", {
			Parent = card,
			Size = UDim2.fromScale(1, 0.5),
			BackgroundColor3 = Color3.fromHSV((lot.artSeed % 360) / 360, 0.3, 0.6),
		}, {
			Theme.stroke(
				if lot.frame == "nu" then C.ink else C.gold,
				if lot.frame == "baroque" then 7 else 4
			),
		})
		make("Frame", {
			Parent = canvas,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if lot.layers >= 3
				then C.overpaint
				elseif lot.layers == 2 then C.varnish
				else C.dust,
			BackgroundTransparency = 0.12,
		}, {
			make("UIGradient", {
				Rotation = (lot.artSeed % 90) - 45,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.1),
					NumberSequenceKeypoint.new(0.6, 0.25),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
		local tag = paper(card, {
			Position = UDim2.fromScale(0.04, 0.54),
			Size = UDim2.fromScale(0.92, 0.46),
			Rotation = (i - 2) * 2,
		})
		Theme.text(string.format("Lot n° %d", 100 + (lot.artSeed % 900)), F.label, C.muted, {
			Parent = tag,
			Position = UDim2.fromScale(0.06, 0.04),
			Size = UDim2.fromScale(0.88, 0.13),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		Theme.text(lot.prov, F.title, C.ink, {
			Parent = tag,
			Position = UDim2.fromScale(0.06, 0.17),
			Size = UDim2.fromScale(0.88, 0.17),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local dirt = {}
		for k = 1, lot.layers do
			table.insert(dirt, Balance.LAYERS[k].name:lower())
		end
		local details = "Cadre " .. lot.frame .. " · " .. table.concat(dirt, ", ")
		if lot.est then
			details ..= "\nEstimé " .. francs(lot.est[1]) .. " – " .. francs(lot.est[2])
		end
		Theme.text(details, F.label, C.ink, {
			Parent = tag,
			Position = UDim2.fromScale(0.06, 0.36),
			Size = UDim2.fromScale(0.88, 0.26),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local canBuy = lot.missingTool == "" and (view.money or 0) >= lot.price
		local b = pushButton(
			tag,
			if lot.missingTool ~= "" then "Il faut le scalpel" else "Acheter " .. francs(lot.price),
			if canBuy then C.blue else C.muted,
			function()
				send({ type = "buy_lot", i = i })
			end
		)
		b.Position = UDim2.fromScale(0.06, 0.66)
		b.Size = UDim2.fromScale(0.88, 0.28)
	end
end

local function renderGallery()
	ui.galleryButton.Text = string.format("Ma galerie  %d/%d", #(view.wall or {}), view.wallSlots or 0)
	for _, child in ui.galleryList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, f in view.wall or {} do
		local row = make("Frame", {
			Parent = ui.galleryList,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 64),
			BackgroundTransparency = 1,
			ZIndex = 12,
		})
		Theme.text(titleOf(f), F.title, C.ink, {
			Parent = row,
			Size = UDim2.fromScale(0.62, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 12,
		})
		local b = pushButton(row, "Revendre " .. francs(dealerOf(f.val)), C.woodDark, function()
			send({ type = "unhang", i = i })
		end)
		b.Position = UDim2.fromScale(0.64, 0.15)
		b.Size = UDim2.fromScale(0.36, 0.7)
		b.Font = F.label
		b.ZIndex = 12
	end
end

local function render()
	renderMoney()
	renderDebt()
	for i, p in ui.places do
		local place = Balance.PLACES[i]
		local open = view.unlocked and view.unlocked[i]
		p.label.Text = if open then place.name else place.name .. " · " .. francs(place.unlock)
		p.button.BackgroundColor3 = if view.place == i then C.bordeaux elseif open then C.wood else C.woodDark
	end
	for id, b in ui.upgrades do
		for _, t in Balance.TOOLS do
			if t.id == id then
				local has = view.tools and view.tools[id]
				b.Text = if has then t.name .. " ✓" else t.name .. " · " .. francs(t.price)
				b.BackgroundColor3 = if has then C.bordeaux else C.woodDark
			end
		end
	end
	renderGallery()
	Easel.setHand(view.hand or {})

	local e = view.easel
	for _, inst in ui.etalScreen do
		inst.Visible = e == nil
	end
	Easel.setVisible(e ~= nil)
	if e == nil then
		local place = Balance.PLACES[view.place or 1]
		ui.placeTitle.Text = place.name
		ui.placeSub.Text = place.sub
		renderEtal()
		setActions("Nouvel étal", function()
			send({ type = "refresh_etal" })
		end, nil, nil)
	else
		Easel.show(e)
		if e.revealed then
			setActions(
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
			setActions(nil, nil, nil, nil)
		end
	end
end

-- --- Événements du serveur ----------------------------------------------------------------

local function onEvent(e: { [string]: any })
	local t = e.type
	if t == "rejected" then
		local msg = REASONS[e.reason]
		if msg then
			toast(msg, C.red)
			Sfx.play("wrong_tool")
		end
	elseif t == "scrubbed" then
		Easel.onScrubbed(e)
	elseif t == "wrong_tool" then
		Easel.onWrongTool(e)
	elseif t == "damaged" then
		Easel.onDamaged(e)
		toast("Attention, tu abîmes la peinture ! (−" .. e.dmg .. " %)", C.red)
	elseif t == "revealed" then
		Easel.showCartel(e, true)
		-- Les boutons apparaissent sans attendre le prochain état complet.
		setActions(
			"Vendre " .. francs(e.dealer),
			function()
				send({ type = "sell" })
			end,
			"Accrocher au mur",
			function()
				send({ type = "hang" })
			end
		)
	elseif t == "sold" then
		Sfx.play("coins")
		toast("Vendu au marchand : " .. francs(e.price), C.blue)
	elseif t == "hung" then
		Sfx.play("pin")
		toast("Accrochée dans ta galerie.", C.bordeaux)
	elseif t == "vautrin_arrives" then
		toast("Vautrin a appris que tu vends. Il veut " .. francs(e.amount) .. ".", C.bordeaux)
	elseif t == "vautrin_near" then
		toast("Vautrin monte l'escalier…", C.bordeaux)
	elseif t == "vautrin_paid" then
		toast("Vautrin empoche " .. francs(e.amount) .. ".", C.bordeaux)
	elseif t == "vautrin_seizes" then
		toast("Vautrin décroche « " .. titleOf(e.item) .. " ».", C.red)
	elseif t == "vautrin_takes" then
		toast("Vautrin vide tes poches et reviendra vite.", C.red)
	elseif t == "free" then
		toast("Tu as remboursé Vautrin. Tu es libre !", C.gold)
	elseif t == "offline_income" then
		toast("Pendant ton absence, ta galerie a rapporté " .. francs(e.gain) .. ".", C.bordeaux)
	elseif t == "money" then
		view.money = e.money
		renderMoney()
	elseif t == "tool_bought" then
		Sfx.play("coins")
		toast("Nouvel outil !", C.blue)
	elseif t == "place_unlocked" then
		toast("Nouveau lieu : " .. Balance.PLACES[e.i].name, C.bordeaux)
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
		-- Entre deux états complets, l'horloge de Vautrin avance d'elle-même à l'écran.
		for _, e in events do
			if e.type == "money" then
				view.debt.left = math.max(0, view.debt.left - 1)
				renderDebt()
			end
		end
	end
end

function AtelierUI.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	buildDecor(playerGui)
	local root = make("ScreenGui", {
		Name = "Atelier",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1,
	})
	-- Construit hors de l'arbre, puis posé d'un coup (plus rapide).
	buildVautrin(root)
	buildLedger(root)
	buildEtal(root)
	local stage = make("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.02),
		Size = UDim2.fromScale(0.56, 0.96),
		BackgroundTransparency = 1,
	})
	Easel.build(stage, {
		scrub = function(cells, tool)
			send({ type = "scrub", cells = cells, tool = tool })
		end,
		buyTool = function(id)
			send({ type = "buy_tool", id = id })
		end,
	})
	buildPlaces(root)
	buildGallery(root)
	buildActions(root)
	setActions(nil, nil, nil, nil)
	root.Parent = playerGui
	Net.update().OnClientEvent:Connect(onUpdate)
end

return AtelierUI
