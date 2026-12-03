#!/usr/bin/env python3
"""Compile bible/*.md tables into content/*.json for the app.

Edit bible/ first, then re-run: python content/build_from_bible.py
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BIBLE = ROOT / "bible"
OUT = Path(__file__).resolve().parent


def write(name: str, data: object) -> None:
    path = OUT / name
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}")


def parse_pipe_table(lines: list[str]) -> list[dict[str, str]]:
    rows: list[dict[str, str]] = []
    headers: list[str] | None = None
    for line in lines:
        line = line.strip()
        if not line.startswith("|"):
            if headers is not None and rows:
                break
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        if all(re.fullmatch(r":?-{3,}:?", c.replace(" ", "")) for c in cells):
            continue
        if headers is None:
            headers = cells
            continue
        rows.append(dict(zip(headers, cells)))
    return rows


def section_after(text: str, heading: str) -> str:
    m = re.search(rf"^## {re.escape(heading)}\s*$", text, re.M)
    if not m:
        raise SystemExit(f"missing heading: {heading}")
    rest = text[m.end() :]
    nxt = re.search(r"^## ", rest, re.M)
    return rest if nxt is None else rest[: nxt.start()]


def build_star_cards() -> dict:
    text = (BIBLE / "star-cards.md").read_text(encoding="utf-8")
    amb_rows = parse_pipe_table(section_after(text, "Ambiguity / review list (not required for starter MVP engine)").splitlines())
    deck_rows = parse_pipe_table(section_after(text, "Default starter deck (signup)").splitlines())
    cat_rows = parse_pipe_table(section_after(text, "Catalog").splitlines())

    ambiguous_ids = [r["id"] for r in amb_rows if "id" in r]
    cards = []
    for r in cat_rows:
        starter = r["starter"].lower() == "yes"
        cards.append(
            {
                "id": r["id"],
                "name": r["name"],
                "category": r["category"],
                "maxCopies": int(r["maxCopies"]),
                "starter": starter,
                "confidence": r["confidence"],
                "effect": r["effect"],
                "ambiguous": r["id"] in ambiguous_ids,
                "priceCredits": None,
            }
        )

    starter_deck = [{"starCardId": r["id"], "quantity": int(r["qty"])} for r in deck_rows]
    total = sum(e["quantity"] for e in starter_deck)
    if total != 24:
        raise SystemExit(f"starter deck qty sum {total} != 24")

    owned = sorted({c["id"] for c in cards if c["starter"]})
    return {
        "schemaVersion": 1,
        "source": "bible/star-cards.md",
        "cards": cards,
        "defaultStarterDeck": starter_deck,
        "ownedAtSignup": owned,
        "ambiguousIds": ambiguous_ids,
    }


def build_perks() -> dict:
    text = (BIBLE / "perks.md").read_text(encoding="utf-8")
    # First table in file
    rows = parse_pipe_table(text.splitlines())
    perks = [
        {
            "id": r["id"],
            "name": r["Name"],
            "definition": r["Definition"],
            "confidence": r["Confidence"],
        }
        for r in rows
        if "id" in r and r["id"] != "id"
    ]
    return {
        "schemaVersion": 1,
        "source": "bible/perks.md",
        "perks": perks,
        "unitShields": {
            "blockAttacks": True,
            "regenPerTurnEnd": 1,
            "clearedBy": "ion_grenade",
        },
        "luckCritChance": 0.35,
    }


def build_units() -> dict:
    return {
        "schemaVersion": 1,
        "source": "bible/units.md",
        "playerRegular": [
            {
                "id": "rebel_soldier",
                "name": "Rebel Soldier",
                "range": {"kind": "fixed", "rings": [1]},
                "ranks": [
                    {"rank": 0, "attacks": 3, "firepower": 3, "evasion": 1, "health": 6},
                    {"rank": 1, "attacks": 3, "firepower": 3, "evasion": 1, "health": 7},
                    {"rank": 2, "attacks": 4, "firepower": 3, "evasion": 1, "health": 7},
                    {"rank": 3, "attacks": 4, "firepower": 4, "evasion": 1, "health": 7},
                ],
            },
            {
                "id": "t47_airspeeder",
                "name": "T-47 / Snowspeeder",
                "range": {"kind": "fixed", "rings": [2, 3]},
                "ranks": [
                    {"rank": 0, "attacks": 2, "firepower": 4, "evasion": 2, "health": 7},
                    {"rank": 1, "attacks": 2, "firepower": 4, "evasion": 2, "health": 8},
                    {"rank": 2, "attacks": 3, "firepower": 4, "evasion": 2, "health": 8},
                    {"rank": 3, "attacks": 3, "firepower": 5, "evasion": 2, "health": 8},
                ],
            },
            {
                "id": "a_wing",
                "name": "A-Wing",
                "range": {
                    "kind": "zone_unlock",
                    "byRank": {0: "zone_1", 1: "zone_2", 2: "zone_3", 3: "all_zones"},
                },
                "ranks": [
                    {"rank": 0, "attacks": 2, "firepower": 4, "evasion": 3, "health": 7},
                    {"rank": 1, "attacks": 2, "firepower": 4, "evasion": 3, "health": 7},
                    {"rank": 2, "attacks": 3, "firepower": 4, "evasion": 3, "health": 7},
                    {"rank": 3, "attacks": 3, "firepower": 5, "evasion": 3, "health": 8},
                ],
            },
            {
                "id": "x_wing",
                "name": "X-Wing",
                "range": {"kind": "fixed", "rings": [3, 4]},
                "ranks": [
                    {"rank": 0, "attacks": 2, "firepower": 5, "evasion": 2, "health": 7},
                    {"rank": 1, "attacks": 2, "firepower": 5, "evasion": 2, "health": 8},
                    {"rank": 2, "attacks": 3, "firepower": 5, "evasion": 2, "health": 8},
                    {"rank": 3, "attacks": 3, "firepower": 6, "evasion": 2, "health": 8},
                ],
            },
        ],
        "playerHeroes": [
            {
                "id": "luke_skywalker",
                "name": "Luke Skywalker",
                "attacks": 3,
                "firepower": 4,
                "evasion": 4,
                "health": 7,
                "shield": 0,
                "perks": ["squad_leader", "behemoth"],
                "special": "Push engaged enemy 1 space; +2 evasion vs Vader",
            },
            {
                "id": "han_solo",
                "name": "Han Solo",
                "attacks": 3,
                "firepower": 5,
                "evasion": 3,
                "health": 7,
                "shield": 0,
                "perks": ["first_strike", "rage"],
                "special": "On win: 2 discard points; retrieve Millennium Falcon if used/discarded",
            },
            {
                "id": "leia_organa",
                "name": "Leia Organa",
                "attacks": 3,
                "firepower": 5,
                "evasion": 5,
                "health": 5,
                "shield": 1,
                "perks": ["protect", "ion_weapon"],
                "special": "On engage: strip all enemy perks in that coordinate",
            },
            {
                "id": "nien_nunb",
                "name": "Nien Nunb",
                "attacks": 2,
                "firepower": 3,
                "evasion": 4,
                "health": 5,
                "shield": 0,
                "perks": ["heavy_weapons", "overload"],
                "special": "On win: pick 1 of 3 star cards (2 up, 1 down)",
            },
            {
                "id": "lando_calrissian",
                "name": "Lando Calrissian",
                "attacks": 5,
                "firepower": 3,
                "evasion": 3,
                "health": 8,
                "shield": 0,
                "perks": ["heavy_weapons", "luck"],
                "special": "On win: retrieve Nien if used/discarded",
            },
            {
                "id": "chewbacca",
                "name": "Chewbacca",
                "attacks": 2,
                "firepower": 6,
                "evasion": 2,
                "health": 8,
                "shield": 0,
                "perks": ["first_strike", "overload"],
                "special": "Push all enemies 1; retrieve Han if used/discarded",
            },
            {
                "id": "jyn_erso",
                "name": "Jyn Erso",
                "attacks": 1,
                "firepower": 1,
                "evasion": 3,
                "health": 7,
                "shield": 0,
                "perks": ["first_strike", "behemoth"],
                "special": "Set enemy evasion to 0; redraw all unit cards",
            },
        ],
        "specialUnits": [
            {
                "id": "millennium_falcon",
                "attacks": 3,
                "firepower": 5,
                "evasion": 2,
                "health": 6,
                "shield": 1,
                "perks": ["first_strike", "squad_leader"],
            },
            {
                "id": "r5_d4",
                "attacks": 3,
                "firepower": 3,
                "evasion": 1,
                "health": 4,
                "shield": 0,
                "perks": [],
                "special": "Removes enemy perks in coordinate on engage",
            },
        ],
        "enemyRegular": [
            {
                "id": "probe_droid",
                "name": "Probe Droid",
                "rank0": {"attacks": 3, "firepower": 3, "evasion": 1, "health": 4},
                "rank3": {"attacks": 4, "firepower": 4, "evasion": 1, "health": 6},
                "perks": ["speed_acceleration"],
                "notes": "spawns extras",
            },
            {
                "id": "stormtrooper",
                "name": "Stormtrooper",
                "rank0": {"attacks": 3, "firepower": 3, "evasion": 1, "health": 6},
                "rank3": {"attacks": 4, "firepower": 4, "evasion": 1, "health": 7},
                "perks": [],
            },
            {
                "id": "speeder_bike",
                "name": "Speeder Bike",
                "rank0": {"attacks": 2, "firepower": 3, "evasion": 2, "health": 5},
                "rank3": {"attacks": 3, "firepower": 4, "evasion": 2, "health": 6},
                "perks": ["speed_acceleration"],
            },
            {
                "id": "tie_fighter",
                "name": "TIE Fighter",
                "rank0": {"attacks": 2, "firepower": 4, "evasion": 3, "health": 7},
                "rank3": {"attacks": 3, "firepower": 4, "evasion": 4, "health": 8},
                "perks": [],
            },
            {
                "id": "tie_interceptor",
                "name": "TIE Interceptor",
                "rank0": {"attacks": 2, "firepower": 5, "evasion": 2, "health": 7},
                "rank3": {"attacks": 3, "firepower": 6, "evasion": 2, "health": 8},
                "perks": [],
            },
            {
                "id": "at_st",
                "name": "AT-ST",
                "rank0": {"attacks": 2, "firepower": 5, "evasion": 2, "health": 8},
                "rank3": {"attacks": 3, "firepower": 6, "evasion": 2, "health": 9},
                "perks": [],
            },
            {
                "id": "at_at",
                "name": "AT-AT",
                "rank0": {"attacks": 2, "firepower": 7, "evasion": 4, "health": 10},
                "rank3": {"attacks": 3, "firepower": 8, "evasion": 4, "health": 11},
                "perks": ["protect"],
            },
        ],
        "enemyHeroes": [
            {
                "id": "slave_i",
                "name": "Slave I",
                "attacks": 3,
                "firepower": 5,
                "evasion": 3,
                "health": 7,
                "shield": 0,
                "perks": ["protect"],
                "special": "No hero AI menu; moves like normal",
            },
            {
                "id": "boba_fett",
                "name": "Boba Fett",
                "attacks": 3,
                "firepower": 5,
                "evasion": 2,
                "health": 7,
                "shield": 0,
                "perks": ["recovery", "resurrection"],
                "special": "Advance 1/2, zone move, remove shield, base ranged attack, stay still; spawn score penalty",
            },
            {
                "id": "darth_vader",
                "name": "Darth Vader",
                "attacks": 4,
                "firepower": 7,
                "evasion": 4,
                "health": 8,
                "shield": 0,
                "perks": ["protect", "overload"],
                "special": "Advance 1/2, remove shield, neutralize unit card, zone move, stay still",
            },
            {
                "id": "palpatine",
                "name": "Palpatine",
                "attacks": 3,
                "firepower": 8,
                "evasion": 3,
                "health": 8,
                "shield": 0,
                "perks": ["rage", "overload"],
                "special": "Advance 1, remove 1–2 shields, neutralize unit card, zone move, summon reinforcements",
            },
            {
                "id": "greedo",
                "name": "Greedo",
                "attacks": 5,
                "firepower": 5,
                "evasion": 3,
                "health": 7,
                "shield": 0,
                "perks": ["squad_leader", "rage"],
                "special": "Advance 1/2, score decrease, cannon energy down, steal discard points",
            },
            {
                "id": "dengar",
                "name": "Dengar",
                "attacks": 7,
                "firepower": 3,
                "evasion": 3,
                "health": 9,
                "shield": 0,
                "perks": ["heavy_weapons", "behemoth"],
                "special": "Advance 1/2, seal unit/star card, remove base boost",
            },
            {
                "id": "bossk",
                "name": "Bossk",
                "attacks": 1,
                "firepower": 6,
                "evasion": 4,
                "health": 7,
                "shield": 0,
                "perks": ["first_strike", "heavy_weapons"],
                "special": "Advance 1, weaken ally cards, escape + HP recovery",
            },
            {
                "id": "orson_krennic",
                "name": "Orson Krennic",
                "attacks": 3,
                "firepower": 5,
                "evasion": 3,
                "health": 7,
                "shield": 2,
                "perks": ["first_strike", "squad_leader"],
                "special": "Advance 1 + (wiki list incomplete)",
            },
        ],
    }


def _spawn(
    turn: int,
    unit_id: str,
    sector: int,
    *,
    range_: int = 4,
    perks: list[str] | None = None,
) -> dict:
    return {
        "turn": turn,
        "unitId": unit_id,
        "sector": sector,
        "range": range_,
        "perks": list(perks or []),
    }


def _siege_01_longevity_script() -> list[dict]:
    """Longevity script (~50 enemies, turns 1–24) with late heavies. See bible/sieges.md."""
    trooper = "stormtrooper"
    probe = "probe_droid"
    probe_perks = ["speed_acceleration"]
    speeder = "speeder_bike"
    tie = "tie_fighter"
    interceptor = "tie_interceptor"
    at_st = "at_st"
    s: list[dict] = []

    # Open 1–6: light
    s += [
        _spawn(1, trooper, 0),
        _spawn(1, probe, 2, perks=probe_perks),
        _spawn(2, trooper, 1),
        _spawn(3, probe, 3, perks=probe_perks),
        _spawn(4, trooper, 0),
        _spawn(4, trooper, 2),
        _spawn(5, probe, 1, perks=probe_perks),
        _spawn(6, trooper, 3),
        _spawn(6, probe, 0, perks=probe_perks),
    ]

    # Mid 7–14: two per turn + early heavies
    mid = [
        (7, trooper, 1, None),
        (7, probe, 0, probe_perks),
        (8, trooper, 2, None),
        (8, speeder, 3, None),
        (9, probe, 1, probe_perks),
        (9, tie, 0, None),
        (10, trooper, 2, None),
        (10, probe, 3, probe_perks),
        (11, trooper, 1, None),
        (11, interceptor, 0, None),
        (12, probe, 2, probe_perks),
        (12, trooper, 3, None),
        (13, at_st, 0, None),
        (13, probe, 1, probe_perks),
        (14, trooper, 2, None),
        (14, tie, 3, None),
    ]
    for turn, unit, sector, perks in mid:
        s.append(_spawn(turn, unit, sector, perks=perks))

    # Push 15–20: denser + AT-ST / interceptors
    push = [
        (15, trooper, 0, None),
        (15, speeder, 2, None),
        (16, probe, 1, probe_perks),
        (16, at_st, 3, None),
        (16, trooper, 0, None),
        (17, interceptor, 1, None),
        (17, trooper, 2, None),
        (18, trooper, 0, None),
        (18, probe, 3, probe_perks),
        (18, tie, 1, None),
        (19, at_st, 2, None),
        (19, trooper, 3, None),
        (20, probe, 0, probe_perks),
        (20, interceptor, 2, None),
        (20, trooper, 1, None),
    ]
    for turn, unit, sector, perks in push:
        s.append(_spawn(turn, unit, sector, perks=perks))

    # Finale 21–24: heavy pressure (still no AT-AT / heroes)
    finale = [
        (21, at_st, 0, None),
        (21, trooper, 2, None),
        (21, probe, 1, probe_perks),
        (22, interceptor, 3, None),
        (22, speeder, 0, None),
        (22, trooper, 1, None),
        (23, at_st, 2, None),
        (23, trooper, 1, None),
        (23, tie, 3, None),
        (24, interceptor, 0, None),
        (24, probe, 2, probe_perks),
        (24, at_st, 1, None),
    ]
    for turn, unit, sector, perks in finale:
        s.append(_spawn(turn, unit, sector, perks=perks))

    return s


def _siege_spacing_script() -> list[dict]:
    """2 enemies in every sector×range cell at turn 1 (32 total)."""
    s: list[dict] = []
    for sector in range(4):
        for rng in range(1, 5):
            s.append(_spawn(1, "stormtrooper", sector, range_=rng))
            s.append(
                _spawn(
                    1,
                    "probe_droid",
                    sector,
                    range_=rng,
                    perks=["speed_acceleration"],
                )
            )
    return s


def _siege_solo_script() -> list[dict]:
    """1 enemy in every sector×range cell at turn 1 (16 total)."""
    s: list[dict] = []
    for sector in range(4):
        for rng in range(1, 5):
            # Alternate art so spokes stay readable.
            if (sector + rng) % 2 == 0:
                s.append(_spawn(1, "stormtrooper", sector, range_=rng))
            else:
                s.append(
                    _spawn(
                        1,
                        "probe_droid",
                        sector,
                        range_=rng,
                        perks=["speed_acceleration"],
                    )
                )
    return s


def _siege_crisis_script() -> list[dict]:
    """Class-demo hard siege: dense multi-spawns, speed rushes, AT-AT (no heroes)."""
    trooper = "stormtrooper"
    probe = "probe_droid"
    probe_perks = ["speed_acceleration"]
    speeder = "speeder_bike"
    speeder_perks = ["speed_acceleration"]
    tie = "tie_fighter"
    interceptor = "tie_interceptor"
    at_st = "at_st"
    at_at = "at_at"
    s: list[dict] = []

    def add(turn: int, rows: list[tuple]) -> None:
        for unit, sector, perks in rows:
            s.append(_spawn(turn, unit, sector, perks=perks))

    # Shock 1–3: fill outer (2 per sector) — probes/speeders race in after advance.
    add(
        1,
        [
            (probe, 0, probe_perks),
            (trooper, 0, None),
            (speeder, 1, speeder_perks),
            (probe, 1, probe_perks),
            (trooper, 2, None),
            (probe, 2, probe_perks),
            (speeder, 3, speeder_perks),
            (probe, 3, probe_perks),
        ],
    )
    add(
        2,
        [
            (probe, 0, probe_perks),
            (speeder, 0, speeder_perks),
            (trooper, 1, None),
            (probe, 1, probe_perks),
            (speeder, 2, speeder_perks),
            (trooper, 2, None),
            (probe, 3, probe_perks),
            (tie, 3, None),
        ],
    )
    add(
        3,
        [
            (speeder, 0, speeder_perks),
            (probe, 0, probe_perks),
            (interceptor, 1, None),
            (probe, 1, probe_perks),
            (speeder, 2, speeder_perks),
            (trooper, 2, None),
            (at_st, 3, None),
            (probe, 3, probe_perks),
        ],
    )

    # Grind 4–7: heavies + sustained 4–6 pressure.
    add(
        4,
        [
            (at_st, 0, None),
            (trooper, 0, None),
            (probe, 1, probe_perks),
            (interceptor, 2, None),
            (speeder, 2, speeder_perks),
            (trooper, 3, None),
        ],
    )
    add(
        5,
        [
            (probe, 0, probe_perks),
            (tie, 1, None),
            (at_st, 1, None),
            (speeder, 2, speeder_perks),
            (trooper, 3, None),
            (interceptor, 3, None),
        ],
    )
    add(
        6,
        [
            (at_st, 2, None),
            (probe, 0, probe_perks),
            (speeder, 1, speeder_perks),
            (trooper, 1, None),
            (interceptor, 0, None),
            (probe, 3, probe_perks),
        ],
    )
    add(
        7,
        [
            (trooper, 0, None),
            (at_st, 1, None),
            (probe, 2, probe_perks),
            (speeder, 2, speeder_perks),
            (interceptor, 3, None),
            (tie, 3, None),
        ],
    )

    # Crush 8–12: AT-ATs + escorts (still no heroes).
    add(
        8,
        [
            (at_at, 0, None),
            (probe, 0, probe_perks),
            (interceptor, 1, None),
            (speeder, 2, speeder_perks),
            (at_st, 3, None),
            (trooper, 3, None),
        ],
    )
    add(
        9,
        [
            (at_at, 2, None),
            (probe, 1, probe_perks),
            (speeder, 1, speeder_perks),
            (interceptor, 0, None),
            (trooper, 3, None),
            (at_st, 3, None),
        ],
    )
    add(
        10,
        [
            (at_st, 0, None),
            (interceptor, 0, None),
            (at_at, 1, None),
            (probe, 2, probe_perks),
            (speeder, 3, speeder_perks),
            (trooper, 2, None),
        ],
    )
    add(
        11,
        [
            (at_at, 3, None),
            (probe, 0, probe_perks),
            (interceptor, 1, None),
            (speeder, 1, speeder_perks),
            (at_st, 2, None),
            (trooper, 2, None),
        ],
    )
    add(
        12,
        [
            (at_at, 0, None),
            (at_at, 2, None),
            (interceptor, 1, None),
            (interceptor, 3, None),
            (probe, 1, probe_perks),
            (speeder, 3, speeder_perks),
            (at_st, 0, None),
            (trooper, 2, None),
        ],
    )

    return s


def build_sieges() -> dict:
    pool = [
        "rebel_soldier",
        "t47_airspeeder",
        "a_wing",
        "x_wing",
    ]
    return {
        "schemaVersion": 1,
        "source": "bible/sieges.md",
        "sectorIndex": {"N": 0, "E": 1, "S": 2, "W": 3},
        "sieges": [
            {
                "id": "siege_01",
                "name": "Welcome to Base Command / The First Line",
                "unlock": "always",
                "difficulty": "easy_longevity",
                "confidence": "invented (product)",
                "starScoreThresholds": {"1": 400, "2": 1000, "3": 2000},
                "starPotsCredits": {"1": 50, "2": 100, "3": 150},
                "unitPool": list(pool),
                "excludeEnemyHeroes": True,
                "excludeAtAt": True,
                "spawnScript": _siege_01_longevity_script(),
                "lastScriptedTurn": 25,
            },
            {
                "id": "siege_spacing",
                "name": "Spacing Test (2-per-cell)",
                "unlock": "always",
                "difficulty": "debug_spacing",
                "confidence": "invented (product)",
                "starScoreThresholds": {"1": 100, "2": 250, "3": 500},
                "starPotsCredits": {"1": 0, "2": 0, "3": 0},
                "unitPool": list(pool),
                "excludeEnemyHeroes": True,
                "excludeAtAt": True,
                "spawnScript": _siege_spacing_script(),
                "lastScriptedTurn": 2,
            },
            {
                "id": "siege_solo",
                "name": "Solo Placement Test (1-per-cell)",
                "unlock": "always",
                "difficulty": "debug_solo",
                "confidence": "invented (product)",
                "starScoreThresholds": {"1": 100, "2": 250, "3": 500},
                "starPotsCredits": {"1": 0, "2": 0, "3": 0},
                "unitPool": list(pool),
                "excludeEnemyHeroes": True,
                "excludeAtAt": True,
                "spawnScript": _siege_solo_script(),
                "lastScriptedTurn": 2,
            },
            {
                "id": "siege_crisis",
                "name": "Crisis Situation",
                "unlock": "always",
                "difficulty": "hard_presentation",
                "confidence": "invented (product)",
                "starScoreThresholds": {"1": 600, "2": 1400, "3": 2400},
                "starPotsCredits": {"1": 50, "2": 100, "3": 150},
                "unitPool": list(pool),
                "excludeEnemyHeroes": True,
                "excludeAtAt": False,
                "spawnScript": _siege_crisis_script(),
                "lastScriptedTurn": 13,
            },
        ],
    }


def build_tunables() -> dict:
    return {
        "schemaVersion": 1,
        "source": "bible/GAME_BIBLE.md",
        "board": {
            "sectors": 4,
            "ranges": [1, 2, 3, 4],
            "baseRange": 0,
            "maxUnitsPerCoordinate": 2,
            "defaultSpawnRange": 4,
            "concealmentSpawnRange": 2,
        },
        "hand": {
            "starDeckSize": 24,
            "maxDecks": 10,
            "drawUnit": 3,
            "drawStar": 3,
            "discardPointsPerTurn": 1,
            "discardPointsMax": 2,
            "maxHeroesPerDeck": 1,
        },
        "base": {
            "health": 10,
            "directionalShields": 4,
            "shieldBreakAttackerDamage": 2,
            "overchargeAttackerDamage": 2,
            "cannonMaxRange": 4,
            "cannonEnergyCycle": [1, 3, 5],
            "cannonIgnoresEvasion": True,
        },
        "combat": {
            "damageFormula": "max(0, firepower - evasion)",
            "critChance": 0.20,
            "luckCritChance": 0.35,
            "critIgnoresEvasion": True,
            "critDamage": "firepower",
            "critPiercesProtect": False,
            "missEnabled": False,
        },
        "scoring": {
            "multiplierQuarterPerKill": True,
            "multiplierTimes2AtKills": 4,
            "multiplierTimes3AtKills": 8,
            "allyDeathDropsFullMultiplierLevel": True,
        },
        "startingCurrency": 0,
    }


def main() -> None:
    star = build_star_cards()
    perks = build_perks()
    units = build_units()
    sieges = build_sieges()
    tunables = build_tunables()

    write("star_cards.json", star)
    write("perks.json", perks)
    write("units.json", units)
    write("sieges.json", sieges)
    write("tunables.json", tunables)
    write(
        "manifest.json",
        {
            "schemaVersion": 1,
            "description": "Compiled game content from bible/. Load these in Flutter/SiegeEngine/ProgressionService.",
            "files": [
                "tunables.json",
                "perks.json",
                "units.json",
                "star_cards.json",
                "sieges.json",
            ],
            "rebuild": "python content/build_from_bible.py",
        },
    )

    # Sanity: every starter deck id exists in catalog
    ids = {c["id"] for c in star["cards"]}
    for e in star["defaultStarterDeck"]:
        if e["starCardId"] not in ids:
            raise SystemExit(f"starter deck unknown id {e['starCardId']}")
    print("ok: starter deck + catalog consistent")


if __name__ == "__main__":
    main()
