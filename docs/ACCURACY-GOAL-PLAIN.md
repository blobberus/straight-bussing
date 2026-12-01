# The accuracy goal, in plain English (goal of 2026-10-17; numbers of 2026-11-30)

What "a good arrival time" means for Straight Bussing, how it is checked, and where things stand. The full
technical version is `docs/GOAL-AND-METHOD.md`; how the data is collected is `docs/HOW-DATA-IS-COLLECTED.md`.

## 1. The goal: the "10 minute shrink"
A time shown to a rider is good if it is close enough to when the bus really came. How close depends on how far
ahead it was shown:

| How far ahead the time was shown | It must be right within |
|---|---|
| 30 minutes or more | 3 minutes |
| 20 to 30 minutes | 2 minutes |
| 10 to 20 minutes | 1 minute |
| under 10 minutes | 1 minute |

This replaced the first goal, the "10% rule" (right within 10% of the time ahead). The old numbers are kept next
to the new ones so the two can be compared.

## 2. "Too late" is the costly mistake
If the app shows a later time than the bus really comes, a rider can miss the bus. If it shows an earlier time,
the rider just waits a little. So a time may be off a little on the early side, but almost never on the late side.
The aim is fewer than 1% "too late".

## 3. Under 10 minutes, each bus is checked only once
Close to the stop, a model could cheat: by always saying "1 minute away" it would be right whenever the bus is
about to arrive, and useless before that. So under 10 minutes each bus is checked **once**, using the time that was
shown about **5 minutes** before it came. There, a constant "1 minute" is 4 minutes off and fails. A model cannot aim
for that moment either, because it never knows exactly when the bus will come.

## 4. How the checking works
- Every day, for every bus that reached a stop, the collector compares what was shown with when the bus came.
- Each bus counts **once** per range (under 10, 10 to 15, 15 to 20, 20 to 30, 30 to 45 minutes ahead), never once
  per minute, so a long wait does not count more.
- Huge misses (more than 10 minutes off) are counted separately, so one strange bus does not hide everything else.
- A new way of predicting may only be shown to riders after it beats Passio on **at least 10 test days** it never
  learned from, without being too late more often, and without being much worse on any route.

## 5. Where things stand (October 12 to November 29: 49 days)
Share of buses where Passio's time was close enough **and** not too late (the goal's measure: it should be 50% or
more), and how often Passio's time was too late:

| How far ahead | Passio close enough, not too late | Passio too late |
|---|---|---|
| under 10 minutes (checked once) | 17% | 27% |
| 10 to 15 minutes | 11% | 17% |
| 15 to 20 minutes | 12% | 11% |
| 20 to 30 minutes | 23% | 8% |
| 30 to 45 minutes | 14% | 3% |

- **Nothing meets the goal yet**, at any distance.
- **Passio changed on October 27.** Since that evening it fills about half of its times with a placeholder ("the
  stop before plus 2 seconds"). Under 10 minutes its time is now too late about a third of the time (11% before).
  Its real forecasts got a little better, but there are far fewer of them. Since November 20 the website shows its
  own estimate, marked "est.", where Passio only has a placeholder.
- **Weekends and Thanksgiving Break** (November 21 to 29) are easier far ahead, with fewer buses and less traffic,
  but Passio is too late more often close to the stop.
- **The best learned model so far** (a small neural network) was tested on 28 days of November it never learned
  from: close enough and not too late 28 / 16 / 16 / 28 / 13% against Passio's 15 / 12 / 13 / 24 / 15%, and too late
  half as often under 10 minutes (17% against 36%). But on four lines (North, South, Regents Express, Red Line/Arts
  Block) it is clearly worse than Passio at some distances, and 30 to 45 minutes ahead it is worse than Passio. So it may
  not be shown to riders yet.
- **Nothing has been shown to riders.** The November 20 target passed with nothing ready, and the app keeps
  Passio's time. The owner decided on December 1: a model has to beat what riders see now, only class days count as
  test days, and nothing is shown before February 1. It will be tested quietly, without showing it, in the first
  three weeks of the winter quarter (January 4 to 22), decided January 25 to 29, and shown from February 1 at the
  earliest if it passes. A quiet test in early December was offered and put off.

The big misses still mostly come from buses leaving the end of their line late (driver breaks, long waits) and from
lines with no timetable. Better information about that will help more than a bigger model.

## 6. Where to look
- The daily scores: `data/eta/summary.csv` on the data branch (`pass_shrink` = close enough by this goal).
- A readable report: `python tools/build_eta_dataset.py report data/eta/summary.csv`.
- The full rules, every period and the plan: `docs/GOAL-AND-METHOD.md` (sections 3.0 and 5.5).
