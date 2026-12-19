class_name Profile
extends RefCounted
## L'atelier de l'oncle : ce qui reste d'une partie à l'autre (progression permanente).
## Les carnets se gagnent en fin de partie et s'échangent contre des améliorations.
## Logique pure ; la sauvegarde sur disque est faite par Game (autoload).

var carnets: int = 0
var unlocked: Array = []        # ids d'UnlockData
var runs: int = 0
var best_week: int = 0

## Carnets gagnés par une partie terminée.
static func carnets_for(s: RunState, bal: Balance) -> int:
	var weeks: int = s.week - (0 if s.outcome == "gagne" else 1)
	var n: int = maxi(0, weeks) * bal.carnets_per_week + int(s.stats.get("fakes_found", 0)) * bal.carnets_per_fake
	n += int(s.stats.get("bluffs", 0))
	if s.outcome == "gagne":
		n += bal.carnets_victory
	return maxi(1, n)

func record_run(s: RunState, bal: Balance) -> int:
	var gained := carnets_for(s, bal)
	carnets += gained
	runs += 1
	best_week = maxi(best_week, s.week)
	return gained

func can_buy(u: UnlockData) -> bool:
	return u != null and not unlocked.has(String(u.id)) and carnets >= u.cost

func buy(u: UnlockData) -> bool:
	if not can_buy(u):
		return false
	carnets -= u.cost
	unlocked.append(String(u.id))
	return true

func to_dict() -> Dictionary:
	return {"carnets": carnets, "unlocked": unlocked, "runs": runs, "best_week": best_week}

static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	p.carnets = int(d.get("carnets", 0))
	p.runs = int(d.get("runs", 0))
	p.best_week = int(d.get("best_week", 0))
	for id in d.get("unlocked", []):
		p.unlocked.append(String(id))
	return p
