# How the data is collected (plain English, 2026-10-17; numbers through Sunday, November 29, 2026)

Riders' phones are not involved: the app collects nothing from the people who use it. Everything comes from the
shuttle system's public feeds. For every file and column, see `docs/DATA-GUIDE.md`; for the technical details,
`docs/DATA.md` and `monitoring.md`.

## 1. Where the information comes from
Passio, the company behind the shuttle tracking, publishes three public feeds that anyone can read:
- **where every bus is right now** (the bus's GPS),
- **the arrival times it is predicting** for each stop,
- **service alerts** (detours, "buses every 30 minutes tonight", and so on).

## 2. Who reads them
A small program runs on GitHub's computers (not on a phone and not on a home PC) and costs nothing. Every
**10 seconds** it asks Passio "where are the buses and what are you predicting?", and every 5 minutes it checks the
alerts. Each session runs 70 minutes, and before it ends it starts the next one, so they overlap and nothing is
missed. A backup alarm restarts the chain if it ever breaks. Since October 18 it only does this **while buses run**
(section 9); the rest of the time it just checks every 2 minutes whether they have started.

## 3. What it writes down
It watches each bus and notices when it reaches a stop, in one of five ways: Passio's "next stop" changes, the
bus's GPS comes close enough to the stop, the GPS track shows it drove past a stop Passio never mentioned, (since
October 17) the GPS track alone shows it reached a stop while Passio's information about that bus was "frozen", or
(since November 18) Passio named the stop while the bus drove past it a little farther away than usual (mainly two
stops whose map point sits 40 to 120 m from where the bus passes). Of all arrivals so far, 60% came the first way, 23%
the second, 8% the third, 9% the fourth and under 1% the fifth. For
each arrival it notes the bus, the route, the stop, the time and how long the bus waited. It also notes **what
Passio was predicting 1, 2, 3, 5, 10, 15, 20 and 30 minutes before** that arrival. Comparing the two is how the
accuracy goal is measured (the "10 minute shrink": within 3 minutes at 30 or more minutes ahead, 2 at 20 or more,
1 below; see `docs/ACCURACY-GOAL-PLAIN.md`).

## 4. Where it is saved
When a session ends, it adds what it saw to a few shared spreadsheet files on the project's separate "data" branch
on GitHub (`arrivals.csv`, `predictions.csv`, `alerts.csv`; since October 30 also `bus_changes.csv`, every time a
line gains or loses a bus, and since November 1 `gtfs_versions.csv`, the timetable it ran with). Because sessions
overlap, the same arrival can be seen twice; the duplicates are removed automatically. A file that reaches 40 MB is
moved to an `archive/` folder and a new one starts (`predictions.csv` has done so twice, on October 29 and November
20). A normal weekday gives about **4,000 arrivals and 19,000 prediction rows** (a Saturday about 950 arrivals, a
Sunday about 770: only the evening lines run). From Thursday, October 8 to Sunday, November 29 that made **156,951
arrivals on 53 days and 666,571 prediction rows**; the guide breaks them down by week, line and station
(`docs/DATA-GUIDE.md`, made with `tools/data_breakdown.py`).

## 5. Once a day
- The raw feed snapshots and every prediction Passio showed that day are **archived permanently**.
- A **minute-by-minute table** of what was predicted against what really happened is built. This is what the Colab
  notebook (`experiments/routeknower/colab/`) learns from.
- Passio is **scored against the accuracy goal** for that day.
- A separate job saves the day's **weather**.

## 6. The public copy
A second project, `straight-bussing-data`, copies the data into easy-to-read files by day and by route, about
every 30 minutes.

## 7. Keeping it honest
- A **checkup tool** (`tools/monitor.py`) says whether everything is running.
- Every checkup and every problem found goes into **`docs/DATA-COLLECTION-LOG.md`**, numbered DC-001, DC-002, and
  so on, with what went wrong, what it affected and how it was fixed.
- Because the raw feeds are archived, a fix can be **replayed over past days**, so old data gets the same repair
  (done on 2026-10-16 for Oct 10 to 15, on 2026-10-17 for the frozen buses below, and on 2026-11-18 for the stops
  passed a little farther away). October 8 and 9 cannot be repaired: their raw feeds were not kept.
- A check (`tools/collection_flags.py`, rerun every Monday) compares each day's arrivals with the buses' GPS
  tracks: from October 10 to November 29, **99.6% of the 127,309 stop visits** the buses drove past have a row
  (every line 98.9% or more).

## 8. A fix: buses Passio "freezes" (DC-003, October 17)
Sometimes Passio's information about a bus freezes: its "next stop" and trip stay the same for an hour while the bus
keeps driving. Before this fix those stops were simply missed (the Red Line only had about 60 to 75% of the stops it
drove past). Now the collector also follows each bus's GPS on its own: when the bus drives into a stop on its route
that nothing else recorded, it is written down as an arrival marked `gps`. These rows only ever add missed visits;
they never change anything else. The Red Line went to about 97% of its stops, and all lines together about 95%
(from 84 to 88%). A hand check of 196 of these new rows against the raw GPS found about 99% correct. The saved days
from October 10 on were filled in too (1,789 arrivals added).

Still open: a bus that Passio lists under the **wrong route** entirely (October 10 to November 29: 131 episodes,
about 1.4% of the bus time). They are measured every day, but their rows keep Passio's route, as Passio's own
predictions do (decided 2026-11-17), so they are left out when a model learns that route.

## 9. Only while buses run (October 18)
Until now the collector asked Passio every 10 seconds all day and all night, even when no bus was out, for example
every weekend morning and most nights after about 12:40 AM. Now it only collects when buses run, with extra time on
both sides because the timetable is not exact:
- **A bus is out:** it collects, and keeps going until **30 minutes after the last bus** stops reporting. So a bus that
  runs late, early, or with no timetable at all is still recorded.
- **A route is about to start:** it starts **45 minutes before** the timetable says a route begins and waits up to
  **30 minutes after** that, even if no bus has shown up yet. So the first bus of the day, and what Passio predicted
  before it, are recorded, and a late start is waited for.
- **When it can't tell** (Passio's feed is down during scheduled hours), it collects, to be safe.
- **Otherwise it waits.** A small "idle" job checks every 2 minutes whether a bus has appeared (three quick looks,
  because Passio sometimes answers "no buses" for a moment even in the day) and every 10 minutes whether a service
  alert changed. As soon as either happens, or a route is 45 minutes from starting, collecting starts again.

Why it trusts the live feed more than the timetable: the timetable says the night routes run until 4:29 AM and one
route runs on weekends, but the feed showed no bus after about 12:40 AM on most nights and none of that route on
weekends. Tried on last week's saved feeds (Oct 10 to 16): buses were out 118 of 168 hours; the new rule would have
collected 130 hours and waited 38 (2 to 4 hours on weekday nights, 10 to 13 hours on weekend days), missing about one
minute of bus time. While it waits, it asks Passio about 90 small questions an hour instead of about 1,400.

## 10. What changed on Passio's side (October 27)
On Tuesday, October 27 at 5:38 PM Passio changed the times it sends. Since then many of them are not forecasts but
just the time of the stop before plus 2 seconds, and the stops just ahead of a bus are often missing from its own
trip. The collector still writes down exactly what Passio showed, so the files hold these times too; they can be told
apart afterwards (`tools/passio_filler.py`). Since then fewer arrivals have a Passio time 1 minute ahead (89% before,
71% after). Details: DC-031 in `docs/DATA-COLLECTION-LOG.md` and `docs/PASSIO-FEED-ISSUES.md`.
