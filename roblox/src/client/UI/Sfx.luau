--!strict
-- Les sons de l'écran, tous joués « à plat » (sans position 3D) depuis SoundService.
-- Une seule table règle chaque son : identifiant, volume, hauteur. Un identifiant vide = son pas
-- encore choisi : rien ne joue. Les sons viennent de la bibliothèque sous licence de Roblox
-- (Creator Store), choisis et écoutés dans Studio.

local SoundService = game:GetService("SoundService")

type Cue = { id: string, volume: number, pitch: number?, looped: boolean? }

local CUES: { [string]: Cue } = {
	-- Frotter, par outil (sons tenus en boucle tant qu'on frotte).
	rub_chiffon = { id = "", volume = 0.5, looped = true },
	rub_solvant = { id = "", volume = 0.45, looped = true },
	rub_scalpel = { id = "", volume = 0.5, looped = true },
	-- Une couche entière vient de partir.
	layer_done = { id = "", volume = 0.5 },
	wrong_tool = { id = "", volume = 0.4 },
	damage = { id = "", volume = 0.6 },
	-- La révélation, de plus en plus riche selon la qualité.
	reveal_croute = { id = "", volume = 0.5 },
	reveal_belle = { id = "", volume = 0.6 },
	reveal_chef = { id = "", volume = 0.7 },
	-- Argent et décisions.
	count_tick = { id = "", volume = 0.25 },
	stamp = { id = "", volume = 0.7 },
	coins = { id = "", volume = 0.6 },
	pin = { id = "", volume = 0.5 },
	tool_pick = { id = "", volume = 0.4 },
	click = { id = "", volume = 0.35 },
}

local Sfx = {}

local sounds: { [string]: Sound } = {}

local function get(name: string): Sound?
	local cue = CUES[name]
	if cue == nil or cue.id == "" then
		return nil
	end
	local s = sounds[name]
	if s == nil then
		s = Instance.new("Sound")
		s.Name = "Sfx_" .. name
		s.SoundId = cue.id
		s.Volume = math.min(cue.volume, 1)
		s.PlaybackSpeed = cue.pitch or 1
		s.Looped = cue.looped == true
		s.Parent = SoundService
		sounds[name] = s
	end
	return s
end

-- Joue un son court. `pitch` varie un peu pour qu'une répétition ne sonne pas mécanique.
function Sfx.play(name: string, pitch: number?)
	local s = get(name)
	if s == nil then
		return
	end
	local cue = CUES[name]
	if cue.looped then
		if not s.IsPlaying then
			s:Play()
		end
		return
	end
	s.PlaybackSpeed = (cue.pitch or 1) * (pitch or 1)
	SoundService:PlayLocalSound(s)
end

function Sfx.stop(name: string)
	local s = sounds[name]
	if s and s.IsPlaying then
		s:Stop()
	end
end

return Sfx
