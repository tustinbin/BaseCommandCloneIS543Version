# Reconcile / grill decisions (settled)

Research-process log. Settled values were **promoted into [`bible/`](../../bible/)**.  
Override: edit this log **and** re-promote into bible — bible wins for implementers.

## Authority (post-promotion)

| Priority | Source | Role |
|----------|--------|------|
| 1 | [`bible/`](../../bible/) | **Canonical** hard truths for code/agents |
| 2 | This folder’s extracts | Provenance snapshots (not live lookup) |
| 3 | Video notes (non-beta) | Secondary evidence when promoting |
| 4 | Beta-flagged video | Do not override wiki-derived bible rows |
| 5 | Product `invented` ([`project_rules.md`](../../project_rules.md)) | Scope / meta — record in bible with `invented` tag |

## Wiki vs video — accept wiki (promoted)

| Topic | Decision | Bible home |
|-------|----------|------------|
| A-wing rank-0 HP | **7** | `bible/units.md` |
| Luke Atk / FP | **3 / 4** | `bible/units.md` |
| Squad Leader (player) | After boosted unit finishes combat, draw **1 unit** into the empty slot (self-replace; hard cap 3). Overrides older wiki “draw star”. | `bible/perks.md` / `GAME_BIBLE.md` (grill 2026-11-28) |
| Unit rank / A-Wing zones | Per **card instance** (not per type). A-Wing: unique starting sectors for 4 copies; rank-up unlocks random remaining sector; loss resets that instance. | `bible/units.md` (grill 2026-11-30) |
| Damage | `FP − evasion` per hit; crit/miss exist on wiki | `bible/GAME_BIBLE.md` |
| Personal Shield | **+3** shield | `bible/star-cards.md` |
| Blaster Cannon | 1 dmg × other cards used while holding | `bible/star-cards.md` |
| Infantry/strike numbers | Wiki CSV values | `bible/star-cards.md` |
| Han on-win discard | **2** discard points | `bible/units.md` |
| Stat naming | Canonical **evasion** (video “agility” = alias) | `bible/GAME_BIBLE.md` / DATA_DESIGN |

## Product / engine decisions (recommended defaults)

| Topic | Decision | Tag | Bible home |
|-------|----------|-----|------------|
| Combat crit/miss | Wiki both `observed`. **Class:** crit **20%** (Luck **35%**), no miss; crit does not pierce Protect — see ADR-0003 | invented (product) | `GAME_BIBLE.md` / `docs/adr/0003-…` |
| Client | **Flutter** (`app/`); Swift archived HW9 fallback | invented (product) | ADR-0001 |
| Multiplier / board / cannon | Follow wiki | observed | `GAME_BIBLE.md` |
| Heroes in star deck | Yes; max **1** hero / deck; counts toward 24 | observed | `GAME_BIBLE.md` / `units.md` |
| Starter star-card set | Video “Base available cards” list = `inferred` until confirmed | inferred | `star-cards.md` |
| Shop / CRUD / star pots / no mid-siege save | Product rules | invented (product) | `GAME_BIBLE.md` + project_rules |
| DATA_DESIGN stat | Field renamed to **evasion** (was “defense”) | naming | `DATA_DESIGN.md` / `GAME_BIBLE.md` |
| Ambiguous translations | Keep wiki text + ambiguity note | inferred | `star-cards.md` |

| Battlefield presentation | On-board duel (attacker model joins cell); red HP pegs + expected-damage pulse; left info strip (phone); both discards on **right** (phone); rank-up toast before flight anim | observed + invented | `GAME_BIBLE.md` (grill 2026-11-30) |

## Grill status

Frontier updated 2026-11-30 (battlefield presentation from combat/starcard example shots). Re-open if you override any row (then re-promote).
