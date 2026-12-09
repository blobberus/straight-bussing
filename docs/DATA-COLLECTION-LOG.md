# Data collection log

Every checkup of the ground-truth collector and every error found in the collected data, newest first. The runbook
is `monitoring.md` (how to check and fix); the data itself is described in `docs/DATA.md` / `docs/DATA-GUIDE.md`.
What the data is for: an honest record of when buses really reached each stop and what Passio showed riders
beforehand, to score predictions against the 10% rule (`docs/GOAL-AND-METHOD.md`).

**Add an entry** after each checkup ("run monitoring.md", a data check) and whenever an error is found:
one `## Checkups` line per checkup, one `DC-NNN` entry per error (next free number). Status is one of
**open**, **fixed** (commit), **accepted** (expected, nothing to fix) or **watch** (fixed or harmless, recheck later).
Impact says which rows are wrong or missing and whether old rows can be repaired.

## Checkups
| When (Chicago) | Verdict | Coverage | Data | Notes |
|---|---|---|---|---|
| 2026-12-08 18:45 | partial checkup (DC-033's watch and DC-034): collector healthy; arrivals.csv's first rotation went through for bus_changes, learned.json and the public copy, but it broke the daily archive (DC-033 item 4, open); Passio's timetable against the posted schedule (DC-034, fixed in the app's data) | 100% since Dec 7 18:44 (collecting 85%, idle with no bus 15%); the collect runs listed by `monitor.py status` all succeeded; 19 buses live at 6:44 PM | arrivals: 4,416 on Mon Dec 7, 3,305 on Tue Dec 8 by 6:29 PM (13 lines each; Nov 30 to Dec 4 4,260 to 4,502; Sat / Sun Dec 5 / 6 1,099 / 1,009); Passio time on 81% of non-`gps` arrivals both days (80 to 85% the week before); arrivals.csv rotated Tue 8:49 AM (`archive/arrivals-20261208-1449.csv`, 40.0 MB, 186,128 rows), live file 2,440 rows by 6:29 PM; bus_changes 1,300 drops (1,053 lasting, 487 with a return time), no older row changed; learned.json fitted on 151,582 arrivals over 61.6 days; timetable 708be9d370e2 unchanged; archive complete through Dec 6, Dec 7 failed | DC-033 watch: bus_changes, learned.json, the public copy (Dec 8's 53rd Street Express: 82 rows from the part + 354 from the live file = 436 in the data repo) and health.py's data checks read the whole log; `monitor.py status`'s data line now counts only the live file (cosmetic); the archive job passes the parts where archive_day.py cannot take them (run `48172014448`, health issue #1 reopened for it; not fixed here); the weekly findings last ran Dec 8 5:46 AM UTC, before the rotation, so Mon Dec 14's run is the first on the rotated log. DC-034: the app's schedule follows the posted page; the collector's gate now reads the posted hours (no start lost that matters) |
| 2026-12-01 15:15 | healthy; arrivals.csv's first rotation (about Dec 8 to 10) would have relabeled every bus change and cut the weekly findings and learned.json to a few days (DC-033, fixed before it happened) | 100% since Nov 30 15:13 (collecting 86%, idle with no bus 14%); every finished run since the last checkup succeeded; 11 buses live at 3:13 PM | arrivals.csv 35.12 MB, ~159,920 rows, newest arrival 2:34 PM; the timetable checked again (calendar.txt to Dec 31, 2027; feed_info's end date rolls, Dec 30 today); site deployed with Dec 1's schedule (feed window Nov 29 to Dec 30), daily archive and the data repo's sync chain running | DC-033 |
| 2026-11-30 18:35 | healthy through Thanksgiving Break, no gap that lost a row; the data repo's sync chain (the outside watchdog) ran only on its cron Nov 25 to 30 (DC-032, fixed) | 100% of the 24 h to Mon 5:40 PM (collecting 93%, idle with no bus 7%); all 404 finished runs since Tue Nov 17 11:40 PM succeeded; one hold (Wed Nov 25, GitHub queued the chain's run 61 min: bridged); one 98-s hole Sat Nov 28 4:26 PM while no bus moved (two backstops in lockstep, fixed) | arrivals: 4,469 / 4,538 / 4,076 on Wed to Fri Nov 18 to 20 (Nov 19 the most of any day), 4,535 / 4,306 / 4,466 on Mon to Wed Nov 23 to 25 (full service on break days), 732 / 770 on Thanksgiving Thu / Fri (the night lines only, as the operator announced), 727 to 951 on the weekends, 2,628 on Mon Nov 30 by 5 PM; whole-database audit 0 errors (159,579 arrivals, 678,722 prediction rows, public copy in step); Passio time on 79 to 87% of non-`gps` arrivals (DC-031); timetable 708be9d370e2 unchanged and not expiring (Dec 1 was feed_info's rolling date; the calendars run to 2027); archive complete through Nov 29; weather daily; arrivals.csv 34.3 MB, rotates about Dec 8 to 10 | DC-032: a sync run GitHub left queued stopped the data repo's chain 5 days (data repo `6a816f25`, `c698bf8e`; owner: cancel run 45636422735); the collect chain guarded against the same (`2837f4f1`); backstops in lockstep (`e175cccd`); a parked bus's false "no arrival" alarm (`2cf7deb4`); break days keep the row checks (`42cbad07`); DC-028's hold bridged its first real queue; Logan Center and Regents Park Apartments logged every day (DC-030 holds); the Connector's downtown stops still without times, its ~17 bus drops a weekday real; the high flags' lines complete except the operator's cuts; backup refreshed (296 files, 542 MB) |
| 2026-11-17 23:40 | healthy; no gap since Monday's noon gap (DC-028); the Collector tests workflow red since Mon 4:13 PM (DC-029, fixed) | 100% of the 24 h to Tue 11:37 PM (collecting 89%, idle with no bus 11%); all 48 finished runs since Mon 2:07 PM succeeded, every chain hand-off on its first try, every dispatched run's job started within 5 s, so no run had to hold | arrivals: 3,963 on Mon Nov 16 (about 120 lost in the noon gap), 4,193 on Tue Nov 17 by 11:20 PM (the most of any Tuesday by then; South 27); whole-database audit 0 errors, 0 warnings (125,087 arrivals, 530,371 prediction rows, public copy in step); Passio time on 82% / 83% of non-`gps` arrivals; timetable 708be9d370e2 unchanged (valid to Dec 1); archive complete through Nov 16; weather daily; data repo synced every 25 min (at most 38 min apart) | DC-029: DC-028's fixes held (no run queued, no hold; tag collector-ok = main 9edbb643, its workaround still untried on GitHub); the tag test's hook was ignored on Linux, so Collector tests failed and skipped its later suites (fixed `3a92a6b9`); South's Tuesday evening under Apostolic/Drexel's label (bus 4322, accepted); an East alert filed under North's id (Passio's side); Logan Center and Regents Park Apartments unchanged (DC-030); the high flags' lines complete except South Tuesday; backup not due |
| 2026-11-16 14:05 | healthy, except one 46-min gap Mon 12:01 to 12:47 PM (DC-028; fixed the same day) | 97% of the 24 h to Mon 2:05 PM (collecting 77%, idle with no bus 20%); all 88 finished runs since Fri 12:02 PM succeeded, every chain hand-off on its first try; no morning hole since the lockstep fix (two stand-downs Sat) | arrivals: 3,644 on Fri Nov 13 (South 26, Regents Express 0), 926 on Sat Nov 14, 715 on Sun Nov 15, 1,811 on Mon Nov 16 by 1:55 PM (about 120 lost in the gap); whole-database audit 0 errors, 0 warnings once explained (118,733 arrivals, 503,861 prediction rows, public copy in step); Passio time on 81% / 77% / 80% / 82% of non-`gps` arrivals; timetable 708be9d370e2 unchanged; archive complete through Nov 15 (Nov 15 dispatched by hand); weather daily; data repo synced every 25 min except Mon 9:13 to 10:26 AM (GitHub's queue) | DC-028: GitHub kept the chain's next run queued 75 min (the only one of 460 over 1 min): a run now holds its logger while the run it started is queued (the lead, item 5); Friday's South evening under the Connector's label and no Regents Express bus, which no check flagged (a line that logs nothing now is, item 4); one row per line (item 3); Logan Center / Regents Park Apartments, the wrong labels and Passio's times still open; backup refreshed (211 files, 409 MB) |
| 2026-11-13 03:30 | healthy; bus line issues recorded per line (DC-027) | 100% since Nov 12 02:56 (collecting 85%, idle with no bus 15%); all 54 finished runs since Wed 12:32 PM succeeded, every chain hand-off on its first try, no hole between runs; an idle run since 2:05 AM Fri, collecting from 4:15 AM | arrivals: 4,286 on Wed Nov 11 and 4,362 on Thu Nov 12 (the most of any Wednesday / Thursday; Nov 12 the most of any day); whole-database audit 0 errors (111,637 arrivals, 476,007 prediction rows, public copy in step); Passio time on 86% / 84% of non-`gps` arrivals; timetable 708be9d370e2 unchanged; archive complete through Nov 11; weather daily; data repo synced every 25 min except Wed 2:36 to 7:48 PM | DC-027: one row per line (item 3); South's Logan Center and Regents Express's Regents Park Apartments get no row on almost every lap since logging began (about 440 and 145 visits; a rule proposed and tried on a replay, the owner's call); North half its rows both evenings (no North bus 9 PM to midnight Thu); Friend Center/Metra's evening loop under an Apostolic/Drexel label again (12 of 15 weekdays); a dispatched run GitHub never started stopped the data repo's sync chain 5 h 12 min (fixed in both chains); one run's polls not archived (11 min, GitHub's artifact service); Passio's late times and missing downtown times unchanged; backup refreshed (187 files, 379 MB) |
| 2026-11-11 03:45 | healthy; the public data repo's per-day files had the wrong columns since Oct 29 (fixed) | 100% since Nov 10 03:19 (collecting 84%, idle with no bus 16%); all 34 finished runs since Tue 12:32 AM succeeded, every chain hand-off on its first try, no hole between runs; an idle run since 1:29 AM Wed, collecting from 4:15 AM | arrivals: 3,897 on Tue Nov 10 (Tuesdays 3,704 to 4,151; no Apostolic bus in the feed until 6:15 AM; Goldblatt Pavilion bypassed 9 AM to about 4 PM for repaving, per the operator's alert); first whole-database audit (new `tools/db_audit.py`): 102,989 arrivals Oct 8 to Nov 10 and 437,521 prediction rows, 0 errors (0 duplicates, 0 time fields off, 0 predictions without their arrival), 4 old line-days flagged; Passio time on 82% of non-`gps` arrivals; ~103,000 rows; timetable 708be9d370e2 unchanged; archive complete through Nov 9 (the schedule, 12:13 PM Tue); weather daily; Pages deploys succeed again; data repo synced every 25 min; flagged lines check: 0 flags yet | DC-026: the data repo's `scripts/sync.py` read `archive/predictions-*.csv` as arrivals since Oct 29 (all 363 per-day files had the 15 prediction columns, 4,297 rows too many), fixed there (`36126a1`, with a test before every rebuild); health's archive check now also wants the alerts / bus-changes files (`b4e2b58c`); the four Downtown Campus Connector downtown stops still without Passio times; since Oct 27 6 PM Passio's times run late on Central, 53rd Street Express, East and the Connector (5 min ahead, the bus more than 2 min earlier than shown: all lines 4.9% -> 21.3%; E31); wrong-line labels Nov 10: 1 episode, 1.2 bus-hours; issue #1 stayed closed; backup verified (Nov 6, due Nov 13 to 20) |
| 2026-11-10 02:50 | healthy; one archive day lost to a GitHub 503 (fixed) | 100% since Nov 9 02:23 (collecting 82%, idle with no bus 18%); all 78 finished runs since Sat Nov 7 12:38 PM succeeded, every chain hand-off on its first try, no hole between runs; an idle run since 12:32 AM Tue, collecting from 4:15 AM | arrivals: 756 on Sat Nov 7 (Saturdays 929 to 1,065: 1 bus a line all evening), 1,017 on Sun Nov 8 (the most of any Sunday), 3,949 on Mon Nov 9 (Mondays 3,925 to 4,070; Apostolic, Midway Metra, Friend Center/Metra and Red Line absent from the feed until 7 to 7:30 AM); 0 duplicates, 0 rows missing ids; Passio time on 82% / 85% / 83% of non-`gps` arrivals; ~101,800 rows; timetable 708be9d370e2 unchanged; archive of Nov 8 failed on one HTTP 503, dispatched by hand (complete through Nov 8); weather daily; data repo synced every 25 min except Mon 12:22 to 2:57 PM (a run GitHub never started); weekly findings ran Mon 6:50 PM (7 h late), +27 rows, no signal ready | DC-025: archive retry on 5xx (`de1d192f`); since Oct 27 evening Passio publishes no time for 4 Downtown Campus Connector stops (Gleacher Center, River East, Randolph & Michigan, Michigan & Roosevelt) and gives the first stops after a terminal their time under another trip id: the Passio share fell from 85 to 93% to 81 to 85% (the owner may tell Passio); wrong-line labels Nov 9: 4 episodes, 3.5 bus-hours; issue #1 closed Nov 8, reopened Nov 9 for the archive, closed again; backup verified (Nov 6, not due) |
| 2026-11-07 13:00 | healthy; nothing lost since the Nov 5 gap | 100% since Nov 6 12:58 (collecting 54%, idle with no bus 46%); 62 of 62 runs since Nov 5 12:39 PM succeeded, every chain hand-off went through on its first try; an idle run since 10:20 AM Sat, collecting from 3:15 PM for the 4 PM Saturday lines | arrivals: 3,987 on Fri Nov 6 (14 lines, 93 stations, 20 buses; Fridays Oct 16 / 23 / 30: 3,995 / 3,944 / 4,203), Sat Nov 7 48 by 4:25 PM (first bus 3:45 PM, 4 lines; earlier Saturdays 29 to 60 by then); 0 duplicates, 0 rows missing ids; Passio prediction on 85% of non-`gps` arrivals (Fridays 85 to 93%), `gps` rows back to 364 (Nov 4 / 5: 611 / 552); ~96,400 rows; timetable 708be9d370e2 unchanged (last seen Nov 7 05:30); archive complete through Nov 6 (by the schedule, 10:37 AM Nov 7); weather daily; data repo synced every 25 min | `collector-health` issue #1 still open for the Nov 5 gap only (closes itself on Nov 8); DC-024: buses driving another line than Passio's label measured over 12 days (Nov 6: 10 episodes, 7.2 bus-hours, the most of any day), the Downtown Campus Connector's real streets against its drawn line, archive polls holding one bus twice, a false "no new arrivals for 3 h" warning at service starts (fixed `0e0699d3`); backup verified (Nov 6, 151 files; not due) |
| 2026-11-06 03:45 | degraded: one 2-hour gap on Thu Nov 5 (DC-023, fixed); otherwise healthy | 92% since Nov 5 03:43 (collecting 66%, idle with no bus 26%), the only gap 10:39 AM to 12:39 PM Nov 5; every collect run since Nov 2 succeeded; an idle run since 02:35, collecting from 4:15 AM | arrivals: 3,931 (Mon Nov 2), 4,148 (Tue), 4,080 (Wed), 3,656 (Thu, about 310 short in the gap); the week before 3,925 / 4,151 / 3,728 / 4,168 / 4,203; 13 lines and 92 stations each day, 0 duplicates, 0 rows missing ids; Passio prediction on 85% / 85% / 81% / 82% of non-`gps` arrivals (the week before 81 to 92%); ~89,400 rows; timetable 708be9d370e2 unchanged (last seen Nov 6 00:37); archive complete through Nov 4, Nov 5 dispatched by hand; weather daily; data repo synced every 25 min | `collector-health` issue #1 open for the Nov 5 gap (it closes itself once Nov 5 leaves the 2-day window, about Nov 8); the data repo's watchdog issue opened 12:12 PM and closed 1:03 PM Nov 5; owner's report of idle buses at Regenstein checked on the raw polls (DC-023 item 5); off-GitHub backup refreshed (151 files, 314 MB, verified; the one before was Nov 2) |
| 2026-11-04 11:30 | healthy; no alert since Nov 2 | 100% since Nov 3 11:26 (collecting 84%, idle with no bus 16%); 13 buses live at 11:25 AM | arrivals: 4,148 on Tue Nov 3 (13 lines, 92 stations: the most of any day so far), 1,385 on Nov 4 by 10:32 AM, ~82,600 rows; 0 duplicates, 0 rows missing ids; prediction on 85% / 88% of non-`gps` arrivals; health.py data all clear; timetable 708be9d370e2 unchanged (last seen Nov 4 10:33); archive complete through Nov 2 | the daily archive's schedule fires 6 to 10 hours late (Nov 1 16:54Z, Nov 2 20:29Z, Nov 3 18:00Z for a 10:41Z cron), so Nov 3 was not archived yet at 11:30 AM: dispatched by hand (it catches up 85 days anyway, and the health check flags a day only after 2 days) |
| 2026-11-03 04:00 | healthy; no alert in 24 h | 100% since Nov 2 03:42 (collecting 90%, idle with no bus 10%); every finished collect run succeeded; an idle run since 01:15, collecting again from 4:15 AM for the 5 AM buses | arrivals: 3,931 on Mon Nov 2 (13 lines, 92 stations; weekdays 3,700 to 4,200), ~80,400 rows; 0 duplicates, 0 rows missing ids; prediction on 85% of non-`gps` arrivals; health.py data all clear; timetable 708be9d370e2 still in use (last seen Nov 3 01:14); archive complete through Nov 1 (the first day on the new release data-archive-2026-11, built with the recorded timetable) | the DC-022 fix held: the same after-service pattern (buses listed on trips on their way to the garage, last arrival 00:06) raised no "buses but no rows" alert this time; no watchdog alert in the data repo |
| 2026-11-02 01:30 | healthy; the first day with the safety nets (DC-021) | 100% since Nov 1 01:26 (collecting 52%, idle with no bus 48%); 28 of 28 finished collect runs since Nov 1 09:00Z succeeded (2 cancelled were my test dispatches), 1 idle run running; Passio 0 buses at 1:26 AM, next start 5 AM | arrivals: 929 on Sat Oct 31 (5 lines, 37 stations), 776 on Sun Nov 1 (4 lines, 35 stations; Sundays 729 to 856), ~79,600 rows; 0 duplicates, 0 rows missing ids; prediction on 71% / 75% of non-`gps` arrivals; health.py data all clear; timetable 708be9d370e2 recorded Nov 1 03:26 to Nov 2 01:23 (no change since Oct 26); archive complete through Oct 31 (archived with the recorded timetable); data repo synced 06:52Z; weather current; collector-tests green; tag collector-ok = main (686ec5d); off-GitHub backup refreshed (121 files, 259 MB) | two automatic alerts in the first day, both false, both closed by themselves (DC-022, fixed); watch: South's single bus 4314 logged 60 to 71% of its stops through the GPS sweep on Sat / Sun (142 and 107 rows; 4320 the same on Oct 27, 93): Passio did not name those stops for that bus, South's totals stayed normal (201, 177), but those arrivals carry no Passio prediction |
| 2026-11-01 03:30 | risk review (DC-021); found an unreported outage | arrivals Oct 12 to 31 replayed through the new data checks: every daytime 10-minute slot that normally has arrivals had some, except Oct 28 7:40 to 8:10 PM | arrivals.csv 72,792 rows, predictions 312,385 (incl. archive), alerts 19, bus changes 44; 0 rows lost in a guard check of the real branch; first off-GitHub backup 257 MB | DC-021: Oct 28, 7:31 to 8:11 PM, every feed read timed out, about 160 arrivals lost, nobody told; safety nets added (self-test + fallback, no-rows-lost guard, health issue, watchdog, timetable versions, archive 85 days, backup) |
| 2026-10-28 15:50 | healthy | 100% since Oct 27 15:50 (collecting 84%, idle with no bus 16%); 31 of 31 finished collect runs since the last checkup succeeded, 2 running; 13 buses live | arrivals: 4,146 on Tue Oct 27 (the most of any day so far; 92 stations, 13 lines), 2,139 on Oct 28 by 3:33 PM, ~61,100 rows; 0 duplicates (none within 300 s), 0 rows missing stop / bus / route; 10-min prediction (within 300 s) for 73% of non-`gps` arrivals Oct 27, 65% Oct 28 so far: before 4 PM Downtown Campus Connector 46% and Apostolic/Drexel 47% against 68% / 86% the day before, while their arrivals were logged as usual (Passio published fewer times; an operator alert 10:21 AM to 1:13 PM rerouted shuttles around a construction vehicle at 59th & Ellis, "Goldblatt Pavilion boarding"); alerts.csv 14 versions; archive complete through Oct 27 (the DC-018 fix held: today's run succeeded); data repo synced 20:43Z; weather current | gaps only overnight; Midway Metra's last arrival 11:38 AM is its usual midday break (a bus was live again at 3:50 PM); recheck the prediction share tomorrow; DC-017 still open |
| 2026-10-27 17:25 | healthy collector; the daily archive failed for Oct 26 (DC-018, fixed) | 100% since Oct 26 17:25 (collecting 84%, idle with no bus 16%); 78 of 78 finished collect runs since the last checkup succeeded, 2 running; 18 buses live | arrivals: 861 on Sun Oct 25 (5 lines, first bus 4:06 PM; the Sunday before 731), 3,926 on Mon Oct 26 (92 stations, 13 lines), 2,531 on Oct 27 by 4:51 PM, ~58,100 rows; 0 duplicates (none within 300 s), 0 rows missing stop / bus / route; 10-min prediction (within 300 s) for 83% / 75% / 78% of non-`gps` arrivals Oct 25 / 26 / 27; alerts.csv 13 versions (2 new: Nightride Route Alert, Oct 26 4:13 PM and Oct 27 4:06 PM), last seen 4:46 PM; archive complete through Oct 25, Oct 26 failed (DC-018); data repo synced 21:54Z; weather current | newest arrival 34 min old (merges land at each run's end); gaps only overnight and on Sunday until 4:06 PM (normal); Passio published a new timetable on Oct 26 (valid to Nov 26): Apostolic 10 -> 11 stops, Apostolic/Drexel 11 -> 13, the live site already serves them; DC-017 still open |
| 2026-10-25 11:45 | healthy | 100% since Oct 24 11:42 (collecting 44%, idle with no bus 56%: a weekend); 59 of 59 finished runs since the last checkup succeeded, 1 idle run running; Passio 0 buses, next start Sun 4 PM (collecting from 3:15 PM) | arrivals: 3,940 on Fri Oct 23 (91 stations, 14 lines with South Loop Shuttle), 1,067 on Sat Oct 24 (the 6 weekend lines, first bus 3:39 PM; earlier Saturdays 1,018 / 1,029), 6 on Sun Oct 25 by 12:45 AM, ~52,400 rows; 0 duplicates (none within 300 s), 0 rows missing stop / bus / route; 10-min prediction (within 300 s) for 64% / 84% of arrivals Oct 23 / 24, 73% / 90% without the `gps` rows, no line under 40% on any day; alerts.csv 11 versions (3 new Oct 23 3:34 PM: North, Central, East Route), last seen Sun 5:26 AM; archive complete through Oct 24; weather current; data repo synced the last new arrivals 06:35Z (it runs every 25 min, commits only when arrivals change) | gaps only overnight and on Saturday until 3:39 PM (normal); Sat and Sun a collect run from 4:16 AM logged 0 rows: the timetable starts Friend Center/Metra at 5 AM every day, it runs weekdays only (expected, docs/DATA.md "When the collector runs"); DC-017 still open |
| 2026-10-23 14:20 | healthy | 100% since Oct 22 14:20 (collecting 77%, idle with no bus 23%); the 5 newest finished runs succeeded, 2 collecting (chain + :07 backstop, slots a and b), the :37 backstop queued behind slot b as designed; 10 buses live on 5 lines | arrivals: 3,754 on Thu Oct 22 (00:00 to 23:57, 90 stations, 13 lines), 1,924 on Oct 23 by 1:57 PM, ~47,700 rows; 0 duplicates (none within 300 s), 0 rows missing stop / bus / route; before 2 PM 1,737 / 1,753 / 1,749 non-`gps` arrivals on Oct 21 / 22 / 23, with a 10-min prediction for 74% / 79% / 71%; every live line logged 24 to 37 min ago (merges at each run's end); last run 420 polls, 0 errors, 3 failed fetches, alerts 0 of 14 failed; alerts.csv 8 versions, last seen 1:53 PM; archive complete through Oct 22 (5 files a day); weather (Oct 23) succeeded; data repo synced 18:36Z | nothing new; DC-017 still open |
| 2026-10-22 20:09 | healthy | 100% since Oct 21 20:08 (collecting 75%, idle with no bus 25%); the 6 newest finished runs succeeded, 2 running, chain `done:dispatched`; 15 buses live on 8 lines | arrivals: 3,099 on Oct 22 by 7:41 PM, ~45,200 rows; 0 duplicates (none within 300 s), 0 rows missing stop / bus / route, 90 stations and 13 lines today; every live line has an arrival 29 to 35 min old (merges land at each run's end, about every 40 min); predictions with a 10-min lead for 79% of today's non-`gps` arrivals, 182,790 rows; last run: 420 polls, 0 errors, 0 failed fetches, alerts 0 of 14 polls failed; alerts.csv 8 versions, last seen 7:36 PM; archive (Oct 22 run) and weather (Oct 22) succeeded; data repo synced 00:37Z | nothing new since the 17:15 checkup; DC-017 still open |
| 2026-10-22 17:15 | healthy | 100% since Oct 21 17:14 (collecting 75%, idle with no bus 25%); the 8 newest runs succeeded, 18 buses live | arrivals: 3,704 (Tue Oct 20), 4,123 (Wed Oct 21, the most of any day so far), 2,487 (Oct 22 by 5:09 PM), ~44,500 rows; 0 duplicates, 0 rows missing stop / bus / route, 90 stations and 13 lines on Oct 20 and 21; predictions with a 10-min lead (joined within 300 s as docs/DATA.md says) for 70% (Oct 20), 61% (Oct 21), 78% (Oct 22 so far) of arrivals, 76% / 70% / 82% without the `gps` rows (no prediction by design, DC-003); alerts.csv 8 versions, polled live (two new today 4:05 PM: North Route, Central & East Night Ride route modified); archive complete through Oct 21 (5 files a day); data repo synced 21:40Z; weather current | no arrivals 00:00 to about 5 AM on Oct 21 and 22: normal (0 to 15 a night even while the collector ran all night, Oct 10 to 17); Oct 21's lower prediction share is mostly Passio's (359 of the 497 non-`gps` arrivals without a row had no Passio prediction 5 to 15 min ahead in the raw archive); found DC-016, DC-017 |
| 2026-10-20 19:00 | healthy | 100% since Oct 19 18:57 (collecting 87%, idle with no bus 13%); no run failed; no warning besides GitHub's Node.js 20 notice | arrivals: 4,070 (Mon Oct 19, the most of any day so far), 2,912 (Oct 20 by 6:39 PM), 0 duplicates, 0 rows missing stop / bus / route, 90 stations and 13 lines on weekdays; predictions with a 10-min lead for 68% (Oct 19) and 72% (Oct 20) of arrivals; alerts.csv 5 versions, polled live; archive complete through Oct 19 (5 files a day); data repo synced 23:42Z; weather current | collecting only while buses run works: idle Sun night 1:35 to 4:16 AM and Mon night 1:30 to 4:15 AM, 0 arrivals inside an idle window, the first bus of each morning 31 to 44 min after collecting resumed (DC-014 checked); DC-015: 27% of daytime polls empty on Oct 19, some runs 75 to 87% for an hour, but every 30-s window from 5 AM to midnight had a full answer from some run (no data lost); from this PC 24 of 24 polls were full, with or without a cache-buster |
| 2026-10-19 19:45 | healthy; first full day collecting only while buses run (DC-014) | 100% since Oct 18 14:48 (collecting 80%, idle with no bus 20%) | arrivals.csv ~33,600 rows, newest 81 s old, 16 buses live | idle run took over Sun 10:57 AM, started collecting Sun 3:16 PM (45 min before the 4 PM routes) and Mon 4:16 AM (before the 5 AM first trips); Sun night idle 2:36 to 4:16 AM after the last bus; `status` showed a false 60-min gap for a backstop run that idled (fixed: `monitor.py auto_idle`) |
| 2026-10-16 12:45 | healthy; verified and backfilled (owner: "make any changes or fixes needed. Update all data collected if needed") | 100% since the last checkup (`monitor.py status` HEALTHY) | fixes DC-009 to DC-012 on main; Oct 10 to 15 replayed with today's code (tools/replay_day.py, validated on Oct 15: 3,431 of 3,431 arrivals identical) and applied (tools/apply_replay.py, data `2db4cbc`): arrivals +576 (Oct 10 +122, 11 +109, 12 +250, 13 +95; GPS pass rows), predictions +2,248 missed rows, -558 previous-lap rows (502 of them predicted over 15 min early), 160 replaced by a fresher copy; 0 duplicates; eta-<day> assets of Oct 10 to 15 re-uploaded and their summary rows rebuilt (data `da1782b`) | Oct 8 / 9 cannot be replayed (no polls were kept); see DC-002, DC-008, DC-010, DC-011 |
| 2026-10-16 01:11 | healthy | 100% of 31.6 h of actual logging time since the last checkup (83 runs, all succeeded, no gap over 1 min) | arrivals: 3,637 (Oct 14), 3,419 (Oct 15), 0 duplicates, 0 rows missing stop / bus / route, 89 to 90 stations and 13 lines a day; predictions.csv 73,396 rows, 10-min coverage 67% (Oct 13) -> 71% (Oct 14) -> 76% (Oct 15); alerts.csv 3 rows, polled live (last_seen 23 min old); archive through Oct 14 incl. alerts-2026-10-14.csv.gz, Oct 15 due with today's run; data repo synced 03:28Z; weather current | `monitor.py status` HEALTHY; found DC-012; DC-008 checked (watch); DC-011 unchanged; traffic context ends 2026-04-30 (known: the city stopped the dataset, RouteKnower §3.4) |
| 2026-10-14 17:33 | healthy | 100% of 33.9 h of actual logging time (job start to end), no gaps, 145/145 runs since Oct 11 succeeded | arrivals: 3,469 (Oct 12), 3,640 (Oct 13), 2,473 (Oct 14 so far); predictions.csv 46,386 rows since Oct 12 12:20; no duplicate rows; archive complete through Oct 13 | `monitor.py status` said DEGRADED: DC-004, DC-005 (both false or harmless); the data check found DC-006 to DC-011 |

## Errors

### DC-034 Passio's timetable vs the posted schedule (fixed in the app's data, 2026-12-08)

Owner (2026-12-08): "the bus schedules especially 53st are laid out in a confusing way. They are also not following
the posted proper schedule on the UChicago bus schedule. Fix this." Not a collector error: the arrivals are what the
buses did. The error was in the schedule the app showed, which came from Passio's timetable (`708be9d370e2`, in use
since Nov 1). The lead compared it with the University's posted schedule
(https://safety-security.uchicago.edu/en/transportation/shuttle-services, read Dec 8) and the logged arrivals of Oct 8
to Dec 7 (weekdays unless said, Thanksgiving Thu and Fri left out, times before 4:30 AM counted to the day before).
The full table and the rules are in `docs/POSTED-SCHEDULE.md`.

**1. Passio's timetable differs from the posted page on 12 of the 14 lines; where the data can tell, the buses follow
the page.**
- 53rd Street Express: a 7:00 PM trip and none at 6:30 PM; the app said "Scheduled until 7:25 PM". Logged: 28
  departures a day, 7:00 AM to 6:00 PM; the 7:00 PM trip on 0 of 43 weekdays; the 6:00 PM trip on about 30 of 38
  days, and only to about Levi Hall (about 6:11 PM).
- North, South, East: trips from 12 AM to 4:29 AM every night (an old 4 AM NightRide schedule; posted: until 12 AM).
  Logged: 2 arrivals after 12:15 AM in 61 nights (East, Oct 9 and 16). Passio's feed goes empty around midnight
  anyway, so this rests on the page.
- The night lines every 15 min all evening (posted: South every 30; North, East and Central every 15 to 30 until 9 PM,
  then every 30 on the hour and half past). Logged: 2 visits an hour at each route's reference stop with 1 bus on
  weekdays; East and Central often 2 buses 4 to 8 PM on weekends.
- Central's last departure 11:00 PM, ending 11:14 PM (posted: until 12 AM). Logged: buses until about 11:51 PM.
- Friend Center/Metra every day (posted: Mon to Fri). Logged: 0 of 9 Saturdays and 0 of 9 Sundays (the gate's 4:15 AM
  weekend runs that logged nothing, Checkups Oct 25, were this).
- Drexel and Apostolic at 10:00 AM (posted final 9:50; Drexel had no 10 AM visit at its first stop),
  Apostolic/Drexel at 12:20 and 12:30 AM (posted final 12:10), Midway Metra 9:50 to 11:55 AM (posted 5:40 to 9:40 AM;
  a median weekday logs none from 11 AM to 3 PM), the Downtown Campus Connector listed to 12:25 AM (posted 10 PM; last
  arrival about 10:11 PM).
- South Loop Shuttle: posted no service in academic breaks or Summer Quarter, listed by Passio every Friday and
  Saturday. Logged: it ran on both Thanksgiving Break Saturdays (19 and 23 arrivals) and after midnight on Fri Nov 27.
- Red Line/Arts Block and Regents Express agree.

**2. Impact.** Riders: every schedule text (route page hours, "Scheduled until", the buses by hour, Lines by Time) and
Directions' Leave at followed Passio, so they listed trips that do not run (the 53rd's 7 PM, the night lines after
midnight, Friend Center/Metra on weekends) and missed one that does (Central's 11:30 PM). Collected data: none. The
timetable the rows carry (stop lists, `sched_buses_hour`, the forecast tables' timetable columns) is Passio's and stays
so (item 4).

**3. Fix (the lead, app data only).** `data/posted_schedule.json`, the page as data (27939b24); `tools/posted_schedule.py`
applies it to Passio's GTFS (9dd0d07e: posted days, academic breaks, trips off the posted set times or after the final
departure dropped, a missing set time copied from Passio's nearest trip where Passio has at least half of that window's
set times, stops after the posted end plus 15 min cut; 11 tests in `tools/test_posted.py`); `build_gtfs.py --posted`
writes service.json and timetable.json with it (bdf61d82); `pages.yml` deploys with it and collector-tests runs the
tests (822cd491); the committed web/data rebuilt (664aeb96). Dec 8's build: North 13 trips dropped, South 23, East 13,
Central 4 dropped and 1 added, 53rd Street Express 1 dropped and 1 cut, Drexel 1, Apostolic 1, Apostolic/Drexel 2,
Midway Metra 1 dropped and 4 cut, the Connector 6 cut, Friend Center/Metra weekdays only, South Loop Shuttle 16 break
dates. The route page's schedule layout follows (web, then iOS).

**4. What stays Passio's.** Each collect run rebuilds its own web/data from Passio's raw zip before logging
(`collect.yml` "Refresh static network data", no `--posted`), so the stop lists, `route_patterns.json` and
bus_changes' timetable counts are Passio's. So are the archive (`build_gtfs.py --zip`), replays, `build_service_seen.py`
(its `listed` hours), the forecast tables and every research build: scores before and after Dec 8 stay comparable.
One part reads the committed copy: the gate (`service_gate.py`, step "Collect or idle") runs before that rebuild, so it
now reads the posted hours. Day by day for Dec 7 to 14 (service.json at 664aeb96^ against 664aeb96): the scheduled
starts are the same on weekdays; Sat Dec 12 loses Friend Center/Metra's 5 AM and the South Loop Shuttle's 6 PM, Sun
Dec 13 Friend Center/Metra's 5 AM. Friend Center/Metra never ran on weekends, and on Saturdays the night lines keep the
collector on from 3:15 PM to past midnight, so a South Loop bus is logged anyway (rule 1, a live bus). The hours' ends
also shrink (the night lines 4:29 AM to 12 AM), so rule 3 ("feed unreadable during service: collect") ends at 12:30
AM, when the feed is empty anyway. **Accepted**, no collector change. Later the same evening (48014f88): with every
changed day carrying Passio's hours as `listed` (break days too, item 5), the gate reads those, so it decides on
Passio's timetable again: `day_spans` on the committed copy matches a raw build of the same zip on every day Dec 7 to
Jan 10 except Friend Center/Metra's weekends (the posted schedule drops those days; 0 of 18 logged). A local `python tools/build_gtfs.py` without
`--posted` and a commit of web/data would put Passio's hours back into the committed copy (the iPhone app's bundled
schedule, the gate's input) while the site stays posted: POSTED-SCHEDULE.md says to build with `--posted`.

**5. For the lead (web and iOS): buses finishing the final posted trip.** service.json's hours now end exactly at the
posted end (53rd Street Express 6:00 PM, Drexel and Apostolic 10:00 AM, Midway Metra 9:40 AM and 6:40 PM, the
Connector 10:00 PM, the night lines 12:00 AM), while the kept trips keep their stops 15 min longer and the buses often
run later. `core/operating.js` rule 3 (Kit `Operating` the same) keeps a bus on a route that is not scheduled now only
while its trip has a live Passio prediction ahead. Logged arrivals inside Passio's old hours but after the posted end,
Oct 8 to Dec 7, per service day (share with a Passio time): Midway Metra 14.6 (78%), Apostolic 7.4 (92%), 53rd Street
Express 6.5 (78%), the Connector 4.3 (74%), Drexel 1.9 (89%), South Loop Shuttle 1.4 (48%), East 0.6 (50%), Red
Line/Arts Block 0.5 (50%), North 0.4 (68%), South and Apostolic/Drexel 0.1. Before Dec 8 those buses counted as
scheduled. A bus whose trip update has no stop ahead (DC-031: Passio leaves out many of the stops just ahead) would now
leave the map and the arrivals while it still serves the last stops. The share with a Passio time is only a proxy (a
trip update can cover a later stop). Check on a real evening (53rd Street Express 6 to 6:15 PM, Midway Metra 6:40 to
7:10 PM) or with a replay; one fix would be the trips' 15 min grace on the hours operating.js reads. The other rules
that read the listed hours (idle.js's "more than 60 min outside its listed hours", the planner's headway, offroute.js's
detour window) now read the posted ones too. **Fixed** (the lead, 0bfce8c5, 1e72f18b, cbf96678, 69d362ed): where the
posted hours differ, a service.json day keeps Passio's own hours as `listed`, and `core/schedule.js isListedNow` (Kit
the same, iOS in progress) is what operating.js rule 3, offroute.js inListedHours (and so idle.js), eta.js's est.
chain and the planner's headways read, so they behave exactly as before Dec 8; `hoursKey` reads `listed` too, so
idle.json and service_seen.json (keyed by Passio's hours) keep applying. Riders still read the posted hours. Test
"riders read the posted hours; the display rules read Passio's listed hours" (web/tests/route-posted.js): a 53rd
Street Express bus at 6:05 PM with no Passio prediction stays in service. Status: **fixed** (web, sw sb-v2-161).
One gap found the same evening: a day only the posted schedule removes (the South Loop Shuttle's 7 break days, Dec 12
to Jan 2) had no hours at all, so the display rules saw it as out of hours where Passio still lists 6:00 PM to 12:55
AM (a reporting bus without a Passio prediction would have been hidden, and idle.json / service_seen.json had no key).
Such an exception now carries Passio's hours as `listed` (build_gtfs e41b9c77, web/data e3eae45f), read by
`isListedNow` and `hoursKey` (55d00321, sw sb-v2-165; Kit on branch ios-fix3). Riders still see no service.

**6. For the owner** (`docs/POSTED-SCHEDULE.md` "Owner questions"): the South Loop Shuttle on breaks (posted none; it
ran on Thanksgiving Break; the app now shows none on the winter break Fridays and Saturdays, Dec 12 to Jan 2);
University-honored holidays (posted no service; not applied: on Thanksgiving the night lines ran); North, East and
Central 4 to 9 PM (posted every 15 to 30 min, the app keeps Passio's 15 min trips, the logged weekday buses came every
30).

**7. The first posted day, Tue Dec 8 (checked 9 PM, arrivals.csv's rotated part plus the live file, 4,016 rows).** Every
line's logged arrivals fell inside its posted hours (10 min before to 20 min after) except two. The 53rd Street
Express ran exactly the posted grid: 28 departures from Harper Court (NE Corner), 6:59 AM to 6:01 PM, every 30 then 15
(8:00 to 10:30) then 30, first arrival 6:51 AM, last 6:06 PM, no 7 PM trip. Night lines through 8:40 PM (the evening
was still running). Outside: Friend Center/Metra once at 4:46 AM (its 5 AM trip, early), and Apostolic 10:01 to 11:50
AM (39 rows: bus 4313, 6 rows to 10:25, finishing its last run; bus 4538, 33 rows to 11:50, under Apostolic trip
501436; 32 of the 39 from the GPS sweep or the transition pass): a bus Passio kept on the Apostolic label after the posted 9:50 AM
final departure, DC-024's wrong-line labels, not service the posted schedule misses. Riders' hours are posted; the
display rules keep Passio's listed hours (item 5), so such a bus is treated as before.

Status: **fixed** (the app's schedule data, 664aeb96; the web route page 328a7be7 and 4247f4af; item 5 0bfce8c5 to
69d362ed; iOS af55bce0 to cc67c46a, ios.yml 48209370299 green; route page follow-ups 7e2c8b1c to 506f95a5).
`.github/workflows/posted-check.yml` checks the page every Monday (tools/check_posted.py), and `monitor.py status`
prints its last result (7d1fdf3a).

### DC-033 arrivals.csv's first rotation (40 MB, about Dec 8 to 10) would have relabeled every bus change and cut the weekly findings and learned.json to the rows since the rotation (fixed before it happened); when it came (Dec 8) it broke the daily archive's arguments (fixed the same evening)

Found on 2026-12-01 while checking what was left from Nov 30 ("Next: arrivals.csv rotates at 40 MB ~Dec 8-10
(watch)"). `merge_arrivals.py --rotate-mb 40` (collect.yml) moves `data/ground_truth/arrivals.csv` to
`archive/arrivals-<UTC stamp>.csv` once it passes 40 MB and starts it again with the header only. predictions.csv has
rotated twice (Oct 29, Nov 20) without trouble; arrivals.csv never has (35.12 MB on Dec 1, about 0.6 MB a class
weekday). Most readers already join the parts (health.py, db_audit.py, monitor.py, replay_day.py, passio_filler.py,
data_breakdown.py, archive.yml, the logger's seed step, the data repo's sync.py, and merge_arrivals.py's own
duplicate check against the newest archive file). Three did not:

1. **`tools/bus_changes.py merge`** (every collect run) re-classifies EVERY row of bus_changes.csv from arrivals.csv
   alone. Replayed on the data branch (1,018 drops: 835 lasting, 368 with a return time): the run right after the
   rotation would have blanked lasting and returned_min on all of them, and the runs after it would have marked them
   all lasting with no return time. check_merge.py counts rows, so it would not have caught it. Fixed in c150a770:
   merge reads archive/arrivals-*.csv with it, and a drop more than 30 min (LASTING_S) before the log's first arrival
   keeps its labels, so a missing part can no longer relabel the history. Before a rotation the output is
   byte-identical to the data branch's bus_changes.csv; after a simulated one it stays identical. Test
   `merge_after_arrivals_rotation_keeps_the_history` (fails on the old code).
2. **`tools/refresh_model.py`** (every collect run, `web/data/learned.json` on the data branch; not deployed to
   riders) would have refit on the rows since the rotation. Fixed in 783ab172: `model_core.read_dicts` / `count_rows`
   read the rotated parts first (also backtest.py, model_segments.py, model_quantile.py, estimate_speed.py and the
   rk_ scripts). learned.json content identical before and after a simulated rotation (163,485 arrivals). Test
   `test_rotated_arrivals_are_read_as_one_log`.
3. **The data repo's weekly `findings/run_findings.py`** copied only arrivals.csv, so E30, E31, collection_flags.py,
   hidden_buses.py and build_service_seen.py would have run on a few days of arrivals from Mon Dec 14. Fixed in the
   data repo 2d9c3ab: `join_csv` writes the parts and the live file as one arrivals.csv (the live file's header;
   older parts mapped by column name if the columns ever change); byte-identical to the real file before and after a
   simulated rotation.

Impact: none yet (nothing has rotated). Status: **watch**: after the first rotation, check that bus_changes.csv's
lasting / returned_min counts did not drop, that the next findings run's `fetch: arrivals.csv` row count matches
the parts, and that `monitor.py status` and the health issue read the whole log. Manual work: a script given a lone
`git show origin/data:data/ground_truth/arrivals.csv` after the rotation sees only the newest rows; join
`data/ground_truth/archive/arrivals-*.csv` first (docs/DATA.md).

**Watch result (2026-12-08): the rotation happened Tue Dec 8 at 8:49 AM; items 1 and 2 held, item 3 waits for Mon Dec
14, and the daily archive broke (item 4, open).** The 8:50 AM merge (data `61b7f7ee`) moved 186,128 rows (40.0 MB,
through 8:49:18 AM) to `archive/arrivals-20261208-1449.csv` and restarted arrivals.csv with the header; the next merge
(9:30 AM) added the first new rows. Times Chicago.
- bus_changes.csv (item 1): before (`0f81d56a`, 8:09 AM merge), at the rotation (`61b7f7ee`) and at 6:40 PM
  (`6e12cff4`): 1,265 / 1,266 / 1,300 drops, lasting 1,028 / 1,028 / 1,053, returned_min set on 473 / 474 / 487;
  every row of 8:09 AM is still there with the same values (0 changed, 0 gone), and the drops logged after the
  rotation got their labels (0 blank by 6:40 PM). Held.
- learned.json (item 2): fitted on 149,439 arrivals before, 149,613 at the rotation, 151,582 at 6:40 PM (span 61.2 to
  61.6 days). Held.
- The weekly findings (item 3): the Monday Dec 7 run started Dec 8 5:46 AM UTC (its cron 12 h late), before the
  rotation. The first run on the rotated log is Mon Dec 14: check its `fetch: arrivals.csv` row count against the
  parts then. Not yet tested.
- The data repo's sync.py: the public copy holds both parts (Dec 8, 53rd Street Express: 82 rows from the part + 354
  from the live file = 436 in `data/arrivals/2026-12-08/`; Dec 7: 430 = 430).
- `monitor.py status` (6:44 PM): HEALTHY, coverage 100% since Dec 7 6:44 PM. Its data line ("arrivals.csv 0.53 MB,
  ~2,449 rows") counts only the live file now; the newest arrival is right, and between a rotation and the next merge
  (header only) it shows none and raises no alarm. Cosmetic, not changed.
- The `collector-health` issue #1: no data gap, thin-day or detector alarm from the rotation (health.py reads the
  parts); reopened Dec 8 4:03 PM for the archive job only (item 4).

4. **The daily archive passed the rotated parts where `archive_day.py` could not take them (found and fixed
   2026-12-08).** Run `48172014448` (the Dec 8 schedule, 4:02 PM) failed in "Archive finished service
   days": `archive_day.py: error: unrecognized arguments: databranch/data/ground_truth/archive/arrivals-20261208-1449.csv`.
   archive.yml builds `--arrivals <live file>`, then `--gtfs-versions ... --gtfs-store ...`, then appends each
   `archive/arrivals-*.csv`: since f8f0f863 (Nov 1) those two options sit between `--arrivals` (nargs `*`) and the
   parts, so the parts land as stray arguments. It never showed because no part existed until today. Impact: Dec 7 is
   not archived (the release holds Dec 6 and before; no eta, raw-polls, pred-updates, bus-changes, alerts or gtfs
   asset for Dec 7), and every later day fails the same way until the step is fixed. Nothing is lost while the run
   artifacts last (90 days; the job catches up 85 days); health.py's archive check will list Dec 7 from Dec 9 (it checks days up to two days back).
   Fix: in archive.yml move the `for f in databranch/data/ground_truth/archive/arrivals-*.csv` loop to right after the
   first `args=(...)` line (a second `--arrivals` would replace the first, not add to it), then dispatch archive.yml
   once. DC-033's list above counted archive.yml among the readers that already join the parts: it passes them, in the
   wrong place. **Fixed** (the lead, 9294adce): the loop now comes right after `--arrivals`; test
   `archive_yml_passes_the_rotated_arrivals_parts_to_arrivals` in tools/test_collect_yml.py runs the step's own bash
   with a stand-in python and the real parser (fails on the old step, a04ca354). Dispatched run `48200960722`: "2026-12-07:
   113100 prediction updates, 79736 position reports, 236288 table rows (11.1 MB gz), 55 bus drops (43 lasting), 2 alert
   versions -> release data-archive-2026-12"; Dec 6 and before already archived. No other workflow passes the parts.

5. **Off-GitHub backup after the rotation (Dec 8, 9:09 PM).** `python tools/backup.py`: 48 new release assets
   (72.7 MB), 345 files, 639 MB in the backup folder, 62 s; `--check` ok. It holds the rotated part
   (`data-branch/data/ground_truth/archive/arrivals-20261208-1449.csv`, 40.2 MB) next to the live file: backup.py copies
   every file on the data branch, so the parts need no change there. The one before was Nov 30 (542 MB). Next due
   about Dec 15 to 22.

Status: items 1, 2, 4, 5 and the public copy **fixed / held**; item 3 **watch** until Mon Dec 14.

### DC-032 Checkup 2026-11-30: healthy through Thanksgiving Break; the data repo's sync chain (the outside watchdog) stopped 5 days on a run GitHub left queued (fixed; the collect chain guarded too); a parked bus raised a false alarm, two backstops in lockstep left 98 s, break days went unchecked (all fixed); the timetable does not expire on Dec 1
Owner (2026-11-30): "Run a data collection check and revise goal files accordingly along with data breakdown." This
entry is the checkup of both repositories from Tue Nov 17 11:40 PM (DC-029) to Mon Nov 30 about 6 PM: thirteen days,
the first holiday period in the data (Thanksgiving Break, Sat Nov 21 to Sun Nov 29 in `data/calendar.json`). Times are
Chicago (CST). Each day is compared with the same weekday on the four weeks before it that are not break or holiday
days (from Oct 19), per line too; Mon Nov 30 up to 5 PM (the newest merged rows). Stop lists come from the timetable in
use (`708be9d370e2`, rebuilt with `build_gtfs.py --zip`), raw polls from the archive (Nov 18 to 29). Passio's filler
times and the drop in arrivals with a Passio time since Oct 27 are DC-031's (just below); this entry only cites them.
Scripts and downloads stayed off the repo (job folder).

**1. Collector: healthy, no gap that lost a row.**
- Runs: all 404 collect runs that started from Tue 11:40 PM and have finished succeeded: 351 logged (299 started by
  the chain or an idle run, 52 by the cron backstop), 42 were idle runs (32 started by the chain, 10 backstops that
  found no bus), 10 backstops stood down next to a collect run that had just started 114 to 141 s before (rule 5,
  DC-027 item 9a: Sat Nov 21 twice, Sun Nov 22, Mon Nov 23, Thu Nov 26 three times, Fri Nov 27, Sat Nov 28, Sun Nov
  29), and one backstop parked 82 min ran 26 s (Mon 3:14 AM; GitHub has no log for it). The
  pre-flight self-test passed in every run on main's code. 4 failed feed reads in all (2 each in the Sun Nov 22 10:42
  PM and Tue Nov 24 11:52 PM runs, of 420 polls), 0 processing errors, 0 failed alert polls; one push was beaten by
  another run and merged again on top of it (Sat 3:15 PM, normal). One dispatch failed once (HTTP 500, Wed
  Nov 25 10:10 AM) and went through on the next try.
- `monitor.py status` HEALTHY at 5:40 PM Monday: coverage 100% of the 24 h since Sunday 5:40 PM (collecting 93%, idle
  with no bus 7%), 19 buses reporting, newest arrival 4:59 PM. `monitor.py holes --days 14` (397 logging runs, 43 idle
  since Nov 16 5:42 PM): one hole between two logging runs, Sat Nov 28 4:26:01 to 4:27:40 PM (98 s, item 9), and 22
  hand-overs next to an idle run (23 to 57 s, no bus running).
- `collector-health` issue #1: Wed Nov 18 4:01 AM it added South's Nov 17 (DC-029 item 5), closed itself Fri Nov 20
  4:38 AM; reopened Wed Nov 25 2:55 AM for "Buses were in the feed for 420 polls but the run logged no arrival" (a bus
  parked at a stop, item 10), closed itself 4:56 AM. Nothing else in 13 days. The data repo's watchdog issue stayed
  closed (but its chain ran only every 5 to 13 h from Nov 25, item 7).
- `python tools/flag_lines.py --check` ok (137 flags, 0 problems). The high flags' lines (South, Regents Express,
  Downtown Campus Connector, North, the late-time lines) are complete in item 4 except where the operator cut service.

**2. DC-028's hold had its first real test, and bridged a 61-minute queue.** Wed Nov 25 the 7:07 AM run
(`45620428919`) dispatched its successor at 7:48 AM (`45627267853`); GitHub accepted it and gave it a job only at
8:49 AM. At 65 min the older run found no other collect run running (`hold on: no other collect run is running yet`),
kept logging past its 70 min and let go at 8:51 AM, two minutes after the new run's job started (`hold off: run
45627267853 has been running for 1 min`): logger 103 min, 619 polls, 592 rows, `held 33 min past the 70`. No gap,
the 7 to 9 AM rush included. The only hold in the 404 runs.

**3. Database: the whole-database audit is clean.** `python tools/db_audit.py --mirror <data repo clone>` (data branch
at 5:01 PM Monday, public copy synced 4:51 PM): **0 errors**, 1 warning (South's Tue Nov 17, explained by DC-029 item 5
and now in the audit's known list, `aae40270`), 10 known notes; 159,579 arrivals over 54 service days (Oct 8 to Nov
30) and 678,722 prediction rows; the archive complete for all 51 days Oct 10 to Nov 29 (every asset kind); the public
copy's 556 files hold 159,402 rows (the rest came with the 5:01 PM merge). 0 duplicates, 0 rows missing ids, 0 time
fields off.

| Day | Arrivals | Same weekday (median of 4) | Lines / buses | Passio time | Note |
|---|---|---|---|---|---|
| Tue Nov 17 | 4,286 | 4,039 | 13 / 21 | 82% | South 28 (DC-029) |
| Wed Nov 18 | 4,469 | 4,129 | 13 / 21 | 84% | |
| Thu Nov 19 | 4,538 | 3,978 | 13 / 22 | 82% | the most of any day so far |
| Fri Nov 20 | 4,076 | 3,992 | 14 / 21 | 86% | NightRide every 30 min (alert) |
| Sat Nov 21 | 951 | 936 | 6 / 9 | 79% | break begins |
| Sun Nov 22 | 756 | 827 | 4 / 4 | 87% | |
| Mon Nov 23 | 4,535 | 3,962 | 13 / 21 | 83% | full weekday service on a break day |
| Tue Nov 24 | 4,306 | 4,164 | 13 / 22 | 79% | |
| Wed Nov 25 | 4,466 | 4,208 | 13 / 21 | 81% | |
| Thu Nov 26 | 732 | 4,289 | 4 / 5 | 85% | Thanksgiving: the night lines only (item 5) |
| Fri Nov 27 | 770 | 4,043 | 5 / 6 | 84% | the same, plus South Loop Shuttle late |
| Sat Nov 28 | 727 | 936 | 5 / 5 | 85% | one bus a line, from 4:30 PM |
| Sun Nov 29 | 746 | 827 | 4 / 5 | 82% | |
| Mon Nov 30 (4 AM to 5 PM) | 2,628 | 2,451 | 13 / 20 | 86% | classes again |

- The busy weekdays are partly more service (Apostolic/Drexel ran 5 buses where it usually runs 4: 1.23 times its
  median; Midway Metra 1.14; the Downtown Campus Connector 1.13) and partly DC-030's `approach` rows (South 112,
  Regents Express 41 in the window). "Passio time" is the share of non-`gps` arrivals with Passio's prediction:
  79 to 87%, against 91 to 93% a week before Oct 27 (DC-031: Passio's change of Oct 27 5:38 PM).
- alerts.csv: "The North route will be running every 30 minutes" Tue to Thu Nov 17 to 19 evenings (no route named);
  the Connector's Michigan/Randolph stop moved to Columbus/Randolph for street closures Fri Nov 20 11:41 AM to midnight;
  "All evening NightRide routes will be running every 30 minutes" Fri Nov 20, Mon Nov 23 to Fri Nov 27 and Mon Nov 30;
  53rd Street Express every 30 min all day Tue Nov 24 and Mon Nov 30 (first arrival 8:12 AM Monday, usually about 6:55;
  Monday's filed under 38732, Passio's own id for the line, which the app maps, DC-009); Thanksgiving's in item 5. The standing "UGo Bus Route Assistance" alert (773-573-7201) all along.
- `arrivals.csv` is 34.3 MB of the 40 MB that rotates it to `archive/`; at about 0.95 MB a class weekday it rotates
  around Dec 8 to 10 (finals week). The rotation works: `predictions.csv` rotated the same way on Nov 20 5:36 AM (its second time,
  `archive/predictions-20261120-0536.csv`, 40.0 MB), and every reader takes `archive/arrivals-*.csv` too (the collect
  run's seed, health.py, db_audit.py, the data repo's sync.py, which skips any other header; test_merge's rotation
  test). Look at the first collect run after it.

**4. Every line, Wed Nov 18 to Mon Nov 30** (DC-027 item 3's form). Per line: arrivals on the six full weekdays (Nov 18
to 20, 23 to 25) against the sum of their same-weekday medians (the range of the daily ratios), weekends Nov 21, 22, 28
and 29 the same way, Thanksgiving Thu/Fri; the stops logged against the timetable's stop list; the listed service
before midnight with no bus of the line in the feed (5-min bins with a fresh report under the line's label, Nov 18 to
29); Passio's times ("late" = the bus came more than 2 min earlier than the time shown 5 min ahead; all lines 4.8%
before Oct 27 6 PM; at 2 min ahead 38% of buses came more than a minute earlier than shown, 5% before: DC-031's
ground); buses driving another line than their label (DC-024's test, Nov 18 to 29: 12 episodes, 10.2 bus-hours; none
Sun Nov 22, Mon Nov 23 or Thu Nov 26 to Sun Nov 29). Move In Charter did not run.

| Line (route id) | What is wrong (Nov 18 to 30) | Since | Numbers | Status |
|---|---|---|---|---|
| 53rd Street Express (4346) | data complete; Passio's times late; no service Thanksgiving Thu/Fri; every 30 min Tue Nov 24 and Mon Nov 30 (alerts) | Oct 27 6 PM (late) | weekdays 2,447 (median 2,572; 0.78 to 1.04: Fri Nov 20 and Tue Nov 24 one bus), 16 of 16 stops; late 51%; no bus 60 to 105 min of the 745 listed each weekday; Mon Nov 30 first arrival 8:12 AM | Passio's side (late); the service cuts accepted (operator's alerts) |
| Apostolic (5702) | data complete; no service Thu/Fri (medical center line) | | weekdays 1,579 (1,552), 10 of 10; Passio time 89% | fine |
| Apostolic/Drexel (6126) | more rows than usual (5 buses where it usually runs 4); Friend Center/Metra's evening loop under its label three evenings; no service Thu/Fri | Oct 23 (DC-024, labels) | weekdays 4,714 (3,826; 1.05 to 1.39), 12 of 12; bus 4331 drove Friend Center/Metra's loop under this label Thu Nov 19 6 to 8:50 PM, Tue Nov 24 6:10 to 8:50 PM and Wed 6:10 to 7:20 PM (13 to 36 rows filed here each time) | wrong labels kept under Passio's label (`1d837ced`); the extra bus accepted |
| Central (1078) | Passio's times late; one bus on the break weekends | Oct 27 6 PM (late) | weekdays 1,268 (1,258), weekends 974 (1,222: one bus Sun Nov 22, Sat Nov 28, Sun Nov 29), Thu/Fri 220 / 225 (ran as usual), 14 of 14; late 61% | Passio's side (late); break service accepted |
| Downtown Campus Connector (5704) | four downtown stops without a time; Passio's times late; about 17 lasting bus drops a weekday (checked: real); no service Thu/Fri | Oct 27 6:30 PM (stops), Oct 27 6 PM (late) | weekdays 3,478 (3,090), 14 of 14; Gleacher Center, River East, Randolph & Michigan, Michigan & Roosevelt: a time on 59 of 1,020 non-`gps` rows (5.8%; the other 10 stops 83 to 99%); late 35%; no bus 80 to 115 min of the 1,050 listed; lasting drops in `bus_changes.csv` Nov 2 to 20: 16.9 a weekday (Red Line/Arts Block 4.8, Apostolic/Drexel 3.6, every other line under 2). Thu Nov 19: 11 buses over the day, 7 at once in the morning and 3 by 1 PM (drops 9:55 AM to 1 PM), the wind-down 6:45 to 10:24 PM; 16 adds and 14 lasting drops, two buses back after about 2 h. That is the operator's relay service (peak buses leaving, buses moving between lines), not a detection artifact: a lasting drop is a bus that logged no arrival on the line for 30 min after it left the feed | Passio's side (stops, late; `docs/PASSIO-FEED-ISSUES.md`); drops accepted (real) |
| Drexel (5701) | data complete; Fri Nov 20 one bus; no service Thu/Fri | | weekdays 1,044 (1,114; Fri Nov 20 101 of 160), 7 of 7 | fine |
| East (1077) | Passio's times late; one bus on the break weekend | Oct 27 6 PM (late) | weekdays 1,161 (1,052), weekends 797 (1,018: one bus Sat Nov 28, from 4:36 PM), Thu/Fri 211 / 210 (ran), 13 of 13; no bus 110 min Fri Nov 20; late 47% | Passio's side (late); break service accepted |
| Friend Center/Metra (5700) | data complete; its evening loop under Apostolic/Drexel's label three evenings; listed every weekend, never runs then | DC-027 (label); timetable | weekdays 2,080 (1,982), 12 of 12, Passio time 94%; no bus of the line 165 and 175 min Thu Nov 19 and Tue Nov 24 (its loop driven as Apostolic/Drexel); weekends 850 to 955 of the 955 listed minutes with no bus, as every weekend; no service Thu/Fri | labels kept (`1d837ced`); weekend listing accepted (Passio's timetable) |
| Midway Metra (5703) | data complete; Passio's share lower Thanksgiving week | | weekdays 2,953 (2,600), 14 of 14; Passio time 78 / 68 / 69% Mon to Wed Nov 23 to 25 (89 to 96% the other days; DC-031); late 20%; no bus 25 to 115 min of the 580 listed; no service Thu/Fri | Passio's side (DC-031) |
| North (1075) | Passio's time on about half to two thirds of its rows; every 30 min Nov 17 to 19 evenings (alert) | Oct 27 | weekdays 589 (595), weekends 488 (437), Thu/Fri 99 / 103 (ran), 7 of 7; Passio time 57% (median 67%; 81 to 100% before Oct 27) | Passio's side (DC-031) |
| Red Line/Arts Block (5699) | data complete; no service Thu/Fri | | weekdays 3,566 (3,415), 11 of 11; `gps` rows 100 to 287 a day (Wed Nov 25 287 of 610) | fine |
| Regents Express (5715) | its namesake stop now logged every service day; Fri Nov 20 a short evening; no service Thu/Fri (not named in the alert) | | weekdays 293 (270), 7 of 7; Regents Park Apartments 4 to 8 rows a day, all `approach` (DC-030); Fri Nov 20 28 rows, first 6:44 PM (no bus 80 of the 220 listed min) | stop **fixed** (DC-030 holds); the rest accepted |
| South (1076) | Logan Center now logged every day; two listed stops driven on four days only; no evening under another label in the window | | weekdays 1,189 (1,082), weekends 877 (811), Thu/Fri 202 / 228 (ran); Logan Center 4 to 16 rows a day (112 `approach` rows in all, DC-030); Stony Island Parking Lot and 59th St & Metra 8 to 14 rows on Sun Nov 22, Wed Nov 25, Fri Nov 27 and Sat Nov 28, none on the other days (none on the reference days either: a variant few trips drive); 14 or 16 of 16 | Logan Center **fixed** (DC-030); the variant accepted |
| South Loop Shuttle (5716) | Fridays and Saturdays only; short on the break | | Fri Nov 20 29 (30), Sat Nov 21 19 and Sat Nov 28 23 (31; no bus 145 and 70 of the 360 listed min), Fri Nov 27 4 rows, all after midnight (no bus of the line before midnight) | break service accepted |

**5. Thanksgiving Break, the first holiday period in the data: the operator cut service as announced; nothing lost.**
- The operator's alert (first seen Mon Nov 23 7:39 AM, active 8:30 AM to Sat 12:00 AM): "Due to the upcoming
  Thanksgiving Holiday on Thursday 26 and Friday 27, no medical center shuttles will be in service. Also the Midway
  Metra, 53rd Street Express, Downtown Campus Connector, and Redline/Arts routes, will not be in service. The evening
  NightRide shuttles will run reduced service, with a frequency of every 30 minutes." (plus CTA 171 / 172 on a holiday
  schedule, 192 not on Thursday). The NightRide alert ("every 30 minutes for the entire evening") ran every evening
  Mon to Fri.
- What ran: Mon to Wed Nov 23 to 25 full weekday service on break days (13 lines, 4,535 / 4,306 / 4,466 arrivals, each
  above its weekday median). Thu and Fri only the night lines Central, East, North and South, each about its usual
  evening (Central 220 / 225, East 211 / 210, North 99 / 103, South 202 / 228), plus South Loop Shuttle late Friday:
  732 and 770 arrivals, weekend-sized. No bus of Apostolic, Drexel, Apostolic/Drexel, Friend Center/Metra (the medical
  center lines), Midway Metra, 53rd Street Express, the Connector or Red Line/Arts Block in the feed either day, and none
  of Regents Express, which the alert did not name. Sat and Sun the weekend lines, Central and East with one bus each
  (Saturday from about 4:30 PM). Low Thursday and Friday rows are the cut service, not a collection problem.
- The gate: Passio's timetable has no exception for the break (calendar_dates.txt holds only Jan 1, 2025), so on Thu
  and Fri it still listed the weekday lines. The gate collected from 45 min before each listed start and stopped 30 min
  after with no bus, then idled (Thu: 6 runs stopped early, 4 idle runs, 3 stand-downs; logging 1,570 min Thu and 1,620
  Fri against 2,115 to 2,590 on the weekdays): a little runner time, no row lost, and collecting at once when the night
  lines started. The app showed those lines as "Scheduled, no live location" (`core/operating.js`) with the operator's alert
  in full, which is what told riders. Passio will likely publish no exception for the winter break either (Sat Dec 12
  to Sun Jan 3): the same then.
- The calendar: `data/calendar.json` marks Sat Nov 21 to Sun Nov 29 a break and Thu Nov 26 a holiday, so health.py and
  db_audit.py left the cut lines alone (no false alarm), and every forecast-table row carries it (`cal_regime`:
  break / holiday) for the models; nothing in the models was changed. The pause was too wide: it skipped the
  duplicate, missing-id and Passio-share checks too (item 11, fixed).

**6. The timetable does not expire on Dec 1 (rider safety: checked first).** DC-029 read "Passio's feed is valid Oct 31
to Dec 1" from `gtfs_versions.csv`'s `feed_end`. That is feed_info.txt's `feed_end_date`, which Passio rewrites every day
(yesterday to about 30 days ahead: Nov 30's zip says Nov 29 to Dec 30) while the timetable stays the same (content
version `708be9d370e2`, unchanged since Nov 1; today's zip hashes the same), and `gtfs_versions.csv` keeps the first
zip's dates of a version. The service calendars themselves (calendar.txt) run from Jan 1, 2025 to Dec 31, 2027.
- The website: the Pages deploy rebuilds web/data from Passio's zip every day (all 10 days succeeded except Mon Nov 23,
  a GitHub artifact error; the next day's deploy fixed it), so the live `service.json` and `timetable.json` say Nov 29
  to Dec 30 (built 4:36 PM Monday). The web and the iPhone app (Kit `Timetable`) use the feed's end only to add "This
  date is outside the published timetable, so the regular weekly pattern is used" in Leave at and Lines by Time;
  nothing reads it to say "no service" or "not running today". Kit `Schedule` and `core/schedule.js` use the weekly
  hours and calendar exceptions only. The iPhone app downloads the same files daily; its bundled copy (the committed
  web/data, built Nov 9, feed end Dec 9) would only add that note after Dec 9.
- The collector's gate (`service_gate.py`) reads the weekly hours and exceptions, never the feed's end, and the live
  feed decides anyway.
- So nothing within the next 14 days could show riders a wrong "no service". The real gap is the one in item 5:
  breaks are not in Passio's timetable.
- `DATA.md` now says what `feed_end` means (`ec4cea09`).

**7. The data repo's sync chain, and the outside watchdog in it, ran only on its cron for five days (fixed, the stuck run
for the owner to cancel).**
- What: from Wed Nov 25 8:39 AM to Mon Nov 30 5:56 PM `sync.yml` in blobberus/straight-bussing-data ran only when its
  cron fired: 16 runs, 5 to 13 h apart (the longest Mon 3:30 AM to 4:50 PM), instead of every 25 min. The same had
  happened five times for 2.8 to 7.2 h between Fri Nov 20 and Wed Nov 25. Nothing reported it: the watchdog is the thing
  that stopped, and the collector does not watch the data repo.
- Impact: no collected row lost (the collector and its own chain were fine); the public copy lagged up to 13 h; the
  watchdog (`health.py watchdog`, DC-021) that would open an issue if buses ran while nothing collected them looked
  only that often.
- Cause: before dispatching its link each run asked whether another sync was already waiting, and if one was, it
  dispatched nothing. Run `45636422735`, dispatched Wed 8:39 AM, never got a job and is still `queued` (GitHub's side);
  every later run saw it and skipped its link. Each of the five earlier gaps began with the same message next to a
  waiting run that never ran (Fri Nov 20: a cron run replaced the chain's waiting link, then found another listed as
  waiting).
- Fix (data repo): `6a816f25` left out runs waiting over 2 h, and `c698bf8e` drops the check: the workflow's
  concurrency group already keeps at most one run waiting (a newer one replaces it), so a second link cannot make a
  second chain; a run waiting over 2 h is named in a warning. A sync dispatched by hand at 5:56 PM restarted it, and it
  linked on by itself at 6:16 PM. Cancelling `45636422735` was refused by this session's permissions. On Dec 1 GitHub refused it too: `gh run cancel` says "Cannot cancel a workflow run that is completed" and force-cancel "has not been queued yet" (HTTP 409), while the run still shows `queued` with no job; only deleting its record would clear it. **Owner (Dec 1): leave it** (harmless since the fix; the warning names it every run). `monitoring.md` now checks
  the sync cadence in every checkup and has a fix-table row (`d13383cc`).

**8. The collect chain had the same weakness, not yet hit (fixed `2837f4f1`).** A collect run that never gets a job
counted as the newest active run (`_start_key`: not started = newest), so every later run would have become its
follower and dispatched nothing, the cron backstops would have carried collection with holes, and only cancelling the
run would end it. `decide()` now leaves out a run still `queued` 3 h after it was created (a real one starts within the
hold's 90 min; the longest queue seen is 75 min, DC-028). test_chain 33/33.

**9. Sat Nov 28: two cron backstops in lockstep, 98 s without a logger, no row lost (fixed `e175cccd`).**
- What: the 12:47 PM backstop (`46177770708`, slot a) waited 2.5 h behind an idle run in its slot and started at
  3:15:46 PM; the 3:15 PM backstop (`46190611813`, slot b) had started at 3:15:21 PM. Both collected (Saturday's
  listed start within 45 min), the newer led, waited for the older to end, and nothing logged 4:26:01 to 4:27:40 PM.
- Impact: none here: the only bus in the feed, 4314 (Central), stood at one spot until 4:31 PM; first arrival 4:32
  PM. At another time a stop visit inside such a minute and a half could go unlogged.
- Cause: the stand-down (rule 5, DC-027 item 9a) counted only `Collect ground truth` runs as twins, so two backstops
  never stood down for each other.
- Fix: a backstop now also counts when its job started before mine (the same second: the lower run id), so exactly one
  of the pair stands down; the gate reads its own job's start for that. test_chain 33/33, the simulations unchanged.

**10. Wed Nov 25: a bus parked at a stop raised "the detector may be broken" (false alarm, fixed `2cf7deb4`).**
- What: issue #1 reopened at 2:55 AM: "Buses were in the feed for 420 polls but the run logged no arrival" (run
  `45570465960`, 1:44 to 2:54 AM).
- Cause: bus 4331, labeled Apostolic/Drexel and on a trip, stood within 25 m of one spot about 100 m from its line's
  Bernard Mitchell Hospital stop from 12:30 to 3:38 AM. It counted as in service (fresh, within 600 m of a stop of its own line: the rule that
  fixed DC-022's buses driving to the garage) but drove past no stop, so no row was right. It also kept the gate
  collecting from 12:30 to 4 AM (cost only).
- Fix: the logger also writes `moving_polls` (polls with an in-service bus that moved 150 m from where the run first saw
  it, `truth_logger.Moving`) and the check uses it; a status file from an older logger (the `collector-ok` fallback)
  still uses `bus_polls`. That run replayed from its raw polls: 422 polls with the bus, 0 moving. test_truth 74/74,
  test_health 13/13.

**11. Break and holiday days skipped every data check, not only the ones that cry wolf (fixed `42cbad07`).** health.py
paused the whole data check on days `data/calendar.json` marks break or holiday, so duplicates, rows without ids or a
collapse of Passio's share would have gone unflagged through Thanksgiving, and through the three weeks of winter break
(Dec 12 to Jan 3). Now only the gap, thin-day and missing-line checks pause; real data Nov 18 to 30 raises nothing new.
During the winter break a stopped collector is still caught by the run checks and the data repo's watchdog (item 7),
but no longer by the data gap check.

**12. The rest.**
- The tag `collector-ok`: moved six times, `9edbb643 -> b53ebd2c -> 35716213 -> d6aa4f96 -> 17bbe423 -> 2698db0a ->
  8e1fa773` (the last on Nov 20), never refused; main = tag until Mon 5:50 PM. Main's `3a031db0` (DC-031's agent) then
  changed `.github/workflows/collector-tests.yml`, so the first run on newer code that finds main moved past its own
  commit takes the workaround path for the first time (DC-028, a commit with main's files and the old tag's `.github/`):
  **watch**. The first run on newer code is `46544893071` (6:24 PM, on `4a16f809`, with items 8 to 10's changes; its
  pre-flight self-test passed on main's code), ending about 7:35 PM: its "collector-ok" line says whether GitHub took the
  move. Result (lead, 8:25 PM): GitHub took it, `collector-ok: 8e1fa773 -> 4a16f809` by the plain push (the tag move
  sent `3a031db0`'s and `ba1ccbd6`'s workflow changes and was not refused, because main had not moved past the run's
  commit); the next run (`46550411009`, on `137f62c2`) moved it to main again. The workaround path itself is still
  untried: it only runs when main moves past a run's commit during the run after a workflow change.
- Collector tests (`collector-tests.yml`): green on every push since Nov 18 (Nov 20 `0acfb3a0`; today's, the last on
  `ec4cea09`; several cancelled by a newer push).
- Site: every daily Pages deploy succeeded except Mon Nov 23 ("Fetching artifact metadata failed", GitHub's side; the
  next deploy, Tue, fixed it).
- Archive: complete for every day through Nov 29 (six asset kinds a day; Nov 29 archived Mon 5:39 PM, 13 h after its
  cron); weather context daily (Nov 17 to 29, every run green).
- Data repo: the weekly findings ran Mon Nov 23 9:27 PM (cron 11:41 AM, 10 h late), so the public registry covers to
  Nov 22; Monday Nov 30's had not fired by 6:30 PM. Sync: item 7.
- Off-GitHub backup (due since Nov 23): `python tools/backup.py` Mon 6:05 PM, 84 new release assets (99.3 MB), 296
  files, 542 MB in the backup folder, done in 82 s; `--check` ok. The one before was Nov 16 (409 MB). Next due about Dec
  7 to 14.

**13. For the owner.** Cancel sync run `45636422735` in the data repo's Actions tab (item 7; Dec 1: GitHub cannot cancel it, owner: leave it). Still open from before:
send `docs/PASSIO-FEED-ISSUES.md` to Passio (the Connector's downtown stops, the late and filler times: DC-031), and
`git push origin --delete route-search fade-buses heading-fix display-rules` (done Dec 1 with the ios-eta CI branches, every one's work on main). `COLLECT_DISPATCH_TOKEN` stays unset (the
lead's decision, DC-029 item 10); item 7 shows the watchdog it would arm can itself stop.

### DC-031 Passio fills about half its trip update times with the previous stop's time + 2 s since Oct 27, 5:38 PM (Passio's side; app fixed 2026-11-20); the same change left the stop just ahead out of many updates, so fewer arrivals have a Passio time (not a collector error)

Owner (2026-11-20): "The upcoming arrivals seem to be broken when looking at individual routes ... Shouldn't each
station have a predicted arrival time when viewing it?" (2026-11-30): "Run a data collection check and revise goal
files accordingly along with data breakdown." Times are Chicago (CDT until Nov 1, then CST). Data: data branch
`9ce994d5` (predictions.csv + `archive/predictions-*.csv`, arrivals.csv), the release assets `pred-updates-<day>`
and `raw-polls-<day>` of Oct 12 to Nov 29 (`data-archive-2026-10`, `-11`). Scripts: `tools/passio_filler.py`
(`days`, `hours`, `lines`, `late`, `goal`, `mark`), `experiments/routeknower/E34-scripts/est_vs_filler.py`; the
coverage check below stayed off the repo (job folder).

**1. What Passio sends.** In one trip update (one vehicle, trip id and timestamp; entries in stop_sequence order),
most entries now carry no forecast of their own: the time of the entry listed before them + 2 s (sometimes 3).
The rule, the same in the app (web `core/eta.js` `markFiller`, iOS Kit `StationTimes.markFiller`) and the tool:
an entry 0 to 3 s after the previous listed entry's time is **filler**; the entry a filler run copies is its
**head** (a real time, kept); the rest are **normal**.
- Onset: Tue Oct 27, 5:38 PM CDT. Filler was 3 to 5% of the entries each minute until 5:36 PM, 12% at 5:37 and 51%
  at 5:38, and has stayed there (`hours --day 2026-10-27 --minutes 1`).
- Size: 49 to 59% of the entries every day from Oct 28 to Nov 29, the Thanksgiving Break week (Nov 23 to 29)
  included; 4 to 11% a day before (Oct 27: 24%). Passio never stopped it: the live feed had 56 filler entries of 100
  on Nov 20 at about 1 PM and 114 of 199 on Mon Nov 30 at 5:47 PM.
- By line, a week since Nov 2 (the weeks of Oct 12 and 19 in brackets; `lines`): Downtown Campus Connector 87 to
  88% (9 to 10%), North 65 to 73% (3 to 4%), East 61 to 65% (4 to 6%), Red Line/Arts Block 58 to 59% (26 to 30%),
  53rd Street Express 54 to 59% (1 to 4%), Apostolic/Drexel 49 to 51%, Central 47 to 50%, Drexel 43 to 46%, South
  42 to 43%, Regents Express 33 to 43%, South Loop Shuttle 30 to 40%, Midway Metra 18 to 26%; Apostolic 7 to 8%
  (7 to 8%) and Friend Center/Metra 6 to 7% (2%).
- The layout: the update under the bus's own trip id (the one vehiclePositions names) often lists the loop's first
  stop (stop_sequence 1) with the bus's NEXT departure from the terminal, then filler for every later stop, so each
  of them shows that departure: 10 to 45 min for a bus a minute or two away. The stops just ahead sit under the next
  trip id (a few real times, then filler) or are in no update. Examples (Nov 18; time after the real arrival):
  53rd Street Express bus 4326 a minute before Ellis Garage & Ratner (12:08 PM): trip 681003 listed seq 1 at +741 s,
  then seq 2, 3, 8 to 17 at +743 to +765 s (filler); trip 681004 only seq 4 at -142 s; seq 4 to 7 nowhere. Downtown
  Campus Connector bus 12642 two minutes before S Lake Park & E 53rd St (4:03 PM): trip 874028 listed seq 1 at
  +2,739 s and seq 2, 3, 4, 13, 14, 15 at +2,741 to +2,751 s.

**2. Which predictions.csv rows are filler, and how scoring sets them apart.** The collector logs what Passio
shows: `store_predictions` (`tools/truth_logger.py`) passes every entry with a trip id, a stop and a time, and the
pred-updates archive is that log; nothing was dropped or re-keyed. So filler rows are in predictions.csv (and in
arrivals.csv's `passio_pred_*`, and the eta tables' `passio_*`) like any other, with no mark. Share of the rows,
Oct 28 to Nov 29, by lead 1 / 2 / 3 / 5 / 10 / 15 / 20 / 30 min: 64 / 61 / 58 / 54 / 47 / 39 / 33 / 47% (2 to 5%
Oct 12 to 26). To tell them apart, `tools/passio_filler.py` reclassifies each row from the archived trip updates:
a row is joined to its update entry on vehicle + stop + `pred_made_epoch` + `pred_epoch` (not the trip id, which
DC-010's re-matching can change) and gets that entry's kind (filler / head / normal; unknown when no archived entry
matches). `mark` writes a copy with one more column `passio_kind` (predictions.csv or an eta table); `goal` scores
Passio three ways. Scoring rule from now on: report Passio **as shown** (every row: what riders saw) and **without
filler** (Passio's own forecasts) side by side, each with its coverage, and never pool days before and after Oct 27
without saying so. The data files keep their format (no new column, no rewrite).

**3. Effect on Passio's measured accuracy** (`goal`; one sample per arrival and lead; band B = the allowed error too
early to 1% of the lead too late, gross misses out; too late = shown more than 1% of the lead later than the bus
came; [95% interval over days]):

| Goal bin (lead) | Oct 12 to 26, as shown | Oct 28 to Nov 29, as shown | Oct 28 to Nov 29, without filler | filler rows only |
|---|---|---|---|---|
| under 10 (5 min) | band B 16.5% [15 to 18], too late 11% | 15.0% [14 to 16], too late 34% | 22.7% [22 to 24], too late 22% | 8.3%, too late 44% |
| 10-15 (10 min) | 10.3% [9 to 12], 11% | 11.6% [11 to 12], 24% | 14.5% [13 to 16], 18% | 7.9%, 32% |
| 15-20 (15 min) | 11.2% [10 to 13], 10% | 12.7% [12 to 14], 15% | 14.2% [13 to 16], 14% | 9.8%, 16% |
| 20-30 (20 min) | 23.4% [21 to 26], 8% | 25.6% [24 to 27], 10% | 29.7% [28 to 32], 12% | 12.8%, 6% |
| 30-45 (30 min) | 16.1% [14 to 20], 3% | 20.1% [18 to 23], 2% | 24.1% [21 to 27], 3% | 10.9%, 2% |

- Coverage: a time on display 5 min ahead for 80% of the arrivals Passio could have named before, 68% after; a real
  (not filler) time for 77% before, 31% after. At 10 min: 74% -> 64% (real 71% -> 34%).
- Per week (band B as shown under 10 / 10-15 / 15-20 / 20-30 / 30-45, too late under 10): Oct 12 15.9 / 10.8 / 11.9
  / 24.4 / 17.0 (11%); Oct 19 16.6 / 9.7 / 10.5 / 23.1 / 15.6 (12%); Oct 26 (onset Tue) 15.7 / 10.2 / 10.6 / 21.3 /
  15.9 (24%); Nov 2 13.9 / 10.9 / 11.6 / 24.9 / 18.7 (33%); Nov 9 14.9 / 11.4 / 12.2 / 23.3 / 17.8 (34%); Nov 16 15.8
  / 11.6 / 12.4 / 26.5 / 21.5 (34%); Nov 23 (Thanksgiving Break) 15.4 / 13.9 / 17.0 / 31.0 / 25.3 (39%).
- Late by line (5 min ahead, the bus more than 2 min earlier than shown; Oct 12 to Oct 27 5:38 PM vs since, `late`):
  Central 5.0% -> 60.5% (without filler 13.8%), 53rd Street Express 1.1% -> 52.3% (10.6%), East 2.9% -> 47.2%
  (3.5%), Downtown Campus Connector 2.3% -> 35.0% (13.8%), Regents Express 3.4% -> 33.7% (8.8%); all lines 4.5% ->
  21.6% (7.9%; filler rows 33.1%).
- Plain reading: band B as shown hardly moved, because the filler rows (8 to 13% in band B) replaced rows of about
  the same score while Passio's real forecasts got a little better; what changed is the dangerous direction (too
  late under 10 min 11% -> 34%) and how many arrivals get a real forecast at all. This is the "late predictions since
  Oct 27" of DC-026 and E31, and the reason for docs/PASSIO-FEED-ISSUES.md section 2.

**4. Fewer arrivals with a Passio time: the same change, Passio's side.** data-breakdown (2026-11-30) found
non-`gps` arrivals with `passio_pred_epoch` falling from 91 to 93% a week (Oct 12 to 25) to 82 to 86% (from Oct 26),
and predictions.csv rows at 1 min ahead from 89% to 71% on weekdays (DC-025 and DC-026 saw it too). Checked per
arrival without a 1-min row against the pred-updates archive (every entry the collector saw; all carry a vehicle
id), week of Oct 19 against week of Nov 16, weekdays:
- the bus's trip updates were on display but listed **no entry for that stop**: 2.3% -> 17.8% of arrivals (Oct 26
  2.3%, Oct 27 6.2%, Oct 28 18.0%, Nov 27 17.8%);
- the stop was listed under another trip id with a time already more than 30 s past (filler copying a head the bus
  had passed; the collector skips a time a screen would already have dropped, `SHOWN_PAST_S`, as the app does):
  0.9% -> 3.4%;
- no update for the bus at all: 3.1% -> 2.0%; listed with a future time but not taken (the long-standing
  other-trip rule, DC-010): 10.2% -> 6.3%.
Weekends (Oct 24 to 25 against Nov 21 to 22): rows 88.0% -> 70.5%; missing stop 2.5% -> 12.6%, past time under
another trip id 1.2% -> 11.0%. So the drop is Passio publishing no time (or only a stale copied one) for the stop
just ahead, not the collector dropping or re-keying entries: no collector fix, no replay. It is also DC-025's "first
stops after a terminal under another trip id" and the four Connector stops without times.

**5. What the app does now (2026-11-20).** Filler is never shown as a live time: data/live.js `parseTrips` marks it
(`31653d29`) and every list that shows a time skips it: route and stop pages and Nearby (`9b142ce0`, `d1fa6aa8`),
bus-near alerts (`efc38220`), Directions (`2698db0a`), the Current trip timeline (`5bff1b02`), the bus menu
(`8e1fa773`); a live time at a stop the bus already passed is no anchor (`a7f7e245`). Those stops get the app's own
estimate ("~5 min" + "est.", from where the bus is and the timetable's ride times, scaled to its real live times);
past 10 min (`EST_MAX_MIN`) no minutes, "3 stops away" + "Not live". iOS Kit the same (`12ed8dc8`, `15c80bfe`,
`9457d6ab`, `3b260585`, `7654fd7b`, `24086ee9`). RouteKnower E34 measured it: on the filler rows of Oct 28 to Nov 29 (212,072 rows, replayed through the shipped `eta.js`), where the app
gives minutes, band B 7.5% (filler) -> 16.7% (app) 5 min ahead and 6.0% -> 14.5% 10 min ahead, too late 44% -> 38%
and 32% -> 9%, late more than 2 min 33% -> 16% at 5 min; past 10 min the app shows no minutes, rightly (its
estimate there would be too late 31 to 51% of the time at 20 to 30 min, filler 2 to 6%). Worse than filler on
North and the Downtown Campus Connector, where the timetable's ride times near the loop's end are too long
(RouteKnower E34).

**6. Told to Passio.** docs/PASSIO-FEED-ISSUES.md section 2 rewritten with these numbers (`ead8f97c`); the owner
sends it.

**Status.** open on Passio's side (still 57% of the live entries on Nov 30); app fixed 2026-11-20 (item 5); tool
`abc12a25`, `0acfb3a0`, `73bfcdda` (`goal`, `lines`), its tests in Collector tests (`3a031db0`); docs/DATA.md
(`0e4eb745`). Owner: send docs/PASSIO-FEED-ISSUES.md; decide GOAL-AND-METHOD 1.4 decision 3 (which Passio a model
must beat).

### DC-030 South's Logan Center and Regents Express's Regents Park Apartments logged: the closest-approach rule (source `approach`, fixed); a week's replay adds 134 rows and changes no other row

Owner (2026-11-17): "resolve all issues and things addressed to me on my behalf". The lead decided DC-027 item 4 on
the owner's behalf: ship the closest-approach rule, window `NEAR_M` (120 m, the transition rule's), as a new `source`
value `approach` so the rows can be counted, sliced or dropped, after a week's replay that adds rows and changes none.
Times are Chicago (CST). Scripts and replay files stayed off the repo (job folder).

**1. The rule (`Tracker._closest_row`, `tools/arrival_detector.py`; constants `APPROACH_*` in `tools/arrivals_lib.py`).**
While Passio names a stop as a bus's next stop, the bus's reports are kept with their distance to it (up to 30 min,
`APPROACH_HIST`). When Passio moves on (a forward switch, a new lap, or a new trip id) while the bus is more than
120 m away and no rule could time the stop (the transition rule found no report within 120 m among the 8 it keeps),
the stop gets an `approach` row at the bus's closest report, the earliest one within 10 m of the closest
(`APPROACH_TIE_M`; a bus that stops off the stop point arrived when it got there), if all of these hold:
- that report was within 120 m (`NEAR_M`);
- the distance fell and then rose by 15 m (`APPROACH_MOVE_M`): it drove past, never a bus that stood off the stop all
  along or started there;
- the bus moved the route's direction there (not the far side's stop);
- the bus was on its route's drawn line, within 40 m of `web/data/shapes.json` (`APPROACH_LINE_M`, the app's own
  "on its line", `web/js/map/track.js` `ON_M`): never a parallel street or a lot off the route (item 3);
- it got into and out of that dip at no more than `MAX_SPEED` (30 m/s): not a GPS jump (item 3);
- no row of that bus at that stop within 15 min, and no GPS-sweep visit of it waiting.
Dwell = how long it stood still at that closest point (0 = drove by); `prev_*` = the link the rules had at that report;
Passio's times are looked up as for a transition row (the previous-visit rule of DC-011 also knows the bus's earlier
`approach` visits). The row is held 10 min (`APPROACH_HOLD_S` = `GPS_HOLD_S`) and dropped if any other row of that bus
at that stop appears within 15 min. A trip change where the new trip names the same stop (Passio renamed it on the
way there) is left to the new trip's own reports. No list of stops.

It is purely additive, like the GPS sweep: it changes none of the rules' state (stops done, the next stop's link, the
bus's last arrival and visits) nor the sweep's checks; a run seeded from the CSV reads `approach` rows only for the
rule's own duplicate check; `merge_arrivals` ranks `approach` below every other source (`SOURCE_RANK`: approach 0,
gps 1, the rules 2), so any other row of the same visit stays, in the shared file and inside one run's file.

**2. Replay Nov 10 to 16 (`tools/replay_day.py`, the same artifacts and seed for both codes; base = origin/main
`9edbb643`, new = this change).** Arrival rows: every base row identical in every field, none removed, only
`approach` rows added; every added row is at a stop of its bus's labeled line's route order (`route_stops`).

| Day | base rows | new rows | identical | changed | removed | added (`approach`) | predictions rows added (all for added arrivals) |
|---|---|---|---|---|---|---|---|
| Tue Nov 10 | 3,897 | 3,917 | 3,897 | 0 | 0 | 20 | 80 |
| Wed Nov 11 | 4,255 | 4,281 | 4,255 | 0 | 0 | 26 | 136 |
| Thu Nov 12 | 4,362 | 4,390 | 4,362 | 0 | 0 | 28 | 101 |
| Fri Nov 13 | 3,650 | 3,662 | 3,650 | 0 | 0 | 12 | 39 |
| Sat Nov 14 | 926 | 939 | 926 | 0 | 0 | 13 | 51 |
| Sun Nov 15 | 715 | 728 | 715 | 0 | 0 | 13 | 75 |
| Mon Nov 16 | 3,963 | 3,985 | 3,963 | 0 | 0 | 22 | 101 |
| week | 21,768 | 21,902 | 21,768 | 0 | 0 | 134 (0.6%) | 583 (0 removed, 0 changed) |

The two stops (rows per day, base -> new; the stop before and after for the number of laps):
- South at Logan Center (8589): 0 -> 7, 0 -> 14, 2 -> 13, 0 -> 2 (Friday's South evening ran under the Connector's
  label, DC-028), 0 -> 7 (Saturday's bus 4314, which Passio names at few stops), 0 -> 13, 0 -> 14: 2 -> 70 in the week,
  against 84 rows at Cottage & 61st before it and 88 at South Campus Residence Hall after it (about 80% of the laps).
- Regents Express at Regents Park Apartments (8578): 0 -> 6, 6, 5, 0 (no service Friday, DC-028), 0, 0, 3: 0 -> 20,
  against 29 at the stop before and 32 after (about 65%; the laps without a row were not checked one by one).

All additions by line and stop, with the bus's distance from Passio's stop point and its speed at the closest report
(from the raw polls), and the bus's distance from its drawn line:

| Line | Stop | added | distance m | speed m/s | off its line m |
|---|---|---|---|---|---|
| South | Logan Center | 68 | 53.5 to 78.4 | 0.0 to 8.5 (median 5.1; 4 stood 5 to 35 s) | 0 to 5.5 (the stop point is 56 m off the line) |
| Regents Express | Regents Park Apartments | 20 | 79.4 to 102.6 | 0.0 to 8.6 (11 stood 4 to 56 s) | 3 to 18 |
| Downtown Campus Connector | UCHICAGO Medicine - River East | 17 | 55.3 to 114.1 | 0.0 to 8.4 (7 stood 5 to 50 s) | 0.5 to 39.2 |
| East | Regents Park Apartments | 4 | 71.5 to 80.1 | 0.1 to 6.3 (3 stood 14 to 26 s) | 17 to 33 |
| Downtown Campus Connector | E Randolph St & S Michigan Ave, S (Upper) Wacker Dr & W Adams St, N (Upper) Wacker Dr & W Madison St | 3, 3, 1 | 49.8 to 88.4 | 0.1 to 6.3 (4 stood 15 to 38 s) | 3.5 to 39.7 |
| Midway Metra | Press Building | 3 | 110.1 to 117.1 | 3.7 to 4.3, then stood 18 to 48 s | 3 to 19 |
| Apostolic/Drexel | 57th Street & Drexel (NB) 2, Apostolic Lot 2, Goldblatt Pavilion, Comer Children's Hospital, 58th Street & Drexel, Wyler Pavilion 1 each | 8 | 44.7 to 117.5 | 0.6 to 6.4 | 1.0 to 38.4 |
| East | Hyde Park Places Apts | 2 | 115.7 to 116.9 | 7.6 to 8.8 | 20 to 29 |
| Apostolic, Drexel, Red Line/Arts Block, South Loop Shuttle | one stop each (two for Apostolic) | 5 | 10.9 to 113.4 | 0.1 to 10.7 | 2.1 to 37.0 |

By distance: 1 within 40 m (no other rule had it), 49 at 40 to 60 m, 50 at 60 to 80, 22 at 80 to 100, 12 at 100 to
120. 121 of the 134 have a previous-stop link, 106 a Passio time; none has a blank trip id.

**3. What changed from DC-027's proposal, and why.**
- **Additive, not a `transition` row through the rules' state.** The first version (the prototype's way: `_arrive`,
  the stop marked done, the next stop linked to it) changed rows on the replay: Nov 10 15 rows, Nov 11 3. Twelve were
  the next stop's link moving to the new row (53rd Street Express's Logan Center now from Goldblatt Pavilion), the
  rest re-timed or re-sourced: two `pass` rows became `gps`, two `transition` rows became the new row 1 and 18 s
  earlier, and the Connector's River East row of Nov 11 10:30 AM came from another run (4 s earlier, dwell blank).
  Causes, traced on the run files: a seeded new row of the lap before marked the stop done for the next lap (the
  Connector keeps one trip id for every lap; on run `43054029611` the base logs River East and the first version did
  not), the next stop's link and the bus's last arrival moved, and the merge kept the richer copy. DC-027's prototype
  (6 rows re-timed by up to 8 s, 5 `gps` rows became `transition`) is consistent with the same mechanisms plus the
  merge rank (a `transition`-labeled row beats the sweep's row of the same visit); it was not rerun. With the
  additive rule: 0 changed.
- **On its line (40 m from the drawn route).** The additive rule without it added 231 rows in the week; 91 were 40 m
  or more off their line: Midway Metra at 59th St & Kimbark / Lab School 18 (57 to 67 m off at 3.7 to 11.3 m/s, never
  stopping: a street the line does not stop on; the line logs that stop within 40 m on 118 of its 133 visits),
  Goldblatt Pavilion 46 on five lines (46 to 73 m off: Apostolic/Drexel's 18 stood 42 to 934 s, layovers off the route
  at the loop's end; 53rd Street Express's 9 drove by at 3 to 10 m/s), the Connector at N (Upper) Wacker Dr & W
  Madison St 8 and River East 2 (43 to 83 m off), Friend Center/Metra and Apostolic at Wyler Pavilion 3 (91 to 98 m
  off), and 14 at 10 other stops. A speed limit (the lead's example) could not separate them: South drives past Logan
  Center at up to 8.5 m/s, Midway Metra's parallel street passes start at 3.7 m/s; the distance from the line does
  (South 0 to 5.5 m, Midway Metra 57 to 67 m). 3 more gave way to a later rule row of the visit (the hold, below).
- **GPS jumps.** 3 rows, all Apostolic at Apostolic Lot (Nov 11 9:26 AM, Nov 16 6:43 and 7:12 AM): one report about
  100 m from the stop between reports 450 m away 9 s apart. Dropped.
- **Held 10 min.** Nov 10 5:14 PM, Apostolic/Drexel at 57th Street & Drexel (NB): the same run logged the visit as a
  `transition` 1 s after the new row's time; the arrivals merge kept the transition, but the new row's Passio rows
  (earlier arrival, so "fresher" for `merge_predictions`) replaced the transition's 5. Now such a row is dropped.
- Left as is: the 12 rows at 100 to 120 m are the least certain (the window the lead set): Midway Metra at Press
  Building stood 18 to 48 s 110 to 117 m from the stop point on three evening laps; East at Hyde Park Places and the
  South Loop Shuttle drove by at 7.6 to 10.7 m/s on their line. Slice them by `source` and distance if needed.
- Left as is: if one run logs a visit only as `approach` and an overlapping run by a rule, `merge_arrivals` keeps the
  rule's row, and `merge_predictions` keeps the fresher copy of each Passio row as it does between any two runs (the
  same Passio updates, the arrival time some seconds apart). Not seen in the week's replay after the line test.

**4. Every reader of `source` and of the row schema.** Changed: `tools/db_audit.py` (`SOURCES`: an unknown source was
an error), `tools/merge_arrivals.py` (the rank), the advice texts of `stops_missed` and `stops_rarely_logged` in
`tools/collection_flags.py` and `data/labeled/collection/README.md` (this rule fills only the stops Passio named that
buses pass 40 to 120 m off). Unchanged and fine: `truth_logger.py` (`schema_errors` counts feed shape, not rows),
`check_merge.py` (counts and columns), `collector_selftest.py`, `merge_predictions.py`, `health.py` and
`collection_flags.py` (only `gps` and `pass` are special), `build_eta_dataset.py` / `model_core.py` (no source
filter), `replay_day.py`, the E19 to E31 scripts (they skip `gps` only), `truth_stats.py` / `rk_data_audit.py`
(counts). The data repo (fresh clone): `scripts/sync.py` copies every row whatever its source, `viewer.js` shows rows
without reading it, `algorithm-test/` reads the forecast tables and predictions, `findings/` runs this repo's scripts:
nothing to change there. `tools/apply_replay.py` gains `--only-source` (item 6).

**5. Tests.** `tools/test_truth.py` 73 (61 before): a stop passed 85 m off with a late switch (one row at the closest
report), the same with a trip change 1.4 km on, a bus parked off the stop (none), a parallel street (none), a visit
already logged or already an `approach` row in the CSV (none), a later rule row of the visit (the held row dropped),
a switch while the close report is kept (the transition row, unchanged), a bus stopping 80 m off (time and dwell), the
far side's direction (none), a GPS jump (none), the whole lap with and without the rule (every other row identical),
the merge ranks and the seed. `test_merge` 13, `test_replay` 6, `test_db_audit` 11, `test_apply_replay` 4,
`test_collection_flags` 17, `collector_selftest.py` ok.

**6. Backfill (add-only), Wed Nov 18 5:55 AM: data branch `5cdefd10`.** Every day whose run artifacts are still kept
(raw polls since Oct 10, 90 days) was replayed with this code (`tools/replay_day.py`, Oct 10 to Nov 17, 39 days) and
only its `approach` rows went in: `python tools/apply_replay.py --data-dir <data checkout> --replay-dir <replays>
--day 2026-10-10 ... 2026-11-17 --only-source approach`. Result: `arrivals_added=722 arrivals_replaced=0
predictions_added=3417 predictions_replaced=0 arrivals_skipped_logged=0` (no live row of the bus at the stop within
15 min of any of them); `check_merge.py verify`: ok, no rows lost; the commit only adds lines (722 + 3,417, 0
removed). By stop: South at Logan Center 380 (39 days; 22 rows there before in 40 service days), Regents Express at
Regents Park Apartments 114, the Connector at River East 51, East at Hyde Park Places 30 (the 100 to 130 m band, item
3), Midway Metra at Press Building 15, 132 at other stops; all with a trip id, 665 with a
previous-stop link, 611 with a Passio time (Oct 10 and 11 had no prediction log). The time's report can be up to
10 m farther than the closest (`APPROACH_TIE_M`): 6 rows are 121 to 126 m from the stop point. Oct 8 and 9 have no
polls left, so their visits stay missing. `db_audit.py` before and after: 0 errors (125,188 -> 125,910 arrivals,
530,670 -> 534,087 predictions rows); new note: arrivals.csv now has a block of 722 older rows at its end (sort by
epoch, as for the Oct 16 replay). Side effects: the next collector merge re-classifies 3 of the 1,249 `bus_changes`
rows (computed on the dry run: a drop's bus back on its route 23 to 27 min later instead of 31 to 33, `lasting` 1 ->
0), and the public data repo's per-day files of those days gain the rows at its next sync. Not done: the forecast
tables of those days (`eta-<day>.csv.gz` and their `data/eta/summary.csv` rows) still have the old labels; rebuild
them per docs/DATA.md "Replaying a day" if a model needs the new visits there.

**7. Live.** Main reached `72231765` / `975ae8fc` at 12:14 AM Wed Nov 18. The first run on it (`44253452893`, 12:43
AM) passed the pre-flight self-test on main's code and idled (no bus). The first logging runs: `44276456804` (3:29 AM,
main `35716213`: self-test ok, no bus for 30 min, 0 rows) and `44283689247` (4:15 to 5:25 AM: self-test ok on main's
code, `logger: 70 min, 420 polls, 31 rows, 0 errors, 0 failed fetches`, merge `added=31 replaced=0`, predictions
`added=88 replaced=0`, `check_merge: ok, no rows lost`, pushed `165bb5b..01bfe5f`, `run healthy (fit for the
collector-ok tag): True`, so `schema_errors` 0 and `health run: all clear`; collector-ok already at `35716213`). No
`approach` row yet in those morning rows (few buses, none of the two stops' lines: South runs about 4 PM to midnight,
Regents Express about 5:30 to 10 PM); the evening's rows at Logan Center (8589) and Regents Park Apartments (8578) are
to be checked after 10:30 PM.

**8. First evening, Wed Nov 18 (rows merged to 10:27 PM).** 17 live `approach` rows: South at Logan Center 8 (13 rows
each at the stops before and after it: 8 of about 13 laps, 62%; the week's replay 80%, its days 44% to all laps; South
runs to midnight), Regents Express at Regents Park Apartments 5 (of 7 laps, 71%; replay 65%), Regents Express at E 56th
St & S Hyde Park Blvd 2, the Connector at River East 1, Apostolic at Apostolic Lot 1; 15 with a Passio time, 12 with a
previous stop. No other row changed: of the 125,911 lines at the backfill commit `5cdefd10` all but one are unchanged,
and that one (Drexel at 58th Street & Drexel, 5:25 AM) only took `dwell_s` 0 for blank from an overlapping run's copy,
source unchanged; `db_audit.py` 0 errors (130,133 arrivals, 552,550 predictions rows).

**Status.** fixed (`72231765`, `975ae8fc`); backfilled Oct 10 to Nov 17 (item 6); live since Nov 18 (items 7 and 8).

### DC-029 Checkup 2026-11-17: healthy, no gap since Monday noon; DC-028's fixes held (no run needed the hold, the fallback tag follows main); the Collector tests workflow red since Nov 16 (a test hook Linux ignored: fixed); South's Tuesday evening driven under Apostolic/Drexel's label (accepted); an East alert filed under North's id (Passio's side)
Owner (2026-11-17): "Run a data collection [check] and resolve all issues". This entry is the checkup of both
repositories from Mon Nov 16 2 PM (DC-028) to Tue Nov 17 11:40 PM, and the first full day on DC-028's fixes. Times are
Chicago (CST). Mon Nov 16 (whole day now; DC-028 stopped at 2 PM) is compared with the Mondays Oct 19, 26, Nov 2 and 9,
Tue Nov 17 (to 11:20 PM, the newest merged rows) with the Tuesdays Oct 20, 27, Nov 3 and 10 to 11:20 PM, per line too.
Stop lists come from the timetable in use (`708be9d370e2`, rebuilt with `build_gtfs.py --zip`); Nov 16's raw polls from
the archive, Nov 17's from the 30 finished runs' artifacts (the archive builds the day tomorrow). Scripts and downloads
stayed off the repo (job folder).

**1. Collector: healthy, no gap.**
- Runs: all 48 finished collect runs from Mon 2:07 PM to Tue 11:27 PM succeeded (39 started by the chain or an idle run,
  9 by the cron backstop). 47 logged (45 the full 70 min, 2 stopped early with no bus running: Mon 11:35 PM to 12:32 AM
  and Tue 12:16 to 12:48 AM), 1 was an idle run (Tue 12:47 to 3:20 AM). The 47 logging runs had 0 processing errors, 1
  failed feed read (Mon 11:04 PM run `44021522709`, 1 of 420), 0 failed alert polls, no rejected push and `health run:
  all clear` each; the pre-flight self-test passed in all 48 on main's code. Every chain hand-off went through on its
  first dispatch (none that GitHub ended without a job), 9 runs stood down as followers of a backstop, none needed the
  stand-down of DC-027 item 9a. Two runs are logging now (the 10:56 PM chain run and the 10:40 PM backstop, job 11:27
  PM).
- Gate: collecting to Tue 12:48 AM (last arrival 12:00 AM, East), idle 12:47 to 3:18 AM, then collecting again because
  one bus reported at 3:18 AM (12645, labeled the Connector; the 3:18 AM run logged 70 min and 0 rows; Monday the same at
  3:22 AM, DC-028 item 6); first arrivals Tue Friend Center/Metra 4:37 AM, Drexel 4:59, Apostolic 5:12. `monitor.py
  status` HEALTHY at 11:37 PM, coverage 100% of the 24 h since Mon 11:36 PM (collecting 89%, idle with no bus 11%), 6
  buses reporting. `monitor.py holes --days 3`: no gap between two logging runs after Monday's noon gap (DC-028 item 5);
  one hand-over next to an idle run, Tue 12:47 AM (55 s, no bus running).
- `collector-health` issue #1: open for Monday's gap only, closes itself once Nov 16 is more than 2 days old (about Thu
  Nov 19 5:27 AM). Its text now says "12:10 PM to 12:40 PM" (at 1:57 PM Monday it said 12:30: the 12:30 slot was not yet
  80 min old, the merge lag the check allows). Wednesday's check should add Tuesday's South (item 5): `health.py data
  --now <Wed 6 AM> --dry-run` on the data at 11:26 PM says "South logged 27 arrivals on Tue Nov 17 (usually about 172)".
  The data repo's watchdog issue stayed closed.
- Data repo: 80 sync runs Mon 2:11 PM to Tue 11:36 PM, 79 succeeded, 1 running, none cancelled, at most 38 min between
  two starts. The weekly findings ran Mon 7:01 PM (cron 11:41 AM, 7 h 20 min late, as the archive's cron): the data
  repo's flag registry now reads 143 active flags, 41 high (newest check Nov 16); the live repo's copy stays at Nov 13
  (137). The secret `COLLECT_DISPATCH_TOKEN` is unset (the lead's decision, item 10).
- Timetable `708be9d370e2` unchanged (last used Tue 11:26 PM; Passio's feed is valid Oct 31 to Dec 1, recheck it next
  time). Weather context daily (Mon 3:05 PM, Tue 1:53 PM). Site: every deploy succeeded.
- Flagged lines: `python tools/flag_lines.py --check` ok (137 flags, 0 problems); the high flags' lines in item 4.

**2. DC-028's fixes over a full day: all held; none had to act.**
- The hold (rule 7 of `collect_chain.py`): 44 of the 47 logging runs reached their 65-min check and each found another
  collect run running (`hold off: run N has been running for 24 to 35 min`; the 2:07 PM run started on the code before
  the hold, the two that stopped early never reached 65 min). No run held: no `held N min` summary, no `Logger held past
  70 min` notice, no `held` line in `status`. GitHub gave every dispatched run its job within 3 to 5 s (39 of 39). The 9
  backstops waited 4 to 68 min, each starting 2 to 4 s after the run of its slot ended: a park in the concurrency group,
  not GitHub's queue, so `monitor.py`'s queued-run warning had nothing to say. The hold's first real test is the next
  time GitHub queues a run.
- The tag `collector-ok`: Monday afternoon GitHub refused three moves, all by runs on code from before the workaround
  `14854d0d` (the 3:59 PM run on `4db57387` and the 5:10 PM run on `3c6bc0b0`, as DC-028's recheck says, and the 4:30
  PM backstop on `3c6bc0b0`); the 5:50 PM run moved it `714d7f7b -> 7bef8ef6` (DC-028's recheck), the 7:42 PM run
  (`43988301782`, the first on `9edbb643`) `7bef8ef6 -> 9edbb643`, and the 39 collect runs that ended since logged
  `collector-ok is already 9edbb643...`. Main did not move from Mon 6 PM to Tue 11:46 PM, so the workaround path (a
  commit with main's files and the old tag's `.github/`) has still not run on GitHub; tag = main `9edbb643` at 11:40
  PM (`git ls-remote`). Main moved at 11:46 PM (the lead's commits, then `3a92a6b9`): the next runs show whether
  GitHub refuses those moves and the workaround works.
- The watchdog counts only running runs: the data repo's 11:17 PM sync logged `2 collecting run(s), 0 idle, 1 queued or
  waiting` (the parked backstop counted as waiting, not collecting) and `all clear`.
- The zero-line rule (a line that usually logs 20 or more and logged none): no line logged none on Monday or Tuesday
  (the fewest, South 27 on Tuesday), so it raised nothing; the finished Monday raised only the gap.

**3. Database: the whole-database audit is clean.** `python tools/db_audit.py --mirror <data repo clone>` (data branch at
Tue 11:26 PM, public copy synced 10:51 PM): **0 errors, 0 warnings**, 11 known notes (DC-028's included); 125,087
arrivals over 41 service days (Oct 8 to Nov 17) and 530,371 prediction rows, 38 archived days; the public copy's 437
files hold 125,011 rows (the 76 newer rows came with the 11:26 PM merge, after its sync). 0 duplicates, 0 rows missing
ids, 0 time fields off.
- Mon Nov 16: 3,963 arrivals (Mondays 4,070 / 3,925 / 3,931 / 3,949; about 120 lost in the noon gap), 13 lines, 92
  stations, 20 buses, `gps` rows 253, Passio time on 82% of non-`gps` arrivals (Mondays 83 to 93%). Archive: 108,111
  prediction updates, 70,891 position reports, 55 bus drops (40 lasting), 2 alert versions.
- Tue Nov 17 to 11:20 PM: 4,193 (Tuesdays to then 3,621 / 4,059 / 4,066 / 3,812: the most of any Tuesday, although
  South logged about 119 fewer than usual, item 5; Central about 121 more, item 4), 13 lines, 92 stations, 21 buses,
  `gps` rows 321, Passio time on 83%.
- alerts.csv: Mon 2:58 PM "All evening NightRide routes will be running every 30 minutes for the entire evening" (no
  route named); Tue 4:05 PM "The North route will be running every 30 minutes, for the duration of this evening's
  service" (no route named); Tue 4:10 PM "East route will run every 30 minutes until 6:15 pm" (filed under North's id,
  item 6). gtfs_versions: one timetable since Nov 1.

**4. Every line, Mon Nov 16 (whole day) and Tue Nov 17 (to 11:20 PM)** (DC-027 item 3's form). Per line: arrivals against
the same weekday's median (four weeks), the stops logged against the timetable's stop list, the listed service before
midnight with no bus of the line in the feed (5-min bins with a fresh report under the line's label), Passio's times
("late" = the bus came more than 2 min earlier than the time shown 5 min ahead; all lines Mon 18.9%, Tue 22.0%, 4.8%
before Oct 27 6 PM), and buses driving another line than their label (DC-024's test: Mon 3 episodes, 1.7 bus-hours; Tue
5 episodes, 4.0 bus-hours, 3.5 of them 4322 on South). Monday's gap (12:01 to 12:47 PM) shows as missing service on
every line that ran then. South Loop Shuttle runs Fridays and Saturdays only.

| Line (route id) | What is wrong (Mon Nov 16 and Tue Nov 17) | Since | Numbers | Status |
|---|---|---|---|---|
| 53rd Street Express (4346) | data complete; Passio's times late; the last bus an hour before the listed end | Oct 27 6 PM (late) | Mon 400 (median 433: the gap), Tue 444 (424), 16 of 16 stops; late 54% / 52% (before 0.8%); first arrival Mon 7:23 AM (DC-028), Tue 6:55; last 6:19 / 6:20 PM, listed to 7:25 (flag `service_end_early`) | Passio's side (open); end of service accepted |
| Apostolic (5702) | data complete | | Mon 238 (222), Tue 274 (245), 10 of 10; first arrival 5:30 / 5:12 AM (Mon no bus 5:00 to 5:25), last 9:59 / 10:32 AM | fine |
| Apostolic/Drexel (6126) | Tuesday its label on the bus that drove South's loop; Monday 40 min of its loop driven by a bus labeled Red Line/Arts Block | Oct 23 (DC-024) | Mon 626 (683: the gap), Tue 640 (591), 12 of 12; Tue 19 rows from 4322 (labeled Apostolic/Drexel from 10:32 AM; 8 of them while it drove South's loop: item 5); Mon 4313, labeled Red Line/Arts Block, drove its loop 8:40 to 9:20 PM (kept the label, no row filed) | wrong labels: kept under Passio's label (the lead, `1d837ced`) |
| Central (1078) | Passio's times late; Tuesday two Central buses all evening (more rows than usual) | Oct 27 6 PM (late) | Mon 203 (197), Tue 297 (176): 4320 and 4324 both on Central's line 4 to 11:20 PM, 28 to 56 arrivals an hour against 14 to 28, no operator alert; 14 of 14; late 70% / 57% (before 7.7%) | Passio's side (open); the extra bus accepted (the operator's service) |
| Downtown Campus Connector (5704) | four downtown stops without a time; Passio's times late; no bus after about 10:30 PM | Oct 27 6:30 PM (stops), Oct 27 6 PM (late) | Mon 518 (548: the gap), Tue 569 (488), 14 of 14; Gleacher Center, River East, Randolph & Michigan, Michigan & Roosevelt: a time on 0 of 145 Mon, 7 of 159 Tue; late 30% / 35% (before 2.2%); last arrival 10:20 / 10:22 PM, listed to 12:25 AM (flag `service_end_early`); Mon 12648 (labeled Red Line/Arts Block, 11:20 to 11:50 AM) and Tue 4317 (53rd Street Express, 11:10 to 11:40 AM) drove its line, relabeled after 40 and 33 min | Passio's side (open: `docs/PASSIO-FEED-ISSUES.md`); end of service accepted |
| Drexel (5701) | nothing wrong | | Mon 197 (204), Tue 196 (192), 7 of 7; first arrival 4:59 AM both; Passio time 67% / 97% | fine |
| East (1077) | Passio's times late; Tuesday's operator alert filed under North; no East bus 8:55 to 9:50 PM Tuesday | Oct 27 6 PM (late) | Mon 186 (182), Tue 222 (195), 13 of 13; Tue 4319, and 4326 from 6:28 PM (after its 53rd Street Express service); late 52% / 49% (before 3.5%); the 4:10 PM alert (item 6) | Passio's side (open); the gap accepted |
| Friend Center/Metra (5700) | data complete; its evening loop under its own label both days | | Mon 359 (343), Tue 363 (321), 12 of 12; first arrival 5:02 / 4:37 AM; no wrong-label episode on its loop (DC-027 item 3's pattern did not recur) | fine |
| Midway Metra (5703) | no bus in the last 80 min of the morning service; Passio's times late | every weekday (buses); Oct 27 6 PM (late) | Mon 406 (406), Tue 479 (430), 14 of 14; first arrival 5:40 / 5:43 AM; no bus of the line for 70 / 75 of the 85 min from 10:30 to 11:55 AM (the end of the morning service) and Mon 3:30 to 3:50 PM; late 16% / 26% (before 1.6%) | accepted (the operator's service); Passio's side |
| North (1075) | Passio's time on about half its rows | Oct 27 (90 to 100% before) | Mon 100 (105), Tue 90 (95; 1 bus, as the operator's 4:05 PM alert said), 7 of 7; Passio time on 53% / 46% of non-`gps` rows (Oct 19 to 26: 81 to 100%; flag `no_passio_time`); Tue's East alert shows on North's route page (item 6) | Passio's side (open) |
| Red Line/Arts Block (5699) | data complete; 212 of Tuesday's 546 rows from the GPS sweep | DC-003 (sweep) | Mon 525 (525), Tue 546 (596), 11 of 11; `gps` 78 / 212 (median 134 / 170: Passio named the stop for 270 of Tuesday's rows, median 392); Tue no bus 7:10 to 7:25 PM and 8:55 to 9:15 PM, last arrival 8:40 PM (listed to 9:15) | accepted |
| Regents Express (5715) | its namesake stop never logged | Oct 8 (DC-027 item 4) | Mon 43 (40), Tue 46 (36), 6 of 7 stops: Regents Park Apartments 0 rows both days (14 and 17 rows there by East buses); bus 4326 Mon, 12644 Tue | stop **open** (the closest-approach rule, DC-030) |
| South (1076) | Tuesday: no bus of the line most of the evening, its loop driven under Apostolic/Drexel's label; Logan Center not logged; two listed stops not driven | Nov 17 (label); since logging began (Logan) | Mon 162 (141), 13 of 16 stops (buses 4322 and 4326); Tue 27 (146; item 5), 14 of 16; Logan Center 0 rows Mon, 1 Tue (12644), while 53rd Street Express and Midway Metra logged 24 and 31 there Mon, 27 and 36 Tue; Stony Island Parking Lot and 59th St & Metra listed, not driven | Tuesday accepted (Passio's label; rows kept under it, the lead); Logan Center **open** (DC-030) |

High flags rechecked (`flag_lines.py --check` ok, 137 active flags): every flagged line's data was complete on Monday
and Tuesday except where the table says (South Tuesday evening, Monday's noon gap). The prediction flags read the same
numbers as above (late times on 53rd Street Express, Central, East, the Connector; the dark Connector stops; North's
missing times); `service_end_early` held on 53rd Street Express and the Connector; `stops_rarely_logged` (Logan Center,
Regents Park Apartments) and `listed_stops_not_driven` (South) unchanged. The display flags need E32's browser replay,
not rechecked here.

**5. Tue Nov 17: South's evening under Apostolic/Drexel's label (accepted: Passio's label).**
- What: South logged 27 arrivals by 11:20 PM (Tuesdays to then 68 / 167 / 164 / 127), all by bus 12644 between 9:05
  and 10:17 PM; its listed service is 4 PM to 4:25 AM.
- Why (raw polls): no bus carried South's label 4 to 9:15 PM and 10:20 PM to midnight (5-min bins). Bus 4322, Monday's
  South bus (137 of Monday's 162 South rows) and Tuesday morning's Drexel bus (99 rows), carried the Apostolic/Drexel
  label from 10:32 AM and drove South's loop 4:00 to 7:20 PM, 8:00 to 9:20 PM and 10:30 to 11:20 PM (94 to 100% of its
  moving reports on South's line in each 10 minutes); Passio never relabeled it. Bus 12644, Regents Express's bus that
  evening, took South's label at 9:17 PM, after Regents Express's service, until it stopped reporting about 10:20 PM: its
  27 rows are Tuesday's South rows. The collector files a visit under the bus's label, so 4322's South laps gave 8 rows
  under Apostolic/Drexel (stops both lines share) and none at South's own stops. No operator alert named South.
- Impact: about 119 South visits short of a usual Tuesday, and their Passio predictions; 4322's visits are in the polls.
  Like Fri Nov 13 (4324 under the Connector's label, DC-028 item 4): the second South evening under another line's
  label in three weekdays. The wrong-label rows stay under Passio's label (decided for the owner, `1d837ced`). The
  health check should name it on Wednesday morning (item 1).

**6. Tue Nov 17, 4:10 PM: an alert about East filed under North's id (Passio's side).**
- What: the alert "East Route: East route will run every 30 minutes until 6:15 pm, after which the route will return to
  15 minute intervals" named route id 38734, Passio's own id for North (DC-009; `route_names` North in alerts.csv). The
  app ties an alert to the routes it names (`core/arrivals.js alertRouteIds`, `ui/views/route.js`), so this one showed on
  North's route page and in the Alerts list, not on East's route page. Nov 4's "North and East Route" alert named North
  only, too; the other 7 alerts since Oct 14 that name a route name the one their text is about (Nov 13's "South route
  ... 6:15 p.m." under South Loop Shuttle matched South Loop Shuttle's bus, DC-028 item 2).
- Impact: none on the collected rows (alerts.csv keeps the alert verbatim). For riders: an East rider saw it only in
  the Alerts list. Matching alerts by their text would be a display decision, not a collection fix. Passio's side.

**7. The Collector tests workflow was red since Mon 4:13 PM (fixed).**
- What: `collector-tests.yml` failed on the pushes `14854d0d`, `9edbb643` and `8b87af22`: in `test_collect_yml.py`,
  `the_tag_moves_even_when_github_refuses_a_workflow_change` (DC-028's workaround test) found the tag moved plainly,
  without the refusal it expects. The pre-receive hook that plays GitHub was written without the executable bit; Git for
  Windows runs such a hook (so the test passed on this PC, 6/6), Git on Linux ignores it.
- Impact: no rows (the collect runs' self-test does not include this suite, it passed in all 48 runs), but the
  workflow's later steps were skipped on those pushes (the archive, replay, monitor, daylight-saving, audit, timetable
  and flag suites), and the red mark is the alarm for a broken collector change.
- Fix (`3a92a6b9`): the test makes the hook executable. test_collect_yml 6/6 here; the other suites of the workflow pass
  here (selftest, test_eta 21/21, test_replay 6/6, test_monitor 13/13, test_dst 6/6, test_db_audit 11/11,
  test_timetable 7/7, test_flag_lines 16/16, test_collection_flags 17/17, test_service_seen ok). On GitHub, Collector
  tests `44247495036` on `3a92a6b9` is green with every step run: the hook now refuses on Linux too, and the workaround
  moved the tag there as it does here.

**8. DC-028's open rows, with the new days.**
- South at Logan Center (8589) and Regents Express at Regents Park Apartments (8578), DC-027 item 4: unchanged (Logan
  Center 0 / 1 rows, Regents Park Apartments 0 / 0); the closest-approach rule is DC-030.
- Monday's evening lines (DC-028's recheck list): Regents Express ran (43, bus 4326, 5:27 to 9:01 PM); Friend
  Center/Metra's evening loop under its own label Monday and Tuesday.
- Passio's late times (DC-026 item 7) and the four dark Connector stops (DC-025 item 3): unchanged (item 4), written up
  for Passio in `docs/PASSIO-FEED-ISSUES.md` (the lead).
- Bus 4314 on South (DC-028, watch): not on South Monday or Tuesday (it drove the Connector).
- DC-025's archive retry on a 5xx: no 5xx in the Nov 16 archive run, still untried in a real run.

**9. Archives: Nov 16 on `data-archive-2026-11`, all six file kinds.** By the schedule Tue 1:20 PM (`44157539704`, 8 h
40 min after its 4:41 AM cron): 108,111 prediction updates, 70,891 position reports, 220,128 table rows, 55 bus drops
(40 lasting), 2 alert versions, timetable `708be9d370e2`; every older day `already archived`. Nov 17's cron fires Wed
4:41 AM and runs 6 to 10 h late: dispatch it by hand (`gh workflow run archive.yml`) if it has not run by about 3 PM Wed.
The audit counts 38 archived days, none missing. Backup not due (last Nov 16, 409 MB; next about Nov 23 to 30).

**10. Owner items (decided by the lead on the owner's behalf, 2026-11-17; the owner: "resolve all issues and things
addressed to me on my behalf").**
- **The closest-approach rule** (DC-027 item 4): shipped, with the window of the transition rule it extends (120 m)
  and its own source value `approach`, after a week's replay that only added rows. See DC-030.
- **Rows of buses under another line's label** (DC-024; item 5 and DC-028 item 4): **not refiled** (`1d837ced`).
  `arrivals.csv` keeps the route Passio reported, the label its predictions carry too, so Passio stays scored on what
  riders saw. `wrong_label_episodes.csv` marks the spans: the copy in the data repo's `findings/collection/` is
  refreshed every Monday. Leave an episode's rows out of the labeled line's training data. Recovering the driven line's
  visits would mean logging under a route the feed did not report, from a 30-min GPS test. It is not worth that for
  about 1.6% of the bus time. Status: decided, closed.
- **Telling Passio** (DC-025 item 3, DC-026 item 7, items 5 and 6): `docs/PASSIO-FEED-ISSUES.md` (`210cd51a`,
  updated with item 5's Tuesday and item 6's alert) has the numbers and a short cover note. It covers:
  - the four dark Connector stops;
  - the late times on four lines;
  - the first stops' trip ids;
  - the wrong labels;
  - the listed stops not driven;
  - the alert under the wrong id.

  Sending it is the owner's: nobody here can send mail, and the contact who gave the permission is the owner's. The
  app keeps showing alerts on the routes they name, not matched by their text: it was off twice in 5 weeks, and
  matching text would put the wrong alert on a line. Status: open until the owner sends it.
- **The secret `COLLECT_DISPATCH_TOKEN`**: **not set** (`8b87af22`). The data repo's watchdog found the collector
  stopped once since Nov 1 (Nov 5, issue #1 there: the cause DC-023 fixed with dispatch retries), and its issue already
  tells the owner. A personal token would sit in a repository secret for that. Status: decided, closed.
- **Leftovers:** 60 worktrees were removed: none had unsaved work, and their commits are on main or the data branch.
  So were 8 left-over agent folders and their stale records. The rest stay:
  - the `colab` worktree, whose notebook differs from main's;
  - two old replay folders, until DC-030's backfill is done;
  - the remote CI-only branches `route-search`, `fade-buses`, `heading-fix` and `display-rules`. Their work is on main.
    Deleting them was not permitted from here: `git push origin --delete route-search fade-buses heading-fix
    display-rules`.

**Status.** Collector healthy over the 34 h checked, no gap after Monday's (DC-028 item 5), and DC-028's fixes held
without having to act (item 2: no run queued, no hold, the tag on main). Found and fixed: the Collector tests workflow
red since Monday afternoon (item 7, `3a92a6b9`). Accepted: South's Tuesday evening under Apostolic/Drexel's label (item
5), Central's extra bus (item 4). Passio's side: the East alert under North's id (item 6), the late times, the dark
Connector stops and North's missing times (item 4). Open: Logan Center and Regents Park Apartments (DC-030). Recheck next
time: the first `collector-ok` moves after main moved (the workaround on GitHub), Nov 17's archive, issue #1 closing
(about Nov 19), the timetable's Dec 1 end.

**Recheck Wed Nov 18, 12:45 AM: the first tag move after main moved past a run's commit was accepted.** Run
`44249155846` (job 12:08 AM, code `b53ebd2c`) stopped its logger after 34 min (no bus for 30 min, 0 rows) and started
the night's idle run; meanwhile main moved past its commit at 12:15 AM (`72231765`, `975ae8fc`, DC-030's work). Its last
step logged `collector-ok: 9edbb643... -> b53ebd2c...`: a plain push, no refusal, so the workaround did not run. The
three refused moves of Nov 16 (item 2) went to commits whose collect.yml differed from the old tag's; this one did not
(no change under `.github/` since `9edbb643`). So GitHub refused only a move that changed collect.yml after main had
moved on; the workaround is still untried on GitHub (tested on Linux in CI since `3a92a6b9`, item 7). Collector tests
green on `975ae8fc` too. Corrected in item 4 the same night: Central's usual hourly counts (14 to 28), Midway Metra's
late-morning hour, the Connector's end of service.

### DC-028 Checkup 2026-11-16: a 46-minute gap Monday noon (GitHub kept the chain's next run queued 75 min: fixed, a run now holds); South's and Regents Express's Friday evening under another label or missing (accepted; a line that logs nothing is now flagged); the lockstep fix held
Owner (2026-11-16): "Run a collector check and make changes as needed to fix any errors." This entry is the checkup of
both repositories from Fri Nov 13 noon (DC-027's recheck) to Mon Nov 16 2 PM. Times are Chicago (CST). Fri Nov 13 is
compared with the Fridays Oct 16, 23, 30 and Nov 6, Sat Nov 14 with the Saturdays Oct 17, 24, 31 and Nov 7, Sun Nov 15
with the Sundays Oct 18, 25, Nov 1 and 8, and Mon Nov 16 (to 2 PM) with the Mondays Oct 19, 26, Nov 2 and 9 to 2 PM, per
line too. Stop lists come from the timetable in use (`708be9d370e2`, rebuilt with `build_gtfs.py --zip`); Nov 16's raw
polls from the run artifacts (the archive builds them tomorrow). Scripts and downloads stayed off the repo (job folder).

**1. Collector: healthy, except one 46-minute gap on Monday (item 5).**
- Runs: all 88 finished collect and idle runs from Fri 12:02 PM to Mon 1:57 PM succeeded (66 started by the chain or an
  idle run, 22 by the cron backstop). 71 logged (62 the full 70 min, 9 stopped early with no bus running), 8 were idle
  runs, 7 backstops became the idle watch and 2 stood down next to a collect run that had just started (item 6). The 71
  logging runs had 0 processing errors, 1 failed feed read (Sun 11:24 PM run, of 420), 0 failed alert polls, no
  rejected push and `health run: all clear` each; the pre-flight self-test passed in all 88 (main's code; tag
  `collector-ok` = main `714d7f7b`). Every chain hand-off went through on its first dispatch (55 dispatches, none that
  GitHub ended without a job), 16 runs stood down as followers. Two runs are logging now (1:27 and 2:07 PM).
- Gate: collecting Fri to Sat 1:42 AM (last arrival 12:49 AM, South Loop Shuttle); Sat 4:15 to 5:32 AM and Sun 4:16 to
  5:59 AM with 0 rows (the timetable lists Friend Center/Metra at 5 AM every day; it runs weekdays only, as every
  weekend), Sat 10:48 to 11:20 AM (one bus in the feed, gone again), Sat 3:15 PM (45 min before the 4 PM lines) to Sun
  1:56 AM, Sun 3:04 PM (a bus in the feed) to Mon 12:38 AM, Mon 3:22 to 3:55 AM (one bus reported at 3:22 AM, then none
  for 30 min) and from 4:16 AM; idle otherwise. `monitor.py status` HEALTHY, coverage 97% of the 24 h to Mon 2:05 PM
  (collecting 77%, idle with no bus 20%), the one gap Mon 12:02 to 12:47 PM.
- `collector-health` issue #1: reopened Sat 5:26 AM for "South logged 26 arrivals on Fri Nov 13 (usually about 173)"
  (item 4), closed itself Mon 5:27 AM; reopened Mon 1:57 PM for "No arrival on any route 12:10 PM to 12:30 PM" (item 5),
  open now; it closes itself once Nov 16 is more than 2 days old (about Thu Nov 19). The data repo's watchdog issue
  stayed closed.
- Archive: Nov 13 and 14 archived by the schedule (Sat 10:44 AM, Sun 11:23 AM); Nov 15's cron had not fired by Mon 2:08
  PM (9.5 h late), dispatched by hand (item 8). Weather context daily (Fri, Sat, Sun). Timetable `708be9d370e2` unchanged
  (last used Mon 1:57 PM; the feed is valid Oct 31 to Dec 1). Site: every deploy succeeded (the last Mon 1:36 PM).
- Data repo: 180 sync runs from Fri noon to Mon 2:11 PM, 172 succeeded, 2 waiting, 6 `cancelled`: each a dispatched run
  waiting in the concurrency group that the cron's run replaced 0 to 6 min later (the cron run then carried the chain;
  as designed). One wait: the run dispatched Mon 9:13 AM got its job only at 10:07 AM (54 min queued, during GitHub's
  Actions incident of that morning), so the public copy and the watchdog paused 73 min. The secret
  `COLLECT_DISPATCH_TOKEN` is still unset (the repo has no secrets; owner, DC-021).
- Flagged lines: `python tools/flag_lines.py --check` ok (137 flags, 0 problems); the high flags' lines in item 3.

**2. Database: the whole-database audit is clean once Monday's gap and Friday's two lines are explained.**
- `python tools/db_audit.py --mirror <data repo clone>` (data branch at Mon 1:57 PM, public copy synced 2:17 PM): first
  run 1 error, Monday's gap (item 5), and 1 warning, South on Fri Nov 13 (26 arrivals, median 172: item 4); with both
  explained and listed as known notes (`5187a40e`) **0 errors, 0 warnings**: 118,733 arrivals over 40 service days (Oct
  8 to Nov 16) and 503,861 prediction rows, the public copy's 419 files hold the same 118,733 rows, methodology in step.
  0 duplicates, 0 rows missing ids, 0 time fields off. The audit's line rule looked only at lines of 50 or more a day,
  so Regents Express's empty Friday (median 34) raised nothing; it now flags a line that usually logs 20 or more and
  logged none (item 4), which in all 40 days raises only that Friday.
- Fri Nov 13: 3,644 arrivals (Fridays 3,994 / 3,944 / 4,203 / 3,987): about 150 South and 37 Regents Express arrivals
  short (item 4), the rest spread over the lines whose buses carried other labels that evening (item 3). 13 lines (no
  Regents Express), 89 stations, 20 buses; `gps` rows 297, Passio time on 81% of non-`gps` arrivals (Fridays 85 to 93%),
  14,557 prediction rows (Fridays 17,677 on Nov 6), 40 bus adds and 40 drops (37 lasting).
- Sat Nov 14: 926 (Saturdays 1,027 / 1,065 / 929 / 756), 5 lines, 37 stations, 7 buses; Sun Nov 15: 715 (Sundays 729 /
  856 / 776 / 1,017), 4 lines, 35 stations, 5 buses. Passio time on 77% / 80% (South's bus Saturday: item 3). `gps`
  rows 167 / 99.
- Mon Nov 16 to 1:55 PM: 1,811 arrivals (Mondays to 2 PM: 2,061 / 1,969 / 1,908 / 1,622), 8 lines, 60 stations, 18
  buses; the weekdays Oct 19 to Nov 13 logged 91 to 135 arrivals (5 lines) in the 45 min that Monday's gap took, so
  about 120 visits have no row (item 5).
- alerts.csv: the standing "UGo Bus Route Assistance" notice every day, the nightly NightRide notice on Friday, and one
  new alert, Fri 2:50 PM: "The South route will have a delayed start time this evening, beginning service at 6:15 p.m."
  (Passio's id 38738 = South Loop Shuttle, whose bus came at 6:15 PM; it says nothing about South or Regents Express).
  gtfs_versions: one timetable since Nov 1.

**3. Every line, Fri Nov 13 to Mon Nov 16 (DC-027 item 3's form).** Per line: arrivals against the same weekday's median
(four weeks; Monday to 2 PM), the stops logged against the timetable's stop list, the minutes of listed service before
midnight with no bus of the line in the feed (5-min bins with a fresh report under the line's label; Monday to noon),
Passio's times ("late" = the bus came more than 2 min earlier than the time shown 5 min ahead; all lines 4.8% before Oct
27 6 PM, 20.6% on Fri Nov 13), and buses driving another line than their label (DC-024's test: 10-min bins, under 30% of
the moving reports on the labeled line, 85% on one other; Fri 7 episodes, 8.5 bus-hours, the most of any day so far:
Nov 6 had 7.8 by the same script; Sat and Sun 0; Mon to noon 2, 1.2 bus-hours). Saturday and Sunday run 5 and 4 lines.

| Line (route id) | What is wrong (Fri Nov 13 to Mon Nov 16) | Since | Numbers | Status |
|---|---|---|---|---|
| 53rd Street Express (4346) | data complete; Passio's times late; Monday's first bus late | Oct 27 6 PM (late) | Fri 429 (median 447), Mon 263 to 2 PM (306: Monday's gap, item 5), 16 of 16 stops; late 54% / 53% (before 0.8%); no bus 60 of 745 min Fri (last arrival 6:23 PM, listed to 7:25), Mon first arrival 7:23 AM (Mondays 6:54 to 7:05) | Passio's side (open); end of service accepted |
| Apostolic (5702) | data complete | | Fri 250 (275), Mon 238 (222), 10 of 10; first arrival 5:11 / 5:30 AM (Mon no bus 5:00 to 5:25); Mon 4322, labeled Apostolic, drove the Connector's line 11 AM to noon (relabeled after 59 min) | fine |
| Apostolic/Drexel (6126) | Friday evening its loop driven by Friend Center/Metra's bus under that label | Oct 23 (DC-024) | Fri 472 (570), 12 of 12; 4313, labeled Friend Center/Metra, drove Apostolic/Drexel's loop 6:50 to 8:20 PM and 9:50 PM to midnight (41 visits filed under Friend Center/Metra at the shared stops); Mon 144 (142) | open (wrong label: the owner's call, DC-024) |
| Central (1078) | Passio's times late; fewer buses than usual Friday and Sunday; no bus after 9:55 PM Saturday | Oct 27 6 PM (late) | Fri 142 (202), 90 of 430 min with no Central bus; Sat 271 (313), last arrival 9:53 PM (listed to 11:14 PM); Sun 217 (324), 1 bus (median 2); 14 of 14; late 59% / 57% / 58% (before 7.7%) | Passio's side (open); accepted (the feed / the operator's service) |
| Downtown Campus Connector (5704) | four downtown stops without a time; Passio's times late; Friday a bus of its label on South's loop | Oct 27 6:30 PM (stops), Oct 27 6 PM (late) | Fri 595 (526), Mon 270 (258), 14 of 14; Gleacher Center, River East, Randolph & Michigan, Michigan & Roosevelt: a time on 2 of 155 Fri, 0 of 70 Mon; late 28% / 26% (before 2.2%); 4324 under its label drove South 4:10 to 9:50 PM Fri (item 4) | Passio's side (open: tell Passio) |
| Drexel (5701) | nothing wrong | | Fri 163 (150), Mon 197 (204), 7 of 7; first arrival 5:09 / 4:59 AM; Passio time 69% / 67% (66 to 96% day to day since Oct 26) | fine |
| East (1077) | Passio's times late; one bus Sunday | Oct 27 6 PM (late) | Fri 151 (138), Sat 318 (288), Sun 204 (208; 1 bus, median 2), 13 of 13; late 49% / 47% / 37% (before 3.5%) | Passio's side (open) |
| Friend Center/Metra (5700) | Friday: no bus of the line until 6:44 AM; its evening loop driven by a bus labeled Red Line/Arts Block | Oct 23 (wrong labels, DC-024) | Fri 319 (368), 12 of 12; first arrival 6:44 AM (Fridays 4:50 to 5:03; 95 min with no bus of the line); 4328, labeled Red Line/Arts Block, drove its loop 3:10 to 8:50 PM (kept the label; 5 visits filed under Red Line), while its own bus 4313 drove Apostolic/Drexel's; Mon 194 (211), first arrival 5:02 AM (on time again) | open (wrong labels: the owner's call); the late Friday start accepted (the feed / the operator's service) |
| Midway Metra (5703) | Friday: no bus until 6:39 AM; fewer buses than listed; Passio's times late Friday | Oct 27 6 PM (late); every weekday (buses) | Fri 405 (446), 160 of 580 min with no bus of the line, first arrival 6:39 AM (Fridays 5:33 to 5:50); Mon 262 to 2 PM (220), first arrival 5:40 AM (on time), 70 of 375 min with none; 14 of 14; late 22% Fri (before 1.6%), 0% Mon | accepted (the feed / the operator's service); Passio's side |
| North (1075) | data complete again | | Fri 109 (106), Sat 109 (136; 1 bus, median 2), Sun 108 (110), 7 of 7; 0 / 5 / 0 min of listed service before midnight with no North bus (DC-027 item 5: 95 and 195 on Nov 11 and 12) | fine (DC-027 item 5 did not recur) |
| Red Line/Arts Block (5699) | data complete; a fifth of the rows from the GPS sweep; Passio's times late the other way; Friday a bus of its label on Friend Center/Metra's loop | DC-003 (sweep) | Fri 552 (582), Mon 243 to 2 PM (278: the gap), 11 of 11; `gps` 117 Fri; the bus came more than 2 min later than shown 5 min ahead 62% Fri, 78% Mon (flag `large_late_miss`); 4328 under its label on Friend Center/Metra 3:10 to 8:50 PM Fri | Passio's side; accepted |
| Regents Express (5715) | no bus at all on Friday evening; no check flagged it (fixed); its namesake stop never logged | Nov 13 (no bus); Oct 8 (stop, DC-027 item 4) | Fri 0 (37), 0 of 7 stops; no bus under its label and none driving its loop 5:20 to 9 PM (220 of 220 min); no operator alert for it; Mon's service not yet at 2 PM | accepted (the operator's service or the feed); the check fixed (item 4); stop **open** (DC-027 item 4) |
| South (1076) | Friday: no bus of the line until 10:15 PM, its loop driven under the Connector's label; Logan Center never logged; Saturday's bus 4314 named by Passio at few stops | Nov 13 (label); since logging began (Logan); Nov 1 (4314) | Fri 26 (173; item 4), Sat 199 (198), Sun 186 (198), 13 of 16 stops each day: Logan Center 0 rows Fri to Sun (22 rows in 40 days), Stony Island Parking Lot and 59th St & Metra listed but not driven; Sat 129 of 199 rows from the GPS sweep (Passio named the stop for only 17; Saturdays 4 `gps` rows), as on Oct 31 / Nov 1 with the same bus (Checkups 2026-11-02); Sun 4315 normal | Friday accepted (wrong label: the owner's call, DC-024); Logan Center **open** (DC-027 item 4); 4314: watch |
| South Loop Shuttle (5716) | started 15 min late Friday, as the operator said | Nov 13 | Fri 31 (27), Sat 29 (32), 5 of 5; Fri bus 4326 from 6:15 PM (the operator's 2:50 PM alert: "delayed start ... 6:15 p.m."), 4327 from 9 PM; Sat 65 of 360 min with no bus | fine |

High flags rechecked (`flag_lines.py --check` ok, 137 active flags): every flagged line's data was complete from Fri to
Mon except where the table says (South and Regents Express Friday, Friend Center/Metra and Midway Metra Friday morning,
Central Saturday night), and no pattern changed since DC-027: the prediction flags (`large_early_miss`,
`stops_without_predictions`, `first_stop_next_trip_times`, `other_trip_times`, `large_late_miss`) read the same numbers
as above; `service_end_early` (53rd 6:23 PM Fri), `after_hours` and Apostolic's 4322 (`feed_drop_mid_route`) hold; the
collection flags `stops_rarely_logged` (South's Logan Center, Regents Express's Regents Park Apartments) and
`listed_stops_not_driven` (South) unchanged (0 rows again). The display flags need E32's browser replay, not rechecked
here.

**4. Fri Nov 13: South's evening under the Connector's label, and no Regents Express bus at all (accepted: a wrong label
and the operator's side); nothing flagged Regents Express (fixed: a line that logs nothing is now flagged).**
- What: South logged 26 arrivals (Fridays 172 / 170 / 234 / 174), all from 10:29 PM on; Regents Express none (Fridays
  34 / 33 / 41 / 40). `health.py` raised South on Sat 5:26 AM (issue #1) and the audit warned about it, but neither said
  anything about Regents Express: their per-line rules look only at lines of 100 (health) and 50 (audit) arrivals a day.
- Why (raw polls): no bus carried South's label until 10:15 PM (12648, which had been North's 9:30 to 10:15 PM). Bus
  4324, labeled Downtown Campus Connector all day, drove South's loop 4:10 to 4:50 PM and 6:00 to 9:50 PM (94 to 100% of
  its moving reports on South's line in each 10 minutes); Passio never relabeled it. The collector files a visit under
  the bus's label, so it logged 8 of those visits as Connector arrivals (stops both lines share) and none at South's eight
  own stops (South Campus Residence Hall, Cottage & 61st, 63rd & Ellis and the rest). Regents Express: no bus under its
  label 5:20 to 9 PM, and none drove its loop (the only buses mostly on its line were 53rd Street Express and East buses
  on the streets the lines share). The one operator alert that evening (2:50 PM, item 2) says "The South route will
  have a delayed start", but it is filed under South Loop Shuttle's id and that line's bus came at 6:15 PM as it said;
  nothing about South or Regents Express. So in Passio's feed, and so in this app, South had no bus from 4 to 10:15 PM
  and Regents Express none: the operator's service and Passio's labels, not the collection (every 30-s window had an
  answer, the other lines logged as usual).
- Impact: about 150 South visits and all of Regents Express's (about 37 a Friday) have no row; 4324's South visits are
  in the polls, so a refiling rule (DC-024, the owner's call) could rebuild them; Regents Express's cannot be.
- Fixed (`b7e49554`, `5187a40e`): `health.py` flags a line that usually logs at least 20 arrivals and logged none
  (`ROUTE_ZERO_MIN`; text "Regents Express logged 0 arrivals on Fri Nov 13 (usually about 40) ..."), and `db_audit.py`
  warns about one (`LINE_ZERO_MIN`); both rules kept as before for a line that only fell short. Tests in
  `test_health.py` and `test_db_audit.py` fail on the old code; replayed on every day from Oct 12 to Nov 16 the new rule
  raises only this Friday. Both lines of Friday are known notes of the audit now.

**5. Mon Nov 16, 12:01 to 12:47 PM: nothing logged for 46 min while 10 buses ran (fixed by the lead: a run now holds
while the run it started is queued).**
- What: run `43912046701` (job 10:51 AM) dispatched its successor `43919278638` at 11:31:33 AM, 40 min in, as always.
  GitHub created that run's job only at 12:46:51 PM: queued 75.3 min. Of the 460 dispatched collect runs since Oct 28,
  this is the only one queued over 1 min (the backstops' longer waits are parks behind their slot, not GitHub's
  queue). GitHub's status page had an incident that morning ("Actions workflow start times"), resolved 10:26 AM; the
  data repo's 9:13 AM sync run was queued 54 min inside it (item 1). The watcher followed the new run for its 10 min
  (`confirming`, item 7 of DC-027), saw it queued, not failed, and ended `done:dispatched ... (not seen starting yet)`,
  as designed; the old run's logger stopped at its 70 min (12:01 PM), and no cron backstop fired in the window. The
  queued run then logged 12:47 to 1:57 PM. `monitor.py holes`: `Mon 11-16 12:01:23 - 12:47:15 (45 min) runs`;
  `status` gap 12:02 to 12:47; issue #1 "No arrival on any route 12:10 PM to 12:30 PM".
- Impact: 53rd Street Express, Apostolic/Drexel, the Connector, Friend Center/Metra and Red Line/Arts Block ran; the
  weekdays Oct 19 to Nov 13 logged 91 to 135 arrivals in those 45 min, so about 120 visits have no row, and their
  Passio predictions none. Not recoverable (no local collector ran).
- Fix (the lead, rule 7 of `collect_chain.py`, "hold"): `13b91e8a` (`truth_logger.py --hold-file / --hold-max`: keep
  polling past `--duration` while the watcher holds), `fe33e0c4` (the watcher holds its logger while the run it started
  is queued and not logging; `GhApi.logging_started`, checked on the live API), `9442f057` (simulation with successors
  GitHub queues 30 to 75 min: worst gap 45.8 min without the hold, 0.0 min with it, never more than 2 runs), `d521bc26`
  (`collect.yml`: `--hold-after 3900`, `--hold-max 5400` = up to 90 min past the 70; logging step 165 min, job 185 min;
  the summary says `held N min past the 70 (why)`), `78b9eaa0` (no 1-s wake-ups after the logger ended; a test of the
  real watch loop), `4a14d554` (`monitor.py status` warns about a run GitHub has kept queued over 10 min), `a54aeb3c`
  (a run still logging past its 70 min is a warning naming it, not "no run started"); docs/DATA.md `5dc0c779`,
  monitoring.md `6d12b4de` (with a fix-table row for "held N min past the 70"). test_chain 30/30, test_truth 61/61,
  test_collect_yml 4/4, test_monitor 13/13, `collector_selftest.py` ok. The audit lists the gap as a known note
  (`5187a40e`).
- Corrected the same afternoon (the lead, after this item was first written): that first rule let go only once another
  run's `Log arrivals` step ran. The service-hours week simulation (idle runs, cron backstops) showed it deadlocks next
  to a cron backstop that has become an idle run while a collect run collects: the idle run waits for the older run to
  end before it starts a collect run (rule 3), the older run held because nobody logged, until the idle run gave up and
  the chain stopped (one seed: worst gap 6 -> 160 min, with GitHub starting every run on time). `09a36894`: any other
  collect.yml run whose job has run a minute releases the hold (`other_running`, via `job_started`; `logging_started`
  is gone); only a queued run, a failed dispatch or an API error holds. `cfe0de14`: the week simulation with the hold is
  identical to the one without when queues are normal (the first rule failed this), and with 10% of dispatched runs
  queued 30 to 75 min (46 x the real rate) bus time covered goes 96.2 -> 99.2% and 93.7 -> 99.8%; the gaps left there
  are the hand-over case below. Wording: `66422c0d` (collect.yml), `2bb761d9` (docs/DATA.md, monitoring.md).
  test_chain 32/32. The first rule was on main 2:15 to 2:57 PM; only run `43953508138` (2:48 PM) started with it, and
  its successor is running when it reaches 65 min, which releases the hold under either rule.
- Also found (the lead): the data repo's outside watchdog (`health.py watchdog`) counted a queued collect run as
  collecting, so it could not have spoken during this gap (it also waits until the newest arrival is 45 min old, so
  12:46 PM at the earliest). `cee71529`: only a run in progress counts (`watchdog_runs`; test_health 13/13); the data
  repo's sync runs main's `health.py`, so it applies there at once.
- Accepted (residual): an idle run that wakes a collect run which GitHub then queues cannot log itself, so that
  hand-over (about 2 a day, mostly the morning start) still has the gap; with 1 queued run in 460 that is about once in
  230 days.

**6. The morning starts since the lockstep fix (`6ba7aea1`, DC-027 item 9a): no hole; the stand-down acted twice on
Saturday, and Monday did not need it.**
- Sat Nov 14, 4:18 AM: the 4:04 AM backstop (`43583480665`), parked behind the night's idle run, started at 4:18, next
  to the collect run that idle run had started at 4:16 (`43584438007`), and stood down: `mode none: Friend Center/Metra
  is scheduled to start at Sat 5:00 AM ...; but collect run 43584438007 started 112 s ago and carries the chain`. Sat
  3:18 PM the same next to `43641884602` (111 s). Before the fix either would have logged side by side with that run
  and left a 1.5-min hole 70 min later; `holes` shows none (only hand-overs next to idle runs, 20 to 51 s).
- Sun Nov 15: the 3:09 AM backstop found no bus and became the idle watch (the older idle run stood down as follower);
  at 4:16 AM it started one collect run. No second run, nothing to stand down.
- Mon Nov 16 (the first real Monday): the night's idle run woke a collect run at 3:22 AM for one bus (`43839113454`; no
  bus for the next 30 min, stopped 3:55 AM); the 3:25 AM backstop found no bus and became the idle watch; at 4:16:05 AM
  it started the morning's collect run (`43847293812`, its job seen running 4:17:42). GitHub fired no other backstop
  before 5:58 AM, so no lockstep start arose and the rule had nothing to do; no hole at the start (the hand-over under 20
  s). First buses in the feed: 4317 (labeled Central) 4:29 AM, Friend Center/Metra 4:36, Drexel 4:48, Apostolic 5:25;
  first arrivals Drexel 4:59, Friend Center/Metra 5:02, Apostolic 5:30, Midway Metra 5:40 (on time again, unlike Fri
  6:39), Red Line/Arts Block 6:19, the Connector 6:30, 53rd Street Express 7:23.
- `monitor.py holes --days 7`: 3 holes between two logging runs, Wed 5:26 AM (91 s) and Fri 5:26 AM (89 s), both before
  the fix, and Monday's noon gap (item 5); 11 hand-overs next to an idle run (20 to 51 s, no bus running).

**7. DC-027's open per-line rows, with the new days.**
- South at Logan Center (8589) and Regents Express at Regents Park Apartments (8578), DC-027 item 4 (detector gap):
  unchanged. South 0 rows at Logan Center Fri, Sat and Sun (22 in 40 service days, while 53rd Street Express and Midway
  Metra logged 27 and 32 there on Friday); Regents Express 2 rows at its namesake stop in all (no service Friday, Monday
  evening still to come). The closest-approach rule waits for the owner and a week's replay: **open**.
- North's evenings (DC-027 item 5): did not recur (109 / 109 / 108 arrivals, at most 5 min of listed service without a
  North bus before midnight). Accepted, closed.
- Friend Center/Metra's evening loop under another label (DC-024, DC-027 item 3): again Friday, this time under the Red
  Line/Arts Block label (4328, 3:10 to 8:50 PM) while the Friend Center/Metra-labeled 4313 drove Apostolic/Drexel's loop
  (item 3); Monday's evening still to come. The refiling rule waits for the owner: **open**.
- Passio's late times (DC-026 item 7) and the four dark Connector stops (DC-025 item 3): unchanged. Late, all lines:
  Mon Nov 9 to Fri Nov 13 20.6 / 19.7 / 20.0 / 18.4 / 20.6% (before Oct 27 4.8%); the dark stops had a time on 1, 10, 1,
  0 and 2 of 141 to 166 arrivals a weekday, 0 of 70 Monday to 2 PM. Passio's side, **open** (tell Passio).
- Friend Center/Metra's 6:44 AM first arrival (DC-027 recheck, Fri Nov 13) and Midway Metra's early mornings (DC-027
  item 9): Monday on time (5:02 and 5:40 AM; Midway Metra on the Mondays Nov 2 and 9: 5:39 and 7:29); Friday's was the
  operator's (no bus of either line in the feed before then). Accepted.
- DC-025's archive retry on a 5xx: no 5xx in the three archive runs since (Nov 13, 14, 15), still untried in a real
  run.

**8. Archives: Nov 13, 14 and 15 on `data-archive-2026-11`, all six file kinds.** Nov 13 by the schedule Sat 10:44 AM
(`43617071900`: 118,288 prediction updates, 83,823 position reports, 214,913 table rows, 40 bus drops of which 37
lasting, 3 alert versions), Nov 14 Sun 11:23 AM (`43740735589`: 20,618 / 15,986 / 52,129, 2 drops, 2 lasting, 1 alert
version). Nov 15's cron had not fired by Mon 2:08 PM (9.5 h late; it fired 6 to 10 h late every day since Nov 1), so it
was dispatched by hand per the fix table (`43946662624`, 2:09 PM: 14,413 / 12,173 / 39,772, 2 drops, 2 lasting, 1 alert
version; every older day `already archived`). Each day: `raw-polls`, `pred-updates`, `eta`, `gtfs` (timetable
`708be9d370e2`), `alerts`, `bus-changes`. The audit counts 37 archived days, none missing.

**9. Off-GitHub backup refreshed (it was due Nov 20 to 27; done now for the new days).** `python tools/backup.py`, Mon
2:26 PM: the data branch's files plus 24 new archive release assets (Nov 12 to 15, 24.7 MB; 174 were already there),
211 files, 409 MB in the backup folder, done in 26 s; `python tools/backup.py --check` ok. The one before was Nov 13
(187 files, 379 MB). Next due about Nov 23 to 30.

**10. Still open, for the owner (unchanged unless said).** The closest-approach rule for South's Logan Center and
Regents Express's Regents Park Apartments (DC-027 item 4: ship it after a week's replay, and the window: 120 m or
smaller); refiling the rows of buses that drive another line than their label (DC-024; Friday's South evening under
the Connector's label and Friend Center/Metra's loop under Red Line/Arts Block's are the newest cases, item 3); telling
Passio about the four Connector downtown stops without a time and the late times on four lines since Oct 27 (item 7);
the secret `COLLECT_DISPATCH_TOKEN` in the data repo (still unset). Accepted, not fixed: the idle-to-collect hand-over
that GitHub queues (item 5, about once in 230 days).

**Status.** Collector healthy over the 74 h checked except Monday's 46-min gap while 10 buses ran (item 5: GitHub queued
the run the chain started 75 min; about 120 visits without a row, not recoverable): fixed by the lead the same
afternoon (a run keeps logging while the run it started is queued: `13b91e8a`, `fe33e0c4`, `9442f057`, `d521bc26`,
`78b9eaa0`, `4a14d554`, `a54aeb3c`, docs `5dc0c779`, `6d12b4de`; its release rule corrected to any running run after
the week simulation found a deadlock next to idle runs, `09a36894`, `cfe0de14`; the outside watchdog no longer counts a
queued run as collecting, `cee71529`). The lockstep fix of DC-027 held (item 6: two
stand-downs Saturday, no morning hole since). Friday evening South's loop ran under the Connector's label and Regents
Express had no bus at all (item 4: the operator's service and Passio's labels, accepted); nothing flagged Regents
Express, now fixed (`b7e49554`, `5187a40e`: a line that usually logs 20 or more and logged none is flagged by the health
check and the audit). The audit is clean (item 2), Nov 13 to 15 archived (item 8, Nov 15 by hand), backup refreshed
(item 9). Open: item 10. Recheck next time: the first runs on the hold code (a `held N min` summary only when GitHub
queues a successor), issue #1 closing itself (about Nov 19), Monday's evening lines (Regents Express, Friend
Center/Metra's labels), DC-025's archive retry in a real run, bus 4314's stops on South.

**Recheck Mon Nov 16, 2:50 PM.** The first collect run on the hold code, `43953508138` (dispatched by the chain 2:48:05
PM, its job running at once), passed the pre-flight self-test on main's code (`a54aeb3c` and before), started its
watcher and is logging in the renamed step ("Log arrivals (70 min, longer while no other run logs ..."); the 2:16 PM
backstop waits behind its slot (`pending`, a park in the concurrency group, not GitHub's queue). Its end and the
`collector-ok` tag on the new code are for the next checkup. `monitor.py status` HEALTHY (9 buses reporting).

**Recheck Mon Nov 16, 4:07 PM (the lead): the hold worked as meant; the fallback tag had frozen (fixed).**
- Run `43953508138` (the first rule) ended 3:59 PM after 70 min of logging (`logger: 70 min, 420 polls, 169 rows, 0
  errors`): its watcher was a follower of the 2:16 PM backstop `43947991680` (which started 3:18 PM on the corrected
  code and collected), and at 3:53 PM wrote `hold off: run 43947991680 has been logging for 34 min`; no hold, no `held`.
  The backstop then started `43965565421` (3:59 PM) once the older run ended, as rule 3 says.
- Found: its last step could not move the tag `collector-ok` to its code: `! [remote rejected] 4db57387 -> collector-ok
  (refusing to allow a GitHub App to create or update workflow .github/workflows/collect.yml without workflows
  permission)`. The step has `continue-on-error`, so the run showed green. Every run since `d521bc26` (the first change
  of collect.yml today) gets the same, so the fallback code froze at `714d7f7b`. On Nov 13 the same step had moved the
  tag across a collect.yml change (`6df322e2` -> `8ab394d0`, over `4fd98f17`) without complaint, so GitHub's check is
  new or stricter. Impact: none yet (main's code passed every self-test). Risk: a broken push to main would have run
  `714d7f7b`'s tools under today's collect.yml, which passes `--hold-file` / `--hold-after`; old argparse stops on an
  unknown option, so the fallback would not have logged at all.
- Fix: `afdc78d7` (collect.yml passes the hold options only to tools whose `--help` lists them; tested against
  `714d7f7b`'s real tools), `14854d0d` (when GitHub refuses the move, the step tags a commit with main's files and the
  old tag's `.github/`, on top of the old tag: the fallback needs only `tools/` and the move changes no workflow file;
  a warning with the manual command if GitHub still refuses; test with a bare remote whose pre-receive hook refuses
  such moves). test_collect_yml 6/6. Recheck: the first healthy run on `14854d0d` or later (about 5:50 PM) should log
  `collector-ok: 714d7f7b... -> <new commit> (main ...'s files, the old tag's .github/)`.
- Recheck 5:57 PM: the tag moved. Run `43972198722` (code `7bef8ef6`) ended 5:50 PM with `collector-ok: 714d7f7b...
  -> 7bef8ef6...`, a plain push of main's own commit; the fallback now has the hold code (`git show
  collector-ok:tools/collect_chain.py` has `other_running`). This corrects the cause above. GitHub did not refuse
  every move across a collect.yml change, only those made after main had moved past the run's commit: the 3:59 PM
  run on `4db57387` (main moved at 2:48 PM) and the 5:10 PM run on `3c6bc0b0` (main moved at 4:11 PM) were refused.
  It accepted the 5:50 PM move (main unchanged since 4:13 PM) and the Nov 13 move to `8ab394d0` (main unchanged
  until 10:45 AM). The likely reason: the run's checkout is shallow, so once main has moved on, the push has to send
  the run's whole tree, collect.yml included, and the run's token may not send a workflow file. If main still points
  at the run's commit, nothing is sent. So the check is not new; today's 36 pushes kept main moving. The workaround
  commit (`14854d0d`) was not needed this time and has not yet run on GitHub. It is for the next day when main keeps
  moving after a change to the workflow.

### DC-027 Checkup 2026-11-13: healthy; bus line issues recorded line by line (South and Regents Express lose a stop on every lap: open; North half its rows two evenings: accepted); a run GitHub never started stopped the data repo's chain 5 h (fixed in both chains); one run's polls not archived (accepted)
Owner (2026-11-13): "Run a data collection check recording bus line issues." This entry is the checkup of both
repositories with every issue found written down per bus line (item 3 is the table, one row per line). The flagged-lines
registry gets a new `collection` category from the same day's line-issues work (`data/labeled/flags/`). Times are
Chicago (CST). Wed Nov 11 is compared with the Wednesdays Oct 14, 21, 28 and Nov 4, Thu Nov 12 with the Thursdays Oct 15,
22, 29 and Nov 5 (Nov 5 had the 2-hour gap of DC-023), per line too. Nov 12's day files were built on this PC from the
run artifacts (`archive_day.py --day 2026-11-12 --no-upload`, read-only; the archive builds them later today). Scripts
and downloads stayed off the repo (job folder).

**1. Collector: healthy, nothing lost from the arrivals (nothing to fix there).**
- Runs: all 54 finished collect and idle runs from Wed Nov 11 12:32 PM to Fri 12:59 AM succeeded (41 collect runs started
  by the chain, 11 by the cron backstop, 2 idle runs); an idle run is watching now. No hole between runs (their logging
  windows too, not only their job windows: item 9), never more than 2
  logging at once; the pre-flight self-test passed in all 54 (main's code; tag `collector-ok` = main `6df322e2`). The 51
  logging runs had 0 processing errors, 0 failed feed reads (of 420 each), 0 failed alert polls, no rejected push and
  `health run: all clear` each. Every chain hand-off went through on its first dispatch; 10 runs stood down as followers
  when a backstop took the lead. One chain check read a GitHub 502 (Wed 2:33 PM, `43091332455`: "GitHub API error, not
  dispatching"); the watcher waited for the older run and dispatched at 3:02 PM, as designed (rule 4 of
  `collect_chain.py`).
- Gate: collecting Wed to Thu 1:01 AM (the last run stopped early, no bus for 30 min), idle 1:01 to 4:16 AM, collecting
  Thu 4:16 AM (first bus in the feed 4:20 AM) to Fri 12:48 AM (last bus 12:05 AM), idle since. The 12:28 AM backstop found
  no bus and became the idle watch, handed over at 2:05 AM (its time limit) to the idle run now watching. Coverage 100%
  since Nov 12 2:56 AM (collecting 85%, idle with no bus 15%).
- `collector-health` issue #1 stayed closed (since Tue Nov 10 2:25 AM); the data repo's watchdog issue stayed closed.
  `health.py data` and `health.py archive` all clear.
- Archive: Nov 11 archived by the schedule at 12:35 PM Thu (`43281125654`: 116,069 prediction updates, 77,329 position
  reports, 231,105 table rows, 50 bus drops of which 34 lasting, 2 alert versions; all six file kinds). The 502 / 503
  lines in its log are test_eta's simulated ones again ("gh api x"), so DC-025's retry is still untried in a real run.
  Nov 12 is due by the schedule today (about noon). One run's polls of Nov 11 never reached the archive: item 6.
- Weather context daily (Thu 12:58 PM). Timetable `708be9d370e2` unchanged (last used Fri 12:47 AM; the feed is valid Oct
  31 to Dec 1). Site: the daily scheduled deploy (Thu 11:36 AM) and every push deploy since Nov 11 succeeded.
  collector-tests green on the last pushes (Nov 11).
- Data repo: 81 sync runs Wed 12:04 PM to Fri 2:51 AM, 79 succeeded, 1 running, and 1 that GitHub never started (Wed 2:36
  PM, `43097056343`, `startup_failure`, no jobs): the chain stopped there until the cron backstop restarted it at 7:48
  PM, so the public copy and the watchdog paused 5 h 12 min (item 7). The secret `COLLECT_DISPATCH_TOKEN` is still unset
  (the repo has no secrets at all; owner, DC-021).
- Flagged lines: `python tools/flag_lines.py --check` ok (99 flags, 0 problems); each high flag's line in item 3.

**2. Database: the whole-database audit is clean; Nov 11 and 12 are the busiest Wednesday and Thursday logged.**
- `python tools/db_audit.py --mirror <data repo clone>` (data branch at Fri 12:48 AM, public copy synced 12:16 AM): **0
  errors**, 111,637 arrivals over 36 service days (Oct 8 to Nov 12) and 476,007 prediction rows, the public copy's 389
  files hold the same 111,637 rows with the 25 arrival columns (DC-026 item 2's fix held), methodology in step. 0
  duplicates, 0 rows missing ids, 0 time fields off. Warnings: three old evening line-days under half their weekday's
  median, each with one bus and other lines logging meanwhile (so no collection gap), now explained from the archived
  raw polls and listed as known notes (`db_audit.py` KNOWN): Central Wed Oct 14 (98, median 248: one bus, 4322,
  reporting in bursts, the bus of item 5; no Central bus in the feed 6:15 to 6:45 PM), East Thu Oct 22 (109, median 236:
  no East bus in the feed 4 to 5:30 PM and 9:15 to 10:15 PM) and, new as the Wednesday median rose with Nov 11, South Wed
  Oct 28 (97, median 198: its one bus stood parked 8 to 9 PM and 9:15 to 10:45 PM, plus the DC-021 outage that evening).
- Wed Nov 11: 4,286 arrivals (Wednesdays 3,995 / 4,124 / 3,728 / 4,080), Thu Nov 12: 4,362 (Thursdays 3,804 / 3,757 /
  4,168 / 3,656), the most of any day so far. 13 lines, 92 stations, 20 and 22 buses. `gps` rows 187 and 311 (the weeks
  before 359 to 611: Passio named more of the stops itself), Passio time on 86% / 84% of non-`gps` arrivals (since Oct 28
  81 to 85%), 19,670 / 18,816 prediction rows (since Oct 28 14,253 to 18,723), bus changes 50 / 48 adds, 35 / 40 lasting
  drops. Every 30-s window of service had an answer; 4,551 / 5,381 polls were Passio's empty lists (DC-015).
- alerts.csv: 2 versions a day, both the nightly NightRide notice ("every 30 minutes for the entire evening", 3:25 PM to
  midnight); no detour or stop alert. gtfs_versions: one timetable since Nov 1.
- Backup off GitHub refreshed (item 10).

**3. Every line, Nov 11 and 12 (the owner's focus).** Per line: arrivals against the same weekday's median (four weeks),
the sources (Passio-named / GPS pass / GPS sweep), the share with a Passio time, the stops logged against the timetable's
stop list (rebuilt from the timetable in use, `708be9d370e2`: the committed `web/data` still has the stop lists from
before Oct 26, without Kimbark Garage and 61st & Kimbark; CI rebuilds them every run, so collection is unaffected), the
minutes of listed service with no bus of the line in the feed (5-min bins; after midnight the night lines never have one,
the known empty night feed, so only minutes before midnight count), and a stop-pass check on the raw polls (a moving bus
within 30 m of a stop of its line): every line logged 89 to 100% of its passes; the rest are stops a line passes in both
directions (Apostolic/Drexel's Kimbark Garage: 64 and 67 rows a day, as many as its other stops) and the 27-m pair at
57th St. & Metra, which the detector tells apart by direction. A stop Passio names for a line that still gets almost no
row: only the two of item 4. "Late" = the bus came more than 2 min earlier than the time shown 5 min ahead (DC-026 item
7); before Oct 27 6 PM all lines 4.8%, Oct 27 6 PM to Nov 10 21.3%, Nov 11 / 12 20.0% / 18.4%.

| Line (route id) | What is wrong (Nov 11 / Nov 12) | Since | Numbers | Status |
|---|---|---|---|---|
| 53rd Street Express (4346) | data complete; Passio's times late; first stops without a time; no bus after about 6:35 PM | Oct 27 6 PM (late), Oct 28 (first stops), every weekday (end) | 442 / 439 arrivals (medians 425 / 383), 16 of 16 stops; late 52% / 51% (before 0.8%); a Passio time at 53rd St & Kenwood, Kimbark Plaza and stop 138837 on 34 of 84 / 44 of 84; no bus 6:35 to 7:25 PM (listed to 7:25) | Passio's side (open); end of service accepted |
| Apostolic (5702) | data complete; bus 4322 reports in bursts; Wyler Pavilion without a time | Oct 10 (4322, E30), Oct 28 (Wyler) | 243 / 307 (248 / 264); first arrival 5:33 / 5:02 AM (no bus 5:00 to 5:30 Wed); 4322 Wed morning about 20 fresh reports per 15 min (4317: 89); Wyler Pavilion 3 of 26 / 2 of 31 with a time | accepted (the bus's reporting; the other buses cover the stops); Passio's side |
| Apostolic/Drexel (6126) | more rows than its own service: Friend Center/Metra's bus filed under it in the evening (Thu); 61st & Kimbark without a time; no bus after 12:05 AM | Oct 23 (wrong label, DC-024), Oct 28 (Kimbark) | 804 / 869 (622 / 545), 12 of 12 stops; 4331, labeled Apostolic/Drexel, drove Friend Center/Metra's loop 6:10 to 8:50 PM Thu; 61st & Kimbark 6 of 62 / 2 of 66 with a time; 57th Street & Drexel's times come under another trip id (flag `other_trip_times`; 66 of 69 / 71 of 76 have one); no bus 12:05 to 12:55 AM (listed) | open (wrong label: the owner's call, DC-024); Passio's side |
| Central (1078) | data complete; Passio's times late; one bus Thursday evening; buses after the listed end | Oct 27 6 PM (late) | 226 / 185 (206 / 245), 14 of 14; 2 / 1 buses (median 2, listed 1); late 72% / 63% (before 7.7%); 65 / 75 min of reports after the listed 11:14 PM end | Passio's side (open); accepted |
| Downtown Campus Connector (5704) | data complete; four downtown stops without a time; Passio's times late; two buses report sparsely | Oct 27 6:30 PM (stops), Oct 27 6 PM (late) | 571 / 570 (498 / 456), 14 of 14, 13 / 12 buses; Gleacher Center, River East, Randolph & Michigan, Michigan & Roosevelt: a time on 1 of 150 / 0 of 159 (Oct 26: 155 of 156); all seven flagged stops 111 of 275 / 92 of 274; late 42% / 34% (before 2.2%); buses 12642 and 12648 4.0 to 4.4 fresh reports a minute while in the feed, the lowest of all buses (median 5.9; E30's flag names 12647, which reported normally, 5.8); no bus 10:10 PM to 12:25 AM (listed) | Passio's side (open: tell Passio); watch (sparse buses) |
| Drexel (5701) | nothing wrong | | 193 / 199 (208 / 159), 7 of 7; first arrival 5:01 / 5:00 AM; Passio time 96% / 78% (medians 94% / 89%) | fine |
| East (1077) | data complete; Passio's times late; first stops without a time; one bus Thursday | Oct 27 6 PM (late), Oct 28 (first stops) | 179 / 170 (166 / 202), 13 of 13; 3 / 1 buses (median 2, listed 1); late 42% / 42% (before 3.5%); Regenstein Library and the next two stops 9 of 41 / 1 of 40 with a time | Passio's side (open) |
| Friend Center/Metra (5700) | Thursday evening without its own bus in the feed: its loop driven by a bus labeled Apostolic/Drexel | Oct 23 (DC-024): 12 of the 15 weekdays since | 360 / 299 (312 / 334); Thu no Friend Center/Metra bus 6:05 to 8:55 PM, 0 rows 6 to 9 PM; Wed complete (bus missing 6:00 to 6:50 PM only); 12 of 12 stops; 100% of stop passes logged | open (wrong label: the owner's call) |
| Midway Metra (5703) | data complete except Thursday's first hour; fewer buses than listed every morning; Passio's times late; a bus on Red Line after its end | Oct 27 6 PM (late); every weekday (buses) | 382 / 455 (452 / 440), 14 of 14; Thu no bus 5:40 to 6:15 AM, first arrival 6:21 AM (Thursdays 5:41 to 5:54); the timetable lists 3 to 6 buses 6 to 10 AM, the feed shows 2; late 13% / 22% (before 1.6%); 12646, labeled Midway Metra, drove Red Line/Arts Block 7:10 to 7:40 PM Thu (flag `after_hours`) | accepted (the feed / the operator's service); Passio's side |
| North (1075) | half its arrivals both evenings: few or no North buses in the feed | Nov 11 | 56 / 59 (106 / 101), 7 of 7 stops; 95 / 195 min of listed service before midnight with no North bus (Oct 27 to Nov 10: 0 to 95, median about 23); item 5 | accepted (the feed / the operator's service; recheck next time) |
| Red Line/Arts Block (5699) | data complete; a third of the rows from the GPS sweep; Passio's times late the other way; one stop without a time | DC-003 (sweep); Oct 28 (stop) | 580 / 567 (594 / 544), 11 of 11; `gps` rows 115 / 184 (DC-003: Passio freezes its buses' stops); the bus came more than 2 min later than shown 5 min ahead 69% / 69% (Oct 28 to Nov 10 65%; flag `large_late_miss`); stop 138836 5 of 43 / 4 of 35 with a time | Passio's side; accepted |
| Regents Express (5715) | its namesake stop is never logged | since logging began (Oct 8) | 48 / 47 (36 / 36), 6 of 7 stops: Regents Park Apartments 2 rows in 26 service days (both Oct 9); item 4. Late the other way 48% / 41% (Oct 28 to Nov 10 52%) | **open** (detector; item 4) |
| South (1076) | Logan Center almost never logged; one bus in the evening against two listed; two listed stops not served | since logging began (Logan) | 202 / 196 (181 / 182), 13 / 14 of 16 stops; Logan Center 22 rows in 36 service days (item 4); Stony Island Parking Lot and 59th St & Metra in the timetable's stop list, but the buses stay 198 to 275 m away (rows only Oct 9 and Oct 30); 1 bus 4 to 9 PM (listed 2); 89% of stop passes logged (61st & Woodlawn and Woodlawn & 61st, passed both ways) | **open** (Logan Center: detector; item 4); the rest accepted |
| South Loop Shuttle (5716) | not listed Wed / Thu (Fri and Sat 6 PM to 12:55 AM) | | no service on these days | nothing to check |

High flags rechecked (`data/labeled/flags/README.md`, "Data agents"; `flag_lines.py --check` ok, 30 high flags on 13
lines): every flagged line's data was complete on Nov 11 and 12 except where the table says (North, Friend
Center/Metra Thursday evening, Midway Metra's first hour Thursday), and no pattern changed since Nov 10: the prediction
flags (`large_early_miss`, `stops_without_predictions`, `first_stop_next_trip_times`, `other_trip_times`,
`large_late_miss`) read the same numbers as above; the transition flags hold: `service_end_early` (53rd 6:35 PM,
Apostolic/Drexel 12:05 AM, Connector 10:10 PM, both days), `after_hours` (Central 65 / 75 min after 11:14 PM, Midway
Metra's bus on Red Line Thu), Apostolic's 4322 `feed_drop_mid_route` / `position_jump` (still in bursts Wed; Thu it
drove the Connector); one moved: the Connector's `sparse_reporting` names 12647, but on Nov 11 and 12 the sparse
Connector buses were 12642 and 12648 (12647 normal); the display flags (Friend Center/Metra `false_hide_offroute_serving_bus`,
South `false_hide_idle_serving_bus`, the Connector's `planner_recommends_leaving_bus`) need E32's browser replay, not
rechecked here.

Collection flags (new the same day, the line-issues work): the registry has a `collection` category, 38 flags on 13
lines (6 high, 20 medium, 12 low; 137 active flags in all, `flag_lines.py --check` clean), from `tools/collection_flags.py`
with its evidence in `data/labeled/collection/`; the data repo's weekly findings run reruns it (first run `43402431148`).
It confirms this checkup: `stops_rarely_logged` (high) for South's Logan Center (closest pass 53 m) and Regents Express's
Regents Park Apartments (71 m), item 4; South's 59th St & Metra and Stony Island Parking Lot listed but not driven (closest
222 and 334 m); bus 4322 carries the report gaps of three lines (Apostolic, North, Central: item 5, item 2). Its other high
flags: the Connector's rows without a Passio time 23.8% against 11.9% for all lines (36.5% in the last 14 days: item 8),
Red Line/Arts Block's rows from the GPS only 26.0% against 8.8% (buses 4331, 4315), and stops Passio never names on
South 38.0% and Regents Express 19.4% against 7.9 / 8.8%. And what it found clean: no empty or unknown route id in
2,062,255 vehicle reports, every trip id in its line's timetable, 99.55% of GPS drive-bys logged (every line at least
98.8%).

**4. South and Regents Express lose one stop on every lap, since logging began (open: a detector gap; the fix is the
owner's call; fixed 2026-11-18 by the closest-approach rule, DC-030).**
- What: South's Logan Center (8589) has 22 rows in 36 service days, while the stop before it (Cottage & 61st, 141863)
  has 461 and the one after (South Campus Residence Hall, 8623) 457: about 440 South visits to Logan Center have no row.
  Regents Express's namesake stop, Regents Park Apartments (8578), has 2 rows in 26 service days (both Oct 9), Shoreland
  before it 147 and Regenstein Library after it 148: about 145 visits without a row. East logs Regents Park Apartments
  normally (491 rows since Oct 12), and so do 53rd Street Express and Midway Metra at Logan Center.
- Why (raw polls of Nov 10 to 12): the stop is one point in Passio's timetable, shared by the lines. East's buses pass
  Regents Park Apartments within 4 m of it; Regents Express's buses pass or stop 74 to 90 m from it. South's bus passes
  Logan Center 55 to 81 m from the point (53rd Street Express and Midway Metra: 233 and 285 rows there since Nov 2).
  Passio's vehicle feed does name the stop for those buses (Regents Express: as the bus's stop for about 15 min each
  lap, until the trip id changes at Law School, 1.4 km on; South: 3 to 5 min each lap), but none of the detector's
  rules can time it: a
  proximity arrival and the GPS pass / sweep need the bus within 40 m (`RADIUS_M`), and a transition needs the bus within
  120 m (`NEAR_M`) when Passio switches to the next stop or in the 8 reports kept before it (`HIST`, about 80 s): when
  Passio switches, the bus is already 300 m to 1.4 km past the stop and its closest report has left the history. So the
  visit is skipped (`skipped`) and the next stops are logged by the GPS pass. A scan of every line's stops (named by
  Passio at least 3 times in the 3 days, under half as many rows, or never within 40 m) found only these two, plus two
  South stops the buses do not drive by at all (item 3).
- Impact: those visits have no row and no Passio score; the segment time logged across them (Cottage & 61st to South
  Campus Residence Hall, Shoreland to Regenstein Library) spans two stops (`prev_stop_id` says so, so nothing is wrong,
  only coarser). For riders: no effect (the app reads Passio's times, not these rows), but a learned model would have no
  data for those two stops on those lines.
- Proposed fix (not made: it changes which rows are logged, so like DC-024's GPS fallback it waits for the owner and a
  replay): while Passio names a stop for a bus, remember the bus's closest report to it; when Passio switches away and no
  rule has timed that stop, log it at that closest report if it was within `NEAR_M` (120 m) and the bus was moving past
  it (source `transition`). It needs no list of stops, and the replay of Oct 12 to Nov 12 (`tools/replay_day.py`) must
  show rows added only at such stops and none changed. Expected: about 13 rows a day for South and 6 for Regents Express.
- Tried (a prototype of that rule in a scratch copy of the tools, not committed): `replay_day.py` of Nov 11 with it,
  against the same replay with today's code: 0 rows removed, 4,249 identical, 6 re-timed by 8 s at most (5 `gps` rows
  became `transition`), 47 added: South 15 (14 at Logan Center), Regents Express 8 (7 at Regents Park Apartments), and 24
  at other lines' stops where the bus came 40 to 81 m from the stop point and drove on (the Connector's River East 7,
  Midway Metra's 59th St & Kimbark / Lab School 5, passed at 7 to 11 m/s, North 3, Apostolic/Drexel 3, Apostolic 2,
  Friend Center/Metra and East 1 each); 218 more prediction rows (Passio's times for the added visits). Most look like
  real visits; the fast passes at 60 to 76 m may be a parallel street, so the owner can pick the window (120 m as
  proposed, or smaller) before it ships, with a week's replay.
- Flagged: the same day's `collection` flags (`data/labeled/flags/collection_flags.csv`, `tools/collection_flags.py`)
  carry both as `stops_rarely_logged` (high) and South's two undriven stops as `listed_stops_not_driven` (low), so models
  and later checkups slice them.

**5. North logged half its arrivals on both evenings: few or no North buses in the feed (accepted: the feed's or the
operator's side; recheck next time).**
- Wed Nov 11: 56 arrivals (Wednesdays 110 / 101 / 95 / 111). Mostly one bus (listed 2 at 4 PM and 9 to 11 PM): 4322 4 to
  6:45 PM and 8 PM to midnight, 4326 6:45 to 7:45 PM. 4322 reported in bursts: 9 fresh reports 4:30 to 4:45 PM, 15 at
  6:45, 9 at 8:30 (a bus reporting normally sends about 90 in 15 min); it is the bus E30 flags on Apostolic mornings
  (`feed_drop_mid_route`, `position_jump`), and it did the same on Apostolic that morning (item 3). With no report near a
  stop, no rule can time it. No North bus at all in the feed for 95 min of the listed service before midnight (5:15 to
  5:30, 6:05 to 6:20 and 9:00 to 9:30 PM the longest).
- Thu Nov 12: 59 arrivals (Thursdays 110 / 80 / 102 / 100). 12644 ran 4:27 PM, stood at Reynolds Club 6:00 to 7:05 PM (no
  moving report) and left the feed; 4326 came over from 53rd Street Express at 6:33 PM and left the feed at 8:56 PM; then
  no North bus 9 PM to midnight (listed 2 at 9 and 10 PM, 1 at 11 PM): 195 min without a North bus before midnight. Central
  and East had one bus each that evening (median 2). No operator alert besides the nightly NightRide notice.
- The weekdays Oct 27 to Nov 10 had 0 to 95 min without a North bus before midnight (median about 23), so Nov 12 is the
  most so far. Not the collection: every 30-s window had an answer and the other lines logged as usual. The audit's
  half-the-median rule did not fire (56 is 53% of 106).

**6. One run's raw polls and prediction updates never reached the archive (accepted: GitHub's artifact service; the
arrivals and predictions are complete).**
- What: run `43085079274` (Wed 1:12 PM) logged 70 min as usual (187 rows, merged), but both its artifact uploads failed:
  GitHub's artifact service answered an HTML error page five times each, 2:23 to 2:44 PM (`Failed to CreateArtifact`),
  the same minutes the chain's run-list read got a 502 (item 1). The upload steps are non-fatal by design, so the run
  ended green and nothing flagged it. The run's summary said `logger: 91 min` because that clock counts the 21 min of
  failed uploads too; the logger itself polled 70 min.
- Impact: the Nov 11 archive (`raw-polls-2026-11-11`, `pred-updates-2026-11-11`, and so the `eta` table built from them)
  has no polls from 1:42:39 to 1:53:33 PM (11 min), when only that run was logging; the overlapping runs cover the rest
  of its 70 min. `arrivals.csv`, `predictions.csv`, the alerts and the bus changes are complete (they reach the data
  branch through the merge, not the artifacts). Not recoverable (the runner is gone); a replay of Nov 11 (`replay_day.py`)
  has no polls for those 11 min either.
- How rare: the only lost upload in the 967 logging runs since Oct 12 noon (86 others kept only the raw polls: no
  prediction to upload in a night or weekend run; the 82 of them read said `No files were found`).
- Not changed: a second upload try later in the job would hold the run's concurrency slot 10 to 20 min longer, and the
  chain waits for an older run to end before it starts the next one, so a retry could open a hole in the arrivals
  themselves, worse than 11 min of archived polls.
- Fixed on the way (`4fd98f17`): the run check's "logger: N min" (and its "logging stopped after N of 70 min" warning)
  now comes from the logger's own end time, so slow uploads no longer hide a short logging run (test in
  `test_collect_yml.py`, which fails on the old step).

**7. A dispatched run that GitHub never starts stopped a chain silently (fixed: both chains now watch that the new
run starts).**
- What: the data repo's sync chain dispatched its next run on Wed 2:36 PM (`43097056343`); GitHub accepted the call,
  then ended the run at 2:41 PM as `startup_failure` with no job. The dispatch had "succeeded", so nothing retried, and
  the chain, the public copy and the watchdog stopped until the cron backstop fired at 7:48 PM (5 h 12 min). The same
  happened on Mon Nov 9 (`42673420807`, `failure` with no job: DC-025 item 1, 2 h 35 min). The collector's own chain
  had the same blind spot: no such failure in its 1,194 runs so far, but its backstop fired only 11 times in the 37 h
  checked, so one would have meant hours without collecting (DC-023's kind of gap).
- Fix (`e39b0001`, `887d6f69`, `tools/collect_chain.py`): after a dispatch call that goes through, the watcher and the
  idle run follow the new run in the run list (state `confirming`, every check for up to 10 min): its job running, the
  run parked behind its slot (pending) or ended normally = done; ended without running (`startup_failure`, or
  `failure`) = a failed try, dispatched again with the same back-off and run-list check; only queued = look again; not
  seen starting in 10 min = done as before. On the real run lists it reads the Nov 11 case as failed and the current
  runs as started. test_chain 26/26 (new: the rules, a run marked failed after 0, 53 and 325 s, a dispatch not listed
  yet), the simulations as bounded as before (24 x 72 h: worst gap 0.0 min), collector-tests green. Data repo
  (`987c910`, `sync.yml`): the chain step watches the run it dispatched for 6 min (it waits behind this run in the same
  concurrency group) and dispatches again if it never ran; the first sleep is 19 min instead of 25, so the sync cadence
  stays the same. monitoring.md: "What is running" and a fix-table row (`4fe8c4ac`).

**8. Still open from DC-024 to DC-026 (Passio's side, numbers in item 3).** The four Connector downtown stops: a time on 1
of 150 and 0 of 159 arrivals (since Oct 27 6:30 PM). Passio's times late on 53rd Street Express, Central, East and the
Connector since Oct 27 6 PM: all lines 20.0% / 18.4% (before 4.8%), no sign of a change. First stops after a terminal
still mostly without a time (North 0 of 8 / 1 of 9, East 3 of 15 / 1 of 14, 53rd 8 of 56 / 20 of 56). Buses on another
line than their label: Nov 11 3 episodes, 2.3 bus-hours (4328 labeled Midway Metra on Red Line 10:20 to 11:10 AM; 12643
labeled 53rd Street Express and 12648 labeled Red Line on the Connector 11 AM to noon), Nov 12 2 episodes, 2.2
bus-hours (item 3: 4331 on Friend Center/Metra, 12646 on Red Line); weekdays Oct 23 to Nov 12: 0.5 to 7.3. The secret
`COLLECT_DISPATCH_TOKEN` in the data repo: still unset.

**9. Fri Nov 13 morning: collecting from 4:16 AM; no Friend Center/Metra bus in the feed by 5:52 AM; a 1.5-min hole at
5:26 AM, the seventh morning so since Oct 28 (open).**
- Gate: the idle run handed over at 4:16 AM (45 min before Friend Center/Metra's 5 AM start); first bus in the feed 5:04
  AM (Drexel 4318; Thu 4:20, Wed 4:30), Apostolic 4327 at 5:07 and 4324 at 5:17. First arrivals: Drexel 5:09, Apostolic
  5:11 (Fri Nov 6 / Tue / Wed / Thu: Drexel 4:58 / 4:45 / 5:01 / 5:00; Apostolic 5:02 / none before 6:15 / 5:33 / 5:02).
  Friend Center/Metra: no bus in the feed at all to 5:52 AM (listed from 5:00; first arrival 4:59 to 5:06 on those
  days); Midway Metra (listed from 5:40): none yet at 5:52 (its 5:40 start often has none: Tue 6:27, Thu 6:21). No
  operator alert. The feed's or the operator's side; rechecked with the archive after noon.
- The first collect runs on today's chain code: the 3:54 AM backstop, parked in slot b behind the night's idle run,
  started the moment it ended (4:16), next to the collect run the idle run had just started in slot a, so two runs
  logged side by side 4:16 to 5:26. The newer one waited for the older to end (rule 3 of `collect_chain.py`), dispatched
  at 5:27:56 and saw the new run's job running 59 s later (item 7's check, its first real use on the collector:
  `confirming`, then `done:dispatched`).
- But nothing logged from 5:26:46 to 5:28:15 AM: two runs that start together end together, and their successor can
  start only after them. The logging windows of all 602 logging runs since Oct 23 (not the job windows, which overlap:
  so earlier checkups and item 1 read "no hole between runs") show the same hole after the same lockstep start on Oct
  28 (77 s), Nov 2 (148 s, at 4:38 AM), Nov 3 (91 s), Nov 4 (91 s), Sun Nov 8 (49 s), Nov 11 (91 s) and today (89 s):
  each time two collect runs had begun within 25 s of each other at the morning start. No other hole between runs:
  every other stretch without a logger is an idle window (no bus) or DC-023's gap. Impact: about 1.5 min of the first
  service hour on those mornings, 2 or 3 lines running; a stop visit inside it may have no row. Fix: below (item 9a).

**9a. Fixed (`6ba7aea1`): a cron backstop stands down next to a collect run that just started.** A backstop (mode auto)
whose gate says collect now ends at once (mode `none`) when a collect run (`Collect ground truth`: started by the chain,
an idle run or by hand) had its job start less than 5 min ago: that run carries the chain and dispatches its successor
40 min in, into the slot the backstop frees, so the runs overlap again. Explicit modes are kept, and any API error means
collect, as before (rule 5 of `collect_chain.py`). The run list it reads now includes the run names. test_chain 27/27
(new: the rule and the gate command); the gated week simulation applies it: holes while buses run 4.4 to 2.0 a week
(16.9 to 9.2 min), worst 7.7 to 6.3 min, lowest coverage of bus time 99.55% to 99.70% (8 seeds; with three times the
backstops 8.4 to 2.8 holes). The first real morning with it is Mon Nov 16 (weekend backstops at 3:15 PM may show it
sooner).
**10. Off-GitHub backup refreshed (it was due Nov 13 to 20).** `python tools/backup.py`, Fri 3:07 AM: the data branch's
files plus 36 new archive release assets (46.2 MB; 138 were already there), 187 files, 379 MB in the backup folder, done
in 39 s; `python tools/backup.py --check` ok. The one before was Nov 6 (151 files, 301 MB). Next due about Nov 20 to 27.

**Status.** Collector healthy, no arrival lost in the 37 h checked (items 1, 2), but 49 to 148 s without a logger on seven
mornings since Oct 28 (item 9; fixed in item 9a, `6ba7aea1`). Fixed too: a dispatched run that GitHub never starts no longer
ends a chain silently (item 7: `e39b0001`, `887d6f69`, data repo `987c910`; first real use in the data repo Fri 4:02 AM:
dispatched, watched 6 min, the new run started); the run check's logger minutes (`4fd98f17`); the audit's three old
line-days explained (`5308c7aa`); monitoring.md (`4fe8c4ac`) and docs/DATA.md (`8ab394d0`). Open: item 4 (South at Logan
Center and Regents Express at Regents Park Apartments get no row on almost every lap: a rule is proposed and tried on a
replay of Nov 11, the owner's call with a week's replay), the wrong-line labels (Friend Center/Metra's evening loop under
an Apostolic/Drexel label: the owner's call, DC-024) and Passio's side (item 8). Accepted: items 5 (North) and 6 (one
run's archived polls). For the owner: decide item 4, tell Passio about item 8, set the secret `COLLECT_DISPATCH_TOKEN` in
the data repo. Recheck next time: North's evenings, the first collect run that confirms its dispatch, the Nov 12 archive
(below), DC-025's retry in a real run, South's and Regents Express's stops if the rule ships.

**Recheck Fri Nov 13, 12:47 PM.** Nov 12 archived by the schedule at 12:00 PM (`43478324632`: all six file kinds;
123,289 prediction updates, 83,505 position reports, 241,370 table rows, 47 bus drops of which 40 lasting, 2 alert
versions: the same counts and file sizes as the build on this PC this morning). The 502 / 503 lines in its log are
test_eta's simulated ones again, so DC-025's retry is still untried in a real run. `db_audit.py --mirror` CLEAN, 0 errors
and 0 warnings (113,280 arrivals = the public copy's 397 files, synced 18:40 UTC). Tag `collector-ok` at `2d46cc8a`
(contains `6ba7aea1` and `887d6f69`: runs on today's chain code finished healthy). `monitor.py status` HEALTHY (100% since
Nov 12 12:48 PM, 10 buses reporting); `monitor.py holes` for today: the one 5:26 AM gap of item 9 and a 21-s hand-over at
4:16, nothing since. Fri morning, first arrivals to noon against Fri Nov 6 / Tue / Wed / Thu: Friend Center/Metra 6:44
AM (4:59 to 5:06; no bus of the line in the feed before then, 113 rows to noon against 124 to 168), Midway Metra 6:39
(5:39 to 6:27), Red Line/Arts Block 6:53 (6:09 to 6:34), the other lines on time; no operator alert besides the standing
route-assistance notice. The feed's or the operator's side, like DC-025 item 4; recheck it next time.
### DC-026 Checkup 2026-11-11: healthy; the public data repo's per-day files had the prediction columns since Oct 29 (fixed); a whole-database audit (new); the archive check missed two file kinds (fixed); Passio's missing stop times unchanged and its times late on four lines since Oct 27 (open)
Owner (2026-11-11): "Check this project on the repo and the straight bussing database repo. From here, run a database
check and an analysis." This entry is the database check of both repositories; the analyses run in parallel (E30 odd
bus behavior at transition times, E31 lines with large prediction misses, E32 the shipped display rules replayed, the
flagged-lines registry `data/labeled/flags/`). Times are Chicago (CST). Tue Nov 10 is compared with the Tuesdays Oct
20, 27 and Nov 3 (Oct 13 too for the totals). Nov 10's raw polls were rebuilt from the run artifacts on this PC
(read-only; the archive builds them later today).

**1. Collector: healthy, no gap since the last checkup (nothing to fix).**
- Runs: all 34 finished collect and idle runs from Tue Nov 10 12:32 AM to Wed 1:29 AM succeeded (26 collect runs
  started by the chain, 5 by the cron backstop, 1 idle run and 2 backstops that idled); an idle run is watching now and
  one backstop waits in its slot's queue. No hole between runs, never more than 2 logging at once; the pre-flight
  self-test passed in all 34 (code `059cbe68`). The 31 logging runs had 0 processing errors, at most 1 of 420 feed
  reads failed (4 runs), 0 alert polls failed and `health run: all clear` each; one push was rejected once (another
  run pushed first) and re-merged. No `dispatch failed`: every chain hand-off went through on its first try; 6 chain
  runs stood down as followers when a backstop took the lead.
- Gate: the Mon night idle run watched to 3:43 AM, the 3:37 AM backstop idled and started collecting at 4:16 AM (45
  min before Friend Center/Metra's 5 AM start), collecting to Wed 12:33 AM (first bus in the feed 4:45 AM, last 12:02
  AM; the last run stopped early, no bus for 30 min), idle since. Coverage 100% since Nov 10 3:19 AM (collecting 84%,
  idle with no bus 16%).
- `collector-health` issue #1 stayed closed (since Tue 2:25 AM); the data repo's watchdog issue stayed closed.
- Archive: Nov 9 archived by the schedule at 12:13 PM Tue (`42872688185`: 111,391 prediction updates, 83,208 position
  reports, 217,570 table rows, 50 bus drops of which 41 lasting, 2 alert versions); no 5xx came, so DC-025's retry is
  still untried in a real run. Every day Oct 10 to Nov 9 has every file kind of its time (item 4). Nov 10 is due by
  the schedule later today.
- Weather context daily (Tue 12:41 PM). Timetable `708be9d370e2` unchanged (last used Wed 12:32 AM). Site: the daily
  scheduled deploy (Tue 11:02 AM) succeeded and rebuilt web/data (live `timetable.json` and `service.json` generated
  17:03 UTC, 14 lines); today's push deploys succeed (first 3:34 AM), so DC-025's two Pages timeouts did not repeat.
- Data repo: 60 sync runs from Tue 2 AM to Wed 3:33 AM, 59 succeeded and 1 was running, no gap over 45 min,
  `health.py watchdog` all clear in all 59, 55 next-sync dispatches on the first try (4 skipped: one was waiting).
  Weekly `findings.yml`: no run since Mon (next Mon Nov 16). The secret `COLLECT_DISPATCH_TOKEN` is still unset (the
  repo has no secrets at all; owner, DC-021).
- Off-GitHub backup verified (`backup.py --check` ok: made Nov 6, 151 files); due Nov 13 to 20.
- Flagged lines (monitoring.md step 1 since today): `python tools/flag_lines.py --check` ok, 0 flags in the registry yet
  (the flagged-lines work of the same day fills it).

**2. The public data repo's per-day files had the prediction columns since Oct 29 (fixed in the data repo, `36126a1`).**
- What: its `scripts/sync.py` read `data/ground_truth/archive/*.csv` as arrivals. On Oct 29, 22:32 UTC, the collector
  rotated predictions.csv into `archive/predictions-20261029-2232.csv` (the 40 MB rule); that file sorted first, so
  its header and rows were taken for arrivals. From the 22:55 UTC sync on, all 363 per-day / per-route files
  (`data/arrivals/<day>/<line>.csv`, every day back to Oct 8, rewritten) and `latest.csv` had the 15 prediction
  columns instead of the 25 arrival columns: `ts_utc`, `dow`, `hour`, `minute_of_day`, `stop_address`, `stop_lat`,
  `stop_lon`, `prev_stop_id`, `dist_prev_m`, `prev_arrival_epoch`, `segment_s`, `speed_mps`, `dwell_s`,
  `passio_pred_epoch`, `passio_pred_lead_s` and `source` were gone, 6 empty prediction columns came instead, and the
  copy listed 107,286 arrivals for the data branch's 102,989 (+4,297, in 193 of the 363 files: prediction rows timed a
  few seconds apart from their arrival survived the exact-key dedupe). The viewer's time x stop chart still drew (it
  needs epoch, stop_index, trip and bus), but its segment column was blank.
- Impact: the public copy only (browsing, downloads, the viewer); this repo's `data` branch, the archive, the
  weekly findings (they read the data branch) and the algorithm test (the archive's tables) were never affected, and no script of either
  repo reads the per-day files. A download of the copy between Oct 29 and Nov 11 has wrong columns: use the data
  branch.
- Found by the new audit's mirror check (item 3); nothing flagged it before, because the sync, its commits and the
  watchdog all stayed green.
- Fix (data repo `36126a1`): `read_rows` reads only `arrivals.csv` and `archive/arrivals-*.csv` and skips a file with
  another header (with a warning); new hermetic `scripts/test_sync.py` (2 tests; fails on the old code) runs in
  `sync.yml` before every rebuild, so a broken sync leaves the copy as it is. A local run of the fixed sync over
  today's data branch rewrote all 363 files and `db_audit.py --mirror` found it clean; the bot's next sync does the
  same.

**3. A whole-database audit (new: `tools/db_audit.py`, `0617f382`) and what its first run found.**
- Why: `health.py` checks the last 2 days on every run and stays the alarm; nothing checked the whole database, its
  smaller files or the public copy. `python tools/db_audit.py` (about 15 s; `--mirror CLONE` for the public copy,
  `--days` for the per-day table, `--json` for every finding; exit 1 = an error) reads every file of the data branch
  through git and every archive asset through gh, all days, and checks headers and field counts against the writers'
  columns, arrivals' time fields against epoch (daylight saving included), ids, sources, coordinates, `segment_s`,
  value ranges, duplicates and late-appended blocks, every service day and each line against the same weekday's
  median plus `health.py`'s gap rule, predictions' leads, errors, first-seen times, duplicates and their arrival, the
  keys and times of bus_changes, alerts, gtfs_versions and eta/summary, each archive day's file kinds and summary rows,
  and the public copy's headers, row counts and methodology. Findings this log already explains are listed as notes
  (DC-002, DC-021, DC-023), and so is a day with no arrival during a break or holiday (`71d13f75`). Hermetic test `tools/test_db_audit.py` (10 tests) in `collector-tests.yml`; the runbook
  (monitoring.md step 2) runs it on a full checkup.
- First run (data branch at Wed 12:33 AM): **0 errors.** 102,989 arrivals over 34 service days (Oct 8 to Nov 10) and
  437,521 prediction rows (archive part 284,803 + live 152,718): 0 duplicates in either, 0 rows whose time fields
  disagree with epoch, 0 rows missing ids, 0 unknown sources, 0 coordinates off the map, every `segment_s` = epoch -
  prev_arrival_epoch, every value in range (dwell at most 1,595 s, Passio's time always within an hour of the
  arrival), 0 prediction rows without their arrival, 0 seen after the moment they score; 312 without
  `pred_seen_epoch`, all from Oct 12 noon (expected). bus_changes (764 rows), alerts (31 versions), gtfs_versions (1
  timetable, its zip present) and eta/summary (8,302 rows, exactly the 31 archived days) consistent. Every day since
  Oct 8 has rows.
- Notes for anyone analysing (docs/DATA.md "Safety nets"): `arrivals.csv` is append-ordered, not sorted: the replays
  of Oct 16 and 17 (DC-002, DC-003) appended 2,343 rows of Oct 10 to 16 after Oct 16's rows, so sort by epoch first.
  The only gaps are the two known ones (Oct 28 7:40 to 8:10 PM, DC-021; Nov 5 10:40 AM to 12:40 PM, DC-023); the only
  thin line-days besides the four below are South's Oct 8 and 9 (DC-002).
- **Watch: four old line-days flagged** (a line under half its weekday median): South Tue Oct 13 (87, median 175) and
  Tue Oct 20 (79), Central Wed Oct 14 (98, median 271), East Thu Oct 22 (109, median 236). Each is an evening line
  with one bus and whole hours without one in the data (South Oct 20: 3 rows 8 PM, none 9 to 11 PM; East Oct 22: none 4 to 6
  PM and 10 to 11 PM; Central Oct 14: 1 row 7 to 8 PM), and no collection gap (other lines logged then), so the bus was
  missing from Passio's feed or off service. Their raw polls are archived; not dug further.

**4. The archive check did not miss a day, but it would have missed two file kinds (fixed, `b4e2b58c`).**
- `archive_day.py` writes `alerts-<day>` (since Oct 14) and `bus-changes-<day>` (since Oct 30) as optional extras:
  when one fails it is skipped quietly and the day still counts as archived (its `eta` file is the marker), so a
  missing one would never have been reported and the catch-up would never retry it. Today every day has them.
- Fix: `health.archive_kinds(day)` = the four main kinds plus `ARCHIVE_EXTRA` from the day each began; `check_archive`
  (the collector-health issue) and `db_audit.py` use it. test_health 11/11, test_db_audit 10/10, collector_selftest ok;
  `health.py archive` all clear on today's releases.

**5. Tue Nov 10 in numbers (normal unless said).**
- 3,897 arrivals (Tuesdays Oct 13 / 20 / 27, Nov 3: 3,998 / 3,704 / 4,151 / 4,148), 13 lines, 92 stations, 21 buses,
  455 `gps` rows, Passio time on 82% of non-`gps` arrivals (Nov 9 83%), 15,316 prediction rows (Nov 3 18,161, Nov 9
  16,669), 46 bus adds, 41 lasting drops, 3 layovers. Feed: no poll gap, every 30-s window answered, 4,625 of 12,019
  polls empty (Passio's empty lists, DC-015), no frozen or duplicated bus, no unknown route.
- **Morning (accepted: the operator's or Passio's side):** no Apostolic bus in the feed until 6:15 AM (listed with 3
  buses from 5 AM): first arrival 6:22 AM (Tuesdays 5:08 to 5:21), 0 rows 5 to 6 AM (median 32), 209 for the day
  (median 270). Midway Metra from 6:27 AM (Oct 20 / 27, Nov 3: 6:28 / 5:39 / 6:23: its 5:40 AM start often has no bus), Friend
  Center/Metra, Drexel and Red Line/Arts Block on time. So DC-025 item 4's Monday hole repeated for Apostolic only.
- **Goldblatt Pavilion bypassed 9 AM to about 4 PM** (operator alert "Goldblatt Boarding Moved Due To Repaving On 59th
  Street", in the feed 9:04 AM to 6:58 PM, 3 versions, network-wide with no stop id; "drivers have been instructed to
  use Midway"): Goldblatt Pavilion (8612) logged 0 to 3 arrivals an hour 9 AM to 4 PM (5 to 26 on Nov 3 and Nov 9),
  149 for the day (223 / 231), Friend Center/Metra 10 and 9 at 11 AM and noon (median 24). The same kind of detour ran
  Oct 28 10:17 AM to 1:14 PM and Nov 5 6:55 AM to 2:15 PM (alerts.csv). For the analyses: in those windows Passio's
  times for Goldblatt are for a stop the buses skipped, and the alert names no stop, so a join on `stop_ids` misses it.
- After hours, as before (DC-023 item 7, DC-025 item 5): Drexel 4324 10:31 to 10:58 AM after its 10:15 end while
  Apostolic/Drexel logged 0 rows 10 to 11 AM (median 23; the Nov 9 pattern, shorter than the 30-min wrong-line test),
  Apostolic 4538 / 4328 10:41 to 11:19 AM, Regents Express 12643 to 10:18 PM (listed end 9 PM; 47 arrivals, median
  30), Central 4328 11:30 PM to 12:02 AM. South had no bus 9 to 10 PM (0 rows; Oct 20 and 27: 0 and 1, Nov 3: 20).

**6. Still open from DC-024 / DC-025 (the numbers go on).**
- Passio's missing stop times (DC-025 item 3): unchanged. The four Downtown Campus Connector downtown stops (Gleacher
  Center, River East, Randolph & Michigan, Michigan & Roosevelt) had a Passio time on 10 of 134 arrivals (Nov 9: 1 of
  133; Oct 26: 155 of 156) and 186 raw trip updates (Oct 26: 9,726). First stops after a terminal: North stops 1 to 3
  44 to 53%, East's Regenstein Library 0 of 16, 53rd Street Express stops 1 and 2 22% and 44%. Owner: tell Passio.
- Buses on another line than their label (DC-024 item 3): Nov 10 1 episode, 1.2 bus-hours: 4331, labeled
  Apostolic/Drexel, drove Friend Center/Metra's loop 6:10 to 8:10 PM (the 5 PM handover: 11 of 13 weekdays now).

**7. Since Tue Oct 27, about 6 PM, Passio's times run later than the bus on four lines (open: Passio's side; found by
E31, RouteKnower.md and `data/labeled/prediction_misses/README.md`).**
- What: the same evening as item 6's lost downtown times (DC-025 item 3), Passio's shown times started to run LATE on
  Central, 53rd Street Express, East and the Downtown Campus Connector: 5 min ahead, the bus came more than 2 min
  earlier than the time on display for Central 6% of times before, 60% since; 53rd Street Express 1% -> 53%; East 5%
  -> 48%; Connector 3% -> 36% (Midway Metra 2% -> 15%, North 6% -> 14%; all lines 4.9% -> 21.3%). 1 min ahead the
  median error went from about -0.6 min to +3.4 to +5.1 min on 53rd, Central and East. Rechecked here on predictions.csv
  (5-min rows, `pred_minus_actual_s` > 120 s): the four lines together 0 to 3% each half-day Oct 25 to 27 morning, then
  47% on Oct 27 from 6 PM, 47 to 58% each half-day since; all lines 4.6% before Oct 27 6 PM, 21.3% after.
- And fewer arrivals have a time at all: a time on display 5 min ahead for 79% of arrivals before, 66% since
  (Connector 74% -> 38%, Central 75% -> 51%, East 87% -> 60%); beyond DC-025's four downtown stops, 55th &
  University and both Lake Park stops lost the 5-min time (1 to 12%, still about 80% at 1 to 3 min ahead).
- Not the collector: E31 found the same in arrivals timed by GPS proximity, the buses' GPS timestamps 3 s behind our
  poll and the shown times about 70 s old (not timetable times); no collector code changed between Oct 27 and Oct 29,
  2:56 AM (DC-025), and an arrival logged late would make Passio look early, not late. Nothing to change in the
  collection.
- Impact: riders on those lines see a bus as later than it is and can miss it (the case the goal's "too late" side
  cares about); for RouteKnower, Passio's error changed sign at short leads on that date: never fit a correction
  across it, test on later days, score each flagged slice alone (E31 "For every model"; flags in
  `data/labeled/flags/prediction_flags.csv`).
- Follow-up (owner): tell Passio together with item 6 (the times running late and the stops with none since Oct 27
  evening). Recheck at the next checkup whether the change stays (E31's weekly refresh).

**Status.** Collector healthy, nothing lost (item 1). Fixed: item 2 (data repo `36126a1`; the copy is rewritten by its
next sync), item 4 (`b4e2b58c`). New: item 3 (`0617f382`, `71d13f75`; monitoring.md step 2 and docs/DATA.md, `8ee673fd`). Accepted: item 5. Open: items 6 and 7
(Passio's side; the owner's call on the wrong-line labels) and the secret `COLLECT_DISPATCH_TOKEN` (owner). Recheck
next time: the Nov 10 archive (and DC-025's retry if a 5xx comes), that the public copy's files carry the 25 arrival
columns, the four downtown stops and item 7's late times, and the backup (due Nov 13 to 20).

**Recheck Wed Nov 11, 12:47 PM.** Nov 10 archived by the schedule at 12:01 PM (`43073740828`: all six file kinds;
114,433 prediction updates, 79,123 position reports, 228,797 table rows, 44 bus drops of which 41 lasting, 5 alert
versions; no real 5xx came, the run log's 502 / 503 lines are test_eta's simulated ones, so DC-025's retry is still
untried in a real run). Wed morning: the idle run handed over at 4:15 AM; first arrivals Friend Center/Metra 4:59,
Drexel 5:01, Apostolic 5:33, Midway Metra 5:39 AM (Tue: Apostolic 6:22, Midway Metra 6:27), so DC-025 item 4's morning
hole did not repeat. `db_audit.py --mirror` CLEAN (0 errors; 104,707 arrivals = the public copy's 371 files, synced
18:29 UTC; the line-day warnings are down to Oct 14 Central and Oct 22 East as the medians move). Tag `collector-ok` at
`c2394d95` (contains `b4e2b58c`); `monitor.py status` HEALTHY (100% since Nov 10 12:47 PM, 8 buses reporting).

### DC-025 Checkup 2026-11-10: healthy; one archive day lost to a GitHub 503 (fixed); Passio stopped predicting some stops on Oct 27 (open, Passio's side); a Monday morning with four lines missing from the feed (accepted)
Owner (2026-11-10): "Run a data collection check." Times are Chicago (CST). Sat Nov 7 is compared with the Saturdays Oct
17, 24 and 31, Sun Nov 8 with the Sundays Oct 18, 25 and Nov 1, Mon Nov 9 with the Mondays Oct 19, 26 and Nov 2. Tue Nov
10 had no service yet at the checkup (2 to 4 AM). Nov 9's raw polls were rebuilt from the run artifacts on this PC
(read-only; the archive builds them later today). Scripts and downloads stayed off the repo (job folder).

**1. Collector: healthy, no gap since the last checkup (nothing to fix).**
- Runs: all 78 finished collect and idle runs from Sat Nov 7 12:38 PM to Tue Nov 10 12:32 AM succeeded (52 collect runs
  started by the chain, 20 by the cron backstop, 6 idle runs; an idle run is watching now); no hole between runs, never
  more than 2 logging at once (slots a and b; a third run waited in its slot's queue). The
  pre-flight self-test passed in every one (tag `collector-ok` = `317aca40`). The 65 logging runs had 0 processing errors,
  at most 2 of 420 feed reads failed (Sat 11:01 PM), 0 alert polls failed, and `health run: all clear` in each (no feed
  outage, no schema error). The DC-023 dispatch retries were never needed: no `dispatch failed` in any run; 13 collect
  runs and 6 idle runs stood down as followers when a cron backstop took the lead.
- Gate: Sat idle until 3:17 PM (the idle run started a collect run 43 min before the 4 PM lines; first bus 3:42 PM),
  collecting to Sun 1:33 AM (last bus in the feed 12:48 AM), idle 1:33 to 4:15 AM, a collect run 4:15 to 5:57 AM for
  Friend Center/Metra's 5 AM listing (weekdays only in practice: 0 rows, known since Oct 25), idle 5:57 AM to 3:16 PM
  (the backstops at 10:59 and 11:13 AM found no bus and idled; the one at 3:01 PM took over the watch and started
  collecting at 3:16 PM), collecting Sun 3:16 PM to Mon 12:52 AM (first bus 3:50 PM, last 12:18 AM), idle 12:52 to 4:16
  AM, collecting Mon 4:16 AM to Tue 12:32 AM (first bus 4:52 AM, last 12:01 AM), idle since. No bus was in the feed while only an idle run watched. Coverage 100% since Nov 9 2:23 AM (collecting
  82%, idle with no bus 18%).
- `collector-health` issue #1: closed itself on Sun Nov 8, 5:26 AM (the Nov 5 gap left the 2-day window, as DC-024 said),
  reopened Mon 3:02 PM for item 2, closed again Tue 2:25 AM. The data repo's watchdog issue stayed closed.
- Data repo: 141 sync runs from Nov 7 12 PM to Nov 10 2:26 AM, 139 succeeded, `health.py watchdog` all clear in every
  one, 130 dispatches on the first try (the rest skipped for a waiting run); one run (Mon 12:22 PM, `42673420807`) failed
  without ever starting a job (GitHub's side: no jobs, no log), so the sync chain stopped until the cron backstop
  restarted it at 2:57 PM: the public copy and the watchdog paused 2 h 35 min, no data lost. The secret
  `COLLECT_DISPATCH_TOKEN` is still unset (owner; DC-021).
- Weekly `findings.yml` (data repo): its first scheduled run (cron Mon 11:41 AM) fired at 6:50 PM, 7 hours late like
  every GitHub cron here, and succeeded: 27 new rows in `findings/leave_eval_history.csv` (run `2026-11-10T00:51Z`, data
  Oct 10 to Nov 7, 29 days, test week Nov 1 to 7), the workbook and `findings/csv/` rebuilt (commit `64411737`), no
  signal ready (`ready_signals` empty; the readiness rule needs data to Nov 26 anyway), no readiness issue. Sun Nov 8 was
  not in it because item 2 kept Nov 8 out of the archive until Tue; next week's run has it.
- Weather context daily (Mon 3:28 PM). Timetable `708be9d370e2` unchanged (last used Nov 10 12:32 AM; today's zip has
  the same content, only feed_info's dates roll daily, now Nov 9 to Dec 10). Site data: the daily scheduled deploy on
  Mon (fired 1:49 PM) was cancelled by a push a minute later (the `pages` concurrency group cancels the older run), but
  each later deploy rebuilt web/data from the fresh zip, and the live `timetable.json` and `service.json` (added Nov 9)
  are from Mon 7:58 PM (15 routes, 93 stops, every line). Only the schedule-only places refresh was skipped that day
  (also Nov 5); harmless. The deploy of this checkup's push (`de1d192f`, tools only) timed out twice on GitHub Pages'
  side (10 min at "syncing_files", 2:27 and 2:41 AM Tue; same 92.7 MB site as the last good deploy, GitHub status
  operational); the live site kept Mon 7:58 PM's deploy, whose web files are the same. The next deploy (the daily
  schedule or a push) retries; recheck that it succeeds.
- Off-GitHub backup verified (`backup.py --check` ok: made Nov 6 4:14 AM, 151 files, 301 MB); not due yet (every week or
  two: next about Nov 13 to 20).

**2. The archive lost Sun Nov 8 to one HTTP 503 (fixed).**
- What: the scheduled archive run Mon 3:01 PM (`42698531311`) failed Nov 8: `gh api .../actions/artifacts/13637265951/zip:
  gh: HTTP 503` on one of that day's artifact downloads, and the whole day was skipped (the other days were already
  archived). `health.py` reopened issue #1 ("The daily archive job could not archive every day"); `health.py archive`
  itself said all clear, because it flags a missing day only after 2 days.
- Impact: none on the data (the artifacts last 90 days); Nov 8's files and summary rows came 11 hours later, and the
  weekly findings run of Mon evening went without Nov 8.
- Fix: archive.yml dispatched by hand Tue 2:24 AM (`42782409229`, success: Nov 8 = 20,617 prediction updates, 15,268
  position reports, 53,138 table rows, 9 bus drops, 1 alert version; 147 summary rows); the issue closed itself. And
  `de1d192f`: `archive_day.gh()` now tries a call GitHub answers with a 5xx or a dropped connection again 10, 30 and 90 s
  later (any other failure, a 404 for instance, is final at once); test `test_archive_gh_retries_server_errors_only`
  (test_eta 21/21, collector_selftest ok, collector-tests green). Nov 9 is archived by today's scheduled run.

**3. Passio stopped publishing times for some stops on Oct 27 (open: Passio's side; facts for the owner).**
- What: the share of non-`gps` arrivals that carry a Passio prediction (`passio_pred_*`) stepped down on Oct 28 and has
  stayed there: weekdays Oct 19 to 27 85 to 93%, since Oct 28 81 to 85% (Mondays Oct 19 / 26 93% / 92%, Nov 2 / 9 85% /
  83%; weekends Oct 17 / 18 / 24 / 25 92 to 98%, since Oct 31 71 to 85%). The 10-min rows of predictions.csv fell alike
  (Mondays 79% / 75%, then 68% / 65%). The Oct 28 checkup saw the drop ("Passio published fewer times") and DC-023 / DC-024
  noted the lower share; this is its cause, in two parts:
  - **Four Downtown Campus Connector stops get no time at all** since Tue Oct 27, about 6:30 PM: Gleacher Center (132963),
    UCHICAGO Medicine - River East (132964), E Randolph St & S Michigan Ave (155006) and S Michigan Ave/Roosevelt Rd
    (132965). Arrivals there with a Passio time: Oct 20 to 26 97 to 99% (Oct 26 155 of 156), Oct 27 98 of 122 (the last at
    6:30 PM), Oct 28 to Nov 9 0 to 6 of 101 to 133 a day. Passio's raw trip updates for those stops: 9,726 on Oct 26, 27
    on Nov 2, 240 on Nov 9. The buses still serve them (Passio's own vehicle feed names them as the bus's stop; the rows
    come from it), and the line's other 10 stops kept their times (73 to 100% a day since Oct 28).
  - **The first stops after a terminal get the time under another trip id:** North stops 1 to 3 (Regenstein Library, Max
    Palevsky, Ellis Garage) 83 to 93% on Oct 26, since Oct 28 7 to 62%; East's stop 1 (Regenstein Library) 100% before,
    0 to 25% since; 53rd Street Express stops 1 and 2 (53rd St & Kenwood, Kimbark Plaza) 88 to 96% before (Oct 20 to 27),
    11 to 37% since; Drexel and South at times (Nov 9: Drexel 67%, South's 63rd & Woodlawn 16%). Of Nov 9's 600 non-`gps` arrivals
    without a Passio time, 233 had one for the same bus and stop under another trip id (Oct 26: 111 of 295); of the 240
    shown 5 min ahead, 166 were more than 3 min earlier than the bus came: the trip update had the bus on the next (or
    previous) timetable trip while its vehicle report kept the other.
- Not the collector: the logger writes every stop time update it gets (`store_predictions`, no stop filter), no collector
  code changed between Oct 27 and Oct 29 2:56 AM (the change before, `e3d8aafc`, only stopped an archive crash), and the
  detector passes over few usable times: only 8 of Nov 9's 600 had a time under their own trip id, first seen 2 to 20
  min before and within 5 min of the arrival (Oct 26: 35 of 295).
- Impact: those arrivals are logged but drop out of the Passio scoring sample (about 130 a weekday at the four downtown
  stops, about 80 more at first stops); for riders, Passio's public feed, which the app reads, has had no live time at
  the four downtown stops since Oct 27 evening.
- Follow-up (owner): tell Passio / UChicago Transportation about the four stops (the feed covers every other stop of the
  line); check what the app's stop pages show there (Gleacher Center, River East, Randolph & Michigan, Michigan &
  Roosevelt). For RouteKnower: at a line's first stops the time riders saw came from the bus's next-trip update; counting
  it as `preds_at` already does for some leads would be a detector change with a replay, the owner's call.

**4. Mon Nov 9, 5 to 7:30 AM: Apostolic, Midway Metra, Friend Center/Metra and Red Line/Arts Block missing from the feed
(accepted: the operator's service or Passio's, not the collection).**
- From 4:52 to 6:15 AM the feed held 2 buses (4319, 4324), from 6:15 more Downtown Campus Connector buses, and no bus and
  no prediction for Apostolic (listed with 3 buses from 5 AM), Midway Metra (2 to 3 from 5:40 AM) and Red Line/Arts Block
  (2 from 6:30 AM) until 7:00 to 7:30 AM; Friend Center/Metra's bus 4319 was relabeled Drexel at 5:30 AM, so that line
  had none until 7:30. First arrivals: Apostolic 7:3x (Oct 19 to Nov 6: 5:00 to 5:40), Midway Metra 7:2x (5:30 to 6:40),
  Red Line 7:3x (6:20 to 7:20). No operator alert. Those morning hours came to about 250 arrivals fewer than on the
  Mondays (Apostolic 149 for the day against 220 to 295, Friend Center/Metra 259 against 302 to 385); the day's total
  stayed in range because Apostolic/Drexel (763 against 580 to 710) and others ran more.
- The collection itself: collecting from 4:16 AM, every 30-s window had an answer, the 2 Drexel buses were logged from
  4:52 AM. Nothing to fix; the rest of Monday came to 3,949 arrivals (Mondays 4,070 / 3,925 / 3,931).

**5. The weekend and Monday in numbers (normal unless said).**
- Sat Nov 7: 756 arrivals (Saturdays 1,027 / 1,065 / 929), 5 lines, 37 stations, 5 buses. The operator ran 1 bus a line
  all evening (on Oct 24 and 31 Central and East had 2 from about 4 to 9 PM, against 1 listed; South is listed with 2
  all evening and had 1 on those Saturdays too): Central 224 (302 to 361), East 206 (281 to 315). South 4315 left the
  feed 9:45 to 10:30 PM (South 10 PM: 4 rows, Saturdays 24 to 26); North 4313 stood at Reynolds Club 9:00 to 9:30 PM.
  No bus count change (no line had 2 buses). Passio time on 82% of non-`gps` arrivals; 2,962 prediction rows.
- Sun Nov 8: 1,017 arrivals, the most of any Sunday (729 / 856 / 776), 4 lines, 35 stations, 8 buses: Central and East
  ran 2 (East 3 at 7 to 9 PM) against 1 listed. 9 bus adds, 5 lasting drops, 4 layovers; Passio 85%; 4,565 prediction
  rows.
- Mon Nov 9: 3,949 arrivals, 13 lines, 92 stations, 21 buses, 350 `gps` rows (Mondays 343 to 347), 16,669 prediction
  rows (Mondays 21,531 / 20,151 / 18,155: item 3), 50 adds, 41 lasting drops, 8 layovers (Nov 2 to 6: 40 to 62 adds, 34
  to 55 lasting drops). Central's bus left the feed at 9:47 PM and no Central bus came back before its listed end
  (11:14 PM); the operator's NightRide notice ("every 30 minutes for the entire evening", 3:25 PM to 12:00:34 AM) was up.
  The NightRide buses left the feed by 12:01 AM.
- Every day: 0 duplicates (same bus and stop within 300 s), 0 rows missing ids, every route id in the timetable, no
  report older than 5 min while its bus stayed in the feed, no two buses at identical coordinates, no poll gap during
  service. After hours: Central 4318 11:30 PM to 12:04 AM on Sat and Sun (the nightly Central pattern of DC-023 item 7,
  on weekends too); Mon: Drexel 4324 10:31 to 11:17 AM and Apostolic 4538 / 4317 / 4322 10:41 to 11:17 AM (item 6),
  Regents Express 12644 at times before its 5:20 PM start and after 9 PM, Midway Metra 12648 7:12 to 7:41 PM (item 6), Red Line 12646 9:31 to 9:43 PM on
  its way to the garage.

**6. Buses on another line than their Passio label (DC-024 item 3, still open; the numbers go on).**
- Same test as DC-024 (moving reports per 10 min against every line's drawn shape). Sat Nov 7 and Sun Nov 8: 0. Mon Nov
  9: 4 episodes, 3.5 bus-hours (weekdays Oct 23 to Nov 6: 0.5 to 7.3; Nov 2 3.3):
  - 4331, labeled Apostolic/Drexel, drove Friend Center/Metra's loop 6:10 to 8:50 PM: the 5 PM handover again (10 of 12
    weekdays now). Friend Center/Metra's own bus 4327 was labeled Apostolic/Drexel from 6 PM. 31 visits of 4331 at the
    shared hospital stops were filed as Apostolic/Drexel, and Friend Center/Metra logged 0 rows 6 to 9 PM (Oct 19 and
    Nov 2: 23 to 25 an hour; Oct 26: 0, the same swap).
  - 4324, labeled Drexel, drove Apostolic/Drexel 10:00 to 11:20 AM (Drexel listed to 10:15): 17 visits filed as Drexel,
    Apostolic/Drexel's first hour (10 AM) 0 rows (Mondays 20 to 35). New in this form; the morning lines' Downtown Campus
    Connector pattern of DC-024 also showed (4317, labeled Apostolic, on the Downtown Campus Connector 10:30 to 11 AM, no
    row).
  - 12648, labeled Midway Metra, drove Red Line/Arts Block 7:10 to 7:40 PM, after Midway Metra's 6:55 PM end (7 of 12
    weekdays now); 1 row.
- Tue Nov 10: no service yet at the checkup; the next checkup counts it.

**Status.** Collector healthy, nothing lost (item 1). Fixed: item 2 (`de1d192f`, Nov 8 archived by hand). Open, Passio's
side: item 3 (four Downtown Campus Connector stops without times since Oct 27, the first stops' times under another trip
id); the owner may tell Passio. Accepted: items 4 and 5. Still open from DC-024: buses on another line than their label
(item 6, the owner's call). Still for the owner: the secret `COLLECT_DISPATCH_TOKEN` in the data repo (DC-021, DC-023).
Recheck next time: Tue Nov 10's day, the Passio share at the four downtown stops, the archive retry in a real run.

### DC-024 Checkup 2026-11-07: healthy; buses on another line than their Passio label (open); the Downtown Campus Connector off its drawn line (facts); a false status warning (fixed)
Owner (2026-11-07): "Run a data collection check." Times are Chicago (CST). Fri Nov 6 is compared with the Fridays Oct
16, 23 and 30 and the weekdays Nov 2 to 5; Sat Nov 7 with the Saturdays Oct 10 to 31. Scripts and downloads stayed off
the repo (job folder).

**1. Collector: healthy, nothing lost since the Nov 5 gap (nothing to fix).**
- Runs: all 62 collect and idle runs from Nov 5 12:39 PM to Nov 7 10:20 AM succeeded; the pre-flight self-test passed
  in every one (tag `collector-ok` = main `30edd298`); the 53 logging runs had 0 processing errors, at most 2 of 420
  feed reads failed, 0 alert polls failed. The DC-023 dispatch retries were never needed: no `dispatch failed` in any
  run, 47 hand-offs on the first try, 15 runs (11 collect, 4 idle) stood down as followers when a cron backstop took
  the lead.
- Gate: collecting Fri 4:15 AM to Sat 1:57 AM (South Loop Shuttle 4328 was the last bus in the feed, to 1:24 AM; last
  arrival 12:53 AM), idle 1:57 to 4:15 AM, a collect run 4:15 to 5:30 AM for Friend Center/Metra's 5 AM listing (it runs
  weekdays only: 0 rows, known since Oct 25), idle since 5:30 AM (the cron backstops at 7:52 and 9:03 AM found no bus
  and idled too). Next: Saturday lines at 4 PM, collecting from 3:15 PM. Coverage 100% since Nov 6 12:58 PM.
- `collector-health` issue #1: only the Nov 5 gap, refreshed 10:37 AM Nov 7; Nov 5 leaves the 2-day data check on
  Nov 8 and the issue closes itself at the next collect run after that.
- Data repo: the sync chain ran every 25 min (46 runs checked, Nov 6 5:03 PM to Nov 7 12:39 PM, all succeeded; each
  dispatch on its first try, 4 times a waiting run made it skip); `health.py watchdog` all clear in every run; the
  secret `COLLECT_DISPATCH_TOKEN` is still unset (owner; DC-021). The weekly `findings.yml` ran once, by hand, Nov 6
  1:32 PM (success): the workbook covers Oct 10 to Nov 5 (27 days, test week Oct 30 to Nov 5, no signal ready); its
  first scheduled run is Mon Nov 9, 11:41 AM.
- Archive complete Nov 1 to 6 (Nov 6 by the schedule at 10:37 AM Nov 7, 6 hours late as usual; nothing to dispatch);
  weather context daily (Nov 7 10:53 AM); timetable 708be9d370e2 unchanged (valid Oct 31 to Dec 1); off-GitHub backup
  verified (made Nov 6 4:14 AM, 151 files; next due about Nov 13 to 20). The only collector-side change since DC-023,
  `f54c536a` (forecast-table transition columns), passed collector-tests.

**2. Fri Nov 6: normal totals; the short line-hours are explained (accepted).**
- 3,987 arrivals (Fridays 3,995 / 3,944 / 4,203), 14 lines, 93 stations, 20 buses, 0 duplicates, 0 rows missing ids,
  17,677 prediction rows (Fri Oct 30 19,440; weekdays Nov 2 to 5 14,253 to 18,161); Passio prediction on 85.3% of
  non-`gps` arrivals (Fridays 84.7 to 92.8%).
- DC-023 item 4 (watch): `gps` rows back to 364 (Fridays 277 to 487; Nov 4 / 5 611 / 552), no bus with hours of
  disagreeing feeds. Red Line/Arts Block 34% `gps` (frozen trips on 4319, 4315, 4331: DC-003's usual case), North 23% (26
  rows of 4327).
- Bus count changes 62 adds and 55 lasting drops (Nov 2 to 5: 40 to 53 and 34 to 50), 9 of the drops a bus moving to
  another line: the most of any day, in step with item 3. Alerts: the NightRide notice ("every 30 minutes for the entire
  evening", 3:15 PM to 12:00:34 AM), as on Nov 2, 3, 5.
- Line-hours under half of the Fridays: Friend Center/Metra 11 AM (0 rows; no Friend Center/Metra bus was in the feed
  from 10:52 to 11:57 AM, between 4319 leaving and 4313 coming: service, not collection), Midway Metra 3 PM (0; Fridays
  29 / 1 / 31), Regents Express 5 PM (0; 1 / 10 / 11), Apostolic/Drexel 6 PM and 11 PM (18 and 28; 50 to 61 and 54 to
  70): all three are buses labeled as another line (item 3). Friend Center/Metra's 35 rows after 9 PM (listed to 8:55
  PM) are Apostolic/Drexel visits filed under it (item 3).
- Feed: no report older than 5 min while its bus stayed in the feed, no two buses at identical coordinates, every route
  id in the timetable. After hours: Central 4326 11:30 PM to 12:08 AM (the nightly Central pattern, DC-023 item 7);
  Apostolic 4325 11:49 AM to 4:27 PM (out of the garage at 11:49, stood at Goldblatt Pavilion from 12:17 to 3:10 PM,
  then drove Midway Metra under the Apostolic label); Drexel 4327 10:31 to 10:53 AM; Regents Express 12648 9:29 to
  10:19 PM (then labeled North); Midway Metra 12646 and Friend Center/Metra 4313 / 4331 in the evening (item 3). The
  NightRide buses left the feed at 12:05 to 12:10 AM like every night; the South Loop Shuttle (listed to 12:55 AM) last.

**3. Buses driving another line than their Passio label, measured over 12 days (DC-003 item 4; open, the owner's call).**
- How: each bus's moving reports (speed 2 m/s or more, or moved 15 m since its last report) per 10 min against every
  line's drawn shape (within about 40 m); a stretch counts when under 30% of the reports lie on the labeled line and 85%
  or more on one other line, for 30 min or more. Archived raw polls of Oct 23 to Nov 6.
- Bus-hours off their label per weekday: Oct 23 2.8, Oct 26 7.3, 27 3.2, 28 3.8, 29 4.7, 30 2.0, Nov 2 3.3, 3 5.3, 4 1.7,
  5 0.5 (2-hour gap), 6 7.2 (10 episodes, the most); the Saturdays and the Sunday 0. Passio relabels most of these buses
  later to the line they were driving (4331 on Nov 6 after 72 min), so the label lags; the path is not unknown.
- Recurring:
  - About 5 PM the Apostolic/Drexel bus takes over Friend Center/Metra's loop and keeps the Apostolic/Drexel label for 40
    to 170 min: 9 of 11 weekdays (4331 on Oct 23, 27, 28, 29, 30, Nov 3, 4, 6; 4315 on Oct 26). At the same time the
    Friend Center/Metra bus drove Apostolic/Drexel's loop under its own label on Oct 29 and 30 (4325) and Nov 6 (4313):
    the two buses swap at the hospital stops.
  - 9:10 to 11:50 AM, buses of the morning lines drive the Downtown Campus Connector's line under their old label
    (Midway Metra 4315 Oct 27 and 28, 4538 Nov 3; Apostolic 4322 Oct 28, 4317 and 4328 Nov 2; Red Line 12648 Oct 28 and
    Nov 3).
  - Around the end of Midway Metra's evening service (6:55 PM) its bus drives Red Line/Arts Block, Apostolic/Drexel or
    Friend Center/Metra for 30 to 50 min under the Midway Metra label: 6 of 11 weekdays (Oct 26, 27, Nov 2, 3, 4, 6).
  - A line's first trips run under the bus's previous label: Regents Express (Nov 6, 12648 labeled Downtown Campus
    Connector 5:20 to 6 PM), East (Oct 23, 12646 labeled 53rd Street Express; Nov 6, 4322 labeled Red Line 4 to 4:30 PM),
    South Loop Shuttle (Nov 6, 4328 labeled 53rd Street Express 7 to 7:30 PM).
- Fri Nov 6 in full: 4331 (Red Line label) on Apostolic/Drexel's loop 3:00 to 4:37 PM; 4325 (Apostolic) on Midway Metra
  3:18 to 4:27 PM; 4322 (Red Line) on East 4:00 to 4:30 PM; 12648 (Downtown Campus Connector) on Regents Express 5:20 to
  6:00 PM; at about 5:55 PM 4331 (Apostolic/Drexel label) and 4313 (Friend Center/Metra) swapped loops, 4331 was
  relabeled at 7:07 PM, 4313 kept its label on Apostolic/Drexel's loop until it left at 12:08 AM; 4328 (53rd Street
  Express) on South Loop Shuttle 7:00 to 7:30 PM; 12646 (Midway Metra) on Red Line 7:10 to 7:50 PM and on
  Apostolic/Drexel 8:40 to 9:20 PM.
- Impact on the rows: a visit is logged under the label's line where both lines have the stop, and missed where only the
  driven line has it. Nov 6: 63 rows of 4313 filed as Friend Center/Metra at the hospital-loop stops (S Drexel Ave &
  57th St, Wyler Pavilion, Bernard Mitchell Hospital, 58th Street & Drexel, Comer Children's Hospital, Goldblatt
  Pavilion) were Apostolic/Drexel visits; 16 rows of 4331 filed as Apostolic/Drexel were Friend Center/Metra visits;
  the short line-hours of item 2. About 2 to 7 bus-hours a weekday, a few percent of the stop visits. For riders such a
  bus is on the map as the wrong line, with that line's times, and the off-route rule (E27b, 250 m) can hide a bus that
  is serving another line.
- The detector's own check (`GPS_WRONG_ROUTE`, off since DC-003): Nov 6 replayed twice from the release files (one pass,
  read-only; the plain replay matched 99.0% of the live rows). With the check on: +29 rows, none removed; 4322 as East
  (7) and 12646 as Red Line/Arts Block (7) are right, 4331 as Friend Center/Metra (15, 3:22 to 4:35 PM) is wrong (it drove
  Apostolic/Drexel: the two lines share the hospital loop under different stop ids), and the other 7 episodes give
  nothing (where the labeled line has most of the stops, Passio's route explains the visits). 2 of 10 found, 1 misfiled:
  it stays off.
- Follow-up (owner's call; nothing changed today): the line-share test above finds these from the GPS alone. It could
  mark the affected rows so scoring leaves them out, refile the visits under the line driven (a replay, only with the
  owner's go-ahead), and give the app the line a bus is really on. For RouteKnower: the 5 PM Apostolic/Drexel to Friend
  Center/Metra handover recurs almost daily.

**4. The Downtown Campus Connector against its drawn line (facts for the app's off-route work, workstream dcc-offroute).**
Owner's report (2026-11-07): the Downtown Campus Connector still shows when it is not on its route. Moving reports of
buses labeled with it, against its drawn line (`web/data/shapes.json`, route 5704). At the time of the report the app
hid a bus more than 250 m off its line (E27b, `BLOCK_M`); the rule that shipped later that day (RouteKnower E27c:
learned driven corridors, 120 m for 2 min near them) was built on the same places:
- Per day (Oct 30, Nov 2 to 6): within 40 m 85 to 90%, 40 to 125 m 4 to 6%, 125 to 250 m 2 to 5%, beyond 250 m 3 to 5%.
  The 40 to 250 m band, which stays on the map, is 1,070 to 2,246 reports a day (6 to 11%), about half downtown and
  half on campus.
- Downtown, every trip, all day: after S (Upper) Wacker Dr & W Adams St the buses turn west on Adams St and south on
  Clinton St, while the drawn line goes on south on Wacker to Van Buren St and west on Van Buren: 125 to 353 m off (Nov 6:
  207 reports from 7 buses; Oct 30: 256 from 8; 6 AM to 9 PM). Only the corner at Clinton and Adams (about 290 to 350
  m) is beyond 250 m, for under a minute.
- Some trips: Columbus Dr instead of Michigan Ave between about Monroe St and Roosevelt Rd (211 to 296 m; Nov 6 9:51 AM
  and 5:44 PM, Oct 30 4:31 PM); Lake Shore Dr (360 to 584 m, already hidden); one bus circling near Gleacher Center and
  River East (125 to 245 m, Oct 30 5:12 to 6:05 PM).
- Campus: buses standing 125 to 250 m from the line with the frequency trip 874028 still attached, so on the map:
  Cottage Grove Ave and 60th St (41.7864, -87.6070, about 160 m off; 12642 Nov 6 12:11 to 12:39 PM, 12643 and 12646 Oct
  30 9:25 to 10:39 AM), near 58th St and Ellis Ave (41.7899, -87.5981; 12646 Oct 30 7:50 to 8:53 PM, 139 to 239 m), and at
  41.7912, -87.6041 (4327 Nov 6 12:25 PM, Oct 30 11:22 AM).
- Its label on a bus driving another line (item 3's test): Nov 6 12648 on Regents Express 5:20 to 6 PM; Nov 5 4315 on
  Apostolic/Drexel 12:50 to 1:20 PM; Oct 26 4331 and 12646 on Red Line/Arts Block (10:30 to 11:30 AM, 2:50 to 4:30 PM)
  and 12648 on Midway Metra (2:40 to 4:10 PM). The reverse, its service under another label, happens most weekday
  mornings (item 3).
- Shared with the dcc-offroute workstream (its progress log; it found the same Union Station and Cottage Grove places
  and proposes redrawing the line downtown); no app code changed here.

**5. Archived position polls can list one bus twice (accepted; documented).**
- 65 of the 12,675 polls in `raw-polls-2026-11-06` hold one bus twice (312 doubled reports; Oct 30: 23 polls, Oct 31:
  none). Both overlapping runs polled in the same second and got snapshots a few seconds apart (12:51:32 PM: 4313 at
  report times 12:51:19 and 12:51:29); `archive_day.merge_raw` keeps every distinct (vehicle, report time), so the merged
  poll lists both, not always in time order. The per-run artifacts have none, and the feed sent none.
- Impact: none on the CSVs or the forecast table (`build_eta_dataset.load_raw` dedupes on vehicle + report time and
  sorts); a reader that takes a poll as one snapshot of the fleet must do the same. docs/DATA.md says so now.

**6. `monitor.py status` warned "no new arrivals merged for 3 h" at each service start (fixed).**
- What: at 4:11 PM Sat the status said DEGRADED, "buses are running but no new arrivals merged for 3 h": the 4 Saturday
  buses (North, South, Central, East) had just started, the newest arrival was last night's (12:53 AM), and the first
  collect run of the stretch (started 3:17 PM by the idle run) merges its rows only at its end (4:27 PM). The same false
  warning shows for about the first 80 min after every idle pause (weekday 5 AM starts, weekend afternoons); the check
  was off from about Nov 4 until DC-023's fix on Nov 6 (item 2 there), which is why no checkup had met it lately.
- Impact: none on the data; a checkup could chase a problem that is not there.
- Fix: `first_merge_due` in tools/monitor.py: while the current stretch of collect runs (back to the last idle run or
  a 10-min hole) is younger than one run plus 15 min, status prints "this stretch's first merge is due by HH:MM"
  instead of the warning; after that, or with no collect run active, the warning stands. Test
  `test_first_merge_due_after_an_idle_pause` (the Saturday start, a chain collecting for hours, a hole before the
  stretch, an idle run only); test_monitor 11/11, collector_selftest ok. The collect runs do not use it.

**7. Sat Nov 7 so far (normal).**
- No Saturday service before 3:45 PM (the Saturday lines start at 4 PM; Friend Center/Metra, listed at 5 AM every day,
  ran no bus). The idle run started a collect run at 3:17 PM, and its merge at 4:27 PM brought 48 arrivals from 3:45 to
  4:25 PM: Central 15, East 13, South 13, North 7; 35 stations, 1 `gps` row, a Passio prediction on 30. Earlier
  Saturdays in the same window: 29 / 54 / 57 / 60 (Oct 10 / 17 / 24 / 31), first bus 3:39 to 3:59 PM.
- One bus per line was in the feed at 4:11 and at 4:46 PM (the Saturday timetable lists 2 for North and South from 4 PM;
  Oct 17 to 31 had 6 or 7 buses by 4:25 PM), and no alert besides the standing route-assistance notice: the operator's
  service, not the collection. Whole Saturdays so far: 929 to 1,065 arrivals on 5 lines; the next checkup compares the
  full day.

**Status.** Collector healthy, nothing lost (item 1). Fixed: item 6 (`0e0699d3`). Open, the owner's call: item 3 (a check
from the GPS that marks or refiles the visits of buses running under another line's label; the detector's own check
stays off). Facts shared: item 4 (dcc-offroute; E27c shipped the same day). Accepted: items 2, 5 (docs/DATA.md says how
to read the archived polls) and 7. Still for the owner: the secret `COLLECT_DISPATCH_TOKEN` in the data repo (DC-021,
DC-023). The `collector-health` issue closes itself on Nov 8.

### DC-023 Checkup 2026-11-06: a 2-hour gap on Nov 5 (GitHub API errors) and the anomalies of Nov 2 to 5 (fixed / open)
Owner (2026-11-06): "Check the data collection status and create a log on any anomalies." Times are Chicago (CST since
Nov 1). Compared with the week before (Oct 26 to 30). Scripts and downloads stayed off the repo (job folder).

**1. Collection gap, Thu Nov 5, 10:39 AM to 12:39 PM (fixed).**
- What: no collect run was active for 2 hours during weekday service (12 buses were live at 12:12 PM). The health
  issue's data check flagged it at 1:50 PM ("No arrival on any route 10:40 AM to 12:40 PM ..."); `monitor.py status`
  shows it as the coverage gap (92%, DEGRADED).
- Cause: run 42055348229 (9:28 to 10:39 AM) tried to start its successor at 10:09 AM; GitHub's workflow-dispatch API
  answered HTTP 502, 500, 500 at 10:09:03, 10:09:56 and 10:10:53, and the chain gave up after its 3 tries
  (`chain done:error: dispatch failed (3/3)`). The `:07` / `:37` cron backstop fired no scheduled run at all from
  5:26 AM to 12:39 PM (GitHub dropped seven hours of them), so nothing restarted the chain until the 12:39 PM
  backstop run (42086383740). The data repo's sync chain failed its single dispatch at 10:15 AM the same way (item 3).
- Impact: lost, not recoverable (no local collector ran): about 310 arrivals (the same window had 282 to 339 on the 8
  weekdays before; 53rd Street Express ~61, Apostolic/Drexel ~80, Downtown Campus Connector ~65, Friend Center/Metra
  ~45, Red Line/Arts Block ~60), about 1,500 prediction rows, ~20 bus count changes, and 2 hours of raw polls and
  prediction updates (the Nov 5 eta table has no rows 10:40 AM to 12:40 PM). Nov 5 totals 3,656 arrivals.
- Fix (`91954826`): a failed dispatch is now tried up to 10 times, 1, 2, 4, then 5 min apart (the last try 77 min into
  a collect run, inside its 85-min deadline), reading the run list again before every try so a run GitHub created
  despite the error is never doubled; idle runs the same. Tests `a_few_minutes_of_github_errors_do_not_stop_the_chain`,
  `sleeper_retries_a_failed_dispatch_with_backoff` (both fail on the old code). An outage of the dispatch API longer
  than about 37 min would still stop the chain; the outside watchdog (item 3) is the net for that, and with the
  owner's `COLLECT_DISPATCH_TOKEN` secret in the data repo it would restart the collector by itself.

**2. `monitor.py status` could not read the data CSV (fixed).**
- What: this checkup's `status` printed `arrivals.csv 0.00 MB, 0 rows` and no newest arrival. GitHub's raw file CDN now
  answers a suffix byte range (`Range: bytes=-65536`, the last 64 KB) with `501 Unsupported client range`; explicit
  ranges (`bytes=N-M`) still work. The 2026-11-04 checkup still read it, so the change came between Nov 4 and 6.
- Impact: none on the data; `status`'s rule "buses are running but no new arrivals merged for 3 h" was silently off,
  and the line looked like an empty data branch. Nothing else reads files that way (the health checks and the
  watchdog read a git checkout).
- Fix (`948734a1`): `fetch_tail` asks for byte 0 (the size comes back in Content-Range), then for the last 64 KB; a read
  error is printed as one instead of zero rows. Test `test_tail_of_the_data_csv_uses_explicit_byte_ranges` (a fake CDN
  that rejects suffix ranges, and a server without range support). Now: `arrivals.csv 19.23 MB, ~93,700 rows`.

**3. The data repo's sync chain and its watchdog stopped in the same window (fixed).**
- What: sync run 42058905057 tried to start the next sync at 10:15 AM Nov 5; its one `gh workflow run` got HTTP 500,
  and no sync ran from 10:15 AM until its cron backstop fired at 12:11 PM. The watchdog lives in that chain, so it
  first saw the collector gap at 12:12 PM ("12 bus(es) are running but no collect run is active and the newest arrival
  is 94 min old"), about 1 h 30 min late, and closed its issue at 1:03 PM.
- Impact: the public data repo was 2 hours stale; the outside net for the collector was down while it was needed.
- Fix (data repo `1ff8349`): the sync chain tries the dispatch up to 6 times, 1, 2, 4, 5 and 5 min apart, with its
  waiting-run check before every try; the job limit went from 45 to 60 min. Checked with a stand-in `gh` failing 0, 3
  and 9 times. Still open for the owner: the watchdog can only report, not restart, until the repository secret
  `COLLECT_DISPATCH_TOKEN` is set in the data repo (DC-021).

**4. Buses whose two Passio feeds disagreed for hours, Nov 4 and 5 (watch: Passio's side).**
- What: `gps` rows (stops found from the GPS track because Passio named none, DC-003) rose to 611 on Wed Nov 4 and 552 on
  Thu Nov 5 (Nov 2 / 3: 241 / 417; the week before 277 to 398), and Passio's prediction share of the other arrivals fell
  to 81% / 82% (Nov 2 / 3: 85%). Three buses explain most of it, each in a different way:
  - **4319, Wed Nov 4, 12:45 to 8:45 PM:** in the vehicle feed its trip and stop froze (Friend Center/Metra trip 499505
    with stop Goldblatt Pavilion all afternoon, then Apostolic/Drexel trip 676394 from 6:15 PM) while Passio's trip
    updates moved on through the timetable's trips (499506 ... 499521, 676395 ... 676405). Friend Center/Metra 23% and
    Apostolic/Drexel 28% `gps` rows that day (normally 0 to 7% and 0 to 2%).
  - **4317, Thu Nov 5, 1:45 to after 8:45 PM:** on Red Line/Arts Block with trip id 672392, which is not in the
    timetable, no stop in any report and not one prediction update all afternoon: all 146 of its arrivals are `gps` rows
    (Red Line/Arts Block 45% that day). Earlier (12:30 to 1:15 PM, on Apostolic/Drexel) its feed trip 675899 and its
    predictions' trip 501459 already differed.
  - **4326, Thu Nov 5, 4 to 9 PM (South):** the vehicle feed advanced through the evening's trips (501625 ... 501643)
    but Passio's predictions stayed on its first two trips (501621, 501625) all evening; 80 of its 126 arrivals are `gps`
    rows (South 43%, normally 1 to 6%).
- Impact: the arrivals themselves were logged through the GPS sweep (4319: 69 + 84 rows, 4317: 146, 4326: 80; daily
  totals of those lines stayed in their usual range), but they carry no Passio prediction, so they drop out of the
  scoring sample; for riders, those buses were on the map with no or stale arrival times (4317 for 7 hours). Nothing in
  the collector to fix; the week before had similar single-bus episodes (South's 4314 / 4320 in the DC-022 watch note),
  so this is Passio's normal noise, larger on these two days.
- Follow-up: recheck the `gps` share at the next checkup; if one bus keeps this up for days, tell the owner (it is the
  case where the app should say "no live times for this bus" rather than show a stale one).

**5. Buses parked at Regenstein Library around 11:50 (owner's report, 2026-11-06; facts from the raw polls).**
The owner saw buses that were not operating, all in front of Regenstein Library, drawn on the map as moving buses, at
about 11:50. What the feed held (positions every 10 s; the owner's point 41.7924, -87.5999):
- **11:50 AM Thu Nov 5: no record.** It falls in the collection gap (item 1). In the polls just before (9:30 to 10:39
  AM) and after (12:39 to 2 PM), and at 11 AM to 1 PM on Nov 2, 3 and 4, no bus stood within 300 m of that point for 4
  minutes or more (the morning lines' buses that lingered after their routes ended stood at Rockefeller Chapel and
  Goldblatt Pavilion, 600 m away).
- **11:50 PM Thu Nov 5: yes, three NightRide buses.** North **4328**, Central **4313** and East **4325** stood still
  together at the **Reynolds Club** stop (57th St and University Ave; their shared terminal, 11 to 61 m from the stop,
  about 200 m from the owner's point and 150 m from the Regenstein Library (N) stop): 4328 from 11:48 to 11:57 PM,
  4313 from 11:51 to 11:57, 4325 from 11:53 to 11:58, so all three from 11:53 to 11:57. Speed 0 to 0.2 m/s (or blank),
  but their reports stayed fresh (2 to 14 s old) and the GPS position moved up to 5 m from poll to poll (4328 within 16
  m of one spot), which an animated map turns into small moves. South **4538** did the same at its own terminal
  (Burton-Judson Courts, 11:46 to 11:57 PM), Apostolic/Drexel **4318** and **12645** at Goldblatt Pavilion.
- Were they operating? The operator's alert that evening said "All evening NightRide routes will be running every 30
  minutes for the entire evening" (4:10 PM to 00:00:34), so the NightRide buses sat 5 to 13 min at Reynolds Club every
  30 min all evening (North 9.0 / 10.4 / 9.2 / 13.0 / 8.7 min at 9:48, 10:16, 10:46, 11:15, 11:48 PM; East and Central
  alike). The listed hours (Thursday timetable): North and East 4:00 PM to 4:29 AM, South to 4:25 AM, Central to
  **11:14 PM**, Apostolic/Drexel to 12:55 AM. So at 11:50 PM North and East were in a scheduled layover, but **Central
  4313 was 36 min past its last listed trip** (501746, 11:00 to 11:14 PM), still carrying that trip; Passio sent no
  prediction for it from 11:51 to 11:57.
- Trip updates: North and East had been given their next timetable trips, both listed 12:00 to 12:29 AM (North 501612,
  East 501707; South 501653, 12:00 to 12:25 AM), and Passio kept predicting them: 212 updates for 4328 and 216 for 4325
  while they stood there; the last ones were made at 11:58 to 11:59 PM for Reynolds Club at 12:16 and 12:22 AM.
- None of those midnight trips ran. Between 11:58 PM and 12:03 AM 4313, 4325, 4328, 4538 and 4318 left campus westbound
  on Garfield Blvd at 10 to 15 m/s with their trips still attached (12645 left the feed at Goldblatt at 12:00:50 AM),
  Passio still showing predictions for them until 12:04 to 12:05 AM, and they dropped out of the feed one after another
  between 12:04:56 and 12:05:46 AM, about 2 km west of campus near Garfield and Wabash.
  The feed stayed empty until collection stopped (12:37 AM), although North, East and South are listed until 4:25 to
  4:29 AM (the known empty overnight feed, ARCHITECTURE "2026-10-10").
- Every night this week: Nov 2 (4317 North, 4325 Central at Reynolds Club / Regenstein Library 11:45 to 11:54 PM),
  Nov 3 (4319 South, 4324 East, 4538 Central, 11:46 PM to midnight), Nov 4 (4327 Central at Ellis Ave & 57th St 11:52 to
  11:58 PM; then 4322 East and 4327 Central stood at 41.8237, -87.6506, near the operator's garage, from 12:15 to 12:33
  AM with fresh reports and Passio still sending predictions for their trips, 194 and 223 updates). A Central bus stayed
  in the feed 36 to 72 min past 11:29 PM (15 min after its last listed trip) every night from Nov 2 to 5.
- Not this checkup's job: the end-of-service analysis (where buses linger before they leave service) and the app
  change are a separate workstream started 2026-11-06 (idle buses); the off-route rule (E27, `core/offroute.js`) does
  not hide these buses because they stand on their own line.
- Follow-up done 2026-11-06 (RouteKnower E28): labeled end-of-trip / end-of-shift episodes in
  `data/labeled/end_of_service/` (one CSV per service day, linger spots, summary by line); the app now hides idle buses
  that are not in service (`core/idle.js` = Kit `Idle.swift`, docs/ARCHITECTURE.md "Idle buses that are not in
  service"): on the Nov 5 polls North 4328 hidden from 11:50 PM, South 4538 11:49, Central 4313 11:54, Apostolic/Drexel
  4318 / 12645 11:53 / 11:58; East 4325 stays (its last bus logs the first stops of the midnight trip). Most affected
  lines: `docs/LINES-MOST-AFFECTED.md`.

**6. The GPS sweep still misses some stops of buses with sparse reports (open, small; detector).**
- Found while checking per-line hours against the week before: Red Line/Arts Block logged 6 and 8 arrivals at 2 and 3 PM
  on Mon Nov 2 (30 and 28 the Monday before) although bus 4322 drove its loop all afternoon. 4322 was on Passio's
  unlisted Red Line trip 672392 (item 4's pattern: no stop, no prediction), so only the GPS sweep could log it, and it
  logged about every other lap: 6 of 17 stops it passed at 2 PM, 4 of 13 at 3 PM.
- Cause, from an instrumented replay of that day (the live rows and a one-pass replay agree, so it is not a run edge):
  (a) Passio sent this bus's position only every 70 to 350 s at times, and the sweep skips any stretch between two
  reports more than `MAX_GAP` (60 s) apart, so the first half of a lap (Institute for the Study of Ancient Cultures,
  Ellis/57th, Smart Museum, Garfield Green Line) went unseen; (b) the second half was then refused by `_fits_rules`:
  its stops were more than half the loop ahead of the bus's last row, which was still inside `MAX_LINK_S` (25 min)
  because a Red Line loop takes about 24 min. Day totals of dropped sweep visits are small (Nov 2: Red Line 13 not
  confirmed + 21 out of order, every other line 0 to 7; Nov 5: 0 to 7 per line), but report gaps over 60 s on moving
  buses are common on the long lines (Nov 2: Downtown Campus Connector 124, Red Line 61, Midway Metra 21).
- Impact: a rough check (a fresh report within 30 m of a stop of the bus's own route, against any row of that bus at that
  stop within 4 min) finds 87 to 100% of stop passes logged per line and day on Nov 2 to 5; the lowest are Red
  Line/Arts Block 87% on Nov 2 (98 to 99% on Nov 3 and 4), South 87 to 91%, Downtown Campus Connector 88 to 93%; by trip,
  Red Line 672392 329 of 407 and the Downtown Campus Connector's frequency trip 874028 1,578 of 1,732. This is the
  residual of DC-003 (91 to 95% after the sweep), not new.
- Follow-up (owner's call, not changed today): a detector change validated by replays, e.g. let the sweep cross a report
  gap of up to about 3 min when both ends lie on the route's line, and ignore a previous-lap row in `_fits_rules` when
  the bus's own GPS visits confirm the new order; then replay a week and count added rows against the raw tracks.
  Rows of past days would change only with the owner's go-ahead (`tools/apply_replay.py`).

**7. Buses reporting on a route outside its listed hours, Nov 2 to 5 (facts; for the idle-buses workstream).**
From every position poll the collector kept (48,242 polls, Nov 2 3:28 AM to Nov 6 12:37 AM; the Nov 5 gap excluded),
a bus counts when its route label is outside the route's listed hours by more than 30 min before the first trip or
15 min after the last (night trips after midnight count for the day before):
- **Central, every night:** one bus 36 to 72 min past 11:29 PM, and it drove one more full loop each night (8 to 14
  arrivals logged 11:30 to 11:51 PM, mostly `gps` rows: the timetable's last Central trip is 11:00 to 11:14 PM), then
  stood at Reynolds Club until midnight (item 5).
- **The morning lines after they end** (Drexel 10:15 AM, Apostolic 10:25 AM): buses kept those labels for 4 to 312
  min. Longest: Tue Nov 3 bus 4328 on Drexel trip 676422 from 10:31 AM to 3:42 PM, frozen on Wyler Pavilion, no
  prediction, driving the hospital loop (Drexel Garage, Goldblatt, Wyler, Bernard Mitchell, 58th & Drexel, Comer)
  about ten times: 58 arrivals logged as Drexel after hours; at 3:45 PM it became Apostolic/Drexel. Same day 4322 (218
  min) and 4317 (92 min) on Apostolic, with 0 and 1 arrivals logged; Mon Nov 2 4313 on Drexel 118 min (11:53 AM to
  1:50 PM, 2 arrivals).
- **Midway Metra after 7:10 PM** (listed to 6:55 PM): 12 to 36 min every evening, 0 to 4 arrivals logged; and 4538
  for 18 min in its midday break (1:17 PM Tue).
- **Single evenings:** Red Line/Arts Block bus 12648 112 min after 9:30 PM on Mon Nov 2 (listed to 9:15 PM), Regents
  Express 12646 43 min to 9:58 PM on Wed (listed to 9 PM), 53rd Street Express 4326 13 min on Wed.
- **Before service:** buses leaving the garage at 4:17 to 6:41 AM with yesterday's or a later route's label (Mon Nov 2
  South Loop Shuttle 4538, a line with no listed service, 64 min from 4:18 AM; NightRide labels 4:41 to 5:33 AM on Thu).
- The evening NightRide ran every 30 minutes all week by the operator's alerts (Nov 2, 3, 5: all NightRide routes,
  4 PM to 00:00:34; Nov 4: North and East, and Central until 6:45 PM), which explains the lower Central and North
  counts in those evenings; in every alert the evening ends at 00:00:34, when the buses leave (item 5).

**8. Everything else checked: normal.**
- Feed: no duplicate vehicle entry in any poll, no two buses at identical coordinates, no report older than 5 min while
  its bus stayed in the feed, every route id in the timetable.
- Runs since Nov 2 (131): all succeeded; 125 logger runs with 0 processing errors, at most 2 of 840 feed reads failed in
  a run, 0 alert polls failed; the 9 runs with under 30 rows all started between 11:59 PM and 1:18 AM or at 3:28 to
  4:15 AM, none while buses were in service. One more dispatch error: an idle run's start of the 4:15 AM collect run
  got HTTP 500 on Wed Nov 4 and went through on its second try two minutes later (the old 3-try limit held that time).
- Data: 0 duplicates, 0 rows missing ids, 13 lines and 92 stations each weekday; per line and hour against the week
  before, the hours under half are the Nov 5 gap, the 30-minute NightRide evenings, single buses that drove away from
  their route (Mon Nov 2 South 10 to 11 PM: its bus 12644 was 4.7 km from the route; Regents Express 9 arrivals that
  day), and item 6; in the other hours checked the stops the buses' tracks passed match the rows logged.
- Bus count changes: 40 to 53 adds and 33 to 50 lasting drops a weekday (Nov 2 to 5), in line with the first week
  (DC-020). Alerts: 6 new versions (the NightRide notices, "Central Night Ride route modified", "Goldblatt Pavilion
  boarding" Nov 5 6:55 AM to 2:15 PM). Timetable 708be9d370e2 unchanged since Nov 1 (the live site rebuilt it Nov 5 1:16 PM).
- Archive: every file for Nov 1 to 4; Nov 5 archived at 3:58 AM Nov 6 by hand (101,849 prediction updates, 76,339
  position reports, 207,478 forecast rows) since the scheduled run fires 6 to 10 h late. Weather context daily. Collector
  tests green on both fix pushes.

**Status.** Fixed: items 1 to 3 (`91954826`, `948734a1`, data repo `1ff8349`). Watch: item 4 (Passio's side; recheck the
`gps` share next time). Open, the owner's call: item 6 (a detector change validated by replays). Facts handed to the
idle-buses workstream: items 5 and 7. For the owner: the repository secret `COLLECT_DISPATCH_TOKEN` in the data repo
would let the watchdog restart the collector by itself (it only reported on Nov 5); nothing lost on Nov 5 can be
recovered. The `collector-health` issue stays open for the Nov 5 gap until about Nov 8 and then closes itself.

### DC-022 Two false alarms on the health alerts' first day (fixed 2026-11-02)
- Found in the 2026-11-02 checkup; both issues had opened and closed by themselves.
- **Data repo watchdog, Sun Nov 1 4:00 to 4:51 PM ("stale"):** the rule "buses running and a collect run active, but no
  arrival merged for 3 h" fires at every service start after a quiet period: Sunday's buses start at 4 PM and the
  newest arrival was from Saturday night, while the first run of the day had not merged yet. Fixed: the rule is gone;
  the watchdog keeps only "buses running but no collect run active and nothing merged for 45 min" (the case only an
  outside observer can see); a run that logs or pushes nothing is reported by the run itself.
- **Main repo, Mon Nov 2 1:23 AM ("buses in the feed for 200 polls but the run logged no arrival", run 41398521566):**
  three buses (4313 North, 4325 Central, 4327 East) stayed in the feed on trips with fresh reports from 00:13 to 00:37
  after the last arrival at 00:06, crawling toward the garage, 3 km from the nearest stop: logging nothing was right.
  The logger counted any poll with a fresh bus. Fixed: `truth_logger.in_service` counts only fresh reports within
  600 m of a stop of their own route (summary `live`, status `bus_polls`); replaying that run's raw polls, 147 polls
  had a fresh bus and 0 a bus in service. Test `only_buses_near_their_own_route_count_as_in_service`; the pre-flight
  self-test caught a stand-in tracker without static data in test_bus_changes before the push (poll() now skips the
  count there).
- Impact: none on the data; two notifications that were not needed. Status: fixed.

### DC-021 Risk review of the collection method: silent failures, one-push breakage, one provider (fixed / mitigated 2026-11-01)
Owner: "Find the greatest constraints and risks in the data collection method and modify the data collection method to
mitigate them." Ranked by how likely each is and how much of the record it would cost:
1. **Silent failure (the biggest).** Every collect run stays green on purpose (rows found so far are always merged),
   and nothing told anyone: problems surfaced only when someone ran monitoring.md. Found while checking it: **Oct 28,
   7:31 to 8:11 PM Chicago, every feed read of both overlapping runs timed out** (runs 40790709084 and 40795139797:
   `TimeoutError: The read operation timed out` from 00:31Z; 320 of 758 reads failed in the first), so no arrival was
   logged for 39 min during service (4 against 145 to 179 in that window on the other weekdays: about 160 lost, no raw
   polls either), and both runs ended green with a warning nobody read; the Oct 28 checkup was before it. Most likely
   Passio's side (two runners, both alerts and vehicles). Not recoverable.
   Fix: `tools/health.py` keeps one GitHub issue (label `collector-health`) in step with automatic checks of the code,
   each run (no status, no polls, the feed unreadable for 15 min or more, the feed in an unexpected shape, buses but no
   rows, a blocked or failed push), the data after each merge (gaps in normally busy hours, thin days, a missing route,
   duplicates, missing ids, missing predictions; paused in breaks and on holidays) and the archive; it opens or
   reopens the issue for a new problem, edits it quietly while problems last and closes it when all is clear. The
   logger's status now reports `bus_polls`, `max_fail_s`, `fail_spans`, `schema_errors`. Replay of Oct 12 to 31: the data
   checks raise exactly one problem, this outage. From outside, the data repo's sync chain runs `health.py watchdog`
   (buses running but no collect run active; a 3-hour "nothing merged" rule was dropped on 2026-11-02, DC-022), which still works if the collector's own chain and
   cron both stop; with a repository secret `COLLECT_DISPATCH_TOKEN` there it also restarts the collector (owner step).
2. **One bad push to main stops collection.** Every run runs main's `tools/` as they are when it starts; a syntax error
   or a broken rule would make every run log nothing while green, and main gets many pushes a week.
   Fix: every run (collect or idle) first runs `tools/collector_selftest.py` (imports, command lines, the offline suites
   of everything a run uses; about 15 s); if main fails, the run uses the code of the git tag `collector-ok`, which
   every healthy collect run on main's code moves to its commit, and the health issue says so.
   `.github/workflows/collector-tests.yml` runs the same tests and the workflow's own merge step against a throwaway
   remote (`tools/test_collect_yml.py`) on every push that touches the collector.
3. **One account, one provider.** The collector, the data branch, the 90-day artifacts and the archive all live on
   GitHub. GitHub's terms allow hosted runners only for activity related to the software project (this data builds the
   app's learned times, so it is, but it is a 24/7 poller), so a suspension, an account problem or a deleted repository
   would stop collection and lose everything at once.
   Mitigation: `tools/backup.py` copies the data branch's files and every release asset off GitHub (first copy on this
   PC: 113 files, 257 MB, `~/StraightBussing-backup`, verified); collection stays light (only while buses run, DC-014);
   `monitor.py local` is the collector that runs without GitHub Actions. Owner option: run `monitor.py local` on an
   always-on machine as a second, independent collector.
4. **A merge could silently lose rows.** Every run rewrites the shared CSVs and the next runs build on them.
   Fix: `tools/check_merge.py` stops the push if rows, alert versions, headers, columns, file ends or archive files would
   be lost or changed (collect.yml and `monitor.py local`); the run's files are kept as the artifact `unmerged-<run>`.
5. **Timetable drift.** `stop_index` depends on the GTFS a run built; nothing recorded which, and the archive stored the
   next morning's zip: `gtfs-2026-10-25.zip` holds Oct 26's stop lists (Apostolic 10 stops, 9 on Oct 25), so a replay
   or forecast table of Oct 25 built from it numbers stops differently from the logged rows.
   Fix: `tools/gtfs_versions.py`: each run records its timetable in `data/ground_truth/gtfs_versions.csv` and keeps the
   zip once per version (`gtfs/gtfs-<version>.zip`); `archive_day.py` archives each day with the version used that day.
   Past days are not rewritten: for day D before 2026-11-01 use the release's `gtfs-<D - 1>.zip` (docs/DATA.md).
6. **Archive window.** The archive caught up 10 days while the raw run artifacts live 90: a longer outage of the archive
   job would have let raw polls expire unarchived. Fix: it catches up 85 days, and the health check lists any finished
   day with missing files and how many days are left.
7. **A feed format change would read as "no buses".** The logger counted entities without the expected fields as
   nothing; the gate would then idle. Fix: `truth_logger.feed_shape` counts such feeds as `schema_errors` (status file,
   health alert); a long outage is now reported too (item 1).
8. **Accepted / watch.** Passio outages (nothing to collect; now reported, not fixable here); feed load (two overlapping
   runs read both feeds every 10 s for 30 of every 40 min; permission granted; kept for redundancy, DC-015); repository
   size (the data branch is about 127 MB on GitHub after 588 commits: years of room); artifact storage (6.7 GB of
   90-day artifacts; GitHub's billing page does not say whether that is free for public repositories; if a quota ever
   bites, uploads fail softly and the archive check reports the missing days).
- Impact: none on existing rows; from now on failures are reported within one run (about 40 min) or one merge, a
  broken push no longer stops collection, and a damaging merge cannot reach the data branch. Status: fixed /
  mitigated (commits 5cc3d2c..b9ab470, then 1ee2af0 and b3ffaf9 for what the first CI runs found).
- Verified live 2026-11-01: collector-tests.yml green (41293406117: self-test, the merge step against a throwaway
  remote, archive / replay / monitor / DST suites; its first run caught a missing PyYAML and a Linux-only zombie
  check in monitor.py, both fixed). A dispatched collect run (41293114859): pre-flight passed in 7 s, logged 30 min
  (no bus, idle stop), recorded timetable 708be9d370e2 (the Oct 26 timetable, feed dates to Dec 1) in
  gtfs_versions.csv with its zip, the guard found no rows lost, health run / data / archive all clear, and the tag
  collector-ok moved from f380dc7 to 1ee2af0. The archive run 41293211039 with the 85-day catch-up and recorded
  timetables succeeded, health clear. The issue path: issue #1 was opened and closed by health.py with a marked test
  problem (label created, comment, close). The data repo's sync run 41293548122 ran the watchdog: feed read, 0 buses,
  1 collecting run seen in the app repo, newest arrival 230 min old: all clear (correct at 4 AM on a Sunday).

### DC-020 Bus count changes (the 2 to 1 bus transitions) were not recorded (added 2026-10-30)
- Owner: "A large propagating timing error I noticed originates from when buses transition from 2 bus to 1 bus
  schedule. When collecting data, flag buses that are during a transition and mark the one that disappears."
- Added: `tools/bus_changes.py`, fed by every poll (`truth_logger.py --changes-out`, replay_day.py too), merged into
  `data/ground_truth/bus_changes.csv` by every collect run and `monitor.py local`. A drop = a bus silent on its route for
  10 min while another bus of the route still reports (timed to its last report); an add = a new bus on a running route
  for 5 min. Feed blips and a route that empties never count. Every merge classifies drops with arrivals.csv: `lasting`
  = 1 if the bus logs no arrival on the route for 30 min, 0 = a layover (`returned_min`, `moved_to_route`). The forecast
  table gains `bus_change_min` / `leaving_bus` (lasting drops); the archive gains `bus-changes-<day>.csv.gz`.
- Why the classification: between trips Passio leaves a bus out of the feed for 10 to 27 min (bus 4322 on Oct 27:
  21 min without a single sighting at Apostolic Lot, back on its next trip), so a 10-min rule alone also finds every
  layover. Returns cluster at 10 to 27 min (layover) and 40 min or more (break, end of peak, moved).
- Week replayed from the raw polls (Oct 20 to 23, 26 to 28; not written to the data branch): 337 drops, 267 lasting
  (91 from 2 to 1; 24 where the timetable itself loses a bus within 30 min), 70 layovers, 49 lasting drops moved to
  another route. Passio 10 to 30 min ahead (one sample per arrival, nearest 15 min), near a lasting drop vs the same
  route's baseline: 2 to 1, staying bus: within 10% 15.5% vs 13.0%, median |err| 5.7 vs 5.4 min, gross 15.1% vs 14.5%;
  2 to 1, leaving bus: 18.2% vs 15.3%, 4.4 vs 4.8 min, gross 7.0% vs 16.1%. By route the staying bus is clearly worse on
  the interlined lines: Apostolic/Drexel 5% vs 14% within 10%, |err| 9.5 vs 6.2 min, gross 48% vs 28%; Apostolic |err|
  14.6 vs 4.4 min (n = 22); Drexel 5.7 vs 2.5 min; not on 53rd Street Express, Midway Metra, Red Line, Central, South.
- Impact: from now on every change is recorded live; past days are not backfilled on the data branch (the archive
  rebuilds `bus-changes-<day>` for each day it archives). Status: added.
- Follow-up 2026-11-06 (RouteKnower E29): every change of Oct 10 to Nov 5 rebuilt from the raw polls and labeled with
  what the bus did (break, shift end, another route, off the map, layover; joins from the garage, a break, another
  route), where it left or joined and where it went, in `data/labeled/transitions/` (main; the data branch is not
  touched). The forecast table gains the transition columns (`transition_min` ... `gone_rule`, docs/DATA.md); the app
  drops the times of a bus gone from the feed for 15 min (`core/transition.js`). The replay agrees with this file on 411
  of 425 events of Oct 30 to Nov 5.

### DC-019 Bug check 2026-10-29: loop-end predictions (DC-017), replay determinism, daylight saving (fixed)
- Loop-end predictions dropped (DC-017's main case): `arrival_detector._candidates` (and `build_eta_dataset.shown`)
  wanted Passio's stop_sequence to equal our index + 1 at a loop's end visit; our merged route order includes stops a
  trip skips (Midway Metra: end at index 15, Passio sequence 15). The end visit now takes the highest sequence Passio
  gives that stop on the trip. Replays against the same code before the fix: Oct 21 +66 prediction rows (11 arrivals),
  Oct 27 +74 (11), 0 removed, no other arrival field changed; added rows median error -86 s / -158 s, 86 to 89% within
  10 min (real predictions for that visit, not another lap). Oct 27's forecast table: 286 of 223,800 rows from "none"
  to "shown", all at that stop.
- Replays were not deterministic: the GPS sweep took the first of a set of (route, index) candidates, so a loop
  terminal's index depended on Python's string hash seed (Apostolic Kenwood & 63rd index 10 one run, 0 the next; the
  live collector too). Now in route order; replays byte-identical across seeds.
- Daylight saving (clocks fall back Sun Nov 1 2026): `raw_fetch.service_day` filed 3 to 4 AM CST polls of Nov 1 under
  Nov 1 (wall clock minus 4 h now, as every other tool); `context_fetch.parse_regions` put local 2 to 6 AM an hour
  early on change days (`chicago_epoch()`; the dataset ended April 2026, so only stored 2022 to 2026 rows were off, 5
  hours per change day); `service_gate`'s fallback clock (used only without zoneinfo, not in CI) read the repeated
  hour as 02:xx. `tools/test_dst.py` pins Nov 1 2026 and Mar 14 2027 across the tools.
- Right after `arrivals.csv` rotates (40 MB), the next runs seeded with no recent visits: collect.yml and
  `monitor.refresh_seed` now seed from the newest archive file. (`predictions.csv`, 38 MB, rotates within days; its
  rotation and the merge after it were simulated and work.)
- Impact: about 11 arrivals and 70 prediction rows a day recovered from now on; past days can be backfilled with
  `tools/replay_day.py` + `tools/apply_replay.py` (owner's go-ahead). Status: fixed (commits b99b1b8, 86c08c9, 635b949).
- Left: the loop-end INDEX choice (`[i for i in idxs if i + 1 in seqs]`): a fix would rewrite 27 (Oct 21) and 13
  (Oct 27) existing arrival rows, so it waits for review; DC-017's index-0 cases.

### DC-018 The daily archive failed for Oct 26: a new timetable added stops (fixed)
- Found 2026-10-27: the archive run of 2026-10-27 stopped on Oct 26 with `IndexError('list index out of range')`
  (`arrivals_lib.dist_between`, called by `build_eta_dataset.build`). Passio published a new GTFS on Oct 26 (feed
  dates 2026-10-26 to 11-26) that adds stops to Apostolic (10 -> 11) and Apostolic/Drexel (11 -> 13). The collector and
  the Pages deploy rebuild the stop lists from the live GTFS on every run, so Oct 26 arrivals carry stop indexes 10 and
  12; `archive.yml` built the forecast table from the committed `web/data`, which still has the old lists.
- Impact: none on arrivals.csv, predictions.csv or alerts.csv (collected as usual), none for riders (the live site
  serves the new stops). The Oct 26 archive files and its summary row were delayed by a day.
- Fixed: `archive.yml` rebuilds `web/data` from the GTFS zip it downloads (as `collect.yml` and `pages.yml` do), and
  `dist_between` answers "unknown" for an index from another timetable version instead of crashing (one bad day must
  never block the others). Checked locally: Oct 26 builds (221,186 table rows); `test_eta.py` 19/19, `test_truth.py`
  54/54. Status: fixed; archive rerun dispatched.

### DC-017 About 40 arrivals a day get no prediction row although Passio showed one for the same trip (fixed in part 2026-10-29, DC-019)
- Found 2026-10-22 comparing Oct 20 / 21 with the raw `pred-updates` archive: 42 (Oct 20) and 39 (Oct 21) non-`gps`
  arrivals (1.2% / 1.1%) have no predictions.csv row and no `passio_pred_*`, yet Passio published a prediction for the
  same bus, stop and trip id 5 to 15 min before, within 5 min of the real arrival.
- Where (Oct 21): 11 at Midway Metra 57th St. & Metra (SB) (stop index 15, Passio stop_sequence 15), 3 at Downtown
  Campus Connector Rockefeller Chapel (index 0, sequence 15), 3 at Red Line Logan Center (index 0, sequence 12), the
  rest 1 or 2 per stop on every line.
- Suspected cause, not confirmed: the loop-stop rule in `arrival_detector._candidates` keeps only a stop_sequence equal
  to index + 1, and these are loop ends where Passio numbers the visit differently; the previous-visit rule (DC-011)
  may take some too.
- Impact: Passio's scores skip these arrivals (about 1%). Repairable: after a fix, replay the days from the raw
  archive (`tools/replay_day.py`, 90 days; applying needs the owner's go-ahead).
- Cause confirmed and fixed for the main case on 2026-10-29 (DC-019): at a loop's end visit our merged route order holds a
  stop the trip skips, so Midway Metra's end is index 15 while Passio numbers it 15, never 16. Left open: visits at
  index 0 whose Passio sequence is the trip's last stop (Downtown Campus Connector Rockefeller Chapel, Red Line Logan
  Center), which are start-or-end ambiguous and need a decision. Status: fixed in part; past days not backfilled.

### DC-016 Central had no Passio predictions on the evening of Oct 20 (accepted: Passio's side)
- Found 2026-10-22: Central's 181 arrivals on Oct 20 (bus 4320, 4 to 11:59 PM) have no prediction row at any lead.
  The raw archive has 3 updates for that bus between 4 PM and midnight; earlier that day it drove Apostolic and the
  Downtown Campus Connector with predictions as usual (3,216). Passio published no times for Central that evening,
  so riders saw none either. Every other line and day since Oct 13 has a row for at least 25% of its arrivals.
- Impact: none on the record (the arrivals are logged; there was nothing to collect). Status: accepted.

### DC-015 Some machines get empty vehicle lists from Passio most of the time (watch; the gate no longer depends on them)
- Found 2026-10-18 while checking why about 1 in 3 polls had no vehicles: on 2026-10-14 16:00 to 16:06 the two
  overlapping CI runs alternated, and one of them got an empty list on 4 of 5 polls while the other always had 11 to
  18 buses. The empty answers carry a fresh feed clock (not a cached copy), so Passio serves them to some clients.
- Impact: none on the data so far (the overlapping run logged the buses). Risk after DC-014: an idle run or a lone
  collect run on such a machine could think no bus runs.
- Fixed: `service_gate.probe` also reads the trip updates when a read has no position (Passio predicts only while
  buses run) and asks with a cache-buster like the app; the logger counts a predicted bus as live
  (`poll(..., pred_count)`, summary `pred=`); scheduled starts still start collecting regardless. Watch whether riders'
  phones see it too (the app would show "No shuttles are reporting live locations" for a poll); since fd369c3 the app
  holds ONE such empty answer (`data/live.js EMPTY_HOLD_S`) and the map keeps a missing bus 45 s while others report.
- Rechecked 2026-10-20 (Oct 19 polls): 27% of daytime polls empty, some runs 75 to 87% for an hour, yet every 30-s window
  from 5 AM to midnight had a full answer from some run, so no data was lost; this PC got 24 of 24 full answers. Status:
  watch (it only costs data if the one run collecting alone, about 10 min of every 40, is such a run).

### DC-014 The collector ran all day and night, even while no bus ran (fixed: only while buses run)
- Found 2026-10-18 (owner: "only run when the bus routes are active ... a buffer for time so that just in case the
  schedule is not exact"). Since DC-001 the chain logged every 10 s around the clock: on Sunday Oct 18 it had run all
  morning while the newest arrival was 10.4 h old; weekend mornings and weekday nights after about 00:40 hold no bus.
- Impact: no rows wrong or missing; wasted runs, feed reads (about 1,400 an hour), raw-poll artifacts and data commits.
- Fixed: `tools/service_gate.py` (collect while a bus reports or did in the last 30 min, or from 45 min before to
  30 min after a scheduled route start, or when the feed can't be read during scheduled service), the logger's
  `--stop-when-idle`, idle runs (`collect.yml` `mode: sleep`, `collect_chain.py sleep`: feed every 2 min with 3 reads,
  alerts every 10 min), `monitor.py` status (idle runs count as covered, `plan` line, new warning when buses report
  while only an idle run is active), the local fallback gated the same way (`--no-gate` = always). Also: a logger that
  ends early (a crash) now hands over at once instead of at minute 40. Tests: test_gate.py (10), test_chain.py (19,
  incl. a week-long simulation: 99.8% of bus time logged, worst gap 5.7 min while buses run). Replay of Oct 10 to 16:
  collects 130 of 168 h (buses 118 h), 1 bus-minute missed.
- Checked 2026-10-19 / 20: the handovers happened as planned (Sun 3:16 PM, Mon 4:16 AM, Tue 4:15 AM), no arrival fell in
  an idle window, and `status` counts idle runs as covered (a backstop run that idled read as a 60-min gap until
  `monitor.py auto_idle`, 2759b8b). Status: fixed.

### DC-013 The public data repo synced every 4 to 5 hours, not every 30 min (fixed)
- Found 2026-10-16 during the verification. github.com/blobberus/straight-bussing-data's `sync.yml` cron is
  `4,34 * * * *`, but GitHub fired it only at 23:35, 03:28, 08:25, 13:26 and 17:36 UTC (Oct 15 to 16), the same
  dropped-schedule behavior as DC-001. The public per-day / per-route CSVs lagged the data branch by up to 5 h.
- Impact: freshness only; every sync rebuilds all days from arrivals.csv, so nothing was lost (the backfilled
  Oct 10 to 13 counts reached it with the 18:50Z sync).
- Fixed (data repo `13a5b57`): each sync run waits 25 min, then dispatches the next run unless one is already
  waiting (one chain; the concurrency group holds at most one waiting run); the cron stays as a backstop; repo
  variable `SYNC_CHAIN=off` stops it. Started by hand at 18:52Z.

### DC-012 Passio's alert ids are list positions, so one alert splits into rows (fixed)
- Found 2026-10-16. serviceAlerts entity ids are the alert's place in the feed, not a stable id: "UGo Bus Route
  Assistance" was id 2 while the North alert was listed first, and became id 1 when that one ended (Oct 15 00:00).
  `alerts.csv` keys a row by (alert_id, version), so the same alert text has two rows: id 2 (first seen Oct 14 18:49)
  and id 1 (first seen Oct 15 00:00, the renumbering, not when it appeared).
- Impact: 3 rows now (2 real alerts). first_seen / last_seen are split across the rows of one alert. Recoverable:
  the version (content hash) is the same, so the rows merge by version with the earliest first_seen and latest
  last_seen.
- Fixed 2026-10-16: `tools/alerts_lib.py` keys a row by its version alone (`key`); `alert_id` lists every entity
  id the version was seen under (`join_ids`, `1;2`), also for one alert under two ids in one feed; `merge_alerts.py`
  collapses rows an older merge split, so alerts.csv migrates itself at the next merge (a run that started on the old
  code may split it once more; the following merge collapses it again). The version includes the active periods,
  so a new posting of the same text with new dates is still its own row. Test
  `an_alert_keeps_one_row_when_passio_renumbers_it` (test_alerts 17); the tests no longer leave a temp dir behind
  (148 had piled up in %TEMP%; git's read-only object files needed a chmod before rmtree).

### DC-011 Many 30-min predictions are another lap's time (fixed in part; the rest is Passio's own error)
- Found 2026-10-14 during DC-008. 35.6% of the 30-min rows and 7.2% of the 20-min rows are more than 15 min off;
  many look like a prediction for a different lap on loops shorter than the lead (e.g. Apostolic/Drexel bus 4538
  at Levi Hall). Either Passio really shows such times (then the rows are right and Passio is bad that far out)
  or the selection pairs a lap's prediction with the wrong arrival. Needs its own experiment (RouteKnower) before
  the 30-min score is trusted.
- 2026-10-16: unchanged on Oct 15: 33.9% of 30-min rows and 7.0% of 20-min rows more than 15 min off.
- Investigated 2026-10-16 (RouteKnower E22): Oct 12 to 15 replayed from the archived raw polls and prediction updates
  through the detector (the replay reproduces the live rows: 99.8% of arrivals, 18,554 of 18,745 shared prediction
  rows identical on Oct 15), every far row traced to the update it came from.
- Cause of the part that was ours: Passio rolls a bus over to its next trip id early and lists the CURRENT lap's
  times under it; the detector skipped a prediction about the bus's previous visit only when that visit had the
  same trip id, so such a time (e.g. Drexel 4325 at Goldblatt: 'in 0.6 min' 20 min ahead, and the bus came 0.6 min
  later on its current lap) was scored against the lap after it. The same in `tools/build_eta_dataset.py`.
- Fixed: a prediction of a time before, or within PREV_VISIT_GAP_S after, the bus's previous visit to the stop is
  about that visit whatever its trip id (`Tracker._candidates` in `tools/arrival_detector.py`; `shown()` in
  `build_eta_dataset.py` marks it `previous_lap`); tests in `tools/test_truth.py`, `tools/test_eta.py`. A real
  next-lap prediction (a later time) is kept. Effect per day, Oct 12 to 15: 73 to 102 predictions.csv rows
  dropped (85 to 100% of them > 15 min off), none added; 30-min rows > 15 min off 38.7 -> 27.9% (Oct 12),
  33.5 -> 27.4%, 36.3 -> 30.9%, 32.4 -> 27.9% (Oct 15); 20-min 0.3 to 1.9 points lower; arrivals.csv only its
  passio_pred_epoch value on 2 to 11 arrivals a day (format unchanged). Forecast table: 1,306 to 1,668 rows a day
  go shown -> previous_lap (99 to 100% > 15 min off, all predicted early).
- Accepted (Passio's own error, rows kept as an honest record): after the fix 95% of the remaining far rows come
  from the update for exactly this visit (this trip id, stop_sequence = the stop's place on the trip), with no
  visit of the bus near the predicted time: mostly predicted too early (schedule times while a bus lays over or
  runs late; the Downtown Campus Connector's downtown stops), or a time already past when shown (92 rows on Oct 15).
  So the 30-min score is now trustworthy as a score of what Passio showed: about 28% of its 30-min times are
  more than 15 min off.
- Backfilled 2026-10-16: the live rows of Oct 12 to 15 that the fixed rule calls a previous-lap prediction and the
  replay does not reproduce were removed (558; 502 predicted over 15 min early, median 22 min early; 360 at the
  30-min lead, 164 at 20 min; Apostolic/Drexel 241, Midway Metra 140). Oct 15: 30-min rows over 15 min off
  33.9% -> 28.8%. The forecast tables of Oct 12 to 15 were rebuilt with `previous_lap`.

### DC-010 The forecast-snapshot table has the same trip id gap as DC-008 (fixed 2026-10-16, backfilled)
- Found 2026-10-14. `tools/build_eta_dataset.py` looked up Passio's prediction by the arrival's trip id only, like
  the detector did before the DC-008 fix, so `eta-<day>.csv.gz` and `data/eta/summary.csv` missed the same
  re-matched predictions (Central the most), and counted those times as `no_arrival` phantom visits.
- Fixed: `OtherTrips` in `build_eta_dataset.py` asks the detector's own `Tracker._other_trip_preds` (reused, not
  copied) for a minute the own trip id left empty after one it filled for the same arrival; never another bus, its
  next trip, its previous visit or a loop stop. The borrowed time is not also a no_arrival row. 2 tests in
  `tools/test_eta.py` (the DC-008 cases).
- Check: the old code rebuilds the archived `eta-2026-10-13` and `eta-2026-10-15` tables row for row; the new
  one changes only empty Passio cells to shown and drops phantom rows. Oct 15: +1,009 cells shown, -731 no_arrival
  rows (205,455 -> 204,724 rows); coverage at 10 min 79.6 -> 81.0%, at 1 min 89.6 -> 91.0%; Central 6-10 min
  79 -> 86%, 10-15 min 78 -> 83%; 10% rule pass within 1 point. Oct 13: +1,266 cells, -1,026 phantom rows; 10 min
  75.2 -> 76.8%; Central 6-10 min 55 -> 78%, 10-15 min 47 -> 69%, and its 10% pass there 26 -> 16% (the filled
  minutes were Passio's confused ones, so the old scores flattered it).
- Past days (2026-10-12 to the deploy; Oct 10-11 have no prediction updates) still have the old tables and summary
  rows: rebuild each from its archived release files (pred-updates, raw-polls, gtfs) with build_eta_dataset.py, after
  any arrivals.csv backfill of that day, then re-upload only eta-<day>.csv.gz (--clobber) and merge its summary rows
  (archive_day.py --merge-summary). Not archive_day.py --replace: that rebuilds from the 90-day run artifacts and
  re-uploads all of the day's files.
- Backfilled 2026-10-16: eta-2026-10-10 to 10-15 rebuilt from the replayed arrivals with the DC-010 and DC-011
  code and re-uploaded (`--clobber`), their rows of data/eta/summary.csv replaced (1,272 rows). The old tables
  can be rebuilt from the same release inputs with the code before fee6831.

### DC-008 Passio predictions vanished between leads: our trip id lookup (fixed)
- Found 2026-10-14 (data check of origin/data at 22:29Z).
- What: 309 arrivals had a 20-min Passio prediction row but no 10-min row (80 on Central, 48% at 10 min vs 54% at
  20); 207 had a 30-min row but no 20-min row.
- Cause (Oct 13 replayed from the archived prediction updates, 144 cases): Passio's tripUpdates move a running bus
  between 2 or 3 timetable trip ids and back while vehiclePositions keeps one, and the stop's prediction moves
  with them; the detector looked only under the arrival's trip id (86 of 144). 44 are real gaps (Passio showed
  nothing for that bus at that stop), 8 borderline on the 90 s display rule, 1 a loop shorter than the lead.
- Impact: about 1.5 points of 10-min coverage lost (Central about 24); the missing rows were Passio's confused
  moments, so its scores were slightly flattering.
- Fixed: `Tracker._other_trip_preds` (`tools/arrival_detector.py`) fills a missing shorter lead from the SAME bus's
  prediction under another trip id (never another bus, never its next trip, never its previous visit, not at loop
  stops); `SHOWN_PAST_S` in `arrivals_lib.py`; 2 tests in `tools/test_truth.py`. Replaying Oct 13: +290 rows, 0
  changed; 10 min 75.9 -> 77.2%, Central 38 -> 62%. Rows before the deploy are not rewritten (a replay of the
  archived updates could add about 290 a day since Oct 12; no tool for that yet).
- Checked 2026-10-16 (watch): 10-min coverage of all arrivals 67% (Oct 13) -> 76% (Oct 15, the first full day on the
  fix), Central 32% -> 69%. Still 151 arrivals on Oct 15 with a 20-min row but no 10-min row (174 on Oct 13; Central
  39 -> 23), spread over the lines (Midway Metra 20, Red Line/Arts Block 17, East 16). Most should be real gaps;
  replay Oct 15's archived prediction updates (pred-updates-2026-10-15, archived after about 15:20Z Oct 16) to split
  real gaps from misses before calling it done.
- Backfilled 2026-10-16: Oct 12 to 14 replayed with today's code and applied (the Checkups line of 2026-10-16):
  10-min coverage Oct 13 67% -> 68% of all arrivals (72% of the arrivals live had), Oct 14 71% -> 72%; Central at
  10 min Oct 13 32% -> 53%, Oct 14 65% -> 76%; arrivals with a 20-min row but no 10-min row Oct 13 174 -> 114,
  Oct 14 145 -> 117. The rest (Oct 15: 149) are Passio's own gaps: the replay with the fix finds nothing more.

### DC-009 An operator alert names Passio's own route id, so the app's route view skips it (fixed, app side)
- Found 2026-10-14 while adding DC-007. The live North alert ("The North route will run every 30 minutes...")
  names `route_id` 38734, Passio's internal id; the GTFS id the app uses for North is 1075. The web route view's
  "Hours & service" (`web/js/ui/views/route.js` `renderService`, matching `informed_entity.route_id` to the GTFS
  id) never shows it on North; check the same match on iOS. The alert still shows where all active alerts are listed.
- Impact on the data: `alerts.csv` keeps the id verbatim and leaves `route_names` blank for non-GTFS ids, so a
  learner must map 38734 -> North itself. Rider safety (ship checklist 1): fix the app's match, not the data.
- Cause (2026-10-16): 38734 is no stray id: it is the GTFS `shape_id` of every North trip in `trips.txt`. Passio's
  internal route id is the route pattern's shape id, and in the official zip each of the 15 shapes belongs to exactly
  one route (Midway Metra has two) and none equals a route id. On the web the alert also lost its route chip in the
  Alerts list and, on a route page with no bus reporting, was dropped from "From the shuttle operator" too (it
  counted as tied to a route), so it showed on no route page at all.
- Fixed: `tools/build_gtfs.py` `route_aliases` writes each route's shape ids into `routes.json` as `alias_ids` (a shape
  two routes share, or equal to a route id, is left out); web `core/arrivals.js` `alertRouteIds` and Kit
  `Arrivals.alertRouteIds` map an informed route id that is not a route through them (an alias two routes list maps
  to neither). Used by the route page's Schedule changes, the route page's operator list (now: alerts tied to no
  known route, so an id nothing matches still shows there) and the Alerts list chips, web and iOS. Tests: build_gtfs,
  core-arrivals, route-view, views-outage, views-render, data-static, Kit ArrivalsTests.
- For the collector (`alerts.csv` route_names): the same rule. A route_id that is a routes.json key names that
  route; else the one route whose `alias_ids` contains it; else (none, or two) leave route_names blank.
- Collector side (2026-10-16): `arrivals_lib.Static.alert_route` (same rule) fills `route_names` in alerts.csv for
  Passio's own ids (38734 -> North); `route_ids` stay verbatim; the North row already written was filled the
  same way (data `629d71d`). Test `an_alert_route_id_maps_like_the_app`.

### DC-007 Operator service alerts were not recorded (fixed)
- Found 2026-10-14.
- What: the CI collector polls tripUpdates and vehiclePositions every 10 s but never serviceAlerts (only the unused
  `tools/collect.py` did). Detours, stop closures and "buses delayed" notices that explain bad arrivals were lost.
- Impact: no alert history before 2026-10-14; cannot be recovered (Passio keeps no alert archive).
- Fixed: `truth_logger.py` polls serviceAlerts at start and every 5 min in its own thread (8 s timeout, own
  counters, never delays the 10 s loop); one row per alert version (id + content hash, first / last seen) merged
  into `data/ground_truth/alerts.csv` by `tools/merge_alerts.py`; daily `alerts-<day>.csv.gz` in the archive;
  a run whose alert polls mostly fail shows the warning "Service alerts not collected" (arrivals unaffected).
  `tools/test_alerts.py`. The data branch now gets a commit on most runs, overnight too (last_seen moves).

### DC-006 Docs said data merges every 30 min (fixed)
- Found 2026-10-14. `docs/DATA.md`, `docs/DATA-GUIDE.md`, `RouteKnower.md` still described the pre-2026-10-10 cadence.
  Since the self-chain (DC-001) a 70-min run starts every 40 min, polls every 10 s and merges once at its end.
- Impact: documentation only. Fixed: the three docs now say about every 40 min.

### DC-005 Local run file left unpushed (fixed)
- Found 2026-10-14. A local collector chunk on this PC (08:22-08:28 CDT) was interrupted before its push.
- Impact: none: `monitor.py resume --hours 0.01` pushed it (+0 rows, CI had logged the same arrivals; +1 row from
  the resume's own few seconds). Commits `13c60b1`, `627d43e` on `data`.

### DC-004 Monitor reported "no run started for 79 min" while a run was logging (fixed)
- Found 2026-10-14 15:10 CDT. `monitor.py status` judged the chain by each run's creation time. A backstop cron run
  created at 13:50 waited in its concurrency slot and only began logging at 14:58, so the newest run looked 79 min
  old (DEGRADED) while collection was continuous; the chain had handed over correctly ("chain follower: a newer run
  leads the chain").
- Impact: false alarm only (could prompt a needless dispatch). No data lost.
- Fixed: `last_start` in `tools/monitor.py` reads the in-progress runs' "Log arrivals" step start when the newest
  run looks late; test `test_last_start_queued_run`.

### DC-003 Buses with a frozen or wrong Passio trip assignment (fixed in part 2026-10-17: frozen / lapped / lagging buses; wrong route open)
- Known since 2026-10-13 (RouteKnower E21). The rules follow Passio's "next stop" for each bus, so they miss the
  stops a bus drives past when that stop is wrong: (1) **frozen** (Passio names the same trip and stop for 15 min
  or more while the bus drives: 60 to 77 bus-hours a weekday Oct 12-15, mostly the Downtown Campus Connector and
  the Red Line), (2) **a jump over the end of a loop** (Passio names a stop of the next lap early; South on Oct 15),
  (3) Passio **behind the bus** or naming the passed stop without a time, (4) a bus **filed under another route**.
  Oct 15, the stop visits buses drove past on Passio's route: 3,768, 84.7% with a row; of the 578 missed, 223
  frozen, 174 loop jumps, 124 named but untimed, 41 behind, 16 named stop not on the route.
- Fixed (1 to 3): the **GPS sweep** in `tools/arrival_detector.py` (`Tracker._sweep`, live and in replay): per bus,
  every stop of its route whose 40 m circle the track enters moving the route's direction, in route order with
  the bus's previous GPS visit (or starting a chain that the next visit confirms), timed like the rules
  (`_approach`). It waits GPS_HOLD_S (10 min) and writes a row, `source = gps`, only if no rule logged that bus at
  that stop within 15 min (`SAME_VISIT_S`) and the visit fits the bus's rows before and after it (route order,
  speed under 30 m/s). trip_id is Passio's trip, blank when Passio had been frozen 15 min (its trip is stale);
  no Passio prediction is attached (none for the accuracy scores: the 10 minute shrink is unchanged by them), no
  previous-stop link, no dwell. It only adds rows: `seed()` keeps GPS rows out of the rules' state and a merge
  keeps any rule's row of the same visit over a GPS row (`merge_arrivals.rank`, also inside one run file).
- Replay with the fix (Oct 10-16, `tools/replay_day.py`): every existing arrival row and every predictions row
  identical on Oct 10-15 (Oct 16 against live: identical but the DC-011 change); added `gps` rows 91, 64, 293,
  282, 359, 374, 363 (1,826: Red Line 773, Central 324, Downtown Campus Connector 214, South 183, the rest under
  70 each). Share of the stop visits driven past with a row: Oct 12 87.3% -> 94.8%, Oct 13 88.0% -> 95.3%,
  Oct 14 86.1% -> 95.4%, Oct 15 84.7% -> 94.7%, weekend Oct 10 / 11 83.7% / 83.4% -> 92.5% / 91.4%; Red Line
  55-75% -> 96-97%, Downtown Campus Connector 82-92% -> 93-97%, South Oct 15 35.1% -> 85.9%.
- Precision: 196 sampled `gps` rows (40 a day, every route, Oct 10-15) checked against the raw polls (the bus
  entered the stop's circle moving the route's way within 90 s of the row; route order with the rows around it;
  speed): 191 pass; of the 5 flagged, 4 are real passes the check misread (two stops 1 s apart, a corner turn, a
  report at exactly 40.0 m, a window into the next lap) and 1 a real pass at an unusual point of the route
  (service unclear): about 99%.
- Still open (4): a bus Passio files under another route. Detection exists (`_wrong_route`: 5 visits over 10 min
  in exactly one other route's order, 3 at stops Passio's route lacks, Passio's route explaining at most one; two
  routes tying = a shared corridor, no change) but is **off** (`GPS_WRONG_ROUTE = False`): on Oct 15 it found 6
  episodes and Passio never named the suggested route for that bus, and a Downtown Campus Connector bus crossing
  campus fits another route's stops too. Those buses keep only the rows on Passio's route.
- Backfilled 2026-10-17: Oct 10-16 replayed with the sweep and applied (data `b487487`): +1,789 arrivals (`source =
  gps`: Oct 10 +85, 11 +64, 12 +281, 13 +263, 14 +359, 15 +374, 16 +363), 0 rows replaced, 0 duplicates; Oct 16
  also got its DC-008 / DC-011 prediction backfill (-58 / +50), Oct 12-13 lost 3 previous-lap rows. Forecast
  tables of Oct 10-16 rebuilt, re-uploaded and their summary rows replaced (`088b807`): arrivals to score +9%
  (18,152 -> 19,792 in each bin, Oct 12-16), Passio's scores unchanged within 0.1 point. One known difference: the
  forecast table's previous-lap rule (DC-011) now sees GPS visits as the bus's earlier visit, so about 0.5% of its
  Passio rows turn `previous_lap`, while predictions.csv's detector ignores GPS rows by design (they never change
  the other rules' rows). Oct 8-9 have no polls and stay as logged.

### DC-002 Stops Passio did not name were not logged (fixed 2026-10-13, backfilled)
- Replaying the raw GPS showed the collector logged only stops Passio named for the bus: South 48%, all lines 83% of
  the stops buses drove past. Fixed by `source = pass` rows from the GPS track (`tools/arrival_detector.py`
  `_passes`, `data/route_patterns.json`) and Midway Metra's afternoon stop: 88%. Earlier rows stay as they were;
  the raw polls (release assets) allow a replay.
- Backfilled 2026-10-16: Oct 10 to 13 replayed from the archived polls with today's detector: +576 arrivals, mostly
  `pass` rows (Oct 10 +122, 11 +109, 12 +250, 13 +95). Oct 8 and 9 have no kept polls and stay as logged.

### DC-001 GitHub dropped most scheduled runs (fixed 2026-10-10, backfilled)
- On 2026-10-09 GitHub fired about 4 of 48 scheduled `collect.yml` runs (23% coverage, multi-hour gaps). Fixed by the
  self-chain (`tools/collect_chain.py`: each run dispatches its successor 40 min in; cron is only a backstop). Gaps
  before 2026-10-10 cannot be filled.
