#!/usr/bin/env python3
"""Chapter 5's story maps (issue #31): set pieces on the road and capital biome maps from tools/make_biomes.py.

Like tools/make_chapter4.py: each map is a biome layout with the story's places put down by hand, and its @spot
lines are what the story missions' steps (data/missions.json, objective kind "script") point at.
    ch5_tollmarch  the queue at the Tollmarch toll wall and its brass gate (The Toll Wall)
    ch5_scribes    the Ledgerway into Ledsham and the College of Scribes (The Great Sitting)
    ch5_ledger     the Spire's stair and the doors of the Great Ledger (The Great Ledger)
The boss arena (maps/spire_ledger.txt) is hand-made, like the Sea Bed.

The capital's ground set is a tracked placeholder (data/placeholders.json tiles:capital); the props are existing ones.

Run through make_biomes.py (it calls build_all), or on its own:
    python3 tools/make_chapter5.py
"""

# Extra prop chars (lowercase, so they never clash with a biome's own) -> prop kind.
SET = {"x": "crates", "w": "barrels", "q": "banner", "l": "lamppost", "t": "townhall", "u": "tollbooth", "v": "taxbanner",
       "c": "cart", "n": "noticeboard", "d": "house_d", "i": "house_e", "s": "stall", "a": "roadlamp", "z": "seized"}

MAPS = {
    "ch5_tollmarch": {
        "biome": "tithe_road", "layout": "b", "name": "The Tollmarch: the Toll Wall", "blank": 70,
        "mood": "grade=1.0,0.95,0.86 mist=1.0 motes=1.0,0.9,0.65",
        "sign": "THE TOLL WALL|Queue here.|Queue has been here since Tuesday.",
        "marks": [("queue", (30, 32)), ("gate", (50, 24), 2)],
        "setpiece": [("u", (50, 18)), ("v", (44, 22)), ("v", (56, 22)), ("c", (26, 28)), ("c", (34, 36)), ("x", (38, 28)),
                     ("w", (22, 36)), ("s", (40, 40))],
    },
    "ch5_scribes": {
        "biome": "capital", "layout": "c", "name": "Ledsham: the College of Scribes", "blank": 74,
        "mood": "grade=1.0,0.95,0.84 mist=0.9 motes=1.0,0.88,0.6",
        "sign": "THE LEDGERWAY|College of Scribes ahead.|Sitting in progress. Do not cough.",
        "marks": [("ledgerway", (30, 20)), ("college", (50, 32), 2)],
        "setpiece": [("t", (50, 26)), ("q", (44, 28)), ("q", (57, 29)), ("l", (40, 32)), ("l", (60, 32)), ("n", (34, 24)),
                     ("x", (26, 28)), ("d", (24, 16))],
    },
    "ch5_ledger": {
        "biome": "capital", "layout": "a", "name": "The Gilded Spire: the Ledger Stair", "blank": 70,
        "mood": "grade=1.04,0.94,0.8 mist=0.7 motes=1.0,0.85,0.5",
        "sign": "THE GILDED SPIRE|Great Ledger: upstairs.|Visitors: no.",
        "marks": [("stair", (32, 30)), ("ledger", (50, 26), 2)],
        "setpiece": [("t", (50, 20)), ("l", (44, 26)), ("l", (56, 26)), ("q", (40, 24)), ("q", (60, 24)), ("z", (36, 34)),
                     ("v", (28, 26))],
    },
}


def build_all(build, biomes):
    for out, m in MAPS.items():
        b = biomes[m["biome"]]
        used = {c for c, _ in m["setpiece"]}
        extra = {
            "name": m["name"], "sign": m["sign"], "seed": 13,
            "props": {k: v for k, v in SET.items() if k in used},
            "setpiece": m["setpiece"], "marks": m["marks"],
        }
        for k in ("blank", "mood"):
            if k in m:
                extra[k] = m[k]
        print(out + ":")
        build(m["biome"], b, m["layout"], out, extra)


if __name__ == "__main__":
    import make_biomes
    build_all(make_biomes.build, make_biomes.BIOMES)
