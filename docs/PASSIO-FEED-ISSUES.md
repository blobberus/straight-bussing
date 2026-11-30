# Issues seen in the public UChicago shuttle feed (for UChicago Transportation and Passio)

Prepared 2026-11-17 (updated Nov 18 and Nov 30) from Straight Bussing's ground-truth collection
(docs/DATA-COLLECTION-LOG.md, entries DC-024 to DC-031). Straight Bussing is an unofficial tracker, used with
UChicago Transportation's permission. It reads Passio's public GTFS-realtime feed
(`passio3.com/chicago/passioTransit/gtfs/realtime/`) and has logged every bus arrival since
October 2026. The arrival times come from the buses' own GPS. The data is public at
https://github.com/blobberus/straight-bussing-data and the exact rows behind every number below can be shared.
Times are Chicago time.

## Cover note (for the owner to send)

> Hello, I run Straight Bussing, the unofficial UChicago shuttle tracker you gave permission for in October. While
> logging the public feed, we noticed four problems that riders feel, all starting on the evening of Tuesday, October 27.
> The details and numbers are below. The data is public and I can send the rows for any of them. Thank you for running
> the feed.

## 1. Four Downtown Campus Connector stops have had no live times since Oct 27, about 6:30 PM

- **Stops:**
  - Gleacher Center (stop 132963)
  - UCHICAGO Medicine - River East (132964)
  - E Randolph St & S Michigan Ave (155006)
  - S Michigan Ave/Roosevelt Rd (132965)
- **Before:** Oct 20 to 26, 97 to 99% of bus arrivals at these stops had a predicted time in the trip updates (Oct 26:
  155 of 156).
- **Since:** Oct 28, 0 to 10 arrivals a day of 101 to 166 have one. From Mon Nov 9 to Fri Nov 13 it was 1, 10, 1, 0
  and 2 of 141 to 166.
- **The buses still serve these stops:** the vehicle feed names each of them as the bus's next stop. The line's other
  10 stops still get their times.
- **Riders:** any app that reads the feed shows no live time at these four stops.

## 2. Most stops get a copied time instead of a prediction since Oct 27, 5:38 PM

- **What changed:** in each trip update, most stops now carry the time of the stop listed before them plus 2 seconds
  (sometimes 3), not a prediction of their own. Between 5:37 and 5:38 PM on Oct 27 the share of such entries in the
  feed went from 4% to 51%.
- **Example:** Fri Nov 20, 12:37 PM, 53rd Street Express trip 681004 (bus 134), about 1 minute from Levi Hall: stop
  8596 at 10.0 minutes, then 8811, 8628, 8630 and every later stop each 2 seconds after the one before. Every one of
  those stops showed "10 min".
- **Why the times run late:** when the copied time is the loop's first stop, which is the bus's next departure from
  the terminal, every later stop shows that departure. The bus then looks 10 to 45 minutes away while it is a minute
  or two from the stop.
- **Size:** 49 to 59% of the entries every day from Oct 28 to Nov 29, including the Thanksgiving Break week (4 to 11%
  a day before Oct 27). In the live feed on Mon Nov 30 at 5:47 PM: 114 of 199 entries.
- **By line,** the share of copied entries a week since Nov 2 (the weeks of Oct 12 and 19 in brackets):

  | Line | Copied entries |
  |---|---|
  | Downtown Campus Connector | 87 to 88% (9 to 10%) |
  | North | 65 to 73% (3 to 4%) |
  | East | 61 to 65% (4 to 6%) |
  | Red Line/Arts Block | 58 to 59% (26 to 30%) |
  | 53rd Street Express | 54 to 59% (1 to 4%) |
  | Apostolic/Drexel, Central | 47 to 51% (3 to 6%) |
  | Drexel, South, Regents Express | 33 to 46% (1 to 13%) |
  | Apostolic, Friend Center/Metra | 6 to 8% (2 to 8%) |

- **The share of late predictions** went up the same evening. A prediction counts as late when, 5 minutes ahead, the
  bus came more than 2 minutes earlier than the time shown. Before = Oct 12 to Oct 27, 5:38 PM; since = from then
  to Nov 29:

  | Line | Late before | Late since | Late since, copied times left out |
  |---|---|---|---|
  | Central | 5% | 61% | 14% |
  | 53rd Street Express | 1% | 52% | 11% |
  | East | 3% | 47% | 3.5% |
  | Downtown Campus Connector | 2% | 35% | 14% |
  | Regents Express | 3% | 34% | 9% |
  | All lines | 4.5% | 21.6% | 7.9% |

- **Passio's own predictions are close to before:** without the copied times, 7.9% are late (4.3% before), and 5
  minutes ahead 33% are within 1 minute of the bus (22% before). The copied times are late 33% of the time.
- **Fewer arrivals have a time at all:** 5 minutes ahead, 68% of arrivals had a time on display (80% before Oct 27)
  and 31% had a real prediction (77% before). One minute before a bus reached a stop on a weekday, its trip updates
  listed other stops but none for that stop in 18% of arrivals (2% before; the week of Nov 16 against the week of
  Oct 19). On the Downtown Campus Connector, 55th Street & University and both Lake Park stops had a time 5 minutes
  ahead for 2 to 15% of arrivals since Oct 28 (89 to 95% before). Section 3 is probably part of the same change.
- **It is not our logging:**
  - The copied times are in the feed itself (checked in the live feed on Nov 20 and Nov 30).
  - Arrivals timed purely by the buses' GPS show the same.
  - No collector code changed between Oct 27 and Oct 29.
  - A late log would make the predictions look early, not late.
- **Riders:** these lines show the bus later than it comes, so riders can miss it. Since Nov 20 Straight Bussing
  shows no copied time as a live time: it shows its own estimate there, labeled as an estimate.
- **What would help:** leaving a stop without a time, or marking a time that is not a prediction, would let apps
  tell the two apart.

## 3. The first stops after a terminal get their time under the next trip's id

- **Stops:**
  - North's first three stops (Regenstein Library, Max Palevsky, Ellis Garage)
  - East's first stop (Regenstein Library)
  - 53rd Street Express's first two stops (53rd St & Kenwood, Kimbark Plaza)
- **What happens:** the trip update for these stops carries a different trip id than the vehicle report, which keeps
  the trip just finished. An app that matches times to the bus by trip id finds no time, or the time of the next or
  previous timetable trip.
- **Size:**
  - Share with a time: before Oct 27, 83 to 100% at these stops; since Oct 28, 0 to 62%.
  - Nov 9: of 600 arrivals without a time under their own trip id, 233 had one under another trip id.
  - Of the 240 arrivals shown 5 min ahead that day, 166 came more than 3 min earlier than shown.

## 4. Buses shown under one line while they drive another

- **What:** some buses report one route id for 30 minutes or more while driving another line's loop. For example:
  - Fri Nov 13, 3:10 to 8:50 PM: bus 4328, labeled Red Line/Arts Block, drove Friend Center/Metra's loop.
  - The same evening, South's loop was driven under the Downtown Campus Connector's label until 10:15 PM.
  - Tue Nov 17, 4:00 to 11:20 PM: bus 4322, labeled Apostolic/Drexel, drove South's loop. No bus carried South's
    label until 9:17 PM, so South riders saw no bus most of the evening (27 South arrivals logged by 11:20 PM, against 68
    to 167 on the four Tuesdays before).
- **Size:** 0.5 to 7.3 bus-hours a weekday (Oct 23 to Nov 12), about 1.6% of all bus time. Every episode is listed
  in `findings/collection/wrong_label_episodes.csv` in the data repository.
- **Riders:** the bus appears on the wrong line, so riders waiting for the line actually driven do not see it coming.

## 5. Smaller points

- **An alert about East was filed under North's route id:** Tue Nov 17, 4:10 PM, "East Route: East route will run
  every 30 minutes until 6:15 pm ..." named route id 38734, which is North. Apps that show an alert on the routes
  it names showed it on North, not on East. The Nov 4 alert about "North and East" named North only.
- **Two stops listed in South's timetable that its buses do not drive past:**
  - Stony Island Parking Lot (8624)
  - 59th St & Metra (8658)

  South's buses stay 198 to 275 m from both. Rows exist only for Oct 9 and Oct 30.
- **Two stop points are off the path one line drives:**
  - Regents Park Apartments (8578): Regents Express buses pass it 74 to 90 m away. East passes within 4 m.
  - Logan Center (8589): South's buses pass it 55 to 81 m away. 53rd Street Express and Midway Metra pass close.

  Apps that measure distance to the stop point may never see those buses arrive.
