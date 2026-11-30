# Economy sim (issue #35)

`tools/balance_sim.gd` ([BALANCE.md](BALANCE.md)) says *what* happened in a long run: story pace, levels,
land, Fray. The economy sim says *where the money went*: every Gilt, Supply, Ink, Insight and Renown, by
source, chapter by chapter, so a resource that runs away or runs dry shows up with its cause next to it.

```sh
godot --headless --audio-driver Dummy --path . -s tools/economy_sim.gd -- 150 steady,casual,rush 3 /tmp/economy
```

Arguments: days per run, policies, seeds per policy, output folder. It writes `economy.md` and prints it.
150 days for three policies and three seeds take about 30 seconds.

## How it counts

`tools/economy_meter.gd` is the balance bot (`tools/balance_bot.gd`) with a meter on it: it plays exactly the
same (it overrides each decision step only to call the bot's own with `super()` and note the change in every
resource), so the two tools always agree. Each day's change is split into:

- the bot's steps: Missions, Buildings (and hurrying), Research, Forge, Claims, Hiring, Feasts, Chronicle (and
  its copyists), Market sales, Wardlamps, Expedition costs, Diplomacy, Bonds, Story;
- `Dawn: <line>`: every line of the daily ledger the screens show (Provinces and Governors are grouped,
  the rest keep their names, e.g. `Dawn: Upkeep`, `Dawn: Inkworks`, `Dawn: Ink lessons`), plus the
  Scriptorium's Insight;
- `Dawn: other`: whatever the clock moved beyond the ledger (expeditions coming home, faction trouble,
  bond perks, Erasers).

The books balance: the sum of every source equals the change in the bank (`tests/test_economy.gd` checks it).
Chapters are read from data/story.json: a beat whose card starts "Chapter N:" opens chapter N, one whose card
starts "Chapter N complete" ends it. "After the last chapter" starts when the ending of the highest chapter
with an ending plays, so a new chapter is counted as soon as its beats are in the story file. Days spent
waiting for the next chapter's gate (Chapter 4 wants 11 provinces) count towards the chapter before it.

## Report

- **Flags.** Upkeep for level 4 and 5 buildings unpaid on more than 5 days (they work as level 3); Gilt, Ink or
  Insight at or near empty on 40% of the days after day 20; a bank past its band (Gilt 1,500, Supplies 600,
  Ink 120, Insight 150) and still climbing over the last 20 days. A pile says when the written story last
  moved and the day the empire ran out of studies or building levels to buy.
- **Runs.** Per run: the day each chapter opened, the day the last written chapter ended, the day the story last moved, the first day of the streak
  (still running at the end) with nothing left to study or build, unpaid upkeep days, end banks.
- **Per policy and chapter**: net a day for each resource, and its sources and sinks a day, biggest first.

## Findings, 2026-11-25 (on top of #256)

150 days, steady / casual / rush, 3 seeds each. The written story (Act 1 to Chapter 3) ends around day 45
for steady and rush, day 85 to 95 for casual.

**Inside the written story: no flags.** Nothing ran short for upkeep in any run, nothing sat empty, nothing
piled up. Gilt stays the tight resource (Buildings and Claims take what Missions and land bring in;
in Chapter 3 the Forge takes over at about 50 a day). Supplies grow +12 a day in Act 1, +4 in Chapter 2 and
level off in Chapter 3 as feasts and upkeep catch up. Insight is spent as fast as it comes in. Ink grows
+6 a day in Chapter 2 with little to buy until Ink lessons start; lessons then take 9 to 13 a day.

**After the story, with no new chapter to open** (what Chapters 4 to 6 have to fill, issue #258):

| Resource | What happens | When |
|---|---|---|
| Insight | Every open study is done; +15 to +20 a day with nothing to buy, 500 to 1,000 banked by day 150 | from day 110 to 130 |
| Ink | Benched heroes reach colour level 3, so lessons stop; the Inkworks' +13 a day piles up (rush: 500 to 750 by day 150) | from about day 120 |
| Gilt | Builders keep it in check until every level 5 is up (one crew: about day 150); a casual player whose map stays small finishes earlier and banks 1,500 | from day 118 (casual) |
| Supplies | Fine: about -3 a day once every level 5 pays upkeep, feasts and the Market absorb the rest | |

Chapters 4 to 6 will open the Coast and Spire research branches (6 nodes, about 300 Insight), which buys
two weeks at most. Re-run this sim when each chapter lands and tune its sinks until the flags clear.

## Late sinks for Chapters 4 to 6 (issue #258)

What the empire spends on once the written story starts to run ahead of it. All of it is in
`scripts/sinks.gd` and the data files, and the balance bot (`tools/balance_bot.gd`) uses every one.

| Sink | Spends | How it lasts | Where |
|---|---|---|---|
| Ranked chapter studies | Insight, some Ink | One 5-rank study at the end of each chapter branch (Abbey, Causeway, Coast, Spire); each rank costs more and takes a day longer. About 2,000 Insight and 165 Ink in all, opening chapter by chapter. | data/research.json `ab_study`, `cw_study`, `co_study`, `sp_study` |
| Ink at the Forge | Ink | Tier 4, 5 and 6 weapon upgrades take 8, 14 and 22 Ink; tier 5 and 6 armour and trinkets 8 and 14. Every field hero's weapon line, so it grows with the roster. | data/forge.json `ink` |
| Deep Ink lessons | Ink | Lessons go past colour level 3 once the Coast opens (level 4, Chapter 4) and the Spire (level 5, Chapter 5); a deep lesson costs 3 Ink. Every benched hero, every colour. This is where most spare Ink goes. | `Sinks.LESSON_DEEP`, `LESSON_INK_DEEP` |
| The Hollowmark Chronicle | Gilt, a little Insight | Repeatable Command project from the end of Chapter 3 (Command Table 3): one volume at a time, 4 days, +3 Renown and a small lasting boon from one of five books (each book capped). Every volume costs 20% more Gilt, and the whole volume 25% more for each chapter past 3 the map has opened. No Ink: deep lessons already take every spare drop. Spare Gilt hires copyists to bind it a dawn sooner. | data/chronicle.json, Buildings screen |

## Findings, 2026-11-30 (issue #258)

150 days, steady / casual / rush, 3 seeds each (and 6 seeds as a check): **no flags.**

Before this, the sim never reached Chapter 4: `ch4_tide` wants 11 provinces held, the free land on the open
map runs out at 10, and the bot never courted a faction far enough to be handed its home province. The bot
now does what the claim tooltip tells a player (Allied standing, then "ask for it"), and a casual player whose
story waits on land reclaims erased land next door before beating off a surge on a calm province (they were
spending every other-day mission on surges). With that, Chapter 4 opens on day 49 to 69 (steady and rush) and
64 to 78 (casual).

- **Insight** is spent as fast as it comes in: the chapter studies' ranks keep the Scriptorium busy to day 150.
- **Ink** sits just above the lesson floor (30 to 45) from Chapter 4 on: deep lessons take 12 to 17 a day.
  The Forge and the Chronicle get their Ink first because lessons only take what is above the floor.
- **Gilt** stays under 1,500 in every run: builders take it until about day 135 to 145, the Chronicle and its
  copyists after that.
- **With Chapter 5 merged in** (test-merge with #31): Chapter 5 opens on day 59 to 90 and the sim still shows
  no flags. Its bigger missions are why the Chronicle charges only Gilt and Insight (an Ink price left volumes
  waiting on the lessons' floor and let Gilt pile up).
- **Chapter 4 is short for an engaged player** (4 days steady, 12 casual): by the time the eleventh province
  is held, the Renown gates of every Chapter 4 mission (62 to 74) are already met. Worth a look when Chapter 5's
  gates are set.
