--!strict
-- La direction artistique de l'écran : Paris 1958, affiche des années 50, atelier sous verrière.
-- Une couleur = une fonction, partout. Pas de panneaux génériques : chaque élément imite un objet
-- réel (étiquette de lot, cartel de musée, billet épinglé, carnet de comptes).

local Theme = {}

Theme.color = table.freeze({
	ink = Color3.fromRGB(24, 18, 16), -- noir d'encre
	wall = Color3.fromRGB(58, 40, 32), -- mur de l'atelier
	wallLight = Color3.fromRGB(96, 66, 46),
	wood = Color3.fromRGB(110, 72, 42), -- chevalet
	woodDark = Color3.fromRGB(70, 44, 26),
	cream = Color3.fromRGB(242, 230, 207), -- papier, cartels
	paper = Color3.fromRGB(230, 214, 182),
	bordeaux = Color3.fromRGB(107, 30, 42), -- Vautrin
	gold = Color3.fromRGB(201, 162, 74), -- argent, rare
	goldLight = Color3.fromRGB(240, 208, 120),
	blue = Color3.fromRGB(31, 59, 209), -- avancer (bleu Klein)
	red = Color3.fromRGB(224, 65, 43), -- refuser, danger
	muted = Color3.fromRGB(150, 132, 110),
	-- Les trois couches de crasse.
	dust = Color3.fromRGB(122, 106, 86),
	varnish = Color3.fromRGB(176, 128, 36),
	overpaint = Color3.fromRGB(82, 90, 64),
})

Theme.font = table.freeze({
	title = Enum.Font.Bodoni, -- affiches, cartels
	label = Enum.Font.SpecialElite, -- étiquettes tapées à la machine
	hand = Enum.Font.Kalam, -- écriture à la main (Vautrin, prix à la craie)
	number = Enum.Font.Bodoni,
})

-- Crée une Instance avec ses propriétés et ses enfants ; `Parent` est posé en dernier.
function Theme.make(class: string, props: { [string]: any }, children: { Instance }?): any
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

function Theme.corner(r: number): UICorner
	return Theme.make("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Theme.stroke(color: Color3, thickness: number, transparency: number?): UIStroke
	return Theme.make("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Theme.text(text: string, font: Enum.Font, color: Color3, props: { [string]: any }?): TextLabel
	local t = Theme.make("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		Font = font,
		TextColor3 = color,
		TextScaled = true,
		Size = UDim2.fromScale(1, 1),
	}, { Theme.make("UITextSizeConstraint", { MaxTextSize = 48, MinTextSize = 10 }) })
	for k, v in props or {} do
		(t :: any)[k] = v
	end
	return t
end

-- « 12 450 F »
function Theme.francs(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", "")) .. " F"
end

return Theme
