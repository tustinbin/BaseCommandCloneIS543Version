# Game bible — core rules & tunables

**This file is canonical** for board, hand, turn, base/cannon, combat, and scoring.  
Confidence: `observed` | `inferred` | `invented`  
Evidence snapshots: [`research/wiki/rules.md`](../research/wiki/rules.md). Grill log: [`research/wiki/DECISIONS.md`](../research/wiki/DECISIONS.md).  
Catalogs: [`units.md`](units.md) · [`star-cards.md`](star-cards.md) · [`perks.md`](perks.md) · [`sieges.md`](sieges.md).

---

## Board

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Layout | 4 sectors × ranges 1–4 + central base (range 0) | observed | research wiki rules |
| Coordinate | One sector × one range; max **2** units; 16 cells | observed | research wiki rules |
| Ring index | **1** = adjacent to base; **4** = outer spawn | observed | research wiki rules |
| Default spawn | Range **4** (unless Concealment → range 2) | observed | research wiki rules |
| Advance | One space toward center per turn (unless Speed Acceleration / hero moves) | observed | research wiki rules |
| Sector lock | Enemies stay in sector except some heroes with zone move | observed | research wiki rules |
| Orientation | Landscape play | invented (product) | project_rules |
| UI style | Schematic geometric (not EA art) | invented (product) | project_rules |

---

## Hand & decks

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Star deck size | 24 | observed | research wiki rules |
| Custom decks (wiki) | Starter + 2 slots | observed | research wiki rules |
| Max decks (product) | **10** | invented (product) | project_rules |
| Hand size | **3 unit + 3 star** hard cap; never more | observed | research wiki + grill 2026-11-28 |
| Turn-start draw | Refill each hand **up to** 3; unused cards kept | observed | research wiki rules |
| Play does not refill | Spending a unit/star leaves an empty slot until next turn-start refill (unless a self-replace effect) | observed | grill 2026-11-28 |
| Self-replace draws | “Draw” effects only **replace the card just spent** (remove first, then draw). Never add a 4th card | observed | grill 2026-11-28 |
| Unit pool | Fixed per siege (not in 24) | observed | research wiki rules |
| Unit rank | Owned by each **unit card instance** (persists through discard/redraw); not shared by type | observed | grill 2026-11-30 |
| A-Wing zones | Per-instance sector unlock by rank — see [`units.md`](units.md) | observed | grill 2026-11-30 |
| Discard points | +1/turn; max 2 | observed | research wiki rules |
| Discard timing | Anytime in player phase while points remain | invented (product) | grill 2026-11-28 |
| Discard = exchange | Remove 1 → immediately draw 1 of the same kind | observed | grill 2026-11-28 |
| Heroes | In star deck; **max 1 hero / deck**; do **not** rank up | observed | research wiki heroes |
| Draft decks | &lt; 24 OK | invented (product) | project_rules |
| Legal for siege | Active deck Σ qty = 24 | invented (product) | project_rules |

---

## Turn loop

| Step | Detail | Confidence | Evidence |
|------|--------|------------|----------|
| Start turn | Gain discard point (cap 2); hand already has kept cards; refill each hand up to 3+3 | observed / inferred | research wiki §2.3 |
| Optional discard | Exchange (see Hand); anytime in player phase with points | observed + grill | research wiki + grill 2026-11-28 |
| Player phase | Play units / star cards / base cannon (once); plays leave empty slots | observed | research wiki + grill |
| End turn | Enemies advance inner→outer (range 1…4); max 2 per sector×range — skip step if destination full; unit shields regen +1 if applicable; cannon energy progresses next turn start | observed + house rule (cap / order) | research wiki rules + playtest |
| Mid-siege save | None | invented (product) | project_rules |

---

## Star-card play UX (battlefield)

Settled grill 2026-11-28. Highlights only — **no** select panel, **no** PLAY button, **no** NW/NE/SE/SW text.

| Star kind | Confirm / target | Confidence |
|-----------|------------------|------------|
| Instant (A New Hope, Trap, Reinforcements, Ion Blast, Inner Perimeter, Base Shield, …) | Select star → **cannon highlights** → tap cannon | invented (product) |
| Sector / area (Bombardment) | Select star → **wedges highlight** → tap a board quadrant | invented (product) |
| Enemy target (Suppressive Fire, Defection) | Select star → tap a legal enemy; Defection plays the same blaster-exchange duel as unit engage | observed + house UX |
| Equip (Squad Leader, War Veteran, Elite Training, New Orders, …) | Select star → tap a **unit card in hand** (that card only gets the boost) | observed |
| Cancel | Re-tap selected star | invented (product) |
| Discard | See **Battlefield presentation** (phone: both discards on the **right**; info strip on the **left**) | invented (product) |
| Real cannon fire | Idle only: tap cannon to arm, then tap enemy in range | observed |

Equip targets: any unit currently in the unit hand (soldier, speeder, A-Wing, X-Wing, …).

---

## Battlefield presentation UX

Settled grill 2026-11-30 from EA-style reference shots (`app/assets/art/combat_example*.png`, `starcard_example1.png`). Phone layout may differ from iPad refs where noted.

### Hands & chrome

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Selection dim | Selected card stays bright; **other** hand cards (both columns) grey out | observed | combat_example2/3 |
| Info strip | Semi-transparent dark panel, **yellow** title/stats (or star name + white body text); optional **(i)** for detail | observed | combat_example3, starcard_example1 |
| Info — unit | Shows selected unit name + compact stat row (atk / FP / … / HP / shield) | observed | combat_example3 |
| Info — star | Shows star **name** + one-line **effect** text | observed | starcard_example1 |
| Info placement (phone) | **Left** of stage (under/near star column) so stage is not covered | invented (product) | grill 2026-11-30 |
| Discard (iPad ref) | Unit discard bottom-right; star discard bottom-left | observed | examples |
| Discard (phone) | **Both** discards on the **right** (under unit column); do not put discard under star column | invented (product) | grill 2026-11-30 |
| Discard visibility | Show when a card of that kind is selected and discard points &gt; 0; reserved slot → **no layout shift** | invented (product) | polish backlog |
| Stage | Do **not** shrink/move stage for info; keep overlay PNG aspect (1000×577) | invented (product) | grill 2026-11-30 |

### Targeting / HP chrome

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Enemy HP | **Red pegs** under token (filled = current HP; empty/dark = missing to max) | observed | combat_example1–3, starcard_example1 |
| Enemy threat glyph | Small crosshair + number beside pegs (display threat/FP as in refs) | observed | examples |
| When HP shows | While a **unit or star** is selected: show pegs on **legal in-range** enemies (even if the star deals no damage, e.g. Suppressive Fire) | observed | combat_example2, starcard_example1 |
| Out of range | Illegal / OOR enemies **grey out**; no (or dim) HP chrome | observed | combat_example3 |
| Expected damage | Pegs that would be lost on a non-crit full volley **pulse** (`max(0, FP − evasion) × attacks`, clamp to current HP) | observed + invented | combat_example2 + grill |
| Range wash | Yellow stage overlays for legal rings/sectors (already shipped) | observed | combat_example2/3 |

### Engagement presentation

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| On-board duel | Attacking **unit model appears on the board** near the target; enemy does **not** leave its cell | observed | combat_example1 |
| Swing feedback | Floating **HIT −N** / **CRIT −N** (and status like **PROTECTED!**) near fighters; red pegs drop as HP changes | observed | combat_example1 |
| Timing | Readable / slower than a flash; board stays visible (soft dim OK, not opaque full-screen takeover) | invented (product) | grill + polish |
| Post-kill toast | Auto-dismiss panel: gold rank chevron, unit name, **RANK N**, bullet of stat gain (e.g. +1 Health) | observed | combat_example4 |
| Rank anim (later) | Gold symbol flies to the unit card → card moves to discard; card returns later with upgrade. **Toast copy first;** flight anim deferred | observed + invented | combat_example4 + grill |

---

## Base & cannon

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Base HP | **10** (no auto-regen unless card) | observed | research wiki rules |
| Shields | **4** directional | observed | research wiki rules |
| Hit on shield (range 1) | Shield breaks; attacker takes **2**; speed-2 units spend only **1** step and stop at range 1. Overcharge damages (**2**) but shield stays. Order: overcharge → normal shield → trap → base (trap only if they get past shields) | observed + product 2026-12-02 | research wiki + playtest |
| Overcharge | Not destroyed on hit; attacker takes **2**; **persists until hit** (then returns to normal intact) | invented (product) | playtest / ticket 08 |
| Enemy at range 0 | Damages base by unit **firepower**, then disappears | observed | research wiki rules |
| Ion Weapon (enemy) vs base | Ignores normal shield (not overcharge) into base | observed | research wiki rules |
| Cannon range | **Any board range (1–4)** | invented (product) | ticket 08 polish / grill |
| Cannon damage | = energy; **ignores evasion**; once/turn | observed | research wiki rules |
| Cannon energy | Unused turns charge **1 → 3 → 5** (cap 5). After firing: **0** that turn; next turn restarts at **1** | invented (product) | playtest / ticket 08 |
| Cannon vs Protect | Can strip Protect with a hit | observed | research wiki / EA |

---

## Combat

| Tunable | Value | Confidence | Evidence |
|---------|-------|------------|----------|
| Stats | Attacks, Firepower, **Evasion**, Health (+ optional shields) | observed | research wiki rules |
| Naming | Canonical **evasion** (video “Agility”; legacy “defense”) | observed / naming | DECISIONS / DATA_DESIGN |
| Damage/hit | `max(0, FP − target evasion)` | observed | research wiki rules |
| Initiative | Player first unless only enemy has First Strike | observed | research wiki rules |
| Exchange | Alternate until destroyed or attacks exhausted | observed | research wiki rules |
| Crit (wiki) | Low chance; increased dmg; ignores evasion | observed | research wiki rules |
| Crit (class MVP) | **20%**; ignores evasion; damage = **FP**; does **not** pierce Protect | invented (product) | grill / ADR-0003 |
| Luck perk | Crit chance **35%** instead of 20% | invented (product) | grill |
| Miss (wiki) | Low chance; independent of FP/evasion | observed | research wiki rules |
| Miss (class MVP) | **None** — use evasion (and Protect/shields) only | invented (product) | grill / ADR-0003 |
| Unit shields | Block N hits; regen +1/turn end; Ion Grenade strips — see [`perks.md`](perks.md) | observed | research wiki rules |
| Rank-up | On **kill**; ranks 0–3; defeat resets; heroes do not rank | observed | research wiki rules |
| Rank-up UI | Auto toast (name / RANK N / +stat); flight anim later — see Battlefield presentation | observed + invented | combat_example4 + grill 2026-11-30 |
| Cross-siege unit XP | None | invented (product) | project_rules |
| Enemy scripts | Fixed per siege | observed | research wiki |
| Product RNG | Shuffle/draw + crit | invented (product) | project_rules |
| Perk definitions | [`perks.md`](perks.md) | observed | — |
| Engine card scope | Implement **starter** effects first; extensible registry for the rest | invented (product) | grill |

---

## Scoring & stars

| Fact | Value | Confidence | Evidence |
|------|-------|------------|----------|
| Stars | 1–3 from score thresholds | observed | research wiki rules |
| Multiplier | +¼ per kill; ×2 at 4 kills; ×3 at 8; **hard cap 3×**; ally death −1 full level | observed + product | research wiki + playtest |
| Remaining HP/shields | Affect end score | observed | research wiki rules |
| Point pots | Fixed per star; each star pays once | invented (product) | project_rules |

---

## Open / TBD

- [ ] Shop **spend** prices / economy tuning — [`star-cards.md`](star-cards.md) (pots placeholders exist on `siege_01`)
- [ ] Richer sieges beyond easy `siege_01`
- [ ] Non-starter card effect implementations (catalog + locks already defined)
- [ ] Review ambiguous cards list in [`star-cards.md`](star-cards.md)
