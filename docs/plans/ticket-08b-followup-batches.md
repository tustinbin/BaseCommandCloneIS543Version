# Ticket 08b — Follow-up polish batches

**Status:** A–C done — authorize next batch (e.g. **go on D**)  
**Parent:** [`ticket-08-battlefield-polish.md`](ticket-08-battlefield-polish.md) (A–E done)  
**Process:** implement batch → stop for playtest → next authorize.

**Hard rules (unchanged):** do not shrink/distort the stage AspectRatio 1000×577 overlay stack; clicking must not reflow unrelated chrome.

---

## Batches (order)

```mermaid
flowchart LR
  A[A_RegressionFixes] --> B[B_HandSlots]
  B --> C[C_TopHud]
  C --> D[D_SpacingSiege]
  D --> E[E_Defection]
  E --> F[F_PhoneLayout]
```

---

### A — Regression fixes (visual / FX)

Unblocks clean playtesting of everything else.

| # | Item | Spec |
|---|------|------|
| A1 | Bottom overflow | Fix `_EnemyTokenFx` / HP chrome height so tokens no longer report “bottom overflowed by 10.0 pixels”. |
| A2 | Cannon / shield size | Restore prior hub scale (`widthFactor` ~0.23). **No grow on select.** Undo inward `Transform.scale(0.88)` on shields (or retune so ring matches pre-shrink look). |
| A3 | Cannon shot FX | Mirror star-hit feedback: red `-HP` floater + shake on the fired target (reuse `_StarHitFx` / `_EnemyTokenFx` path after `FireCannon`). |

**Touch:** [`battlefield_screen.dart`](../../app/lib/screens/battlefield_screen.dart)  
**Test:** Start siege → arm cannon → shoot; no overflow banners; cannon size stable; floater/shake visible.

---

### B — Hand slot stability

| # | Item | Spec |
|---|------|------|
| B1 | Replace-in-slot | Hand is 3 **fixed slots**. Discard/spend must put the replacement in the **same index**, not `removeAt` + append (no upward shift). |
| B2 | Single discard → single draw | Discarding one card must refill **one** hole only (bug: discarded one of two remaining and two were replaced). Trace `_discard` + `_refillUnits` / engage spend paths. |

**Touch:** [`siege_engine.dart`](../../app/lib/engine/siege_engine.dart) (`_discard`, engage spend, `_refillUnits` / `_refillStars`); [`_HandColumn`](../../app/lib/screens/battlefield_screen.dart) if UI assumes dense lists.  
**Likely model:** `List<HandCard?>` length 3, or always keep length 3 with placeholder empties; draw into the vacated index.  
**Test:** Discard middle star/unit → new card appears middle; bottom stays. Spend one unit with 2 in hand → only one new card.

---

### C — Top HUD + multiplier

Match ref strip (screenshot): MENU · score/stars · base HP · **4 shield quadrant pips (intact only)** · cannon damage · enemies left · **2 gold discard circles**.

| # | Item | Spec |
|---|------|------|
| C1 | HUD chrome | Rebuild `_TopHud`: add directional shield arcs (white/filled = `shieldsIntact[i]`; empty = broken). Supercharge **ignored** in HUD. Add two gold discs = `discardPoints` (filled count). |
| C2 | Multiplier cap | Hard-cap score multiplier at **3×** in [`scoring.dart`](../../app/lib/engine/scoring.dart) (and bible note). |

**Touch:** `_TopHud`, `ScoringTracker`, bible scoring row if needed.  
**Test:** Break a shield → that HUD pip empties; overcharge does not change HUD; discard pips 0/1/2; multiplier never shows above 3.

---

### D — Spacing test siege + cell placement — DONE

| # | Item | Spec |
|---|------|------|
| D1 | `siege_spacing` | New bible/content siege: **2 enemies in every sector×range cell** (4×4×2 = 32) at turn 1 (or dense opening script). Entry from briefing/debug or sieges list for playtest. |
| D2 | Cell UV + stack gap | Retune [`BoardLayout.cellUv`](../../app/lib/engine/board_layout.dart) so singles sit centered in wedges; increase two-stack tangent separation so pairs are **evenly spaced**, not coincident. |

**Touch:** `bible/sieges.md`, `build_from_bible.py` / `sieges.json`, briefing or sieges router args, `board_layout.dart`.  
**Test:** Open spacing siege → every cell readable; two-per-cell clearly side-by-side; aligns with gold rings/sectors.

---

### E — Defection — DONE

Depends on D2 (shared-cell spacing).

| # | Item | Spec |
|---|------|------|
| E1 | Implement effect | Replace stub in [`effects.dart`](../../app/lib/engine/effects.dart): legal when target cell has **2** enemies; they fight each other (reuse engagement/damage rules as product allows); clear “bad state” false negative. |
| E2 | UX | Keep enemy-target select; only cells/units that share a double-stack are legal (grey others). |

**Test:** Push two onto one cell → spaced → Defection resolves without `StateError`.

---

### F — Phone layout restructure (largest UI change) — DONE

Do last so A–E aren’t fighting a moving frame.

| # | Item | Spec |
|---|------|------|
| F1 | Stage up | Shift stage (and overlays / tokens / cannon / shields — same stack) **up**; free bottom band. |
| F2 | END TURN | Move under stage (centered in bottom band). |
| F3 | Larger hands | Grow star/unit card faces using vertical space (no info/discard under columns). |
| F4 | Bottom chrome | **Discard** between unit hand and stage edge; **descriptor** between star hand and stage edge (wider strip OK in that gutter). |

**Touch:** main `BattlefieldScreen` layout only; keep stage `AspectRatio` 1000/577.  
**Test:** Cards readable; discard + info usable; stage overlays still aligned; no zero-shift regressions on select.

---

## Explicitly out of scope (unless you add later)

- Ticket 09 pots/leaderboard  
- Rank-up flight animation  
- Hand-painted range overlays  

---

## Execution gate

Do **not** start a batch until authorized (`go on A`, `go on B`, …).  
After each batch: hot **restart**, playtest checklist above, then next.
