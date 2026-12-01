# The shuttle data, in plain English

This guide explains every data file and column for someone who has never seen them, and what the data collected
so far says. No coding needed: the CSV files open in Excel, Google Sheets or Numbers. Numbers in this guide: data
up to **Sunday, November 29, 2026**, the last full service day (collection started Thursday, October 8, 5 AM). The
counts come from `python tools/data_breakdown.py` and the coverage per line from `tools/collection_flags.py`, so
anyone can redo them on a later day.

- **How the data is collected**, in a page: **`docs/HOW-DATA-IS-COLLECTED.md`**.
- **The accuracy goal**, in a page: **`docs/ACCURACY-GOAL-PLAIN.md`**.
- **The goal** (since October 17 the "10 minute shrink": within 3 minutes at 30 or more minutes ahead, 2 at 20 or
  more, 1 below; before it the 10% rule), how predictions are scored, where each predictor stands and the plan to optimize the
  algorithm: **`docs/GOAL-AND-METHOD.md`**. This guide only refers to it.
- How arrivals are detected, technically: `docs/DATA.md`. A visual overview: `docs/prediction-explainer.html`.
- **Every finding in one workbook (for agents):** the data repo's `findings/straight-bussing-findings.xlsx` (CSV copies
  in `findings/csv/`, index `findings/README.md`; github.com/blobberus/straight-bussing-data), rebuilt every Monday:
  transitions, end-of-service lingering, lines most affected, off-route, the forecast bench, collection anomalies, and
  the weekly retry of "which bus will leave".

## What exists, and what each file is for

| File | Where | One row is | Use it for | So far |
|---|---|---|---|---|
| `arrivals.csv` | `data` branch of this repo, `data/ground_truth/` | one bus arriving at one stop | the truth: when buses really came | 156,951 rows, Oct 8 to Nov 29 (34 MB; moves to `archive/` when it reaches 40 MB, not yet) |
| `predictions.csv` | same folder, plus `archive/predictions-*.csv` (the file moves there each time it reaches 40 MB: Oct 29, Nov 20) | one arrival x one "how far ahead" (1 to 30 min) | **checking** predictions against the goal | 666,571 rows in the three files, Oct 12 12:20 PM to Nov 29 |
| `eta-<day>.csv.gz` | Releases page, "Prediction data archive" | one minute x one bus x one stop it reaches in the next 45 min | **training** a better algorithm | 51 days, Oct 10 to Nov 29 (Passio from Oct 12) |
| `data/eta/summary.csv` | `data` branch | one day x predictor x lead range x route | the daily scoreboard | 51 days, Oct 10 to Nov 29 (Passio on 49, from Oct 12) |
| `bus_changes.csv` | `data` branch, `data/ground_truth/` | one moment a line lost or gained a bus | finding the 2 to 1 bus transitions and the predictions around them | 1,882 rows, Oct 30 to Nov 29 (a normal weekday: about 48 drops, 39 of them lasting) |
| `gtfs_versions.csv` (+ `gtfs/`) | `data` branch, `data/ground_truth/` | one version of the public timetable the collector ran with, and the timetable itself | knowing which timetable a day was collected and scored against | from Nov 1: one version so far (15 lines, 93 stops, 487 trips); for earlier days use the Releases page's `gtfs-<day>.zip` |
| `transitions.csv` (+ spots, summary, windows) | main repo, `data/labeled/transitions/` | one bus leaving or joining a line, labeled (break, shift end, another line, off the map; from the garage, a break, another line) with where it happened and where it went | which buses go on break, where and when; testing predictions in transition time | Oct 10 to Nov 10: 2,250 events (about 40 leaves and 39 joins a weekday that are not layovers) |
| `odd_episodes.csv` (+ `odd_summary.csv`, `../flags/transition_flags.csv`) | main repo, `data/labeled/transitions/` | one odd episode around a transition (a bus vanishing from the feed mid-route, jumping, under another line's label, lingering or off its line not in service, reporting after hours; Passio keeping times for a bus that left or none for one that joined; the timetable's buses or hours not matching the feed), with the line, bus, spot, minutes, the transition window and what Passio showed | which lines and buses misbehave at transition times (and which episodes to keep out of training labels); the summary has the rate per line and bus inside vs outside the windows, before vs after Nov 6 | Oct 10 to Nov 10: 5,815 episodes, 22 codes, 40 line flags (RouteKnower E30) |
| `large_misses.csv.gz` (+ `line_summary.csv`, `stop_hotspots.csv`, `weekly_trend.csv`, `slices.csv`, `../flags/prediction_flags.csv`) | main repo, `data/labeled/prediction_misses/` | one Passio time that was off by more than twice the goal's allowed error (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), with the direction (the bus came earlier than shown: a rider can miss it; or later), the minutes to the nearest bus count change, no timetable time and how far behind the bus was; the tables give the rates per line, lead, stop, hour and week and the stops with no time 5 min ahead | which lines and stops Passio gets far wrong, and which way (every model scores these as their own slices); since Oct 27 about 6 PM the bus beats the shown time on Central, 53rd Street Express, East and the Downtown Campus Connector | Oct 12 to Nov 10: 154,106 large misses of 236,889 times at the goal leads, 37 line flags (RouteKnower E31) |
| `line_days.csv` (+ `line_summary.csv`, `stop_coverage.csv`, `wrong_label_episodes.csv`, `missed_visits.csv.gz`, `../flags/collection_flags.csv`) | main repo, `data/labeled/collection/` | one service day x one line: how complete and right the collected data is (rows only the GPS saw, stops Passio never named, rows without a Passio time, rows outside the listed hours, thin days; from the raw polls: stops driven past with no row, rows off the GPS pass, buses under another line's label all day, listed time with no bus, report gaps, frozen GPS); per stop the closest approach of the line's buses and its rows against the line's median; every wrong-label episode with the rows filed under the label | **before** training on a line or reading a line-day in a checkup: where its data is thin, misfiled or GPS-only (each collection flag is a slice; leave the wrong-label episodes' rows out of training labels) | Oct 8 to Nov 11: 107,275 rows, 85,526 stop visits driven past (99.55% logged), 102 wrong-label episodes, 38 line flags (`tools/collection_flags.py`, README there) |
| `flagged_lines.csv` (+ `docs/FLAGGED-LINES.md`) | main repo, `data/labeled/flags/` | one flagged line x one problem (odd behavior at transition times, large prediction misses, what the display showed, gaps or mistakes in the collected data itself), with where and when (stops, hours, buses), the line's number against all lines, the evidence and what an agent must do | **before** training or scoring a model (each flag is its own slice) or changing how the app shows buses; the README says what every agent must do | from 2026-11-11 (RouteKnower E30, E31, E32; since 2026-11-13 `tools/collection_flags.py`; merged by `tools/flag_lines.py`) |
| `service_seen.json` | main repo, `web/data/` (the app can read it) | one line x one day type: the listed hours, when its buses are really seen starting and ending (line and Bus 1, Bus 2, ... in the order they first report: median, 10th to 90th percentile, days), their breaks; plus every usual move of a bus from one line to another (when, where, which label it carries on the way) | when service really starts and ends against the timetable; which bus leaves which line for which other line, and when | Oct 10 to Nov 10: 14 lines, 32 transition patterns; the reasoning is inside the file (`tools/build_service_seen.py`) |
| `hidden_buses.csv` | main repo, `data/labeled/hidden_buses/` | one stretch in which the app's display rules hid a bus or its times (off its route, idle, gone, or reshown after a hide) while Passio still published times for it: the line, bus, minutes, stops with times, whether those times came true and whether the bus came to serve within 15 min | checking every hide (did it hide a bus about to serve?), and knowing which Passio times riders did not see | Oct 10 to Nov 10: 1,698 episodes (RouteKnower E33); the `#` lines at the top explain the file; refreshed weekly in the data repo |
| `alerts.csv` | `data` branch, `data/ground_truth/` | one version of one announcement by the operator (detour, reduced service, phone help) | explaining odd days and big misses | 51 versions of 16 announcements, Oct 14 to Nov 29 |
| per-day / per-route copies, `latest.csv` | [github.com/blobberus/straight-bussing-data](https://github.com/blobberus/straight-bussing-data) | as `arrivals.csv` | browsing in GitHub | synced every 30 min |

**Where it comes from:** the shuttles' public live tracking feed (Passio, the same data the official app uses).
A collector checks it every 10 seconds whenever buses run (GitHub, with a backup on the owner's PC), and writes a
row each time a bus reaches a stop. The files update about every 40 minutes (the browsing copies every 30). They hold bus positions and times
only: nothing about riders.

## How much, and is every station and line collected?

**Rows per week** (Monday to Sunday; a service day runs 4 AM to 4 AM, so a bus at 1 AM counts for the day before).
In all, **156,951 rows on 53 service days**, Thursday October 8 to Sunday November 29:

| Week of | Days | Rows | A weekday (median) | Saturday | Sunday | Note |
|---|---:|---:|---:|---:|---:|---|
| Oct 5 | 4 | 8,654 | 3,407 | 1,040 | 800 | from Thu Oct 8; Oct 8 and 9 lack the later GPS rows (below) |
| Oct 12 | 7 | 21,686 | 4,017 | 1,048 | 744 | |
| Oct 19 | 7 | 21,657 | 3,973 | 1,084 | 871 | |
| Oct 26 | 7 | 22,003 | 4,166 | 932 | 782 | |
| Nov 2 | 7 | 21,695 | 4,010 | 768 | 1,033 | |
| Nov 9 | 7 | 21,913 | 3,971 | 939 | 728 | |
| Nov 16 | 7 | 23,061 | 4,286 | 951 | 756 | the busiest week |
| Nov 23 | 7 | 16,282 | (break) | 727 | 746 | Thanksgiving Break: Mon to Wed 4,535, 4,306, 4,466; Thu 732, Fri 770 |

**A normal day** (Thanksgiving Break's weekdays left out): a weekday has about **4,000 rows** (median 4,014 over 32
weekdays), a Saturday about 950, a Sunday about 770:

| | Mon | Tue | Wed | Thu | Fri | Sat | Sun |
|---|---:|---:|---:|---:|---:|---:|---:|
| Rows (median) | 3,978 | 4,091 | 4,128 | 3,822 | 4,009 | 945 | 769 |
| Days | 6 | 6 | 6 | 7 | 7 | 8 | 8 |

Weekends are small because only the evening routes (North, South, East, Central; South Loop Shuttle on
Saturdays) run. On weekdays the busiest hours are 7 to 10 AM and 4 to 7 PM.

**Thanksgiving Break (Mon to Fri, November 23 to 27)** is set apart in every table that compares days. The buses
ran a full weekday on Monday to Wednesday (all 13 weekday lines, the same rows as a normal weekday). On Thursday
and Friday only the evening lines ran, as on a weekend: the operator's announcement "Thanksgiving Holiday Shuttle
Schedule" said the medical center shuttles, Midway Metra, 53rd Street Express, Downtown Campus Connector and Red
Line/Arts Block would not run and the evening lines would come every 30 minutes. The weekends around the break looked
like normal weekends. Monday, November 30 was still running when these numbers were taken (2,877 rows by 5:41 PM)
and is not counted.

**Lines:** 14 of the 15 lines in the official timetable have rows. The 15th, "Move In Charter", has no trips
scheduled this term.

| Line | Rows | Share | A normal weekday (median) | Stations with rows |
|---|---:|---:|---:|---:|
| Apostolic/Drexel | 22,422 | 14.3% | 620 | 12 |
| Red Line/Arts Block | 19,618 | 12.5% | 568 | 11 |
| Downtown Campus Connector | 18,213 | 11.6% | 518 | 14 |
| Midway Metra | 15,358 | 9.8% | 441 | 15 |
| 53rd Street Express | 14,708 | 9.4% | 428 | 16 |
| Central | 12,019 | 7.7% | 200 | 14 |
| Friend Center/Metra | 11,807 | 7.5% | 340 | 12 |
| East | 10,736 | 6.8% | 184 | 13 |
| South | 9,453 | 6.0% | 178 | 16 |
| Apostolic | 8,887 | 5.7% | 248 | 10 |
| Drexel | 6,356 | 4.0% | 190 | 7 |
| North | 5,571 | 3.5% | 100 | 7 |
| Regents Express | 1,388 | 0.9% | 44 | 7 |
| South Loop Shuttle | 415 | 0.3% | 29 (Fridays only) | 5 |

Central, East, North and South also run every evening of the weekend, so their weekday medians are only part of
their rows.

**Stations:** all **93** stations in the timetable have rows. The timetable had 91 until October 25, when it added
Kimbark Garage and 61st & Kimbark (Apostolic and Apostolic/Drexel); both have rows from October 26.

**Buses and trips:** **24 buses** so far (21 on a normal weekday, 6 on a weekend day; bus 4319 first appeared on
October 28) and 440 trip numbers.

**How the rows were detected** (the `source` column, explained below) and how that changed over time:

| Week of | Rows | `transition` | `proximity` | `pass` | `gps` | `approach` | Rows (not `gps`) with a Passio time |
|---|---:|---:|---:|---:|---:|---:|---:|
| Oct 5 | 8,654 | 67.3% | 28.0% | 2.7% | 1.7% | 0.4% | 93% |
| Oct 12 | 21,686 | 58.8% | 25.1% | 7.4% | 8.0% | 0.6% | 92% |
| Oct 19 | 21,657 | 60.3% | 21.1% | 8.1% | 9.9% | 0.6% | 91% |
| Oct 26 | 22,003 | 57.9% | 23.1% | 8.7% | 9.7% | 0.6% | 86% |
| Nov 2 | 21,695 | 57.9% | 22.3% | 8.7% | 10.6% | 0.6% | 84% |
| Nov 9 | 21,913 | 58.9% | 24.0% | 8.0% | 8.5% | 0.6% | 83% |
| Nov 16 | 23,061 | 61.3% | 23.8% | 6.8% | 7.6% | 0.5% | 83% |
| Nov 23 | 16,282 | 64.4% | 20.1% | 7.2% | 7.3% | 0.9% | 82% |
| **All** | **156,951** | **60.2%** | **23.2%** | **7.6%** | **8.5%** | **0.6%** | **86%** |

- **`pass`** rows (stops Passio never named) started on October 13 and **`gps`** rows (buses whose Passio entry was
  frozen) on October 17; both were then rebuilt from the kept GPS for October 10 on (DC-002, DC-003). **`approach`**
  rows started on November 18 and were rebuilt for October 10 on the same day (DC-030). October 8 and 9 have none
  of the three (no GPS was kept then), which is why that first week looks different. On weekends `pass` rows are a
  larger share (13%, against 7.5% on weekdays) because Passio skips the night lines' stops nobody requested.
- **Fewer rows have a Passio time since October 28** (91 to 93% a week before, 82 to 86% after; 96 to 98% on weekend
  days before, 71 to 75% after). This is Passio's side, not the collector: on Tuesday, October 27 at 5:38 PM Passio
  changed its feed. Since then the times it sends for a bus's own trip start with the next lap's first stop, and the
  stops just ahead of the bus are listed under the next trip or left out, so often no time was shown for the stop the
  bus reached. Many of the times it does send are now just the time of the stop before plus 2 seconds, not forecasts
  of their own. Details: DC-031 in `docs/DATA-COLLECTION-LOG.md` and `docs/PASSIO-FEED-ISSUES.md`.

**Is every visit logged?** Since November 13, `tools/collection_flags.py` checks every day's rows against the
buses' raw GPS tracks (kept from October 10 on; rerun every Monday in the data repo). A bus "drove past a stop" when two of its GPS reports, at most a
minute apart, draw a line that comes within 40 m of the stop moving the route's direction, inside the line's listed
hours, while the bus carries its own line's label. The visit counts as logged when there is a row of that bus at
that stop within 10 minutes. Through November 29 (51 days):

| Line | Stop visits driven past, Oct 10 to Nov 29 | Logged | Thu Nov 19 (a normal weekday) | Sun Nov 29 (a weekend day) | Bus time under another line's label | Bus time in report gaps |
|---|---:|---:|---:|---:|---:|---:|
| North | 4,550 | 99.9% | 90: 100% | 94: 100% | 0.2% | 1.0% |
| 53rd Street Express | 13,217 | 99.9% | 431: 100% | | 0.7% | 0.2% |
| East | 9,058 | 99.9% | 226: 100% | 167: 100% | 0.4% | 1.7% |
| Drexel | 4,935 | 99.8% | 126: 99.2% | | 1.0% | 0.6% |
| Friend Center/Metra | 9,211 | 99.8% | 268: 100% | | 2.3% | 0.4% |
| Midway Metra | 12,744 | 99.7% | 451: 99.8% | | 3.3% | 0.5% |
| Central | 9,892 | 99.6% | 198: 100% | 187: 100% | 0.2% | 2.0% |
| Red Line/Arts Block | 18,412 | 99.6% | 600: 100% | | 2.4% | 0.3% |
| Regents Express | 1,121 | 99.6% | 41: 100% | | 2.4% | 1.2% |
| Apostolic/Drexel | 16,693 | 99.5% | 583: 99.7% | | 3.6% | 2.1% |
| South | 8,280 | 99.4% | 165: 98.2% | 206: 100% | 1.4% | 0.7% |
| Downtown Campus Connector | 12,603 | 99.2% | 428: 99.5% | | 0.4% | 2.4% |
| South Loop Shuttle | 223 | 99.1% | | | 0.0% | 1.2% |
| Apostolic | 6,370 | 98.9% | 229: 100% | | 1.6% | 2.1% |
| **All lines** | **127,309** | **99.6%** (523 missed) | **3,836: 99.8%** | **654: 100%** | **1.4%** | **1.5%** |

(The day columns give the visits driven past that day and the share logged; a blank = the line does not run that
day.) What this check cannot see: the **report gaps** (a bus that moves on with no report for more than 2 minutes, so
its track cannot be drawn: 1.5% of the bus time, most on the Downtown Campus Connector, Apostolic, Apostolic/Drexel
and Central) and the time a bus carries **another line's label** (1.4%; below). This count is stricter than the one
behind the October 12 table below, so the two are not directly comparable: by this count October 12 itself, after
the rebuilds of October 16 and 17 and November 18, reads 99.7%.

**History: the first check, Monday, October 12** (a looser count: a bus "drove past a stop" when its track came
within 40 m of it, moving the route's direction):

| Line | Stops buses drove past | Logged by the old collector | Logged since Oct 13 |
|---|---:|---:|---:|
| 53rd Street Express | 429 | 99% | 99% |
| Apostolic/Drexel | 551 | 97% | 99% |
| North | 90 | 90% | 97% |
| East | 206 | 93% | 97% |
| Drexel | 187 | 91% | 95% |
| Midway Metra | 474 | 93% | 95% (+ its afternoon stop, below) |
| Apostolic | 203 | 92% | 94% |
| Friend Center/Metra | 391 | 91% | 93% |
| South | 161 | **48%** | **88%** |
| Downtown Campus Connector | 449 | 70% | 84% |
| Central | 191 | 76% | 79% |
| Regents Express | 45 | 53% | 67% |
| Red Line/Arts Block | 581 | 57% | 62% |
| **All lines** | **3,958** | **83%** | **88%** |

On Sunday (evening lines only) the same check gives 74% before and 88% after; South 54% to 88%.

What was wrong, and what changed on October 13:
- The collector used to log only the stops Passio's feed named as each bus's "next stop". **Passio skips
  stops** (night lines skip stops nobody requested; on the Red Line one step in five jumps over a stop), renames
  Red Line trips in the middle of a lap, and sometimes moves on 150 m before the bus reaches a stop. Since October
  13 the collector also logs a stop when the **GPS track itself** goes past it (source `pass`, below). Every such
  row is backed by the track, and arrival times of the other rows did not change.
- **Midway Metra's afternoon loop** (from 3:30 PM, 20 of 46 weekday trips) runs through **57th St. & Metra
  (NB)**, which the morning loop does not serve. That stop had no Midway Metra rows at all; its afternoon visits
  were logged at 57th St. & Metra (SB), 27 m across the street. Both are fixed.
- **Buses whose feed entry freezes** (Passio's "next stop" and trip number stay the same for an hour or more while
  the bus drives; 60 to 77 bus-hours a weekday, mostly the Downtown Campus Connector and the Red Line) are logged
  since October 17 from the GPS track alone (source `gps`): the Red Line went from 55-75% of the stops it drove
  past to 96-97%, all lines from 84-88% to 91-95%. Past days from October 10 are redone from the archived GPS.
- **Still missing:** buses that Passio lists under the wrong route keep only the stops on the route Passio says
  (measured all day since 2026-11-13: `data/labeled/collection/wrong_label_episodes.csv`; October 10 to November 29,
  131 episodes, 1.4% of the bus time, most on Apostolic/Drexel, Midway Metra, Red Line/Arts Block, Regents Express and
  Friend Center/Metra; the data repo's `findings/collection/` copy is refreshed every Monday). Their rows keep Passio's label, as Passio's
  own predictions do, and are not refiled (decided 2026-11-17, DC-029): leave an episode's rows out of the labeled
  line's training data and score them apart.
- **Stops the buses pass 50 to 120 m from the stop's map point** (outside the 40 m radius: South's Logan Center,
  Regents Express at Regents Park Apartments) are logged since November 18 when the feed named them as the bus's next
  stop (source `approach`, DC-030; a week's replay: South at Logan Center 70 of about 86 laps instead of 2, Regents
  Express at Regents Park Apartments 20 of about 30 instead of 0). Days from October 10 on were backfilled from the
  kept GPS on November 18 (722 rows: South at Logan Center 380, Regents Park Apartments 114); October 8 and 9 stay
  without them (`data/labeled/collection/stop_coverage.csv`, `closest_m`). Through November 29: 944 `approach` rows.

## `arrivals.csv`: the 25 columns

**What one row is:** one bus arriving at one stop. If bus 4315 on the East route reaches Hyde Park Places Apts at
9:15 PM, that is one row. **How accurate:** arrival times are good to about 10 seconds either way (GPS is off by a
few metres and the feed reports every 10 seconds or so).

### When the bus arrived

| Column | What it means | Example |
|---|---|---|
| `epoch` | The arrival time as one number: seconds since January 1, 1970 (a standard computer time). Handy for sorting or subtracting. You can use `local_time` instead. | `1791684942` |
| `ts_utc` | The same moment in UTC (world time; `Z` = UTC). Chicago is 5 hours behind UTC in summer, 6 in winter. | `2026-10-11T02:15:42Z` |
| `local_time` | The same moment on a Chicago clock. **The column most people want.** | `2026-10-10 21:15:42` (9:15:42 PM) |
| `dow` | Day of the week: **0 = Monday** ... 6 = Sunday. | `5` (Saturday) |
| `hour` | Hour on a Chicago clock, 0 to 23. | `21` |
| `minute_of_day` | Minutes since midnight, Chicago time. 720 = noon. | `1275` |

### Which bus

| Column | What it means | Example |
|---|---|---|
| `route_id` | The route's number in the public timetable. Use it to tell routes apart; names can change. | `1077` |
| `route_name` | The route's name, as riders know it. | `East` |
| `trip_id` | The feed's number for one run of the route. Caveats: the feed changes a bus's trip number in the middle of a run (Red Line: up to twice a lap), reuses numbers, sometimes names an earlier scheduled run than the one the bus drives, and gives every Downtown Campus Connector bus the same one (`874028`). Use it together with `vehicle_id`. Blank on a `gps` row logged while the feed was frozen (its number was stale). | `501697` |
| `vehicle_id` | The bus. The same bus keeps its ID all day, even when it switches routes. | `4315` |

### Which stop

| Column | What it means | Example |
|---|---|---|
| `stop_id` | The stop's number in the public timetable. | `140014` |
| `stop_name` | The stop's name, as shown in the apps. | `Hyde Park Places Apts` |
| `stop_address` | Nearest street address (from OpenStreetMap; sometimes just a street). | `South Hyde Park Boulevard` |
| `stop_lat`, `stop_lon` | The stop's map position. Paste `41.7942, -87.58402` into any map app. | `41.7942`, `-87.58402` |
| `stop_index` | Where the stop sits in the route's order, **counting from 0**. On a loop, the last number means "back at the first stop". **Midway Metra from October 13 on:** its afternoon stop 57th St. & Metra (NB) is 14, so the end of its loop (SB) is 15 (it was 14 before). | `9` (the 10th stop) |

### The drive from the previous stop

Blank when there is no trustworthy previous arrival of the same bus on the same run (first stop seen, previous one
more than 25 minutes earlier, or the bus was logged on another run in between), and on every `gps` row: **17% of
rows** (10% of the rows that are not `gps`). "In the data so far" below means October 8 to November 29.

| Column | What it means | In the data so far | Example |
|---|---|---|---|
| `prev_stop_id` | The stop this bus arrived at just before. Usually the previous stop on the route; stops can be skipped. | | `140013` |
| `prev_arrival_epoch` | When it arrived there. | | `1791684926` |
| `dist_prev_m` | Metres driven between the two stops, along the route's streets (divide by 1609 for miles). | median 380 m; 1 in 12 over 1.6 km | `155.8` |
| `segment_s` | **Seconds** from arriving at the previous stop to arriving here, including any wait at the previous stop. | median 97 s; middle 80% from 26 s to 7 min | `16` |
| `speed_mps` | Average driving speed between the two stops, in metres per second, not counting the wait at the previous stop (x 2.237 = mph). Blank when there is no previous stop, or if impossibly fast (0.5% of the rows that have one). | median 5.0 m/s = **11 mph**; slowest tenth under 5 mph, fastest tenth over 18 mph | `9.74` (22 mph) |

### At the stop

| Column | What it means | In the data so far | Example |
|---|---|---|---|
| `dwell_s` | Seconds the bus stood at this stop. **0 = drove past without stopping.** Blank = unknown (13% of rows: every `gps` row, and 5% of the others). | **64% of visits are 0** (no one waiting or getting off); when a bus does stop, a median 25 s; 5% of visits are a minute or more (layovers, timed stops) | `0` |

**For the goal:** Passio's far predictions assume buses never stop (GOAL-AND-METHOD section 4). These dwell times
are what a better algorithm adds back.

### What the official app predicted (2 minutes ahead)

| Column | What it means | Example |
|---|---|---|
| `passio_pred_epoch` | When the official feed predicted this bus would arrive here, from a prediction made **at least 2 minutes before** it did. Blank if there was none: since October 10, 14% of the rows that are not `gps` (9% until Passio's feed change of October 27, 17% after; see "How the rows were detected" above). Always blank on `gps` rows. | `1791684889` |
| `passio_pred_lead_s` | How many seconds before the arrival that prediction was made: **always 120 or more, on purpose**. See below. | `153` |

#### Reading the prediction lead (`passio_pred_lead_s`)

**What the feed does.** While a bus drives toward a stop, the feed publishes a predicted arrival time and refreshes
it about once a minute. So one arrival has many predictions (6 minutes before, 3 minutes before, 20 seconds
before...).

**Which one this file keeps.** The newest prediction that was **already at least 2 minutes old** when the bus
arrived: about the time it takes to walk to a stop, so it is the one a rider planned with. `passio_pred_lead_s` is
how long before the arrival it was made, so never under 120. Minus 120, it is how old the feed's prediction was at
the 2-minute mark.

**In the data so far** (rows since the collector fixes of October 10, 5:18 AM): until Passio's feed change of
October 27 (43,141 rows), half of the leads are under **191 seconds** (the feed's prediction was about a minute old
at the 2-minute mark), 37% are under 3 minutes and **9% are 5 minutes or more**, which means the feed had stopped
updating that bus (a feed failure, not a long-range forecast). Since October 28 (74,259 rows) the median is 203
seconds and **24% are 5 minutes or more**.

**"The lead is longer than the drive from the previous stop: did the app miss its chance?"** No. In 74% of rows
(83% since October 28) the lead is longer than `segment_s`. That only means the kept prediction was made while the bus was still 2 or more
stops away. The feed kept updating afterwards; those later, easier predictions are just not stored here, on
purpose. **What a missed chance looks like:** a blank `passio_pred_epoch`, or a lead well over 3 minutes.

**How good it was** (leads under 5 minutes; Oct 10 to 27 = until Passio's feed change of October 27, 5:38 PM;
the median is how much later than shown the bus came, negative = earlier):

| Lead | Rows, Oct 10 to 27 | Within 1 minute | Median | Rows, Oct 28 to Nov 29 | Within 1 minute | Median |
|---|---:|---:|---:|---:|---:|---:|
| 120 to 129 s (fresh) | 561 | 70% | 37 s later | 241 | 41% | 17 s earlier |
| 130 to 149 s | 3,568 | 65% | 43 s later | 3,932 | 39% | 20 s earlier |
| 150 to 179 s | 11,693 | 56% | 50 s later | 15,855 | 37% | 12 s earlier |
| 180 to 239 s | 21,268 | 44% | 62 s later | 32,155 | 34% | 1 s later |
| 240 to 299 s | 2,029 | 27% | 92 s later | 4,192 | 35% | 30 s later |

Until October 27: 49% within 1 minute; **the bus came later than shown 87% of the time** (median 56 s later) and
more than a minute *earlier* than shown only 5% of the time; weekends were easier than weekdays (61% against 47%
within 1 minute). Since October 28: 35% within 1 minute (weekends 29%), and the misses go both ways: later than
shown 49% of the time, more than a minute earlier 38% (an average miss of about 2.7 minutes against 1.5). Riders
can miss a bus that comes early, so this matters; what changed in the feed is in DC-031. Scores against the goal:
GOAL-AND-METHOD section 3.

**For the goal:** this column only covers the 2-minute mark. Predictions 1 to 30 minutes ahead are in
`predictions.csv`.

### How we know

| Column | What it means | Example |
|---|---|---|
| `source` | How the arrival was detected (shares of all rows to November 29). **`transition`**: the feed's "next stop" for this bus moved past this stop; the time is when the bus actually passed it (60%). **`proximity`**: the bus was seen standing within 40 m of the stop (23%). **`pass`** (from October 13, about 5 PM, and October 10 on after the backfill): the feed never named this stop, but the bus's GPS track went past it within 40 m in the route's direction; the time is its closest approach (7.6%: 7.5% of weekday rows, 13% of weekend rows). **`gps`** (from October 17, and October 10 on after the backfill): the feed's "next stop" for this bus was wrong (frozen, ahead, behind), and the GPS track alone shows the bus reached the stop in the route's order; no Passio prediction, previous stop or dwell; `trip_id` blank when the feed had been frozen (8.5%). **`approach`** (from November 18, DC-030): the feed named this stop as the bus's next stop while the bus drove past it on its own line 40 to 120 m from the stop's map point (South's Logan Center, Regents Express at Regents Park Apartments), and moved on only when the bus was far past; the time is the bus's closest report then, `dwell_s` how long it stood there, with the Passio time and previous stop as on a `transition` row (944 rows, 0.6%). All five are real arrivals. | `transition` |

## `predictions.csv`: what Passio showed 1 to 30 minutes ahead

For each arrival, **one row per "how far ahead"**: what the official feed was showing 1, 2, 3, 5, 10, 15, 20 and 30
minutes before the bus arrived. The arrivals file is unchanged. This is the file that checks the goal (scoring
rules: GOAL-AND-METHOD section 2).

| Column | What it means | In the data so far |
|---|---|---|
| `epoch` ... `stop_index` | The arrival, exactly as in the arrivals file (to find its row: same `vehicle_id` and `stop_id`, `epoch` within a few seconds). | 120,153 arrivals have at least one row (Oct 12, 12:20 PM to Nov 29): 86% of the arrivals logged since then that are not `gps` (92% until Passio's feed change of Oct 27, 83% after) |
| `lead_target_s` | How far ahead this row looks, in seconds: 60, 120, 180, 300, 600, 900, 1200 or 1800. | |
| `pred_epoch` | The time the feed was showing at that moment (its newest prediction then). | |
| `pred_made_epoch` | When the feed made that prediction. | |
| `pred_lead_s` | How long before the arrival it was made. Never under `lead_target_s`; the difference is how old the prediction already was. | at every lead, the shown prediction was a median **72 s old** (the feed refreshes about once a minute) |
| `pred_minus_actual_s` | **Predicted minus real arrival time, in seconds. The number the goal judges.** Positive = the prediction was too late (the bus came early: riders can miss it). Negative = the bus came later than shown (riders wait). | mostly negative: see the table below |
| `pred_seen_epoch` | When our collector first saw that prediction. The feed sometimes changes a predicted time without updating its timestamp; a prediction counts from when it actually appeared. Blank on the first 312 rows (Oct 12 before about 1 PM). | |

**How far ahead the feed shows anything at all** (share of the arrivals that are not `gps` with a row at that lead):

| | 1 min | 2 min | 3 min | 5 min | 10 min | 15 min | 20 min | 30 min |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Oct 12 to 27 | 89% | 88% | 86% | 83% | 77% | 71% | 59% | **18%** |
| Oct 28 to Nov 29 | 71% | 70% | 69% | 68% | 64% | 58% | 47% | **15%** |

The feed predicts the bus's current trip and its next one, never two ahead, so 30 minutes ahead it usually has
nothing yet. **A missing row is information:** nothing was on display then. The drop since October 28 is Passio's
feed change of October 27 (see "How the rows were detected" above).

**Many rows since October 27 are Passio's filler, not forecasts.** Since that feed change about half of Passio's
times are just the time of the stop before plus 2 seconds. The collector logs what Passio showed, so these are in
the file like any other row (October 28 to November 29: 64% of the 1-minute rows and 54% of the 5-minute rows; 4 to
5% before), and nothing in the row marks them. `tools/passio_filler.py mark` adds a column that tells them apart
(`docs/DATA.md`, DC-031). The app has skipped them since November 20.

**What the errors look like** (as shown to riders, filler included; huge errors set aside as GOAL-AND-METHOD 1.3
defines; median error, and the range of the middle 80%). Until Passio's feed change (October 12, 12:20 PM to
October 27, 5:38 PM):

| Lead | Rows | Median error | Middle 80% of errors | Bus later than shown | Huge errors set aside |
|---|---:|---:|---|---:|---:|
| 1 min | 39,436 | 41 s later | 106 s later to 6 s early | 87% | 1% |
| 2 min | 38,800 | 58 s later | 154 s later to 7 s early | 88% | 1% |
| 5 min | 36,712 | 1.8 min later | 4.9 min later to 3 s early | 89% | 2% |
| 10 min | 34,163 | 3.0 min later | 7.1 min later to 11 s early | 89% | 6% |
| 15 min | 31,599 | 3.4 min later | 7.9 min later to 7 s early | 89% | 13% |
| 20 min | 25,968 | 3.6 min later | 8.5 min later to on time | 90% | 21% |
| 30 min | 8,066 | 7.3 min later | 13 min later to 1.8 min later | 97% | 28% |

Since then (October 28 to November 29) the near times miss both ways:

| Lead | Rows | Median error | Middle 80% of errors | Bus later than shown | Huge errors set aside |
|---|---:|---:|---|---:|---:|
| 1 min | 63,595 | 9 s early | 124 s later to 6.8 min early | 46% | 4% |
| 2 min | 62,837 | 6 s later | 159 s later to 6.4 min early | 52% | 4% |
| 5 min | 60,569 | 1.0 min later | 4.6 min later to 5.2 min early | 64% | 6% |
| 10 min | 57,269 | 2.0 min later | 7.0 min later to 3.2 min early | 73% | 11% |
| 15 min | 52,020 | 2.6 min later | 7.7 min later to 1.4 min early | 81% | 19% |
| 20 min | 41,672 | 2.9 min later | 8.0 min later to 40 s early | 85% | 26% |
| 30 min | 13,657 | 6.0 min later | 12.7 min later to 1.2 min later | 95% | 43% |

The same error by line, 10 minutes ahead (median, filler included). Until October 27: South shows times closest to
reality (20 s later), North 1.4 min, Friend Center/Metra 1.7 min, East 2.4 min, 53rd Street Express 3.4 min; Red
Line/Arts Block is furthest off (5.1 min later). Since October 28: Central (10 s later), East (20 s) and 53rd Street
Express (40 s) are closest, the Downtown Campus Connector's buses come 1.4 min *earlier* than shown, and Red
Line/Arts Block is still furthest off (5.5 min later). Scores against the goal: GOAL-AND-METHOD section 3.

**What the huge errors 15 to 30 minutes ahead are** (we looked, as asked): almost all are buses that came **much
later** than shown (of 11,700 set aside at 15 to 30 minutes until October 27, 513 were early; since then 613 of
26,407). Two causes, found in the first days:
1. **The bus left the end of its line or the garage 10 to 25 minutes after the printed departure** Passio
   assumed (driver breaks; most often Apostolic/Drexel at Drexel Garage, the Red Line, the Downtown Campus
   Connector). Real, and riders saw it.
2. **At 30 minutes ahead, about half were a lap mix-up**: the same bus did pass the stop near the predicted time,
   but under another trip number, and the row was matched to the visit a lap later. Since 2026-10-16 the
   collector never pairs a prediction about the bus's previous visit with the next lap, and Oct 12 to 15 were
   rebuilt (558 rows removed, DC-011 in docs/DATA-COLLECTION-LOG.md), so these rows are gone; the far misses left
   are what Passio really showed.

**Checking a row against the goal in a spreadsheet** (the 10 minute shrink):
`=ABS(pred_minus_actual_s) <= IF(lead_target_s >= 1800, 180, IF(lead_target_s >= 1200, 120, 60))`. The old 10% rule:
`=ABS(pred_minus_actual_s) <= 0.1 * lead_target_s`.

## `bus_changes.csv`: when a line loses or gains a bus

The owner noticed big timing errors when a line goes from 2 buses to 1. Since October 30 the collector writes a row
every time a line's number of running buses changes: a **drop** when a bus stops reporting on that line for 10 minutes
while another bus of the line keeps going, an **add** when a new bus has been on the line for 5 minutes. A line's last
bus of the day is not a drop, and short gaps in the feed (it sometimes sends empty lists) never count.

**Most drops are layovers, not transitions.** Between trips the live feed leaves a bus out for 10 to 27 minutes while it
waits at the end of the line (Apostolic Lot, Drexel Garage, 59th & Ellis). So each drop is checked against the
arrivals log: if the bus is back on the line within 30 minutes it is a layover (`lasting` = 0); if not, it is a
**lasting drop** (`lasting` = 1), the transition the owner means: the line really runs with one bus fewer (end of a
peak, a driver break, the bus moved to another line). `returned_min` says when it came back, `moved_to_route` where it
went.

| Column | What it means | Example |
|---|---|---|
| `route_id`, `route_name` | The line. | `5699`, `Red Line/Arts Block` |
| `epoch`, `local_time` | When it happened: for a drop, the leaving bus's last report; for an add, the new bus's first. | `2026-10-27 11:19:00` |
| `kind` | `drop` (a bus left) or `add` (a bus joined). | `drop` |
| `buses_before`, `buses_after` | Running buses on the line before and after. | `2`, `1` |
| `vehicle_id` | **The bus that left** (or joined). | `4320` |
| `last_stop_id`, `last_stop_name` | Drops: the last stop it was logged at on that line. | `Logan Center for Arts` |
| `last_seen_epoch`, `trip_id` | Its last report and trip number. | |
| `staying_vehicles` | The buses still running on the line, separated by `;`. | `12644` |
| `sched_buses_hour`, `sched_buses_next_hour`, `expected` | What the timetable says for that hour and the next, and `expected` = 1 if the timetable itself loses (or gains) a bus within 30 minutes of the change. | `2`, `1`, `1` |
| `moved_to_route` | The line the bus showed up on next, if any. | `5704` |
| `returned_min`, `lasting` | Minutes until it was logged on the line again (blank = not within 3 hours); 1 = lasting drop, 0 = layover, blank = too early to tell. | `blank`, `1` |
| `returning` | Adds only: 1 = a bus coming back from its layover, 0 = a new bus. | `0` |

**What a week showed (Oct 20 to 23 and 26 to 28, replayed):** 337 drops, 267 lasting (91 of them from 2 buses to 1), 70
layovers. Around lasting 2 to 1 drops, Passio's predictions for the bus that stays were clearly worse on the lines that
share buses (Apostolic/Drexel: 5% within 10% of the lead against 14% the rest of the day, gross misses 48% against 28%;
Apostolic: typical miss 14.6 against 4.4 minutes; Drexel 5.7 against 2.5 minutes), but not on the other lines, so across
all lines there was no clear effect. The forecast table marks rows near a lasting drop (`bus_change_min`, `leaving_bus`)
so a model can learn this.

**So far (October 30, 12:37 PM to November 29):** 1,882 rows: 935 drops (780 lasting, 317 of them from 2 buses to 1;
155 layovers) and 947 adds. A normal weekday has a median of 48 drops, 39 of them lasting. Most lasting drops are on
the Downtown Campus Connector, the line with the most buses (about 20 a weekday), then the Red Line/Arts Block (about
6, 3.6 of them from 2 buses to 1) and Apostolic/Drexel (about 4); every other line loses a bus for good about twice a
weekday or less. The timetable itself expects only 11% of the lasting drops (`expected` = 1), and 19% of the leaving
buses show up next on another line (`moved_to_route`).

**The labeled log of every transition (since November 6):** `data/labeled/transitions/transitions.csv` in the main
repo goes further for October 10 to November 5: for every bus that left or joined a line it says where (the last spot
on the line, named after the nearest stop), what kind of change it was (`break`, `shift_end`, `route_switch` to
another line, `feed_drop` = gone from the map mid-route, or a layover; for joins: from the garage, from a break, from
another line), where the bus went or came from (the garage, a parked spot, off the map), how long it was away, where it
came back, whether Passio kept showing times for it, and whether another bus replaced it. Its README explains every
column; `transition_spots.csv` lists the usual places and times per line (for example the Apostolic bus 4322 that
takes a half-hour break at South Campus Residence Hall at 8:43 AM).

## `alerts.csv`: what the operator announced

The shuttle operator posts announcements in the same live feed ("the North route will run every 30 minutes",
detours, stop closures, a phone number for help). They explain days when buses ran unusually, so a big prediction
miss on those days is not necessarily the algorithm's fault. The collector checks the announcements **every 5
minutes** and keeps **one row per version**: when the wording, the time window or the routes change, a new row
starts; while nothing changes, the same row's "last seen" time just moves on. The text is the operator's, word for
word (including their own names, such as "UGo").

| Column | What it means | Example |
|---|---|---|
| `alert_id` | The feed's number(s) for the announcement, separated by `;`. **The number is only its place in the feed's list**: it changes when an announcement above it ends (so one announcement can show `1;2`), and numbers are reused for unrelated announcements. Use `version` to tell announcements apart. | `1;2` |
| `version` | A short code for this exact wording, time window and route list: one row per version. | `f7acfe751f53` |
| `first_seen`, `last_seen` (+ `_local`) | The first and last time our collector saw this version in the feed (seconds since 1970, and the same on a Chicago clock). Good to about 5 minutes: it was taken down within about 5 minutes after `last_seen`. | `2026-10-14 17:56:24` |
| `active_start`, `active_end` (+ `_local`) | When the operator says it applies. Blank = no limit on that side (or no window given: always). | `2026-10-14 15:55:00` to `2026-10-15 00:00:00` |
| `active_periods` | All the windows, if there are several, as `start/end` separated by `;`. | `1792011300/1792040400` |
| `cause`, `effect` | The operator's category, if it sends one (it has not so far). | blank |
| `agency_ids` | `1068` means the announcement is about the whole shuttle system. | `1068` |
| `route_ids`, `route_names`, `stop_ids` | Which routes or stops it names, separated by `;`. **Careful:** the feed sometimes uses its own route numbers, not the timetable's (the North announcement on October 14 said `38734`; North is `1075` everywhere else), so `route_names` is blank there. | `38734` |
| `header`, `description` | The announcement's title and text, word for word. | `North Route` / `The North route will run every 30 minutes throughout the evening.` |

**So far (October 14 to November 29):** 51 versions of 16 announcements, on 32 of the 47 service days. Most are
about fewer buses: "Nightride Route Alert" (24 evenings: all evening NightRide routes every 30 minutes) and the North
route every 30 minutes (8 versions). The rest: boarding moved at Goldblatt Pavilion (repaving on 59th Street), Night
Ride route changes on Central and East, the 53rd Street Express every 30 minutes, a Downtown Campus Connector stop
moved for street closures on Michigan Avenue (November 20), the Thanksgiving holiday schedule (November 26 and 27),
and the standing "UGo Bus Route Assistance" phone help, up since collection of announcements began.

**Good to know:** an announcement that was up for less than 5 minutes, or while the collector was down, can be
missing. The first rows of October 14 have `first_seen` = when collection began, not when the operator posted them
(`active_start` shows that). The day's announcements are also kept with the daily files on the Releases page
(`alerts-<day>.csv.gz`).

## The training table: `eta-<day>.csv.gz`

On the main repo's Releases page ("Prediction data archive", one release per month), one file per finished day
(about 9 MB zipped for a weekday and 1 MB for a weekend day; open with any unzip tool, or directly in Python or R).
**One row = one minute, one bus, and one stop that bus later reached within the next 45 minutes.** So one arrival
appears up to 45 times, once for each minute before it: exactly what is needed to learn "how good is a prediction
6, 10 or 30 minutes ahead". So far 51 days, October 10 to November 29 (290 MB zipped in all). October 10 and 11
have the timetable predictors only; the feed's prediction log starts October 12 (from 12:20 PM that day). Since
October 27 the `passio_*` columns hold what Passio showed, filler included (DC-031); `tools/passio_filler.py mark`
tells the filler apart here too.

| Column | What it means |
|---|---|
| `query_local` | The minute the question is asked (Chicago clock). |
| `vehicle_id`, `route_name`, `stop_name` | Which bus, route and stop. |
| `lead_s` | How many seconds later the bus actually got there (600 = 10 minutes ahead). |
| `next_trip` | 1 if that arrival is on the bus's **next** run (it first has to finish its loop and usually wait at the end). The hardest case. |
| `stops_away`, `dist_m` | Stops and metres still to go. |
| `standing_s`, `last_age_s` | How long the bus had been standing still; how long since it last reached a stop. |
| `delay_s` | How late the bus was against the timetable at its last stop. |
| `passio_epoch`, `passio_status` | What the feed showed at that minute (`shown`, `none`, or `previous_lap`: it belonged to the earlier lap). |
| `passio_rel` | Its error as a share of the time left: -0.10 = the bus came 10% later than shown. **The 10% rule = between -0.10 and +0.10; band B (the working goal) = between -0.10 and +0.01.** |
| `tt_rel`, `ttd_rel` | The same for the printed timetable, and for the timetable shifted by the bus's current delay. |
| `transition_min`, `transition_kind` | Since November 6: minutes from the nearest change in the line's bus count (a bus leaving for good, or a new bus joining) to this minute; negative = it is still to come; `leave` or `add`. |
| `bus_leaves_min`, `bus_leaves_within` | Minutes until **this** bus leaves the line for good (blank = not within 45); 10, 20 or 30 = it leaves within that many minutes, 0 = not within 30. What really happened, for testing; a phone cannot know it. |
| `added_recently`, `break_window`, `leave_spot_dist_m` | What a phone could know: minutes since this bus joined the line; 1 = this time of day is one when a bus of this line usually leaves (`leave_windows.csv`); metres from the bus to that usual leave stop. |
| `absent_s`, `gone_rule` | Seconds since the bus last sent its position; 1 = the app now hides this bus's times (no position for 15 minutes while other buses report). |

**Do not average the rows**: one arrival appears up to 45 times.

## The daily scoreboard: `data/eta/summary.csv`

One row per day, predictor (`passio`, `timetable`, `timetable_delay`), lead range (the goal ranges 0-10, 10-15, 15-20, 20-30, 30-45; under 10 minutes the goal counts each arrival once, at
about 5 minutes ahead, so always showing "1 minute" cannot pass; 0-6 and 6-10 are extra detail
only), route (or `ALL`) and segment (`all`, `current_trip`, `next_trip`). Each arrival counts **once** per
lead range. So far 51 days, October 10 to November 29 (13,447 rows); Passio is scored on 49 of them, from October
12. Since October 27 Passio's rows score what the feed sent, filler included (DC-031); GOAL-AND-METHOD section 3
also scores Passio with the filler set apart.

| Column | What it means |
|---|---|
| `targets` | Arrivals with a row in that lead range. |
| `n` | Of those, how many the predictor had a time for. `n / targets` = coverage. (October 12's Passio coverage looks low, about 50%, only because its log starts at 12:20 PM.) |
| `pass_shrink`, `early_shrink` | How many were within the allowed error of the goal (the 10 minute shrink), and how many were shown too early by more than that. |
| `pass_10`, `pass_10_floor` | The old goal, kept for comparison: within 10% of the lead; the same with a 1-minute floor. |
| `late_1` | How many were more than 1% of the lead too late (the bus came early). |
| `early_10` | How many were more than 10% too early (the bus came late). |
| `gross`, `gross_early` | Huge errors (set aside), and how many of them were "bus came early". |
| `mae_s`, `median_err_s` | Average size of the error and the median error, without huge errors. |

**Pass rate of a row:** `pass_shrink / (n - gross)` (the old 10% rule: `pass_10 / (n - gross)`). Pooled over days, with uncertainty ranges over days:
`python tools/build_eta_dataset.py report data/eta/summary.csv`. The current standings are in GOAL-AND-METHOD
section 3.

## Reading one row, start to finish

```
1791684942,2026-10-11T02:15:42Z,2026-10-10 21:15:42,5,21,1275,1077,East,501697,4315,140014,Hyde Park Places Apts,
South Hyde Park Boulevard,41.7942,-87.58402,9,140013,155.8,1791684926,16,9.74,0,1791684889,153,transition
```

On **Saturday, October 10, 2026 at 9:15:42 PM**, bus **4315** on the **East** route arrived at **Hyde Park Places
Apts** (the route's 10th stop, on South Hyde Park Boulevard). It had come from S. Hyde Park Blvd/55th Street,
**156 metres** back, in **16 seconds**, averaging about **22 mph**. It **did not stop**. The official feed, 153
seconds earlier, had predicted 9:14:49 PM, so the bus came **53 seconds later than predicted**: within 1 minute,
but outside the 10% rule at that lead (12 to 15 seconds) and, like 87% of rows before October 28, later than shown. Detected by the
bus passing the stop (`transition`).

## Good to know

- **A service day runs 4:00 AM to 3:59 AM.** In the data repo's per-day folders, a bus at 1 AM Saturday is filed
  under Friday. `local_time` always shows the real calendar date.
- **Blank cells mean "not known" or "not applicable"**, never zero.
- **Rows are only roughly in time order** (a row is written when the bus leaves the stop). Sort by `epoch` first.
- **Gaps in time** usually mean no buses were running or the feed went quiet (it sends no buses from about
  midnight to 4:30 AM, even while night routes are scheduled). Not bad data.
- **Known quirks in the earliest rows** (before October 10, 2026): the same visit now and then appears twice a few
  minutes apart, and a few percent of "previous stop" links skip stops. `docs/DATA.md` ("Known defects").
- **October 8 and 9 have no `pass`, `gps` or `approach` rows** (no GPS was kept then, so they could not be rebuilt):
  stops Passio skipped are simply missing there (see "Is every station and line collected?").
- **Unofficial data**, collected by an unofficial student project from the public feed, not from the University.
  For official service information call 773.702.8181.

## Quick recipes (Excel / Google Sheets)

- **`epoch` to a date and time:** `=A2/86400 + DATE(1970,1,1)` gives UTC. Easier: use `local_time`.
- **How late was the official prediction?** `=A2 - W2` (seconds; positive = the bus came later than predicted;
  column A is `epoch`, W is `passio_pred_epoch`).
- **Speed in mph:** `=U2 * 2.237`. **Distance in miles:** `=R2 / 1609`.
- **Wait between buses at a stop:** filter to one `stop_id` and one `route_id`, sort by `epoch`, subtract each
  row's `epoch` from the next; divide by 60 for minutes.
