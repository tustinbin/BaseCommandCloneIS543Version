# Siege definitions

Canonical siege index and demo siege for implementers.  
Evidence snapshot (campaign names): [`research/wiki/sieges-list.md`](../research/wiki/sieges-list.md).

**Product rule:** each star pot pays **once** per `(user, siege, starLevel)`.

---

## Demo / tutorial (class) — `siege_01`

| Field | Value | Confidence | Evidence |
|-------|-------|------------|----------|
| id | `siege_01` | invented (product) | project_rules / grill |
| name | Welcome to Base Command / The First Line | inferred | campaign index + HW8 mock |
| unlock | always | invented (product) | |
| Difficulty | Longevity siege (~24 spawn turns) with late heavies so ranked units recycle | invented (product) | grill + playtest |
| star1 score threshold | **400** | invented (product) | longevity tune |
| star2 score threshold | **1000** | invented (product) | longevity tune |
| star3 score threshold | **2000** | invented (product) | longevity tune |
| star1 pot (credits) | **50** | invented (product) | grill placeholder |
| star2 pot (credits) | **100** | invented (product) | grill placeholder |
| star3 pot (credits) | **150** | invented (product) | grill placeholder |
| unit pool | Soldier, T-47, A-Wing, X-Wing (standard) | observed | wiki |
| enemy heroes / AT-AT | None (AT-ST / TIE Interceptor allowed) | invented (product) | grill + playtest |

### Spawn script (`invented` — longevity + heavies)

Sectors: `N=0`, `E=1`, `S=2`, `W=3`. Range 4 = outer spawn unless noted.  
**~50 enemies across turns 1–24**; turn 25 = no spawn (clear remaining). No heroes / AT-AT. Built by `content/build_from_bible.py` (compiled `sieges.json` is authoritative for the engine).

| Phase | Turns | Pattern |
|-------|-------|---------|
| Open | 1–6 | 1–2 light spawns (stormtrooper / probe_droid) |
| Mid | 7–14 | 2 per turn; introduce TIE / speeder / AT-ST |
| Push | 15–20 | 2–3 per turn; AT-ST + TIE Interceptor |
| Finale | 21–24 | Heavy pressure (AT-ST / interceptor mix) |
| Clear | 25 | No spawn; `lastScriptedTurn` = 25 |

After turn 25, if board clear → win; if base HP 0 → lose. Tune freely; tag stays `invented`.

---

## Spacing / Defection playtest — `siege_spacing`

| Field | Value | Confidence | Evidence |
|-------|-------|------------|----------|
| id | `siege_spacing` | invented (product) | ticket 08b D1 |
| name | Spacing Test (2-per-cell) | invented (product) | ticket 08b D1 |
| unlock | always (sieges list) | invented (product) | |
| Difficulty | Debug board fill — not a scored campaign siege | invented (product) | |
| star thresholds | 100 / 250 / 500 | invented (product) | placeholder |
| star pots | 0 / 0 / 0 | invented (product) | |
| unit pool | same as siege_01 | invented (product) | |
| spawn | **Turn 1:** 2 enemies in every sector×range (4×4×2 = 32) | invented (product) | D1 |
| lastScriptedTurn | 2 | invented (product) | clear remaining |

Use to verify cell centering, 2-stack tangent spacing, and Defection (only legal on shared cells).

---

## Solo placement playtest — `siege_solo`

| Field | Value | Confidence | Evidence |
|-------|-------|------------|----------|
| id | `siege_solo` | invented (product) | placement tune |
| name | Solo Placement Test (1-per-cell) | invented (product) | placement tune |
| unlock | always (sieges list) | invented (product) | |
| Difficulty | Debug — one enemy per sector×range | invented (product) | |
| star thresholds | 100 / 250 / 500 | invented (product) | placeholder |
| star pots | 0 / 0 / 0 | invented (product) | |
| unit pool | same as siege_01 | invented (product) | |
| spawn | **Turn 1:** 1 enemy in every sector×range (4×4 = 16) | invented (product) | |
| lastScriptedTurn | 2 | invented (product) | |

Use to verify alone (non-stack) cell centers after spoke tuning.

---

## Campaign index (names — observed)

Daily siege: wiki notes rotating daily with bonus credits — optional / post-class.

### First Command

Welcome to Base Command; Scouting Party; Return of the Empire; Viper Probe Recon; Ion Weapon Forces; AT-ST Access; Walker Raid; Hunter Boba Fett

### Guardian of the Rebel Alliance

Block; Wrath of the Empire; Stormtrooper Raid; Rise of the Empire; Guardian of the Empire; Vader's Choice

### Empire's Behemoth

Behemoth; Injury Recovery Attack; Heavy Weapons; Temptation of the Dark Side; Amnesty Raid; Dangerous Behemoth; Crisis Situation

### Emperor's Will

Dark Bounty; Emperor's Gesture; Dangerous Stormtrooper; Final Attack

### Battle of Jakku

Land Never Seen; Fighter Squadron; Speeder Bike Attack; Rebel vs Villain; Turning Point

### Outer Rim

Hunter And…; Stormtrooper Shield; Rookie Stand Up; Return of Greedo; Surprise Attack; Vicious Attack; Bounty Hunters; Heavy Equipment Raid; Shield Walker Raid; Contract in Vain

### Hero Holiday

Hero Holiday I–IV

### Master variants

First Command / Defender / Imperial Colossus / etc. “II” remasters listed in wiki §6.8+ (names only until scripted)
