# The prediction goal, and how we get there

This file is the **goal** for Straight Bussing's arrival predictions and the **method** for improving the algorithm
until it meets that goal: how every prediction is scored, where each predictor stands today, and the step-by-step
plan. What the data files and their columns mean, with the numbers collected so far, is in the companion file
`docs/DATA-GUIDE.md`. The technical plan and experiment log behind this summary is `RouteKnower.md`; a visual
overview is `docs/prediction-explainer.html`.

Numbers below: data up to Tuesday, October 13, 2026, 4:20 PM.

## 1. The goal

### 1.1 The 10 minute shrink (owner, October 17, 2026)

> "The new rule is the 10 minute shrink: >=30min = 3 min accurate, >=20 min = 2 min accurate, >=10min = 1 min
> accurate."

| How far ahead the prediction was made | Allowed error (either way) |
|---|---|
| 30 minutes or more | **3 minutes** |
| 20 to 30 minutes | **2 minutes** |
| 10 to 20 minutes | **1 minute** |
| under 10 minutes | 1 minute (assumed: the owner named no tighter step, and 0 would be unreachable; owner to confirm) |

It replaced the **10% rule** of October 12 (allowed error = 10% of the lead: 6 s at 1 min, 1.5 min at 15 min, with a
proposed 1-minute floor under 10 min). The new rule is the same at exactly 10, 20 and 30 minutes, stricter between
those steps (at 15 or 25 minutes ahead) and above 30, and the same as the floored 10% rule under 10 minutes. The
daily summary keeps the 10% counts (`pass_10`) next to the new ones (`pass_shrink`), so both can be compared.
Code: `tools/arrivals_lib.py` `shrink_tol`.

**Under 10 minutes, measured once** (owner, October 17): "the under 10 minute accuracy should be measured once ...
avoid the edge case where predictions infinitely go to 1 minute and the model avoids being inaccurate by
precalculating the prediction to 60s (1min) for every minute/second under 10 mins away." With a flat 1-minute
allowance, scoring every minute as the bus comes would reward a model that always shows "1 min away" (it is right
whenever the bus is 2 minutes or less away). So each arrival counts **once** for the whole window under 10 minutes:
the prediction made closest to **5 minutes ahead** (the middle of the window; there a constant "1 min" is 4 minutes
off, and a model cannot aim at that moment because it does not know when the bus will really come). This is the
goal bin `0-10` in the daily summary; the finer `0-6` and `6-10` bins, and `predictions.csv`'s 1, 2 and 3 minute
leads, are diagnostics only, never part of the goal or the ship gate. In `predictions.csv` the goal's under-10 point
is the 5-minute lead (`lead_target_s` 300).

"Error" always means **predicted time minus actual arrival time**:
- **Positive = "too late"**: the prediction said a later time than the bus really came. The bus came early, and a
  rider who trusted the prediction **can miss the bus**. This is the dangerous direction.
- **Negative**: the bus came later than predicted. The rider waits longer than planned: annoying, not dangerous.

### 1.2 The 1% rule: almost never too late

> "Most arrival times should be under 1% too late."

This sentence can be read three ways. All three are measured, but one is adopted until the owner confirms:

| Reading | What it asks | Status |
|---|---|---|
| **B (adopted)** | Each prediction may be up to the allowed error (section 1.1) too early, but at most **1% of L too late** (10 min ahead: at most 6 s too late, at most 60 s too early; 25 min ahead: 15 s late, 2 min early). "Most" predictions should land in that window. | **Working target. Owner to confirm.** |
| A1 | Fewer than 1% of all predictions are too late at all. | Measured. Reaching it means shifting every prediction so much earlier that almost none stays within 10% (E19). |
| A2 | Fewer than 1% of predictions are too late by more than 10% of L. | Measured. Same problem as A1, a little milder. |

So the **single number we optimize** is the share of predictions inside the window **from the allowed error too
early to 1% of L too late** ("band B"), checked separately at each lead time (1, 2, 3, 5, 10, 15, 20, 30 minutes).
The plain rule (the allowed error either way) is reported next to it. Until October 17 the early edge was 10% of L.

### 1.3 Huge errors are set aside, but never hidden

The owner asked to leave huge errors out because they come from different problems. The rule (adopted in E19):
- A **gross miss** is an error larger than **10 minutes or half the lead, whichever is larger** (30 minutes ahead:
  more than 15 minutes off).
- Gross misses are **left out of the pass rates** but **counted and reported**, split by direction. A gross miss
  where the bus came early still counts against the 1% rule.
- What is **never** left out: predictions that were stale, already in the past, or about the wrong run. Riders saw
  those numbers, so they count.
- What **is** left out as a logging mistake, not a prediction: a prediction that belonged to the bus's previous
  lap past the same stop, and arrivals of a bus that was never at the stop.

### 1.4 Open decisions for the owner

1. **Which reading of the 1% rule** (section 1.2). B is assumed.
2. **A floor for short leads.** Settled by the 10 minute shrink (October 17): 1 minute from 10 to 20 minutes ahead.
   Under 10 minutes the 1-minute floor is assumed (the old proposal: at 1 to 3 minutes ahead a 10% rule was only 6 to
   18 seconds, tighter than the arrival detector's own accuracy and finer than the app's whole minutes). Owner to
   confirm.
3. **Do Passio's filler times count against Passio?** (New, November 30.) Since the evening of October 27 Passio
   fills many stop times with "the stop before plus 2 seconds" (DC-031). Since November 20 the website no longer
   shows those as live times; it shows its own estimate, marked "est.". The ship gate asks a model to beat
   "Passio". That can mean (a) Passio as the feed sends it, filler included (the numbers in 3.0), (b) Passio with
   the filler times left out, or (c) what the app shows riders now (filler replaced by the app's estimate).
   Proposed: (c), because a model only has to beat what riders see. Owner to decide.
4. **Do break days count as test days?** (New, November 30.) Thanksgiving Break (November 21 to 29) had
   weekday-sized service Monday to Wednesday and weekend-sized service Thursday to Sunday; Passio scored better there
   at 10 minutes and more ahead, and was too late more often under 10 minutes. Winter break (December 12 to January 3)
   will be quieter still. Proposed: the 10 test days must be class days; break days are their own slice, where a
   model may not be more than 10% worse than Passio (like a route). Owner to decide.
5. **A new target date.** Fri November 20 passed with nothing to ship (5.4). The proposal in 5.5 tests a frozen
   model in the shadow in December and January and ships no earlier than late January. Owner to decide.

## 2. How every prediction is scored

These rules make results comparable from one week to the next and between predictors.

1. **One sample per arrival and lead.** For each real arrival and each lead L, take the prediction that was
   **on display** L minutes before the arrival: the newest one our collector had actually seen by then, and that
   was still being shown. Never average over minutes: one arrival would count dozens of times.
2. **What counts as the arrival.** The time the bus reached the stop (`epoch` in the arrivals file). At a route's
   first stop, compare with the **departure** instead (Passio predicts when the bus leaves there).
3. **Only data logged after the collector fixes** (from October 10, 2026, 5:18 AM). Older rows contain logging bugs
   that look like prediction errors (E01, E19).
4. **Gross misses**: set aside and counted (section 1.3).
5. **Days are the unit of noise.** A result is only trusted with at least **10 separate service days** in the test
   period; the uncertainty range comes from resampling whole days (bootstrap, 2,000 times). With fewer days, a
   result is "first look" or "inconclusive".
6. **Same rows for every predictor.** Two methods are compared only on the arrivals both of them predicted.
7. **Coverage is reported too.** A method that only predicts the easy arrivals is not better. Every table shows
   how many arrivals had a prediction at that lead.
8. **Split by what the bus is doing**: arrivals on the trip the bus is driving now ("current trip") vs on its next
   trip (it first has to finish its loop and usually wait at the end). These behave completely differently.
9. **New, from this week's data: the rider's view.** At 30 minutes ahead, half of Passio's gross misses happen
   because the feed's trip number moved on a lap: the same bus did reach the stop near the predicted time, but
   under another trip number. A rider at the stop only cares that *a* bus of the route came. From E20 on, each lead
   is also scored as "the next bus of this route at this stop", next to the per-trip score, and both are reported.
   Update 2026-10-16 (DC-011): most of these were OUR pairing, not Passio: the feed listed the bus's current lap
   under its next trip number and the collector scored that time against the next lap. The collector now never
   scores a prediction about the bus's previous visit against the next one, and the past days were rebuilt
   (558 such rows removed). What is left at 30 minutes (about 28% more than 15 minutes off) is Passio's own error.

## 3. Where we stand

### 3.0 Under the 10 minute shrink (October 12 to 16, 2026; the daily summary)
Passio, one sample per arrival and lead bin, huge misses set aside (`python tools/build_eta_dataset.py report
data/eta/summary.csv`). **A first look: 5 days.**

| Lead | Passio within the allowed error | (old 10% rule) | too late (more than 1% of the lead) |
|---|---|---|---|
| under 10 min (once per arrival, about 5 min ahead) | 22% | 8% | 10% |
| 10 to 15 min | 13% | 16% | 10% |
| 15 to 20 min | 14% | 24% | 8% |
| 20 to 30 min | 26% | 31% | 6% |
| 30 to 45 min | 12% | 13% | 4% |

First learned corrections (Colab notebook, test days Oct 14 to 16, band B, goal bins): trees +0.3 points at 10 to
15 minutes and +1.4 at 20 to 30, but -1.2 at 15 to 20 and no gain under 10, with less "too late"; one route (North)
more than 10% worse; a deep network no real gain (RouteKnower E23c). The tables below are the October 13 look
under the 10% rule.

**Newest (November 1, 19 days, RouteKnower E26):** the data repo's test bench (`algorithm-test/` in
github.com/blobberus/straight-bussing-data, conclusion in `algorithm-test/CONCLUSION.md`) tested on October 20 to 30
with every model trained on earlier days. Band B under 10 / 10 to 15 / 15 to 20 / 20 to 30 / 30 to 45 minutes:
Passio 18 / 10 / 11 / 21 / 12%; a small neural network tuned to the safety rule 27 / 15 / 15 / 26 / 13%, no more
often too late than Passio within the noise. Nothing meets the goal; even fits that see the answers stay under 34%,
so better inputs (lateness carried into the next trip, spacing for frequency trips, time at stops, traffic, bus count
changes) come before bigger models, and a language model is not worth training for this. The four biggest lateness
perpetrators: trips with no timetable (the Downtown Campus Connector), buses already more than 10 minutes behind, the
Red Line/Arts Block, and the 3 to 7 PM rush.

### 3.1 Under the 10% rule (October 13, 2026)

**Newer, with 13 days (October 12 to 24) and broken down by trip, delay, route, stop, hour and weekday:**
`docs/TEN-PERCENT-SHORTFALLS.md` (E24). The table below is the first look.

Share of predictions within the 10% rule. "Band B" = within 10% too early to 1% too late (the working goal).
Passio: `predictions.csv`, Monday 12:20 PM to Tuesday 4:20 PM (1.2 days; 900 to 3,700 arrivals per lead).
Timetable rows: the daily summary, October 10 to 12 (3 days). Our model: E19 (October 8 to 12). **All of this is
a first look: far fewer than 10 days.**

| Lead | Passio, 10% rule | Passio, band B | Passio, gross misses | Bus later than Passio showed | Plain timetable (bin) | Timetable + current delay (bin) | Our model (E19) |
|---|---:|---:|---:|---:|---:|---:|---:|
| 1 min | 8% (67% with a 1-min floor) | 4% | 1% | 88% | | | |
| 2 min | 9% (49% with the floor) | 6% | 1% | 90% | 6% (0-6 min) | 7% (0-6 min) | |
| 5 min | 9% (21% with the floor) | 6% | 2% | 91% | | | |
| 10 min | 16% | 12% | 5% | 90% | 17% (6-10) | 9% (6-10) | 30% |
| 15 min | 25% | 19% | 11% | 90% | 26% (10-15) | 16% (10-15) | |
| 20 min | 31% | 25% | 18% | 90% | 35% (15-20) | 29% (15-20) | |
| 30 min | 19% | 17% | 33% | 97% | 42% (20-30) | 57% (20-30) | 20% |

What this says:
- **Nobody meets the goal yet**, at any lead. The best single numbers are around 30 to 60%, against a goal of
  "most".
- **Passio is rarely too late** (8 to 11% of predictions are more than 1% of L too late; 2% at 30 minutes ahead),
  so it comes close to the 1% rule. Its problem is the other direction: **buses come later than Passio shows, 9 times out of 10**, by a
  median of 1 minute at 2 minutes ahead, 3 minutes at 10 minutes ahead and 6 minutes at 30 minutes ahead.
- **Far ahead, the printed timetable beats Passio** (42 to 49% vs 19 to 31%; other days and lead bins, so roughly), because Passio's far predictions
  assume buses never stop at stops and leave the end of the line exactly on time (section 4).
- **Huge errors grow with the lead**: 5% of 10-minute predictions, 33% of 30-minute ones. Almost all are "the bus
  came much later" (section 4, last point).

## 4. Why Passio misses far ahead (what we learned about its method)

From Passio's own prediction feed (E20 preliminary, `experiments/routeknower/E20-prelim-*`):
1. **The trip the bus is driving now**: Passio adds up its own drive times between stops from where the bus is,
   with **zero time standing at stops**. Real buses stop, so they arrive later than shown, and the gap grows with
   every stop still to come.
2. **The bus's next trip**: Passio starts it at the **printed departure time** from the end of the line (94% of
   the time exactly), whether or not the bus is running late. A late bus therefore shows up late again, and its
   lateness is never carried forward.
3. **The switch**: when the bus starts its next trip (often while still waiting at the end of the line), Passio
   switches to "leaves now", so the prediction jumps by up to 10 minutes.
4. **Freezes**: some buses' predictions stop updating for minutes or hours (on Monday, about 60 bus-hours in which
   the feed's "next stop" did not move while the bus drove on).
5. **The huge errors 15 to 30 minutes ahead** (this week's data): most are a bus leaving the end of its line or the
   garage 10 to 25 minutes after the printed departure Passio assumed (driver breaks, Apostolic/Drexel at Drexel
   Garage, Red Line/Arts Block). At 30 minutes ahead, about half used to be the lap mix-up from section 2,
   point 9; since 2026-10-16 those rows are gone from the data (DC-011), so the rest is Passio's own error.

The error is **one-sided and structural**, not random noise. That is good news: a correction can learn it.

## 5. The plan for optimizing the algorithm

### 5.1 The algorithm, in three parts (one per situation the bus is in)

| Part | Situation | Prediction | First version |
|---|---|---|---|
| **A. Near** | the target stop is on the trip the bus drives now (Passio predicts it, usually under 8 minutes) | Passio's time **plus a learned correction**: how much later buses come than Passio shows at this stop, at this time of day, this many stops ahead | E18: a per-stop offset took 2-3 minutes ahead from 62% to 87% within 1 minute, but buses more than 1 minute early rose from 3% to 7%; so it must be tuned against the 1% rule, not just accuracy |
| **B. Next trip** | the bus must first reach the end of its line and wait | **when it will leave the end of the line**, learned from history (printed departure, how late the bus arrives there, the shortest break drivers take, route, hour), then the drive time to the stop with **learned stop times** | new; E19 found the end-of-line wait is the biggest error source for our own model (median 5 minutes too early at 30 minutes ahead) |
| **C. Doubtful** | Passio's data for this bus looks frozen, or the bus is running far from its trip's timetable (wrong run) | fall back to the timetable (plus current delay), or show the time as less certain | new; 92 wrong-run predictions in 4.5 days, buses 5 to 35 minutes earlier than shown |

A final **blend per lead** (how much to trust each part 1, 2, 3, 5, 10, 15, 20 and 30 minutes ahead) is learned on
past days only.

### 5.2 What the algorithm learns from

- **Training table**: the daily `eta-<day>.csv.gz` files (one row per minute, per bus, per stop it reaches in the
  next 45 minutes, with everything known at that minute and what really happened). Columns: `docs/DATA-GUIDE.md`.
- **Evaluation**: `predictions.csv` and the daily `data/eta/summary.csv` (one sample per arrival and lead).
- **Features already in the table**: lead, current vs next trip, stops and metres still to go, how long the bus has
  been standing, how old its last stop is, its delay against the timetable, route, hour, weekday or weekend,
  academic calendar period, Passio's age. To add: minutes until the next trip's printed departure (end-of-line
  wait), weather class, and today's congestion measured by the shuttles themselves.

### 5.3 The test protocol (no cheating)

1. **Time order only.** Learn on earlier days, test on later ones. Never shuffle.
2. **Nothing from the future.** A prediction for an arrival L minutes ahead may only use what was known L minutes
   before the arrival. Settings (offsets, blend weights, cut-offs) are fitted on the learning days only.
3. **Rolling weeks.** Learn on weeks 1 to k, test on week k + 1; repeat for every week we have.
4. **Score with section 2** and compare on the same arrivals.
5. **Slices**: a method that wins on average but loses badly on one route, time of day, weekday/weekend or class
   vs break week is not shipped.
   Every active flag in `data/labeled/flags/flagged_lines.csv` (lines with odd transitions, large misses or gaps
   and misfiled rows in the collected data, narrowed to their stops, hours and buses) is a slice too:
   `data/labeled/flags/README.md`.

### 5.4 When a new version may reach riders (the ship gate)

All of these must hold on at least 10 test days:
1. Better than Passio in **band B** in every goal bin up to 30 minutes (under 10 minutes scored once per arrival,
   at about 5 minutes ahead; then 10-15, 15-20, 20-30), with the day-resampled uncertainty range above zero.
2. **Too late no more often than Passio** (the 1% rule must not get worse; an early bus is a missed bus).
3. No route more than 10% worse than Passio.
4. In the app, every derived time stays labelled "est." with its source, and stale data is still flagged (ship
   checklist in `.claude/rules/project.md`).

A version that fails keeps Passio's time in the app. No exceptions near a deadline.

### 5.5 Timeline

**What happened to the October plan** (written October 13; checked November 30):

| Planned | What happened |
|---|---|
| now to Oct 19: collect | Done, and collection goes on. Passio's predictions from Oct 12, the stops Passio skips from Oct 13, the GPS sweep for frozen or lapped buses from Oct 17 (E21), the closest-approach rule from Nov 17 (DC-030). Each gap so far (a feed outage on Oct 28 evening, Nov 5 late morning, Nov 16 noon) led to a safety net (DC-021, DC-023, DC-028). |
| Oct 19: E20, first look at Passio at every lead | Done as E24 on Oct 25 (13 days, under the 10% rule): 93% of Passio's misses are a bus coming later than shown, and the bus's next trip is far worse than its current one. |
| ~Oct 22: decide part A (a correction on Passio) | Decided against a fixed correction: a per-stop shift learned on past days makes Passio "too late" 2 to 5 times in 10 instead of 1 in 10 (E24, leak-checked Nov 1). |
| Oct 22 to Nov 4: parts B and C, the blend | Replaced by one learned model for every situation, tested on the data repo's bench (E26, Nov 1). Best: a small network tuned to the safety rule (`deep_safe`), inside the window 27 / 15 / 15 / 26 / 13% vs Passio 18 / 10 / 11 / 21 / 12% (Oct 20 to 30). |
| Nov 5 to 12: ship evaluation, model freeze Nov 12 | No candidate passed: on Nov 11 `deep_safe` lost on 45 of the 67 flagged slices with enough samples (bench step 13). No model was frozen. |
| Fri Nov 20: ship whatever passed | Nothing had passed, so nothing shipped. The app keeps Passio's live time; that day the website stopped showing Passio's filler times as live (DC-031). `learned.json` has never been deployed. |
| Nov 30: rerun on November | E35 (section 3.0): the bench's models on Nov 2 to 29, which none of them had seen. |

**Proposed next timeline (a proposal for the owner, not adopted).** It follows the 2026-27 College Catalog
(`data/calendar.json`): last class week Nov 30 to Dec 4, reading period Dec 5 to 7, finals Dec 8 to 11, winter break
Dec 12 to Jan 3, Winter Quarter from Mon Jan 4 (Martin Luther King Jr. Day Jan 18). It keeps the 10-test-day rule
and the gate (5.4) as they are.

| When | What |
|---|---|
| Dec 1 to 4 | Pick ONE candidate and freeze it: the model, its settings and its training days (Oct 12 to Nov 29), all chosen without looking at any later day. The owner decides 1.4 items 3 and 4 (which Passio to beat, which days count). |
| Nov 30 to Dec 11 (12 days: 5 class, 3 reading period, 4 finals) | **Shadow test 1.** The frozen model is scored every day on the archived tables and never shown to riders. Reading period and finals are their own slices. |
| Dec 12 to Jan 3 (winter break) | Not test days (proposal). Add the inputs E26 found missing (lateness carried into the next trip, the next trip's printed departure, spacing on trips with no timetable, time at stops) and build the deploy path of RouteKnower section 9 behind its `approved.json` gate (nothing reaches riders). Check the new timetable file: the one in use ends Dec 1. |
| Jan 4 to 22 (Winter Quarter weeks 1 to 3) | **Shadow test 2** on the winter timetable: the frozen model, or a second one frozen on Jan 3 with the new inputs, on at least 10 class days (Jan 18 apart). |
| Jan 25 to 29 | Gate decision (5.4) on shadow test 2, every flagged slice included; owner review. |
| from Feb 1 | If it passed: ship behind the gate, every time labelled "est." with its source, weekly checks (RouteKnower 6.7). If not: Passio stays, and the next decision comes before winter finals (about Mar 1). |

### 5.6 What still limits us (November 30, 2026)

- **Enough days for a test, not for a year.** We now have 49 service days of Passio's predictions (October 12 to
  November 29: 40 class days and the 9 days of Thanksgiving Break) and 53 days of arrivals (from October 8; clean
  from October 10). That is enough for the 10-test-day rule. But it is all one autumn quarter on one timetable: no
  finals week, no winter break, no winter-quarter timetable, no snow yet (Midway reported measurable rain on about
  14 of the 49 days).
- **Passio changed while we measured it.** From the evening of October 27 Passio fills many of its stop times with
  "the stop before plus 2 seconds" (DC-031). Under 10 minutes its "too late" share went from 11% to 35% (section
  3.0). A model trained on October learns the old Passio, and the bar a model has to beat moved too (open decision
  3 in 1.4). Days before and after October 27 are scored apart.
- **The inputs cap accuracy, not the size of the model.** Even fits that see the answers stay under 34% inside the
  window (E26). What is missing: lateness carried into the bus's next trip, minutes until that trip's printed
  departure, spacing on trips with no timetable (the Downtown Campus Connector), time standing at stops, today's
  traffic.
- **Every flagged line is a slice.** `data/labeled/flags/flagged_lines.csv` lists the lines, stops, hours and buses
  with odd transitions, large misses or display problems (137 flags on November 30). A candidate that loses on a
  flagged slice is not shipped (5.3). On November 11 the best candidate lost on 45 of 67 slices with enough samples.
- **Some arrivals are still missing.** The GPS sweep (October 17) and the closest-approach rule (November 17, DC-030)
  bring the logged share to about 91 to 95% of the stops buses drive past. Still missing: buses Passio files under
  another route (about 0.5 to 7 bus-hours a weekday; not refiled, owner's decision of November 17).
- **Timetables change.** The published timetable file in use runs October 31 to December 1
  (`data/ground_truth/gtfs_versions.csv`). The winter quarter (from January 4) will likely bring new trips, and a
  changed trip starts its learned history again (RouteKnower section 4).
- **Short leads vs the detector.** Arrival times are good to about 10 seconds and the app shows whole minutes, so
  under 10 minutes the 1-minute allowance is the finest that can be checked (1.4, decision 2).
