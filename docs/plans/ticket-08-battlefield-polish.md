# Ticket 08 — Battlefield polish backlog

**Status:** A+B+C+D+E done  
**Refs:** [`app/assets/art/combat_example1–4.png`](../../app/assets/art/), [`starcard_example1.png`](../../app/assets/art/starcard_example1.png)  
**Bible:** [`bible/GAME_BIBLE.md`](../../bible/GAME_BIBLE.md) § Battlefield presentation UX (grill 2026-11-30)

**Scope:** Finish playable battlefield UX before ticket 09 (pots/leaderboard).  
**Process:** grill → bible lock → implement one batch → stop.  
**Hard UI rule:** clicking must not move/resize unrelated UI. **Do not shrink/move the stage** (keeps 1000×577 overlay stack aligned).

---

## Batches

```mermaid
flowchart LR
  A[A_ZeroShiftChrome] --> B[B_BoardOverlays]
  B --> C[C_CombatReadability]
  C --> D[D_SelectionChrome]
  D --> E[E_CannonShieldsTrap]
```

### A — Zero-shift chrome — DONE (partial vs new refs)

| # | Item | Status |
|---|------|--------|
| A1 | Remove STARS/UNITS labels | Done |
| A2 | Card faces `BoxFit.contain` / aspect hug | Done |
| A3 | Discard without reflow | Done under each hand — **superseded for phone** by D0 (both discards on right) |

### B — Board overlays — DONE

Ranges = first-try abutting bands; A-Wing sectors = soft + stage alpha. UVs inset. Shields → E.

### C — Combat readability — DONE

| # | Item | Shipped |
|---|------|---------|
| C1 | Red HP pegs + FP glyph | `_EnemyHpChrome` under in-range tokens when selecting |
| C2 | Expected-damage pulse | Unit select pulses pegs; stars show pegs without pulse; OOR grey |
| C3 | On-board engagement | Attacker model joins cell; HIT/CRIT floaters; ~780ms/swing |
| C4 | Rank-up toast | Auto-dismiss after kill rank-up (`RankUpInfo` from engine) |

Flight anim deferred. Suppressive Fire highlights rings 1–3.

### D — Selection chrome & phone layout — DONE

Driven by `combat_example2/3`, `starcard_example1`. Phone adaptation (iPad refs differ).

| # | Item | Shipped |
|---|------|---------|
| D0 | Discard (phone) | Shared yellow `_DiscardSlot` under **unit** column (right); reserved height |
| D1–D2 | Info strip | `_SelectionInfoStrip` under star column; unit stats / star effect; **(i)** detail |
| D3 | Hand grey-out | `dimUnselected` on both `_HandColumn`s while a card is selected |
| D4 | Rank mark | Units: gold Elite-Training badge **only after rank ≥ 1**; rank 0 blank; **A-Wing: pie only** |
| D5 | Trap hub | Trap star-card glyph near hub when `trapArmed` |

### E — Cannon / shields — DONE

| # | Item | Shipped |
|---|------|---------|
| E1 | Cannon any range | `cannonMaxRange: 4`; UI highlights rings 1–4 |
| E2 | Shield art | Bare cannon; `shield_{nw..sw}` blue + `shield_over_*` purple from `extract_cannon_shields.py` |
| E3 | Wire shields | Segments stacked on cannon; geometric `_ShieldArcsPainter` removed |

Regen shields: `python app/tooling/extract_cannon_shields.py` (source: `cannon_gameboard_source.png`).

---

## Layout sketch (phone)

```
[ MENU · HUD · enemies ]
[ star hand ] [     STAGE     ] [ unit hand ]
[ info strip] [   END TURN    ] [ discards  ]
```

- Stage stays centered AspectRatio 1000/577.  
- Info never steals stage height.  
- Discards always reserve right-column height (zero shift).

---

## Explicitly deferred

- Rank-up **flight** animation (symbol → card → discard pile)  
- Ticket 09 pots/leaderboard  
- Hand-painted range overlays beyond current generator  
- Perfect ellipse↔gold-ring flush  

---

## Execution gate

Ticket 08 batches complete. Next product work: ticket 09 (pots/leaderboard) when authorized.
