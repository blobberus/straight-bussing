> RouteKnower E35 (2026-11-30): the data repo's `algorithm-test/flagged.py --models passio,deep_q15,deep_safe --test-days 28`, test days Nov 2 to 29, every model refit daily on all earlier days, flags = data/labeled/flags/flagged_lines.csv of Nov 30 (137 active). Summary: `deep_safe` has 30+ samples in 106 slices and loses on 68 (18 high; 35 too late more often than Passio by more than 1 point, 53 band B more than 10% below Passio's); `deep_q15` loses on 74.

# Flagged lines: every model on each flagged slice

Test days: 2026-11-02 to 2026-11-29 (28 days, 218,872 samples; each model trained only on earlier days). Flags: the main repo's data/labeled/flags/flagged_lines.csv, 137 active (open or watch); each is the flag's line narrowed by its scope (README there). RouteKnower.md 6.4: a model that wins on average but loses on a flagged slice is not shipped.

## Which model loses where

Loses = in a bin with 30+ samples, band B more than 10% (relative) below Passio's, or too late more often than Passio by more than 1 point.

| model | flagged slices it loses on (ship gate: not shipped while any) |
|---|---|
| deep_q15 | `prediction_miss:large_early_miss:4346`, `prediction_miss:stops_without_predictions:4346`, `transition:position_jump:5702`, `prediction_miss:stops_without_predictions:6126`, `collection:no_passio_time:5704`, `transition:sparse_reporting:5704`, `prediction_miss:stops_without_predictions:5704`, `prediction_miss:worse_when_behind:5701`, `collection:gps_only_rows:5699`, `prediction_miss:large_late_miss:5699`, `prediction_miss:stops_without_predictions:5699`, `collection:feed_skipped_stops:5715`, `prediction_miss:large_late_miss:5715`, `collection:stops_rarely_logged:5715`, `display:false_hide_idle_serving_bus:1076`, `collection:feed_skipped_stops:1076`, `prediction_miss:large_early_miss:1076`, `transition:linger_not_in_service:1076`, `collection:stops_rarely_logged:1076`, `prediction_miss:worse_when_behind:1076`, `transition:after_hours:5702`, `display:bus_number_churn:5702`, `display:false_hide_gone_serving_bus:5702`, `transition:staying_bus_late_after_drop:5702`, `transition:bunching_after_add:6126`, `prediction_miss:large_late_miss:6126`, `transition:off_route_drive:6126`, `collection:service_under_other_label:6126`, `collection:wrong_line_label:6126`, `transition:wrong_line_label:6126`, `transition:extra_bus_added:1078`, `collection:gps_only_rows:1078`, `collection:feed_skipped_stops:5704`, `collection:frozen_gps:5704`, `prediction_miss:large_early_miss:5704`, `collection:report_gaps:5704`, `display:ghost_times_after_leave:5701`, `transition:extra_bus_added:1077`, `prediction_miss:worse_when_behind:1077`, `transition:extra_bus_added:5700`, `prediction_miss:first_stop_next_trip_times:5700`, `transition:service_start_missing:5700`, `collection:service_under_other_label:5700`, `transition:timetable_add_missed:5703`, `collection:no_passio_time:1075`, `prediction_miss:stops_without_predictions:1075`, `transition:timetable_add_missed:1075`, `prediction_miss:worse_when_behind:1075`, `transition:extra_bus_added:5699`, `display:ghost_bus_on_map:5699`, `display:ghost_times_after_leave:5699`, `collection:listed_time_no_bus:5715`, `prediction_miss:stops_without_predictions:5715`, `collection:gps_only_rows:1076`, `transition:off_route_drive:1076`, `display:planner_recommends_leaving_bus:1076`, `collection:feed_skipped_stops:5716`, `collection:listed_time_no_bus:5702`, `display:false_hide_idle_serving_bus:1078`, `collection:report_gaps:1078`, `display:ghost_bus_on_map:5701`, `prediction_miss:other_trip_times:5701`, `transition:staying_bus_late_after_drop:5701`, `transition:unscheduled_leave:5701`, `collection:report_gaps:1077`, `collection:wrong_line_label:5700`, `prediction_miss:large_late_miss:5703`, `transition:service_start_late:5703`, `display:false_hide_idle_serving_bus:1075`, `collection:row_time_off_gps:5699`, `transition:wrong_line_label:5699`, `collection:no_passio_time:5715`, `collection:listed_stops_not_driven:1076`, `transition:unscheduled_leave:1076` |
| deep_safe | `prediction_miss:large_early_miss:4346`, `transition:position_jump:5702`, `prediction_miss:stops_without_predictions:5702`, `collection:no_passio_time:5704`, `prediction_miss:worse_when_behind:5701`, `prediction_miss:large_early_miss:1077`, `collection:gps_only_rows:5699`, `prediction_miss:large_late_miss:5699`, `prediction_miss:stops_without_predictions:5699`, `collection:feed_skipped_stops:5715`, `prediction_miss:large_late_miss:5715`, `collection:stops_rarely_logged:5715`, `display:false_hide_idle_serving_bus:1076`, `collection:feed_skipped_stops:1076`, `prediction_miss:large_early_miss:1076`, `transition:linger_not_in_service:1076`, `collection:stops_rarely_logged:1076`, `prediction_miss:worse_when_behind:1076`, `transition:after_hours:5702`, `display:bus_number_churn:5702`, `display:false_hide_gone_serving_bus:5702`, `transition:staying_bus_late_after_drop:5702`, `transition:bunching_after_add:6126`, `prediction_miss:large_late_miss:6126`, `transition:off_route_drive:6126`, `collection:wrong_line_label:6126`, `transition:wrong_line_label:6126`, `transition:extra_bus_added:1078`, `collection:gps_only_rows:1078`, `collection:feed_skipped_stops:5704`, `prediction_miss:large_early_miss:5704`, `display:ghost_times_after_leave:5701`, `transition:extra_bus_added:1077`, `prediction_miss:worse_when_behind:1077`, `transition:extra_bus_added:5700`, `prediction_miss:first_stop_next_trip_times:5700`, `transition:service_start_missing:5700`, `collection:service_under_other_label:5700`, `transition:timetable_add_missed:5703`, `transition:joining_bus_no_predictions:1075`, `collection:no_passio_time:1075`, `prediction_miss:stops_without_predictions:1075`, `transition:timetable_add_missed:1075`, `prediction_miss:worse_when_behind:1075`, `transition:extra_bus_added:5699`, `collection:listed_time_no_bus:5715`, `collection:gps_only_rows:1076`, `transition:off_route_drive:1076`, `display:planner_recommends_leaving_bus:1076`, `collection:feed_skipped_stops:5716`, `collection:listed_time_no_bus:5702`, `display:false_hide_idle_serving_bus:1078`, `collection:report_gaps:1078`, `display:ghost_bus_on_map:5701`, `prediction_miss:other_trip_times:5701`, `transition:staying_bus_late_after_drop:5701`, `transition:unscheduled_leave:5701`, `collection:report_gaps:1077`, `collection:wrong_line_label:5700`, `prediction_miss:large_late_miss:5703`, `transition:service_start_late:5703`, `display:false_hide_idle_serving_bus:1075`, `collection:row_time_off_gps:5699`, `collection:wrong_line_label:5699`, `transition:wrong_line_label:5699`, `collection:no_passio_time:5715`, `collection:listed_stops_not_driven:1076`, `transition:unscheduled_leave:1076` |

## All rows (for comparison)

| rows | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | model |
|---|---|---:|---|---|---|---|---|---|
| (all rows) | all lines | 218,872 | 15.4% / 36.4% (63,750) | 12.1% / 20.5% (53,363) | 12.7% / 12.8% (48,219) | 24.2% / 9.2% (39,803) | 15.4% / 2.2% (13,737) | passio |
| (all rows) | all lines | 218,872 | 30.5% / 22.0% (63,750) | 17.8% / 14.8% (53,363) | 16.8% / 11.5% (48,219) | 27.8% / 7.3% (39,803) | 9.4% / 0.5% (13,737) | deep_q15 |
| (all rows) | all lines | 218,872 | 28.7% / 17.1% (63,750) | 16.3% / 13.4% (53,363) | 15.9% / 11.1% (48,219) | 27.9% / 8.8% (39,803) | 12.8% / 1.2% (13,737) | deep_safe |

## Each flagged slice

Each cell: band B / too late (samples). Band B = inside the allowed error early to 1% of the lead late (the goal: 50% or more); too late = shown later than the bus came by more than 1% of the lead. Bins with fewer than 30 samples are shown in parentheses and never decide a verdict.

### prediction_miss:first_stop_next_trip_times:4346 (high, open)

53rd Street Express; scope: stops=8811|8628;lead=0-10;note=stop positions 1 2, 330 of 330 times the bus came later than shown (not applied: note=stop positions 1 2, 330 of 330 times the bus came later than shown); 291 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 1.0000 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | 53rd Street Express | 291 | 10.1% / 11.7% (291) |  |  |  |  | reference |
| deep_q15 | 53rd Street Express | 291 | 23.4% / 12.0% (291) |  |  |  |  | holds |
| deep_safe | 53rd Street Express | 291 | 17.2% / 10.3% (291) |  |  |  |  | holds |

### prediction_miss:large_early_miss:4346 (high, open)

53rd Street Express; scope: lead=5-20;stops=8589|8631|8632|161844|8612;note=last 14 days 21.7%, before them 1.4% (worse) (not applied: note=last 14 days 21.7%, before them 1.4% (worse)); 5,381 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.2166 (all lines 0.1098).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | 53rd Street Express | 5,381 | 1.5% / 97.2% (1,125) | 4.5% / 72.7% (2,188) | 7.9% / 13.9% (2,068) |  |  | reference |
| deep_q15 | 53rd Street Express | 5,381 | 34.8% / 16.5% (1,125) | 21.9% / 22.6% (2,188) | 19.2% / 24.0% (2,068) |  |  | loses: too late 24.0% vs Passio 13.9% at 15-20 min |
| deep_safe | 53rd Street Express | 5,381 | 35.9% / 16.2% (1,125) | 20.2% / 20.7% (2,188) | 18.1% / 23.6% (2,068) |  |  | loses: too late 23.6% vs Passio 13.9% at 15-20 min |

### transition:service_end_early:4346 (high, open)

53rd Street Express; scope: hours=18-19;days=weekday;note=before Nov 6 89.474, from Nov 6 66.667 (2 episodes) (not applied: note=before Nov 6 89.474, from Nov 6 66.667 (2 episodes)); 135 samples. Flag: service days whose last bus left more than 15 min before the line's listed end, per 100 spans 86.364 (all lines 27.793).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | 53rd Street Express | 135 | 9.6% / 25.7% (74) | 5.3% / 15.4% (39) | (0.0% / 0.0% (19)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | 53rd Street Express | 135 | 30.1% / 10.8% (74) | 31.6% / 2.6% (39) | (11.8% / 0.0% (19)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | holds |
| deep_safe | 53rd Street Express | 135 | 28.8% / 5.4% (74) | 26.3% / 5.1% (39) | (11.8% / 0.0% (19)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | holds |

### prediction_miss:stops_without_predictions:4346 (high, open)

53rd Street Express; scope: stops=8811|8628|138837;lead=0-10;note=a time at any lead 1 to 30 min ahead 47%, before the last 14 days 87% of 843 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 47%, before the last 14 days 87% of 843 arrivals had one 5 min ahead); 699 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0833 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | 53rd Street Express | 699 | 12.5% / 17.9% (699) |  |  |  |  | reference |
| deep_q15 | 53rd Street Express | 699 | 31.5% / 20.7% (699) |  |  |  |  | loses: too late 20.7% vs Passio 17.9% at 0-10 min |
| deep_safe | 53rd Street Express | 699 | 27.9% / 15.3% (699) |  |  |  |  | holds |

### transition:feed_drop_mid_route:5702 (high, open)

Apostolic; scope: vehicles=4322;hours=6-9;days=weekday;stops=8623;note=before Nov 6 2.789, from Nov 6 0.647 (1 episodes), top spot South Campus Resident Hall (54 of 64) (not applied: note=before Nov 6 2.789, from Nov 6 0.647 (1 episodes), top spot South Campus Resident Hall (54 of 64)); 0 samples. Flag: buses vanishing from the feed while moving on the line (5 min or more), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 2.512 (all lines 0.958).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 0 |  |  |  |  |  | no rows |
| deep_q15 | Apostolic | 0 |  |  |  |  |  | no rows |
| deep_safe | Apostolic | 0 |  |  |  |  |  | no rows |

### transition:position_jump:5702 (high, open)

Apostolic; scope: vehicles=4322;hours=5-9;days=weekday;note=before Nov 6 4.135, from Nov 6 1.295 (4 episodes), top spot Woodlawn Ave & 61st St (34 of 98) (not applied: note=before Nov 6 4.135, from Nov 6 1.295 (4 episodes), top spot Woodlawn Ave & 61st St (34 of 98)); 1,121 samples. Flag: position jumps (500 m or more in one report, faster than 35 m/s), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 3.768 (all lines 1.242).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 1,121 | 25.3% / 11.2% (295) | 1.1% / 16.4% (244) | 1.5% / 16.0% (244) | 9.7% / 9.2% (262) | 16.7% / 0.0% (76) | reference |
| deep_q15 | Apostolic | 1,121 | 29.1% / 15.6% (295) | 5.1% / 17.6% (244) | 3.0% / 17.2% (244) | 22.8% / 8.8% (262) | 27.8% / 0.0% (76) | loses: too late 15.6% vs Passio 11.2% at 0-10 min; too late 17.6% vs Passio 16.4% at 10-15 min; too late 17.2% vs Passio 16.0% at 15-20 min |
| deep_safe | Apostolic | 1,121 | 31.1% / 12.9% (295) | 3.2% / 17.6% (244) | 3.4% / 17.2% (244) | 29.2% / 9.5% (262) | 38.9% / 1.3% (76) | loses: too late 12.9% vs Passio 11.2% at 0-10 min; too late 17.6% vs Passio 16.4% at 10-15 min; too late 17.2% vs Passio 16.0% at 15-20 min; too late 1.3% vs Passio 0.0% at 30-45 min |

### prediction_miss:stops_without_predictions:5702 (high, open)

Apostolic; scope: stops=8613;lead=0-10;note=a time at any lead 1 to 30 min ahead 9%, before the last 14 days 81% of 293 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 9%, before the last 14 days 81% of 293 arrivals had one 5 min ahead); 41 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0442 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 41 | 35.9% / 29.3% (41) |  |  |  |  | reference |
| deep_q15 | Apostolic | 41 | 34.1% / 29.3% (41) |  |  |  |  | holds |
| deep_safe | Apostolic | 41 | 22.5% / 29.3% (41) |  |  |  |  | loses: band B 22.5% vs Passio 35.9% at 0-10 min |

### prediction_miss:other_trip_times:6126 (high, open)

Apostolic/Drexel; scope: stops=8609;lead=0-10;note=stop positions 5, 75 of 109 times the bus came later than shown (not applied: note=stop positions 5, 75 of 109 times the bus came later than shown); 1,018 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.7431 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 1,018 | 11.2% / 40.9% (1,018) |  |  |  |  | reference |
| deep_q15 | Apostolic/Drexel | 1,018 | 31.0% / 32.2% (1,018) |  |  |  |  | holds |
| deep_safe | Apostolic/Drexel | 1,018 | 31.0% / 23.8% (1,018) |  |  |  |  | holds |

### transition:service_end_early:6126 (high, open)

Apostolic/Drexel; scope: hours=0-1;days=weekday;note=before Nov 6 94.737, from Nov 6 100.0 (3 episodes) (not applied: note=before Nov 6 94.737, from Nov 6 100.0 (3 episodes)); 25 samples. Flag: service days whose last bus left more than 15 min before the line's listed end, per 100 spans 95.455 (all lines 27.793).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 25 | (0.0% / 22.2% (9)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | Apostolic/Drexel | 25 | (0.0% / 22.2% (9)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | too few rows |
| deep_safe | Apostolic/Drexel | 25 | (11.1% / 0.0% (9)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | too few rows |

### prediction_miss:stops_without_predictions:6126 (high, open)

Apostolic/Drexel; scope: stops=225834;lead=0-10;note=a time at any lead 1 to 30 min ahead 3%, before the last 14 days 68% of 97 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 3%, before the last 14 days 68% of 97 arrivals had one 5 min ahead); 34 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0021 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 34 | 21.9% / 23.5% (34) |  |  |  |  | reference |
| deep_q15 | Apostolic/Drexel | 34 | 17.6% / 32.4% (34) |  |  |  |  | loses: band B 17.6% vs Passio 21.9% at 0-10 min; too late 32.4% vs Passio 23.5% at 0-10 min |
| deep_safe | Apostolic/Drexel | 34 | 26.5% / 23.5% (34) |  |  |  |  | holds |

### transition:after_hours:1078 (high, open)

Central; scope: hours=23-24;note=before Nov 6 3.596, from Nov 6 4.449 (4 episodes), top spot Operator garage (20 of 44) (not applied: note=before Nov 6 3.596, from Nov 6 4.449 (4 episodes), top spot Operator garage (20 of 44)); 574 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 3.688 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 574 | 2.5% / 86.1% (230) | 5.1% / 80.6% (170) | 6.6% / 73.3% (101) | 18.2% / 47.8% (69) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | Central | 574 | 22.2% / 40.9% (230) | 17.0% / 37.6% (170) | 12.9% / 27.7% (101) | 32.6% / 5.8% (69) | (0.0% / 0.0% (4)) | holds |
| deep_safe | Central | 574 | 25.9% / 41.3% (230) | 19.1% / 38.2% (170) | 15.6% / 28.7% (101) | 23.3% / 11.6% (69) | (0.0% / 0.0% (4)) | holds |

### prediction_miss:large_early_miss:1078 (high, open)

Central; scope: lead=5-20;stops=140016|141862|140009|140012;hours=22-05;note=last 14 days 24.1%, before them 4.5% (worse) (not applied: note=last 14 days 24.1%, before them 4.5% (worse)); 372 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.2407 (all lines 0.1098).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 372 | 0.0% / 98.6% (138) | 2.4% / 93.6% (156) | 16.2% / 39.7% (78) |  |  | reference |
| deep_q15 | Central | 372 | 29.7% / 25.4% (138) | 12.9% / 25.0% (156) | 24.4% / 14.1% (78) |  |  | holds |
| deep_safe | Central | 372 | 34.8% / 22.5% (138) | 17.3% / 24.4% (156) | 23.1% / 14.1% (78) |  |  | holds |

### prediction_miss:other_trip_times:1078 (high, open)

Central; scope: stops=8634|8635|140009;lead=0-10;note=stop positions 7 8 9, 212 of 213 times the bus came earlier than shown (not applied: note=stop positions 7 8 9, 212 of 213 times the bus came earlier than shown); 1,090 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.9953 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 1,090 | 2.3% / 95.2% (1,090) |  |  |  |  | reference |
| deep_q15 | Central | 1,090 | 40.5% / 17.9% (1,090) |  |  |  |  | holds |
| deep_safe | Central | 1,090 | 38.2% / 17.2% (1,090) |  |  |  |  | holds |

### collection:no_passio_time:5704 (high, open)

Downtown Campus Connector; scope: stops=132965|8654|132963|155006|132964;days=weekday;note=all days 23.8% (all lines 11.9%), last 14 days 36.5% (all lines 16.0%), 2421 rows on 23 days (not applied: note=all days 23.8% (all lines 11.9%), last 14 days 36.5% (all lines 16.0%), 2421 rows on 23 days); 3,763 samples. Flag: share of the line's non-gps arrival rows with no Passio prediction at any lead 1 to 30 min (predictions.csv, the same bus and stop within 60 s), since Oct 12 noon (percent; all collected days) 23.801 (all lines 11.859).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 3,763 | 5.6% / 9.0% (787) | 18.8% / 7.3% (737) | 5.4% / 7.4% (741) | 12.3% / 4.1% (756) | 1.6% / 3.0% (742) | reference |
| deep_q15 | Downtown Campus Connector | 3,763 | 10.8% / 9.1% (787) | 13.4% / 6.8% (737) | 18.7% / 5.4% (741) | 9.3% / 3.2% (756) | 11.5% / 0.4% (742) | loses: band B 13.4% vs Passio 18.8% at 10-15 min; band B 9.3% vs Passio 12.3% at 20-30 min |
| deep_safe | Downtown Campus Connector | 3,763 | 10.0% / 9.1% (787) | 15.4% / 6.5% (737) | 20.5% / 5.0% (741) | 6.1% / 3.6% (756) | 11.5% / 1.1% (742) | loses: band B 15.4% vs Passio 18.8% at 10-15 min; band B 6.1% vs Passio 12.3% at 20-30 min |

### display:planner_recommends_leaving_bus:5704 (high, open)

Downtown Campus Connector; scope: note=after the rules shipped (2026-11-06 to 2026-11-10): 14.7 vs all lines 5.7, 349 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 14.7 vs all lines 5.7, 349 events); 26,852 samples. Flag: percent of the planner's live bus legs (sampled stop pairs every 5 min, core/planner.js plan()) whose bus never boarded on the line or logged no arrival near the rider's stop (left the line first) 17.8 (all lines 7.1).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 26,852 | 6.5% / 37.4% (4,831) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 26,852 | 21.5% / 14.1% (4,831) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 26,852 | 19.0% / 12.4% (4,831) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### transition:service_end_early:5704 (high, open)

Downtown Campus Connector; scope: hours=22-23;days=weekday;note=before Nov 6 100.0, from Nov 6 100.0 (3 episodes) (not applied: note=before Nov 6 100.0, from Nov 6 100.0 (3 episodes)); 36 samples. Flag: service days whose last bus left more than 15 min before the line's listed end, per 100 spans 100 (all lines 27.793).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 36 | (15.4% / 33.3% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | reference |
| deep_q15 | Downtown Campus Connector | 36 | (14.3% / 4.2% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | too few rows |
| deep_safe | Downtown Campus Connector | 36 | (7.1% / 0.0% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | too few rows |

### transition:sparse_reporting:5704 (high, open)

Downtown Campus Connector; scope: vehicles=12647;days=weekday;note=before Nov 6 0.398, from Nov 6 0.596 (11 episodes), top spot E Randolph St & S Michigan Ave (3 of 58) (not applied: note=before Nov 6 0.398, from Nov 6 0.596 (11 episodes), top spot E Randolph St & S Michigan Ave (3 of 58)); 3,620 samples. Flag: bus reporting only every few minutes (gaps of 5 min or more), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 0.426 (all lines 0.201).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 3,620 | 6.9% / 37.0% (652) | 12.8% / 22.3% (694) | 11.1% / 14.6% (719) | 8.8% / 3.8% (770) | 7.4% / 2.2% (785) | reference |
| deep_q15 | Downtown Campus Connector | 3,620 | 20.1% / 10.0% (652) | 15.0% / 8.4% (694) | 9.1% / 4.9% (719) | 10.9% / 3.8% (770) | 8.2% / 1.1% (785) | loses: band B 9.1% vs Passio 11.1% at 15-20 min |
| deep_safe | Downtown Campus Connector | 3,620 | 17.8% / 9.2% (652) | 15.2% / 8.2% (694) | 13.0% / 4.9% (719) | 10.6% / 4.2% (770) | 11.5% / 2.3% (785) | holds |

### prediction_miss:stops_without_predictions:5704 (high, open)

Downtown Campus Connector; scope: stops=140009|151794|155005|132965|155006|132963|132964;lead=0-10;note=a time at any lead 1 to 30 min ahead 37%, before the last 14 days 89% of 2722 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 37%, before the last 14 days 89% of 2722 arrivals had one 5 min ahead); 640 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0226 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 640 | 9.8% / 5.8% (640) |  |  |  |  | reference |
| deep_q15 | Downtown Campus Connector | 640 | 9.6% / 6.9% (640) |  |  |  |  | loses: too late 6.9% vs Passio 5.8% at 0-10 min |
| deep_safe | Downtown Campus Connector | 640 | 9.9% / 5.6% (640) |  |  |  |  | holds |

### prediction_miss:worse_when_behind:5701 (high, open)

Drexel; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 4,117 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.7904 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 4,117 | 26.1% / 5.5% (857) | 22.9% / 4.9% (1,299) | 24.5% / 4.1% (1,454) | 28.4% / 0.4% (507) |  | reference |
| deep_q15 | Drexel | 4,117 | 28.0% / 10.4% (857) | 19.9% / 8.2% (1,299) | 22.9% / 7.4% (1,454) | 41.1% / 1.0% (507) |  | loses: too late 10.4% vs Passio 5.5% at 0-10 min; band B 19.9% vs Passio 22.9% at 10-15 min; too late 8.2% vs Passio 4.9% at 10-15 min; too late 7.4% vs Passio 4.1% at 15-20 min |
| deep_safe | Drexel | 4,117 | 25.6% / 7.6% (857) | 20.0% / 6.6% (1,299) | 22.5% / 6.1% (1,454) | 37.7% / 1.4% (507) |  | loses: too late 7.6% vs Passio 5.5% at 0-10 min; band B 20.0% vs Passio 22.9% at 10-15 min; too late 6.6% vs Passio 4.9% at 10-15 min; too late 6.1% vs Passio 4.1% at 15-20 min |

### prediction_miss:large_early_miss:1077 (high, open)

East; scope: lead=5-15;stops=140013|8578|140014|140015;hours=22-05;note=last 14 days 17.9%, before them 2.9% (worse) (not applied: note=last 14 days 17.9%, before them 2.9% (worse)); 504 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.1788 (all lines 0.1098).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 504 | 0.5% / 92.9% (197) | 17.5% / 34.2% (307) |  |  |  | reference |
| deep_q15 | East | 504 | 22.8% / 10.7% (197) | 16.7% / 10.4% (307) |  |  |  | holds |
| deep_safe | East | 504 | 23.9% / 7.6% (197) | 14.8% / 8.5% (307) |  |  |  | loses: band B 14.8% vs Passio 17.5% at 10-15 min |

### prediction_miss:stops_without_predictions:1077 (high, open)

East; scope: stops=8633|8634|8635;lead=0-10;note=a time at any lead 1 to 30 min ahead 8%, before the last 14 days 76% of 698 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 8%, before the last 14 days 76% of 698 arrivals had one 5 min ahead); 193 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0607 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 193 | 13.1% / 14.5% (193) |  |  |  |  | reference |
| deep_q15 | East | 193 | 15.6% / 12.4% (193) |  |  |  |  | holds |
| deep_safe | East | 193 | 14.5% / 12.4% (193) |  |  |  |  | holds |

### display:false_hide_offroute_serving_bus:5700 (high, open)

Friend Center/Metra; scope: hours=18-21;vehicles=4325|4313;stops=8612;note=after the rules shipped (2026-11-06 to 2026-11-10): 68.2 vs all lines 24.4, 88 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 68.2 vs all lines 24.4, 88 events); 23 samples. Flag: percent of minutes core/offroute.js hid a bus (and its times) that then logged an arrival on the line within 15 min 53.1 (all lines 19.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 23 | (0.0% / 100.0% (5)) | (0.0% / 80.0% (5)) | (25.0% / 16.7% (6)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | reference |
| deep_q15 | Friend Center/Metra | 23 | (0.0% / 100.0% (5)) | (0.0% / 80.0% (5)) | (0.0% / 33.3% (6)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | too few rows |
| deep_safe | Friend Center/Metra | 23 | (0.0% / 100.0% (5)) | (0.0% / 60.0% (5)) | (25.0% / 16.7% (6)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | too few rows |

### transition:after_hours:5703 (high, open)

Midway Metra; scope: hours=19-20;days=weekday;note=before Nov 6 1.039, from Nov 6 1.058 (5 episodes), top spot Operator garage (6 of 32) (not applied: note=before Nov 6 1.039, from Nov 6 1.058 (5 episodes), top spot Operator garage (6 of 32)); 4 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 1.041 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | reference |
| deep_q15 | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | too few rows |
| deep_safe | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | too few rows |

### collection:gps_only_rows:5699 (high, open)

Red Line/Arts Block; scope: days=weekday;vehicles=4331|4315;note=all days 26.0% (all lines 8.8%), last 14 days 29.5% (all lines 9.9%), 3596 rows on 26 days (not applied: note=all days 26.0% (all lines 8.8%), last 14 days 29.5% (all lines 9.9%), 3596 rows on 26 days); 7,228 samples. Flag: share of the line's arrival rows the GPS sweep logged alone (source gps: Passio's next stop for the bus was frozen or wrong; such a row has no Passio time, previous stop, segment or dwell, and a blank trip_id when the feed was frozen) (percent; all collected days) 25.953 (all lines 8.827).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 7,228 | 9.2% / 20.6% (2,418) | 3.5% / 8.3% (1,850) | 4.5% / 7.8% (1,623) | 8.5% / 4.8% (1,234) | 3.8% / 0.0% (103) | reference |
| deep_q15 | Red Line/Arts Block | 7,228 | 33.4% / 22.3% (2,418) | 14.5% / 9.9% (1,850) | 9.8% / 6.8% (1,623) | 8.5% / 1.2% (1,234) | 0.0% / 0.0% (103) | loses: too late 22.3% vs Passio 20.6% at 0-10 min; too late 9.9% vs Passio 8.3% at 10-15 min; band B 0.0% vs Passio 3.8% at 30-45 min |
| deep_safe | Red Line/Arts Block | 7,228 | 31.0% / 15.9% (2,418) | 12.0% / 7.1% (1,850) | 9.4% / 5.9% (1,623) | 7.3% / 1.3% (1,234) | 0.0% / 0.0% (103) | loses: band B 7.3% vs Passio 8.5% at 20-30 min; band B 0.0% vs Passio 3.8% at 30-45 min |

### prediction_miss:large_late_miss:5699 (high, open)

Red Line/Arts Block; scope: lead=5-45;note=last 14 days 79.6%, before them 79.5% (same) (not applied: note=last 14 days 79.6%, before them 79.5% (same)); 17,957 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.7956 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 17,957 | 8.4% / 8.3% (3,313) | 2.9% / 8.0% (5,646) | 3.9% / 8.0% (4,970) | 7.5% / 5.3% (3,721) | 1.0% / 0.7% (307) | reference |
| deep_q15 | Red Line/Arts Block | 17,957 | 29.9% / 14.2% (3,313) | 13.1% / 8.0% (5,646) | 7.9% / 5.3% (4,970) | 7.2% / 1.0% (3,721) | 0.0% / 0.0% (307) | loses: too late 14.2% vs Passio 8.3% at 0-10 min; band B 0.0% vs Passio 1.0% at 30-45 min |
| deep_safe | Red Line/Arts Block | 17,957 | 26.4% / 9.6% (3,313) | 10.4% / 6.1% (5,646) | 7.1% / 4.8% (4,970) | 6.0% / 1.2% (3,721) | 0.0% / 0.0% (307) | loses: too late 9.6% vs Passio 8.3% at 0-10 min; band B 6.0% vs Passio 7.5% at 20-30 min; band B 0.0% vs Passio 1.0% at 30-45 min |

### prediction_miss:stops_without_predictions:5699 (high, open)

Red Line/Arts Block; scope: stops=138836;lead=0-10;note=a time at any lead 1 to 30 min ahead 6%, before the last 14 days 92% of 461 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 6%, before the last 14 days 92% of 461 arrivals had one 5 min ahead); 40 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.0198 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 40 | 30.8% / 7.5% (40) |  |  |  |  | reference |
| deep_q15 | Red Line/Arts Block | 40 | 55.0% / 20.0% (40) |  |  |  |  | loses: too late 20.0% vs Passio 7.5% at 0-10 min |
| deep_safe | Red Line/Arts Block | 40 | 46.2% / 22.5% (40) |  |  |  |  | loses: too late 22.5% vs Passio 7.5% at 0-10 min |

### collection:feed_skipped_stops:5715 (high, open)

Regents Express; scope: stops=8633;days=weekday;note=all days 17.1% (all lines 7.9%), last 14 days 19.4% (all lines 8.8%), 73 rows on 10 days (last 14 days) (not applied: note=all days 17.1% (all lines 7.9%), last 14 days 19.4% (all lines 8.8%), 73 rows on 10 days (last 14 days)); 345 samples. Flag: share of the line's arrival rows for stops Passio's feed never named as the bus's next stop (source pass: timed at the GPS track's closest approach) (percent; last 14 service days) 19.363 (all lines 8.761).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 345 | 34.6% / 33.6% (110) | 22.6% / 19.6% (107) | 15.2% / 14.7% (102) | (5.6% / 4.8% (21)) | (0.0% / 0.0% (5)) | reference |
| deep_q15 | Regents Express | 345 | 49.1% / 17.3% (110) | 13.2% / 10.3% (107) | 8.1% / 2.0% (102) | (5.6% / 0.0% (21)) | (0.0% / 0.0% (5)) | loses: band B 13.2% vs Passio 22.6% at 10-15 min; band B 8.1% vs Passio 15.2% at 15-20 min |
| deep_safe | Regents Express | 345 | 37.6% / 12.7% (110) | 13.2% / 2.8% (107) | 5.1% / 1.0% (102) | (0.0% / 0.0% (21)) | (0.0% / 0.0% (5)) | loses: band B 13.2% vs Passio 22.6% at 10-15 min; band B 5.1% vs Passio 15.2% at 15-20 min |

### prediction_miss:large_late_miss:5715 (high, open)

Regents Express; scope: lead=5-30;note=last 14 days 70.5%, before them 57.7% (worse) (not applied: note=last 14 days 70.5%, before them 57.7% (worse)); 1,720 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.7048 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 1,720 | 11.4% / 29.4% (303) | 11.4% / 8.5% (503) | 11.3% / 4.8% (500) | 9.2% / 1.9% (414) |  | reference |
| deep_q15 | Regents Express | 1,720 | 17.2% / 19.8% (303) | 5.9% / 4.8% (503) | 4.8% / 2.0% (500) | 4.9% / 1.2% (414) |  | loses: band B 5.9% vs Passio 11.4% at 10-15 min; band B 4.8% vs Passio 11.3% at 15-20 min; band B 4.9% vs Passio 9.2% at 20-30 min |
| deep_safe | Regents Express | 1,720 | 16.8% / 17.2% (303) | 6.0% / 3.2% (503) | 4.3% / 1.6% (500) | 5.4% / 1.2% (414) |  | loses: band B 6.0% vs Passio 11.4% at 10-15 min; band B 4.3% vs Passio 11.3% at 15-20 min; band B 5.4% vs Passio 9.2% at 20-30 min |

### collection:stops_rarely_logged:5715 (high, open)

Regents Express; scope: stops=8578;note=8578 Regents Park Apartments 2 rows (line median 136), closest 71 m, 1 of 7 stops, 33 days (not applied: note=8578 Regents Park Apartments 2 rows (line median 136), closest 71 m, 1 of 7 stops, 33 days); 163 samples. Flag: share of the line's stops (its route order) that its buses come within 120 m of but that get under a quarter of the line's median rows per stop (the collector's 40 m radius misses the stop as the buses drive it) (percent; all collected days) 14.286 (all lines 1.266).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 163 | 6.5% / 93.6% (47) | 7.4% / 18.4% (38) | 8.7% / 2.8% (36) | 7.1% / 0.0% (37) | (0.0% / 0.0% (5)) | reference |
| deep_q15 | Regents Express | 163 | 27.7% / 51.1% (47) | 2.6% / 13.2% (38) | 2.9% / 0.0% (36) | 2.9% / 0.0% (37) | (0.0% / 0.0% (5)) | loses: band B 2.6% vs Passio 7.4% at 10-15 min; band B 2.9% vs Passio 8.7% at 15-20 min; band B 2.9% vs Passio 7.1% at 20-30 min |
| deep_safe | Regents Express | 163 | 38.3% / 46.8% (47) | 2.6% / 13.2% (38) | 3.2% / 0.0% (36) | 2.9% / 0.0% (37) | (0.0% / 0.0% (5)) | loses: band B 2.6% vs Passio 7.4% at 10-15 min; band B 3.2% vs Passio 8.7% at 15-20 min; band B 2.9% vs Passio 7.1% at 20-30 min |

### display:false_hide_idle_serving_bus:1076 (high, open)

South; scope: hours=21-22|23-24;stops=8631|8633;note=after the rules shipped (2026-11-06 to 2026-11-10): 96.4 vs all lines 37.0, 27 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 96.4 vs all lines 37.0, 27 events); 404 samples. Flag: percent of minutes core/idle.js hid a still bus that then logged an arrival on the line within 15 min 47.4 (all lines 23.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 404 | 5.5% / 75.9% (141) | 25.7% / 45.7% (129) | 17.2% / 27.5% (80) | 22.2% / 24.4% (41) | (0.0% / 15.4% (13)) | reference |
| deep_q15 | South | 404 | 28.6% / 13.5% (141) | 17.4% / 17.8% (129) | 9.0% / 13.8% (80) | 23.1% / 4.9% (41) | (0.0% / 7.7% (13)) | loses: band B 17.4% vs Passio 25.7% at 10-15 min; band B 9.0% vs Passio 17.2% at 15-20 min |
| deep_safe | South | 404 | 20.7% / 12.1% (141) | 11.0% / 20.2% (129) | 6.2% / 13.8% (80) | 29.6% / 4.9% (41) | (0.0% / 7.7% (13)) | loses: band B 11.0% vs Passio 25.7% at 10-15 min; band B 6.2% vs Passio 17.2% at 15-20 min |

### collection:feed_skipped_stops:1076 (high, open)

South; scope: stops=8652|140011|8623|8633|140010|8630;note=all days 38.0% (all lines 7.9%), last 14 days 35.6% (all lines 8.8%), 2195 rows on 35 days (not applied: note=all days 38.0% (all lines 7.9%), last 14 days 35.6% (all lines 8.8%), 2195 rows on 35 days); 6,120 samples. Flag: share of the line's arrival rows for stops Passio's feed never named as the bus's next stop (source pass: timed at the GPS track's closest approach) (percent; all collected days) 37.969 (all lines 7.869).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 6,120 | 14.0% / 49.9% (2,105) | 17.9% / 32.4% (1,568) | 14.9% / 13.9% (1,226) | 28.1% / 12.6% (1,007) | 12.9% / 1.4% (214) | reference |
| deep_q15 | South | 6,120 | 35.8% / 15.5% (2,105) | 16.2% / 9.2% (1,568) | 11.5% / 5.5% (1,226) | 30.9% / 4.9% (1,007) | 5.7% / 0.5% (214) | loses: band B 11.5% vs Passio 14.9% at 15-20 min; band B 5.7% vs Passio 12.9% at 30-45 min |
| deep_safe | South | 6,120 | 30.7% / 10.6% (2,105) | 12.8% / 8.7% (1,568) | 10.2% / 4.8% (1,226) | 32.6% / 5.3% (1,007) | 9.8% / 0.5% (214) | loses: band B 12.8% vs Passio 17.9% at 10-15 min; band B 10.2% vs Passio 14.9% at 15-20 min; band B 9.8% vs Passio 12.9% at 30-45 min |

### prediction_miss:large_early_miss:1076 (high, open)

South; scope: lead=5-15;stops=8652|8633|8630|8631;hours=22-05;note=last 14 days 9.9%, before them 13.6% (better) (not applied: note=last 14 days 9.9%, before them 13.6% (better)); 476 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), all service days 0.1183 (all lines 0.0694).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 476 | 6.7% / 83.3% (180) | 22.9% / 47.6% (296) |  |  |  | reference |
| deep_q15 | South | 476 | 35.8% / 12.8% (180) | 16.5% / 17.2% (296) |  |  |  | loses: band B 16.5% vs Passio 22.9% at 10-15 min |
| deep_safe | South | 476 | 26.3% / 11.7% (180) | 12.1% / 16.9% (296) |  |  |  | loses: band B 12.1% vs Passio 22.9% at 10-15 min |

### transition:linger_not_in_service:1076 (high, open)

South; scope: hours=20-24;note=before Nov 6 8.163, from Nov 6 8.477 (9 episodes), top spot Burton-Judson Courts (38 of 80) (not applied: note=before Nov 6 8.163, from Nov 6 8.477 (9 episodes), top spot Burton-Judson Courts (38 of 80)); 5,771 samples. Flag: bus still for 5 min or more on the map but not in service (E28 break, end of shift, garage return, never served), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 8.198 (all lines 2.528).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 5,771 | 18.9% / 42.8% (2,167) | 20.3% / 21.7% (1,392) | 17.9% / 10.8% (1,123) | 35.5% / 11.4% (928) | 30.6% / 6.2% (161) | reference |
| deep_q15 | South | 5,771 | 31.9% / 17.4% (2,167) | 17.4% / 8.7% (1,392) | 15.0% / 5.8% (1,123) | 38.3% / 7.8% (928) | 24.2% / 0.6% (161) | loses: band B 17.4% vs Passio 20.3% at 10-15 min; band B 15.0% vs Passio 17.9% at 15-20 min; band B 24.2% vs Passio 30.6% at 30-45 min |
| deep_safe | South | 5,771 | 26.7% / 13.7% (2,167) | 15.6% / 8.5% (1,392) | 15.3% / 5.6% (1,123) | 38.2% / 8.7% (928) | 27.0% / 0.6% (161) | loses: band B 15.6% vs Passio 20.3% at 10-15 min; band B 15.3% vs Passio 17.9% at 15-20 min; band B 27.0% vs Passio 30.6% at 30-45 min |

### collection:stops_rarely_logged:1076 (high, open)

South; scope: stops=8589;note=8589 Logan Center 20 rows (line median 437), closest 53 m, 1 of 16 stops, 33 days (not applied: note=8589 Logan Center 20 rows (line median 437), closest 53 m, 1 of 16 stops, 33 days); 487 samples. Flag: share of the line's stops (its route order) that its buses come within 120 m of but that get under a quarter of the line's median rows per stop (the collector's 40 m radius misses the stop as the buses drive it) (percent; all collected days) 6.250 (all lines 1.266).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 487 | 11.4% / 8.4% (155) | 2.2% / 6.7% (105) | 2.4% / 2.9% (102) | 16.9% / 4.2% (95) | 28.6% / 3.3% (30) | reference |
| deep_q15 | South | 487 | 21.4% / 8.4% (155) | 11.3% / 9.5% (105) | 10.5% / 3.9% (102) | 40.7% / 9.5% (95) | 7.1% / 0.0% (30) | loses: too late 9.5% vs Passio 6.7% at 10-15 min; too late 9.5% vs Passio 4.2% at 20-30 min; band B 7.1% vs Passio 28.6% at 30-45 min |
| deep_safe | South | 487 | 19.5% / 6.5% (155) | 9.4% / 6.7% (105) | 7.0% / 2.9% (102) | 34.6% / 6.3% (95) | 7.1% / 0.0% (30) | loses: too late 6.3% vs Passio 4.2% at 20-30 min; band B 7.1% vs Passio 28.6% at 30-45 min |

### prediction_miss:worse_when_behind:1076 (high, open)

South; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 10,593 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.5409 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 10,593 | 15.6% / 34.7% (2,052) | 19.1% / 21.0% (3,313) | 18.0% / 9.6% (2,844) | 35.8% / 8.6% (2,384) |  | reference |
| deep_q15 | South | 10,593 | 33.2% / 14.2% (2,052) | 17.5% / 8.4% (3,313) | 16.0% / 5.5% (2,844) | 41.4% / 5.7% (2,384) |  | loses: band B 16.0% vs Passio 18.0% at 15-20 min |
| deep_safe | South | 10,593 | 27.5% / 10.2% (2,052) | 15.2% / 8.1% (3,313) | 14.7% / 4.9% (2,844) | 41.8% / 6.6% (2,384) |  | loses: band B 15.2% vs Passio 19.1% at 10-15 min; band B 14.7% vs Passio 18.0% at 15-20 min |

### prediction_miss:large_early_miss:5716 (high, open)

South Loop Shuttle; scope: lead=5-45;stops=141882;note=last 14 days 41.8%, before them 21.2% (worse) (not applied: note=last 14 days 41.8%, before them 21.2% (worse)); 63 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), all service days 0.2872 (all lines 0.0694).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 63 | (0.0% / 100.0% (5)) | (66.7% / 85.0% (20)) | (0.0% / 86.4% (22)) | (50.0% / 40.0% (10)) | (50.0% / 16.7% (6)) | reference |
| deep_q15 | South Loop Shuttle | 63 | (0.0% / 100.0% (5)) | (20.0% / 85.0% (20)) | (0.0% / 86.4% (22)) | (0.0% / 40.0% (10)) | (0.0% / 16.7% (6)) | too few rows |
| deep_safe | South Loop Shuttle | 63 | (0.0% / 100.0% (5)) | (25.0% / 90.0% (20)) | (0.0% / 86.4% (22)) | (0.0% / 40.0% (10)) | (0.0% / 16.7% (6)) | too few rows |

### transition:after_hours:5702 (medium, open)

Apostolic; scope: hours=10-11;days=weekday;note=before Nov 6 1.827, from Nov 6 4.531 (8 episodes), top spot Operator garage (4 of 29) (not applied: note=before Nov 6 1.827, from Nov 6 4.531 (8 episodes), top spot Operator garage (4 of 29)); 235 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 2.177 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 235 | 14.3% / 0.0% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | reference |
| deep_q15 | Apostolic | 235 | 11.4% / 2.2% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | loses: band B 11.4% vs Passio 14.3% at 0-10 min; too late 2.2% vs Passio 0.0% at 0-10 min |
| deep_safe | Apostolic | 235 | 7.5% / 2.2% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | loses: band B 7.5% vs Passio 14.3% at 0-10 min; too late 2.2% vs Passio 0.0% at 0-10 min |

### display:bus_number_churn:5702 (medium, open)

Apostolic; scope: hours=05-10;vehicles=4538;note=after the rules shipped (2026-11-06 to 2026-11-10): 17.1 vs all lines 14.7, 21 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 17.1 vs all lines 14.7, 21 events); 4,170 samples. Flag: Bus 1 / Bus 2 swaps per 10 service hours (a bus shown in two polls in a row whose number changed) 34.33 (all lines 16.53).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 4,170 | 27.6% / 18.1% (1,096) | 13.1% / 10.0% (933) | 14.1% / 10.0% (920) | 27.6% / 4.7% (867) | 25.6% / 1.4% (354) | reference |
| deep_q15 | Apostolic | 4,170 | 32.9% / 23.4% (1,096) | 17.5% / 20.6% (933) | 12.1% / 15.8% (920) | 22.9% / 7.3% (867) | 10.4% / 0.3% (354) | loses: too late 23.4% vs Passio 18.1% at 0-10 min; too late 20.6% vs Passio 10.0% at 10-15 min; band B 12.1% vs Passio 14.1% at 15-20 min; too late 15.8% vs Passio 10.0% at 15-20 min; band B 22.9% vs Passio 27.6% at 20-30 min; too late 7.3% vs Passio 4.7% at 20-30 min; band B 10.4% vs Passio 25.6% at 30-45 min |
| deep_safe | Apostolic | 4,170 | 31.2% / 18.3% (1,096) | 15.7% / 18.2% (933) | 12.0% / 14.0% (920) | 25.6% / 9.6% (867) | 22.1% / 0.8% (354) | loses: too late 18.2% vs Passio 10.0% at 10-15 min; band B 12.0% vs Passio 14.1% at 15-20 min; too late 14.0% vs Passio 10.0% at 15-20 min; too late 9.6% vs Passio 4.7% at 20-30 min; band B 22.1% vs Passio 25.6% at 30-45 min |

### display:false_hide_gone_serving_bus:5702 (medium, open)

Apostolic; scope: hours=05-10;vehicles=4322;stops=8612;note=after the rules shipped (2026-11-06 to 2026-11-10): 100.0 vs all lines 9.9, 9 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 100.0 vs all lines 9.9, 9 events); 159 samples. Flag: percent of minutes core/transition.js GONE dropped a bus's times (no report for 15 min) and the bus then logged an arrival on the line within 15 min 94.1 (all lines 16.3).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 159 | 14.3% / 18.6% (43) | 0.0% / 13.5% (37) | 6.5% / 13.5% (37) | 26.7% / 14.3% (35) | (0.0% / 0.0% (7)) | reference |
| deep_q15 | Apostolic | 159 | 12.5% / 14.0% (43) | 3.2% / 13.5% (37) | 6.1% / 13.5% (37) | 45.2% / 8.6% (35) | (0.0% / 0.0% (7)) | loses: band B 12.5% vs Passio 14.3% at 0-10 min |
| deep_safe | Apostolic | 159 | 11.1% / 16.3% (43) | 5.3% / 13.5% (37) | 6.2% / 13.5% (37) | 41.9% / 14.3% (35) | (0.0% / 0.0% (7)) | loses: band B 11.1% vs Passio 14.3% at 0-10 min |

### transition:staying_bus_late_after_drop:5702 (medium, open)

Apostolic; scope: hours=10-11;days=weekday;note=staying bus 14.7 min vs 6.2 min at other times, 42 times from 21 drops, late by 3 min or more 92.9 vs 60.6 percent, top spot Wyler Pavilion (1 of 3) (not applied: note=staying bus 14.7 min vs 6.2 min at other times, 42 times from 21 drops, late by 3 min or more 92.9 vs 60.6 percent, top spot Wyler Pavilion (1 of 3)); 235 samples. Flag: mean absolute error of the staying bus's Passio times 10 to 20 min ahead in the 45 min after a 2-to-1 drop, divided by the line's at other times 2.37 (all lines 0.956).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 235 | 14.3% / 0.0% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | reference |
| deep_q15 | Apostolic | 235 | 11.4% / 2.2% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | loses: band B 11.4% vs Passio 14.3% at 0-10 min; too late 2.2% vs Passio 0.0% at 0-10 min |
| deep_safe | Apostolic | 235 | 7.5% / 2.2% (89) | 0.0% / 0.0% (68) | 0.0% / 0.0% (59) | (0.0% / 0.0% (16)) | (0.0% / 0.0% (3)) | loses: band B 7.5% vs Passio 14.3% at 0-10 min; too late 2.2% vs Passio 0.0% at 0-10 min |

### transition:bunching_after_add:6126 (medium, open)

Apostolic/Drexel; scope: hours=17-19;days=weekday;stops=8612;note=before Nov 6 8.889, from Nov 6 22.222 (2 episodes), top spot Goldblatt Pavilion (7 of 10) (not applied: note=before Nov 6 8.889, from Nov 6 22.222 (2 episodes), top spot Goldblatt Pavilion (7 of 10)); 593 samples. Flag: joins after which the new bus ran within 2 min of another at 3 stops in 30 min, per 100 joins that are not a layover 10.101 (all lines 4.045).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 593 | 4.3% / 2.1% (188) | 0.0% / 0.0% (169) | 0.0% / 0.6% (157) | 0.0% / 0.0% (68) | (0.0% / 0.0% (11)) | reference |
| deep_q15 | Apostolic/Drexel | 593 | 18.6% / 15.4% (188) | 12.6% / 7.1% (169) | 15.6% / 5.1% (157) | 1.9% / 1.5% (68) | (0.0% / 0.0% (11)) | loses: too late 15.4% vs Passio 2.1% at 0-10 min; too late 7.1% vs Passio 0.0% at 10-15 min; too late 5.1% vs Passio 0.6% at 15-20 min; too late 1.5% vs Passio 0.0% at 20-30 min |
| deep_safe | Apostolic/Drexel | 593 | 14.9% / 8.5% (188) | 12.6% / 3.6% (169) | 13.7% / 5.1% (157) | 1.9% / 1.5% (68) | (0.0% / 0.0% (11)) | loses: too late 8.5% vs Passio 2.1% at 0-10 min; too late 3.6% vs Passio 0.0% at 10-15 min; too late 5.1% vs Passio 0.6% at 15-20 min; too late 1.5% vs Passio 0.0% at 20-30 min |

### display:false_hide_offroute_serving_bus:6126 (medium, open)

Apostolic/Drexel; scope: hours=18-21;vehicles=4331;stops=8609;note=after the rules shipped (2026-11-06 to 2026-11-10): 56.6 vs all lines 24.4, 141 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 56.6 vs all lines 24.4, 141 events); 57 samples. Flag: percent of minutes core/offroute.js hid a bus (and its times) that then logged an arrival on the line within 15 min 37.0 (all lines 19.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 57 | 3.0% / 24.2% (33) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (4)) |  |  | reference |
| deep_q15 | Apostolic/Drexel | 57 | 27.3% / 6.1% (33) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (4)) |  |  | holds |
| deep_safe | Apostolic/Drexel | 57 | 24.2% / 0.0% (33) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (4)) |  |  | holds |

### transition:feed_drop_mid_route:6126 (medium, open)

Apostolic/Drexel; scope: vehicles=4322;days=weekday;stops=8623;note=before Nov 6 1.842, from Nov 6 0 (0 episodes), top spot South Campus Resident Hall (70 of 81) (not applied: note=before Nov 6 1.842, from Nov 6 0 (0 episodes), top spot South Campus Resident Hall (70 of 81)); 0 samples. Flag: buses vanishing from the feed while moving on the line (5 min or more), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 1.622 (all lines 0.958).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 0 |  |  |  |  |  | no rows |
| deep_q15 | Apostolic/Drexel | 0 |  |  |  |  |  | no rows |
| deep_safe | Apostolic/Drexel | 0 |  |  |  |  |  | no rows |

### prediction_miss:large_late_miss:6126 (medium, open)

Apostolic/Drexel; scope: lead=5-45;note=last 14 days 66.9%, before them 65.5% (same) (not applied: note=last 14 days 66.9%, before them 65.5% (same)); 24,140 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.6687 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 24,140 | 12.8% / 29.3% (5,087) | 9.4% / 14.6% (8,185) | 9.6% / 11.5% (5,684) | 18.2% / 6.0% (3,847) | 6.0% / 0.9% (1,337) | reference |
| deep_q15 | Apostolic/Drexel | 24,140 | 24.0% / 18.5% (5,087) | 13.9% / 13.0% (8,185) | 16.3% / 8.8% (5,684) | 17.6% / 3.5% (3,847) | 2.1% / 0.0% (1,337) | loses: band B 2.1% vs Passio 6.0% at 30-45 min |
| deep_safe | Apostolic/Drexel | 24,140 | 22.0% / 13.7% (5,087) | 12.7% / 12.0% (8,185) | 16.4% / 8.4% (5,684) | 18.4% / 4.1% (3,847) | 3.5% / 0.0% (1,337) | loses: band B 3.5% vs Passio 6.0% at 30-45 min |

### transition:off_route_drive:6126 (medium, open)

Apostolic/Drexel; scope: hours=16-21;days=weekday;note=before Nov 6 5.603, from Nov 6 4.817 (25 episodes), top spot 63rd & Ellis (84 of 270) (not applied: note=before Nov 6 5.603, from Nov 6 4.817 (25 episodes), top spot 63rd & Ellis (84 of 270)); 11,995 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 5.509 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 11,995 | 11.7% / 30.5% (4,511) | 4.3% / 5.5% (3,308) | 2.5% / 6.0% (2,188) | 3.8% / 0.7% (1,468) | 0.8% / 0.4% (520) | reference |
| deep_q15 | Apostolic/Drexel | 11,995 | 26.6% / 22.5% (4,511) | 8.8% / 8.6% (3,308) | 10.2% / 4.4% (2,188) | 3.2% / 0.8% (1,468) | 0.8% / 0.0% (520) | loses: too late 8.6% vs Passio 5.5% at 10-15 min; band B 3.2% vs Passio 3.8% at 20-30 min |
| deep_safe | Apostolic/Drexel | 11,995 | 24.6% / 17.4% (4,511) | 7.8% / 7.6% (3,308) | 9.3% / 5.0% (2,188) | 3.0% / 1.0% (1,468) | 1.1% / 0.0% (520) | loses: too late 7.6% vs Passio 5.5% at 10-15 min; band B 3.0% vs Passio 3.8% at 20-30 min |

### collection:service_under_other_label:6126 (medium, open)

Apostolic/Drexel; scope: hours=10-11|18-23;days=weekday;note=all days 3.4% (all lines 1.6%), last 14 days 4.2% (all lines 1.4%), 26 episodes on 24 days, labels used Friend Center/Metra, Red Line/Arts Block, Drexel (not applied: note=all days 3.4% (all lines 1.6%), last 14 days 4.2% (all lines 1.4%), 26 episodes on 24 days, labels used Friend Center/Metra, Red Line/Arts Block, Drexel); 10,843 samples. Flag: bus time this line's route was driven by a bus labeled with another line (the same test), as a share of the line's own labeled bus time (percent; all collected days) 3.449 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 10,843 | 13.3% / 39.9% (4,519) | 8.0% / 12.9% (2,847) | 6.6% / 12.0% (2,064) | 16.8% / 4.3% (962) | 10.1% / 1.6% (451) | reference |
| deep_q15 | Apostolic/Drexel | 10,843 | 24.6% / 25.8% (4,519) | 14.5% / 12.8% (2,847) | 14.1% / 7.1% (2,064) | 14.3% / 3.2% (962) | 6.5% / 0.0% (451) | loses: band B 14.3% vs Passio 16.8% at 20-30 min; band B 6.5% vs Passio 10.1% at 30-45 min |
| deep_safe | Apostolic/Drexel | 10,843 | 23.6% / 21.5% (4,519) | 13.8% / 11.4% (2,847) | 13.8% / 7.6% (2,064) | 15.7% / 3.7% (962) | 11.7% / 0.0% (451) | holds |

### collection:wrong_line_label:6126 (medium, open)

Apostolic/Drexel; scope: hours=18-20;days=weekday;vehicles=4331;note=all days 3.9% (all lines 1.6%), last 14 days 2.9% (all lines 1.4%), 23 episodes on 24 days, lines driven Friend Center/Metra, Regents Express, Central, 359 rows filed under this line meanwhile (not applied: note=all days 3.9% (all lines 1.6%), last 14 days 2.9% (all lines 1.4%), 23 episodes on 24 days, lines driven Friend Center/Metra, Regents Express, Central, 359 rows filed under this line meanwhile); 270 samples. Flag: share of the line's labeled bus time a bus spent driving another line's route (DC-024's test all day: 10-min bins with under 30% of the moving reports on the label's line and 85% or more on one other, 30 min or more) (percent; all collected days) 3.927 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 270 | 3.5% / 18.9% (143) | 2.2% / 0.0% (72) | 0.0% / 0.0% (32) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (3)) | reference |
| deep_q15 | Apostolic/Drexel | 270 | 14.7% / 11.2% (143) | 0.0% / 0.0% (72) | 0.0% / 0.0% (32) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (3)) | loses: band B 0.0% vs Passio 2.2% at 10-15 min |
| deep_safe | Apostolic/Drexel | 270 | 16.1% / 5.6% (143) | 0.0% / 0.0% (72) | 0.0% / 0.0% (32) | (0.0% / 0.0% (20)) | (0.0% / 0.0% (3)) | loses: band B 0.0% vs Passio 2.2% at 10-15 min |

### transition:wrong_line_label:6126 (medium, open)

Apostolic/Drexel; scope: vehicles=4331;hours=18-19;days=weekday;note=before Nov 6 0.691, from Nov 6 0.85 (3 episodes), top spot Goldblatt Pavilion (9 of 23) (not applied: note=before Nov 6 0.691, from Nov 6 0.85 (3 episodes), top spot Goldblatt Pavilion (9 of 23)); 148 samples. Flag: bus labeled this line while it drove another line's road for 30 min or more, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 0.71 (all lines 0.301).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 148 | 1.1% / 21.8% (87) | 4.8% / 0.0% (33) | (0.0% / 0.0% (17)) | (0.0% / 0.0% (11)) |  | reference |
| deep_q15 | Apostolic/Drexel | 148 | 14.9% / 6.9% (87) | 0.0% / 0.0% (33) | (0.0% / 0.0% (17)) | (0.0% / 0.0% (11)) |  | loses: band B 0.0% vs Passio 4.8% at 10-15 min |
| deep_safe | Apostolic/Drexel | 148 | 12.6% / 4.6% (87) | 0.0% / 0.0% (33) | (0.0% / 0.0% (17)) | (0.0% / 0.0% (11)) |  | loses: band B 0.0% vs Passio 4.8% at 10-15 min |

### transition:extra_bus_added:1078 (medium, open)

Central; scope: hours=18-20;note=before Nov 6 64.706, from Nov 6 0 (0 episodes), top spot Reynolds Club (4 of 11) (not applied: note=before Nov 6 64.706, from Nov 6 0 (0 episodes), top spot Reynolds Club (4 of 11)); 4,649 samples. Flag: buses joining the line above its listed bus count (no timetable change), per 100 joins that are not a layover 61.111 (all lines 21.236).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 4,649 | 10.6% / 65.7% (1,261) | 15.7% / 27.5% (1,087) | 15.4% / 8.3% (1,058) | 33.7% / 3.8% (1,011) | 21.6% / 0.4% (232) | reference |
| deep_q15 | Central | 4,649 | 31.2% / 25.3% (1,261) | 20.9% / 21.1% (1,087) | 20.9% / 15.5% (1,058) | 39.1% / 9.3% (1,011) | 12.6% / 0.0% (232) | loses: too late 15.5% vs Passio 8.3% at 15-20 min; too late 9.3% vs Passio 3.8% at 20-30 min; band B 12.6% vs Passio 21.6% at 30-45 min |
| deep_safe | Central | 4,649 | 27.6% / 22.3% (1,261) | 19.8% / 19.9% (1,087) | 18.3% / 14.5% (1,058) | 39.2% / 11.7% (1,011) | 16.8% / 0.0% (232) | loses: too late 14.5% vs Passio 8.3% at 15-20 min; too late 11.7% vs Passio 3.8% at 20-30 min; band B 16.8% vs Passio 21.6% at 30-45 min |

### collection:gps_only_rows:1078 (medium, open)

Central; scope: stops=8658|141882|9593|8584;note=all days 18.4% (all lines 8.8%), last 14 days 16.5% (all lines 9.9%), 1472 rows on 35 days (not applied: note=all days 18.4% (all lines 8.8%), last 14 days 16.5% (all lines 9.9%), 1472 rows on 35 days); 3,058 samples. Flag: share of the line's arrival rows the GPS sweep logged alone (source gps: Passio's next stop for the bus was frozen or wrong; such a row has no Passio time, previous stop, segment or dwell, and a blank trip_id when the feed was frozen) (percent; all collected days) 18.405 (all lines 8.827).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 3,058 | 19.4% / 41.3% (705) | 19.9% / 11.6% (681) | 20.1% / 13.2% (727) | 44.1% / 8.7% (746) | 27.6% / 0.5% (199) | reference |
| deep_q15 | Central | 3,058 | 19.1% / 46.2% (705) | 23.2% / 13.4% (681) | 22.3% / 6.6% (727) | 45.1% / 9.0% (746) | 17.2% / 0.0% (199) | loses: too late 46.2% vs Passio 41.3% at 0-10 min; too late 13.4% vs Passio 11.6% at 10-15 min; band B 17.2% vs Passio 27.6% at 30-45 min |
| deep_safe | Central | 3,058 | 18.9% / 42.3% (705) | 22.9% / 9.8% (681) | 18.9% / 5.0% (727) | 44.9% / 11.3% (746) | 24.0% / 0.0% (199) | loses: too late 11.3% vs Passio 8.7% at 20-30 min; band B 24.0% vs Passio 27.6% at 30-45 min |

### collection:rows_outside_hours:1078 (medium, open)

Central; scope: hours=23-24;note=all days 4.9% (all lines 0.70%), last 14 days 4.9% (all lines 0.81%), 378 rows on 34 days (not applied: note=all days 4.9% (all lines 0.70%), last 14 days 4.9% (all lines 0.81%), 378 rows on 34 days); 574 samples. Flag: share of the line's arrival rows more than 15 min after the end or 30 min before the start of its listed hours (or on a day it is not listed) (percent; all collected days) 4.872 (all lines 0.703).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 574 | 2.5% / 86.1% (230) | 5.1% / 80.6% (170) | 6.6% / 73.3% (101) | 18.2% / 47.8% (69) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | Central | 574 | 22.2% / 40.9% (230) | 17.0% / 37.6% (170) | 12.9% / 27.7% (101) | 32.6% / 5.8% (69) | (0.0% / 0.0% (4)) | holds |
| deep_safe | Central | 574 | 25.9% / 41.3% (230) | 19.1% / 38.2% (170) | 15.6% / 28.7% (101) | 23.3% / 11.6% (69) | (0.0% / 0.0% (4)) | holds |

### prediction_miss:stops_without_predictions:1078 (medium, open)

Central; scope: stops=141882|8584|8644|8597;lead=0-10;note=a time at any lead 1 to 30 min ahead 73%, before the last 14 days 66% of 708 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 73%, before the last 14 days 66% of 708 arrivals had one 5 min ahead); 811 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.1243 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 811 | 15.1% / 56.4% (811) |  |  |  |  | reference |
| deep_q15 | Central | 811 | 22.2% / 50.1% (811) |  |  |  |  | holds |
| deep_safe | Central | 811 | 22.7% / 45.9% (811) |  |  |  |  | holds |

### prediction_miss:worse_when_behind:1078 (medium, open)

Central; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 13,047 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.3071 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 13,047 | 10.9% / 60.9% (2,100) | 14.1% / 34.0% (3,542) | 15.1% / 14.5% (3,627) | 33.9% / 8.9% (3,778) |  | reference |
| deep_q15 | Central | 13,047 | 29.6% / 23.6% (2,100) | 20.5% / 21.2% (3,542) | 20.9% / 13.4% (3,627) | 39.2% / 7.6% (3,778) |  | holds |
| deep_safe | Central | 13,047 | 26.7% / 20.8% (2,100) | 20.0% / 19.3% (3,542) | 19.0% / 12.6% (3,627) | 39.7% / 9.7% (3,778) |  | holds |

### display:bus_number_churn:5704 (medium, open)

Downtown Campus Connector; scope: note=after the rules shipped (2026-11-06 to 2026-11-10): 120.42 vs all lines 14.7, 569 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 120.42 vs all lines 14.7, 569 events); 26,852 samples. Flag: Bus 1 / Bus 2 swaps per 10 service hours (a bus shown in two polls in a row whose number changed) 119.35 (all lines 16.53).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 26,852 | 6.5% / 37.4% (4,831) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 26,852 | 21.5% / 14.1% (4,831) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 26,852 | 19.0% / 12.4% (4,831) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### collection:feed_skipped_stops:5704 (medium, open)

Downtown Campus Connector; scope: stops=132967|132968;days=weekday;note=all days 15.1% (all lines 7.9%), last 14 days 17.9% (all lines 8.8%), 1878 rows on 25 days (not applied: note=all days 15.1% (all lines 7.9%), last 14 days 17.9% (all lines 8.8%), 1878 rows on 25 days); 6,556 samples. Flag: share of the line's arrival rows for stops Passio's feed never named as the bus's next stop (source pass: timed at the GPS track's closest approach) (percent; all collected days) 15.143 (all lines 7.869).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 6,556 | 10.7% / 53.5% (1,367) | 16.0% / 32.6% (1,331) | 13.1% / 22.4% (1,318) | 11.1% / 4.8% (1,297) | 2.9% / 1.3% (1,243) | reference |
| deep_q15 | Downtown Campus Connector | 6,556 | 25.6% / 21.5% (1,367) | 18.3% / 24.2% (1,331) | 13.8% / 20.7% (1,318) | 19.7% / 12.2% (1,297) | 9.1% / 1.9% (1,243) | loses: too late 12.2% vs Passio 4.8% at 20-30 min |
| deep_safe | Downtown Campus Connector | 6,556 | 20.9% / 16.5% (1,367) | 17.1% / 21.3% (1,331) | 13.4% / 19.8% (1,318) | 19.5% / 14.0% (1,297) | 9.0% / 5.1% (1,243) | loses: too late 14.0% vs Passio 4.8% at 20-30 min; too late 5.1% vs Passio 1.3% at 30-45 min |

### collection:frozen_gps:5704 (medium, open)

Downtown Campus Connector; scope: days=weekday;vehicles=12647;note=all days 0.92% (all lines 0.27%), last 14 days 1.6% (all lines 0.46%), 16 frozen runs on 23 days (not applied: note=all days 0.92% (all lines 0.27%), last 14 days 1.6% (all lines 0.46%), 16 frozen runs on 23 days); 3,620 samples. Flag: share of the line's labeled bus time with the GPS position frozen while the bus was moving (5 or more reports over 5 min or more at identical coordinates) (percent; all collected days) 0.922 (all lines 0.266).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 3,620 | 6.9% / 37.0% (652) | 12.8% / 22.3% (694) | 11.1% / 14.6% (719) | 8.8% / 3.8% (770) | 7.4% / 2.2% (785) | reference |
| deep_q15 | Downtown Campus Connector | 3,620 | 20.1% / 10.0% (652) | 15.0% / 8.4% (694) | 9.1% / 4.9% (719) | 10.9% / 3.8% (770) | 8.2% / 1.1% (785) | loses: band B 9.1% vs Passio 11.1% at 15-20 min |
| deep_safe | Downtown Campus Connector | 3,620 | 17.8% / 9.2% (652) | 15.2% / 8.2% (694) | 13.0% / 4.9% (719) | 10.6% / 4.2% (770) | 11.5% / 2.3% (785) | holds |

### transition:frozen_gps:5704 (medium, open)

Downtown Campus Connector; scope: days=weekday;note=before Nov 6 0.142, from Nov 6 0 (0 episodes), top spot Unnamed (41.8102, -87.5905) (5 of 16) (not applied: note=before Nov 6 0.142, from Nov 6 0 (0 episodes), top spot Unnamed (41.8102, -87.5905) (5 of 16)); 26,852 samples. Flag: GPS frozen at one point for 5 min while the bus moved, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 0.122 (all lines 0.055).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 26,852 | 6.5% / 37.4% (4,831) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 26,852 | 21.5% / 14.1% (4,831) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 26,852 | 19.0% / 12.4% (4,831) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### display:ghost_times_after_leave:5704 (medium, open)

Downtown Campus Connector; scope: note=2026-10-10 to 2026-11-10: 6.5 vs all lines 4.6 (not applied: note=2026-10-10 to 2026-11-10: 6.5 vs all lines 4.6); 26,852 samples. Flag: percent of bus-minutes with times on display (1 to 30 min ahead) from a bus that then logged no arrival on the line until 15 min after its last displayed time (shipped rules) 6.0 (all lines 3.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 26,852 | 6.5% / 37.4% (4,831) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 26,852 | 21.5% / 14.1% (4,831) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 26,852 | 19.0% / 12.4% (4,831) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### prediction_miss:large_early_miss:5704 (medium, open)

Downtown Campus Connector; scope: lead=5-30;stops=151793|151792|132967;note=last 14 days 15.6%, before them 3.2% (worse) (not applied: note=last 14 days 15.6%, before them 3.2% (worse)); 5,358 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus beat by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.1555 (all lines 0.1098).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 5,358 | 2.1% / 97.2% (828) | 11.0% / 76.9% (1,534) | 15.4% / 59.4% (1,502) | 14.4% / 15.4% (1,494) |  | reference |
| deep_q15 | Downtown Campus Connector | 5,358 | 24.2% / 23.8% (828) | 14.2% / 22.8% (1,534) | 12.9% / 21.2% (1,502) | 13.9% / 10.4% (1,494) |  | loses: band B 12.9% vs Passio 15.4% at 15-20 min |
| deep_safe | Downtown Campus Connector | 5,358 | 21.2% / 22.5% (828) | 15.7% / 22.6% (1,534) | 12.6% / 23.0% (1,502) | 14.4% / 13.6% (1,494) |  | loses: band B 12.6% vs Passio 15.4% at 15-20 min |

### prediction_miss:large_late_miss:5704 (medium, open)

Downtown Campus Connector; scope: lead=5-45;note=last 14 days 67.5%, before them 69.8% (same) (not applied: note=last 14 days 67.5%, before them 69.8% (same)); 24,802 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.6747 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 24,802 | 5.6% / 34.1% (2,781) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 24,802 | 20.8% / 12.4% (2,781) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 24,802 | 17.5% / 11.3% (2,781) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### collection:report_gaps:5704 (medium, open)

Downtown Campus Connector; scope: days=weekday;vehicles=12647;note=all days 3.2% (all lines 1.8%), last 14 days 2.8% (all lines 1.4%), 591 gaps on 23 days (not applied: note=all days 3.2% (all lines 1.8%), last 14 days 2.8% (all lines 1.4%), 591 gaps on 23 days); 3,620 samples. Flag: share of the line's labeled bus time inside report gaps over 2 min while the bus drove on (200 m or more) and the feed had other buses (percent; all collected days) 3.153 (all lines 1.838).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 3,620 | 6.9% / 37.0% (652) | 12.8% / 22.3% (694) | 11.1% / 14.6% (719) | 8.8% / 3.8% (770) | 7.4% / 2.2% (785) | reference |
| deep_q15 | Downtown Campus Connector | 3,620 | 20.1% / 10.0% (652) | 15.0% / 8.4% (694) | 9.1% / 4.9% (719) | 10.9% / 3.8% (770) | 8.2% / 1.1% (785) | loses: band B 9.1% vs Passio 11.1% at 15-20 min |
| deep_safe | Downtown Campus Connector | 3,620 | 17.8% / 9.2% (652) | 15.2% / 8.2% (694) | 13.0% / 4.9% (719) | 10.6% / 4.2% (770) | 11.5% / 2.3% (785) | holds |

### transition:after_hours:5701 (medium, open)

Drexel; scope: hours=10-11;days=weekday;note=before Nov 6 1.322, from Nov 6 3.267 (3 episodes), top spot Rockefeller Chapel (3 of 11) (not applied: note=before Nov 6 1.322, from Nov 6 3.267 (3 episodes), top spot Rockefeller Chapel (3 of 11)); 16 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 1.61 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | Drexel | 16 | (0.0% / 20.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |
| deep_safe | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |

### display:ghost_times_after_leave:5701 (medium, open)

Drexel; scope: hours=09-11;note=2026-10-10 to 2026-11-10: 2.4 vs all lines 4.6 (not applied: note=2026-10-10 to 2026-11-10: 2.4 vs all lines 4.6); 981 samples. Flag: percent of bus-minutes with times on display (1 to 30 min ahead) from a bus that then logged no arrival on the line until 15 min after its last displayed time (shipped rules) 5.9 (all lines 3.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 981 | 24.2% / 21.6% (501) | 18.8% / 12.6% (198) | 13.3% / 11.1% (198) | 18.8% / 0.0% (70) | (0.0% / 0.0% (14)) | reference |
| deep_q15 | Drexel | 981 | 27.6% / 24.4% (501) | 15.2% / 14.1% (198) | 11.3% / 11.6% (198) | 22.2% / 1.4% (70) | (0.0% / 0.0% (14)) | loses: too late 24.4% vs Passio 21.6% at 0-10 min; band B 15.2% vs Passio 18.8% at 10-15 min; too late 14.1% vs Passio 12.6% at 10-15 min; band B 11.3% vs Passio 13.3% at 15-20 min; too late 1.4% vs Passio 0.0% at 20-30 min |
| deep_safe | Drexel | 981 | 28.0% / 21.4% (501) | 14.2% / 14.1% (198) | 10.0% / 11.1% (198) | 14.7% / 2.9% (70) | (0.0% / 0.0% (14)) | loses: band B 14.2% vs Passio 18.8% at 10-15 min; too late 14.1% vs Passio 12.6% at 10-15 min; band B 10.0% vs Passio 13.3% at 15-20 min; band B 14.7% vs Passio 18.8% at 20-30 min; too late 2.9% vs Passio 0.0% at 20-30 min |

### transition:off_route_drive:5701 (medium, open)

Drexel; scope: hours=10-11;days=weekday;note=before Nov 6 5.667, from Nov 6 6.533 (6 episodes), top spot Apostolic Lot (10 of 36) (not applied: note=before Nov 6 5.667, from Nov 6 6.533 (6 episodes), top spot Apostolic Lot (10 of 36)); 16 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 5.795 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | Drexel | 16 | (0.0% / 20.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |
| deep_safe | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |

### collection:rows_outside_hours:5701 (medium, open)

Drexel; scope: hours=10-13;days=weekday;note=all days 1.9% (all lines 0.70%), last 14 days 4.3% (all lines 0.81%), 80 rows on 10 days (last 14 days) (not applied: note=all days 1.9% (all lines 0.70%), last 14 days 4.3% (all lines 0.81%), 80 rows on 10 days (last 14 days)); 16 samples. Flag: share of the line's arrival rows more than 15 min after the end or 30 min before the start of its listed hours (or on a day it is not listed) (percent; last 14 service days) 4.283 (all lines 0.809).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | Drexel | 16 | (0.0% / 20.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |
| deep_safe | Drexel | 16 | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | too few rows |

### prediction_miss:stops_without_predictions:5701 (medium, open)

Drexel; scope: stops=8612|8613;lead=0-10;note=a time at any lead 1 to 30 min ahead 85%, before the last 14 days 64% of 597 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 85%, before the last 14 days 64% of 597 arrivals had one 5 min ahead); 821 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.1849 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 821 | 39.1% / 21.8% (821) |  |  |  |  | reference |
| deep_q15 | Drexel | 821 | 47.6% / 18.6% (821) |  |  |  |  | holds |
| deep_safe | Drexel | 821 | 45.5% / 15.3% (821) |  |  |  |  | holds |

### transition:extra_bus_added:1077 (medium, open)

East; scope: hours=18-21;stops=8579;note=before Nov 6 66.667, from Nov 6 80.0 (4 episodes), top spot Reynolds Club (10 of 16) (not applied: note=before Nov 6 66.667, from Nov 6 80.0 (4 episodes), top spot Reynolds Club (10 of 16)); 451 samples. Flag: buses joining the line above its listed bus count (no timetable change), per 100 joins that are not a layover 69.565 (all lines 21.236).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 451 | 0.8% / 0.0% (135) | 1.7% / 1.7% (121) | 1.9% / 0.0% (118) | 1.6% / 0.0% (72) | (0.0% / 0.0% (5)) | reference |
| deep_q15 | East | 451 | 9.6% / 6.7% (135) | 15.1% / 14.0% (121) | 12.0% / 14.4% (118) | 26.5% / 5.6% (72) | (0.0% / 0.0% (5)) | loses: too late 6.7% vs Passio 0.0% at 0-10 min; too late 14.0% vs Passio 1.7% at 10-15 min; too late 14.4% vs Passio 0.0% at 15-20 min; too late 5.6% vs Passio 0.0% at 20-30 min |
| deep_safe | East | 451 | 5.9% / 4.4% (135) | 16.8% / 10.7% (121) | 12.8% / 14.4% (118) | 26.5% / 5.6% (72) | (0.0% / 0.0% (5)) | loses: too late 4.4% vs Passio 0.0% at 0-10 min; too late 10.7% vs Passio 1.7% at 10-15 min; too late 14.4% vs Passio 0.0% at 15-20 min; too late 5.6% vs Passio 0.0% at 20-30 min |

### collection:no_passio_time:1077 (medium, open)

East; scope: stops=8633|8635|8634;note=all days 15.4% (all lines 11.9%), last 14 days 26.4% (all lines 16.0%), 721 rows on 14 days (last 14 days) (not applied: note=all days 15.4% (all lines 11.9%), last 14 days 26.4% (all lines 16.0%), 721 rows on 14 days (last 14 days)); 643 samples. Flag: share of the line's non-gps arrival rows with no Passio prediction at any lead 1 to 30 min (predictions.csv, the same bus and stop within 60 s), since Oct 12 noon (percent; last 14 service days) 26.430 (all lines 16.031).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 643 | 13.1% / 14.5% (193) | 25.4% / 9.8% (132) | 28.6% / 5.1% (138) | 43.1% / 7.9% (152) | (44.4% / 0.0% (28)) | reference |
| deep_q15 | East | 643 | 15.6% / 12.4% (193) | 25.9% / 2.3% (132) | 29.8% / 2.9% (138) | 60.3% / 2.0% (152) | (50.0% / 0.0% (28)) | holds |
| deep_safe | East | 643 | 14.5% / 12.4% (193) | 23.1% / 3.8% (132) | 34.0% / 2.9% (138) | 59.6% / 3.3% (152) | (50.0% / 0.0% (28)) | holds |

### prediction_miss:other_trip_times:1077 (medium, open)

East; scope: stops=140014;lead=0-10;note=stop positions 9, 35 of 40 times the bus came earlier than shown (not applied: note=stop positions 9, 35 of 40 times the bus came earlier than shown); 366 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.8750 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 366 | 2.5% / 94.3% (366) |  |  |  |  | reference |
| deep_q15 | East | 366 | 30.9% / 15.3% (366) |  |  |  |  | holds |
| deep_safe | East | 366 | 29.0% / 9.6% (366) |  |  |  |  | holds |

### prediction_miss:worse_when_behind:1077 (medium, open)

East; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 11,866 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.3994 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 11,866 | 9.5% / 56.5% (2,062) | 15.0% / 28.2% (3,614) | 13.4% / 11.2% (3,282) | 29.9% / 10.5% (2,908) |  | reference |
| deep_q15 | East | 11,866 | 25.9% / 19.3% (2,062) | 18.4% / 16.5% (3,614) | 17.6% / 13.6% (3,282) | 35.2% / 10.6% (2,908) |  | loses: too late 13.6% vs Passio 11.2% at 15-20 min |
| deep_safe | East | 11,866 | 23.4% / 15.3% (2,062) | 16.9% / 14.9% (3,614) | 16.6% / 13.1% (3,282) | 34.9% / 12.8% (2,908) |  | loses: too late 13.1% vs Passio 11.2% at 15-20 min; too late 12.8% vs Passio 10.5% at 20-30 min |

### transition:after_hours:5700 (medium, open)

Friend Center/Metra; scope: hours=21-22;days=weekday;note=before Nov 6 1.531, from Nov 6 3.391 (3 episodes), top spot Operator garage (5 of 12) (not applied: note=before Nov 6 1.531, from Nov 6 3.391 (3 episodes), top spot Operator garage (5 of 12)); 28 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 1.873 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 28 | (12.5% / 22.2% (9)) | (0.0% / 25.0% (4)) | (0.0% / 25.0% (4)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (5)) | reference |
| deep_q15 | Friend Center/Metra | 28 | (11.1% / 11.1% (9)) | (50.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (5)) | too few rows |
| deep_safe | Friend Center/Metra | 28 | (11.1% / 11.1% (9)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (4)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (5)) | too few rows |

### transition:extra_bus_added:5700 (medium, open)

Friend Center/Metra; scope: days=weekday;stops=8612;note=before Nov 6 92.308, from Nov 6 100.0 (2 episodes), top spot Goldblatt Pavilion (7 of 14) (not applied: note=before Nov 6 92.308, from Nov 6 100.0 (2 episodes), top spot Goldblatt Pavilion (7 of 14)); 1,755 samples. Flag: buses joining the line above its listed bus count (no timetable change), per 100 joins that are not a layover 93.333 (all lines 21.236).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 1,755 | 35.2% / 40.5% (432) | 14.2% / 39.7% (416) | 12.1% / 36.4% (412) | 25.7% / 26.6% (402) | 29.4% / 9.7% (93) | reference |
| deep_q15 | Friend Center/Metra | 1,755 | 30.9% / 40.0% (432) | 20.3% / 24.5% (416) | 15.3% / 19.4% (412) | 21.5% / 12.7% (402) | 10.9% / 0.0% (93) | loses: band B 30.9% vs Passio 35.2% at 0-10 min; band B 21.5% vs Passio 25.7% at 20-30 min; band B 10.9% vs Passio 29.4% at 30-45 min |
| deep_safe | Friend Center/Metra | 1,755 | 28.1% / 33.6% (432) | 17.6% / 21.9% (416) | 11.2% / 20.1% (412) | 22.1% / 15.4% (402) | 10.9% / 0.0% (93) | loses: band B 28.1% vs Passio 35.2% at 0-10 min; band B 22.1% vs Passio 25.7% at 20-30 min; band B 10.9% vs Passio 29.4% at 30-45 min |

### prediction_miss:first_stop_next_trip_times:5700 (medium, open)

Friend Center/Metra; scope: stops=8613;lead=0-10;note=stop positions 1, 38 of 67 times the bus came earlier than shown (not applied: note=stop positions 1, 38 of 67 times the bus came earlier than shown); 378 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.9701 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 378 | 13.9% / 5.8% (378) |  |  |  |  | reference |
| deep_q15 | Friend Center/Metra | 378 | 15.2% / 8.2% (378) |  |  |  |  | loses: too late 8.2% vs Passio 5.8% at 0-10 min |
| deep_safe | Friend Center/Metra | 378 | 11.4% / 5.6% (378) |  |  |  |  | loses: band B 11.4% vs Passio 13.9% at 0-10 min |

### collection:listed_time_no_bus:5700 (medium, open)

Friend Center/Metra; scope: hours=16-20;days=weekend;note=all days 14.6% (all lines 7.8%), last 14 days 14.5% (all lines 7.7%), 365 empty bins on 33 days, 149 more bins had the route driven under another label (not counted) (not applied: note=all days 14.6% (all lines 7.8%), last 14 days 14.5% (all lines 7.7%), 365 empty bins on 33 days, 149 more bins had the route driven under another label (not counted)); 0 samples. Flag: share of the line's listed 10-min bins with no bus of the line reporting or logged, while the collector polled and the feed had other buses (percent; all collected days) 14.606 (all lines 7.770).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 0 |  |  |  |  |  | no rows |
| deep_q15 | Friend Center/Metra | 0 |  |  |  |  |  | no rows |
| deep_safe | Friend Center/Metra | 0 |  |  |  |  |  | no rows |

### transition:off_route_drive:5700 (medium, open)

Friend Center/Metra; scope: hours=18-21;days=weekday;stops=8614;note=before Nov 6 5.102, from Nov 6 7.913 (11 episodes), top spot Apostolic Lot (30 of 53) (not applied: note=before Nov 6 5.102, from Nov 6 7.913 (11 episodes), top spot Apostolic Lot (30 of 53)); 0 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 5.62 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 0 |  |  |  |  |  | no rows |
| deep_q15 | Friend Center/Metra | 0 |  |  |  |  |  | no rows |
| deep_safe | Friend Center/Metra | 0 |  |  |  |  |  | no rows |

### transition:service_start_missing:5700 (medium, open)

Friend Center/Metra; scope: hours=5-6;note=before Nov 6 29.63, from Nov 6 40.0 (2 episodes) (not applied: note=before Nov 6 29.63, from Nov 6 40.0 (2 episodes)); 1,473 samples. Flag: listed spans with no bus in their first 60 min, per 100 spans 31.25 (all lines 7.629).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 1,473 | 24.8% / 27.8% (399) | 20.2% / 23.4% (354) | 16.7% / 21.9% (320) | 27.7% / 14.3% (307) | 12.3% / 10.8% (93) | reference |
| deep_q15 | Friend Center/Metra | 1,473 | 28.0% / 29.1% (399) | 16.2% / 21.8% (354) | 12.9% / 16.9% (320) | 29.2% / 9.8% (307) | 6.0% / 0.0% (93) | loses: too late 29.1% vs Passio 27.8% at 0-10 min; band B 16.2% vs Passio 20.2% at 10-15 min; band B 12.9% vs Passio 16.7% at 15-20 min; band B 6.0% vs Passio 12.3% at 30-45 min |
| deep_safe | Friend Center/Metra | 1,473 | 25.4% / 23.1% (399) | 13.1% / 20.6% (354) | 9.8% / 16.2% (320) | 30.7% / 11.4% (307) | 6.0% / 1.1% (93) | loses: band B 13.1% vs Passio 20.2% at 10-15 min; band B 9.8% vs Passio 16.7% at 15-20 min; band B 6.0% vs Passio 12.3% at 30-45 min |

### collection:service_under_other_label:5700 (medium, open)

Friend Center/Metra; scope: hours=18-20;days=weekday;vehicles=4331;note=all days 6.6% (all lines 1.6%), last 14 days 4.8% (all lines 1.4%), 20 episodes on 23 days, labels used Apostolic/Drexel, Red Line/Arts Block, Midway Metra (not applied: note=all days 6.6% (all lines 1.6%), last 14 days 4.8% (all lines 1.4%), 20 episodes on 23 days, labels used Apostolic/Drexel, Red Line/Arts Block, Midway Metra); 723 samples. Flag: bus time this line's route was driven by a bus labeled with another line (the same test), as a share of the line's own labeled bus time (percent; all collected days) 6.558 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 723 | 11.0% / 36.8% (174) | 20.0% / 51.5% (169) | 26.7% / 55.6% (171) | 33.1% / 58.1% (172) | 35.1% / 29.7% (37) | reference |
| deep_q15 | Friend Center/Metra | 723 | 28.7% / 23.0% (174) | 22.9% / 15.4% (169) | 21.7% / 8.8% (171) | 28.4% / 5.2% (172) | 10.8% / 0.0% (37) | loses: band B 21.7% vs Passio 26.7% at 15-20 min; band B 28.4% vs Passio 33.1% at 20-30 min; band B 10.8% vs Passio 35.1% at 30-45 min |
| deep_safe | Friend Center/Metra | 723 | 26.4% / 16.1% (174) | 25.0% / 15.4% (169) | 22.4% / 9.9% (171) | 32.0% / 9.9% (172) | 16.2% / 0.0% (37) | loses: band B 22.4% vs Passio 26.7% at 15-20 min; band B 16.2% vs Passio 35.1% at 30-45 min |

### collection:listed_time_no_bus:5703 (medium, open)

Midway Metra; scope: hours=10-12;days=weekday;note=all days 16.9% (all lines 7.8%), last 14 days 15.5% (all lines 7.7%), 221 empty bins on 23 days, 5 more bins had the route driven under another label (not counted) (not applied: note=all days 16.9% (all lines 7.8%), last 14 days 15.5% (all lines 7.7%), 221 empty bins on 23 days, 5 more bins had the route driven under another label (not counted)); 34 samples. Flag: share of the line's listed 10-min bins with no bus of the line reporting or logged, while the collector polled and the feed had other buses (percent; all collected days) 16.948 (all lines 7.770).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | reference |
| deep_q15 | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | too few rows |
| deep_safe | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | too few rows |

### transition:service_end_early:5703 (medium, open)

Midway Metra; scope: hours=10-11;days=weekday;note=before Nov 6 44.737, from Nov 6 50.0 (3 episodes) (not applied: note=before Nov 6 44.737, from Nov 6 50.0 (3 episodes)); 34 samples. Flag: service days whose last bus left more than 15 min before the line's listed end, per 100 spans 45.455 (all lines 27.793).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | reference |
| deep_q15 | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | too few rows |
| deep_safe | Midway Metra | 34 | (0.0% / 0.0% (14)) | (0.0% / 0.0% (13)) | (0.0% / 0.0% (6)) | (0.0% / 0.0% (1)) |  | too few rows |

### transition:timetable_add_missed:5703 (medium, open)

Midway Metra; scope: hours=8-10;days=weekday;note=before Nov 6 65.789, from Nov 6 50.0 (6 episodes) (not applied: note=before Nov 6 65.789, from Nov 6 50.0 (6 episodes)); 4,269 samples. Flag: timetable steps up (one more bus per hour) with no bus joining within 45 min, per 100 steps up 63.636 (all lines 42.174).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 4,269 | 22.9% / 9.9% (1,639) | 4.1% / 5.2% (1,135) | 2.8% / 3.9% (841) | 4.0% / 1.0% (493) | 0.0% / 0.0% (161) | reference |
| deep_q15 | Midway Metra | 4,269 | 31.0% / 23.3% (1,639) | 11.8% / 12.9% (1,135) | 6.2% / 5.1% (841) | 3.6% / 0.6% (493) | 0.0% / 0.0% (161) | loses: too late 23.3% vs Passio 9.9% at 0-10 min; too late 12.9% vs Passio 5.2% at 10-15 min; too late 5.1% vs Passio 3.9% at 15-20 min |
| deep_safe | Midway Metra | 4,269 | 31.2% / 18.2% (1,639) | 7.9% / 11.6% (1,135) | 5.3% / 4.3% (841) | 3.4% / 0.4% (493) | 0.0% / 0.0% (161) | loses: too late 18.2% vs Passio 9.9% at 0-10 min; too late 11.6% vs Passio 5.2% at 10-15 min; band B 3.4% vs Passio 4.0% at 20-30 min |

### collection:wrong_line_label:5703 (medium, open)

Midway Metra; scope: hours=10-11|19-20;days=weekday;note=all days 4.1% (all lines 1.6%), last 14 days 3.6% (all lines 1.4%), 19 episodes on 23 days, lines driven Red Line/Arts Block, Apostolic/Drexel, Downtown Campus Connector, 48 rows filed under this line meanwhile (not applied: note=all days 4.1% (all lines 1.6%), last 14 days 3.6% (all lines 1.4%), 19 episodes on 23 days, lines driven Red Line/Arts Block, Apostolic/Drexel, Downtown Campus Connector, 48 rows filed under this line meanwhile); 38 samples. Flag: share of the line's labeled bus time a bus spent driving another line's route (DC-024's test all day: 10-min bins with under 30% of the moving reports on the label's line and 85% or more on one other, 30 min or more) (percent; all collected days) 4.120 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 38 | (0.0% / 0.0% (15)) | (0.0% / 0.0% (14)) | (0.0% / 0.0% (7)) | (0.0% / 0.0% (2)) |  | reference |
| deep_q15 | Midway Metra | 38 | (0.0% / 0.0% (15)) | (0.0% / 0.0% (14)) | (0.0% / 0.0% (7)) | (0.0% / 0.0% (2)) |  | too few rows |
| deep_safe | Midway Metra | 38 | (0.0% / 0.0% (15)) | (0.0% / 0.0% (14)) | (0.0% / 0.0% (7)) | (0.0% / 0.0% (2)) |  | too few rows |

### transition:wrong_line_label:5703 (medium, open)

Midway Metra; scope: hours=19-20;days=weekday;note=before Nov 6 0.692, from Nov 6 0.705 (3 episodes), top spot 60th & Cottage Grove (4 of 18) (not applied: note=before Nov 6 0.692, from Nov 6 0.705 (3 episodes), top spot 60th & Cottage Grove (4 of 18)); 4 samples. Flag: bus labeled this line while it drove another line's road for 30 min or more, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 0.694 (all lines 0.301).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | reference |
| deep_q15 | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | too few rows |
| deep_safe | Midway Metra | 4 | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) |  | too few rows |

### transition:joining_bus_no_predictions:1075 (medium, open)

North; scope: hours=16-17;stops=8579;note=before Nov 6 34.7, from Nov 6 63.6 (n 22), this line's other arrivals 17.4, top spot Reynolds Club (4 of 6) (not applied: note=before Nov 6 34.7, from Nov 6 63.6 (n 22), this line's other arrivals 17.4, top spot Reynolds Club (4 of 6)); 178 samples. Flag: share of a joining bus's arrivals in its first 30 min on the line with no Passio time (percent) 43.66 (all lines 26.97).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 178 | 0.0% / 6.5% (46) | 0.0% / 7.0% (43) | 0.0% / 9.3% (43) | 0.0% / 5.3% (38) | (0.0% / 0.0% (8)) | reference |
| deep_q15 | North | 178 | 2.3% / 6.5% (46) | 0.0% / 7.0% (43) | 4.8% / 9.3% (43) | 8.1% / 5.3% (38) | (0.0% / 0.0% (8)) | holds |
| deep_safe | North | 178 | 4.5% / 6.5% (46) | 0.0% / 7.0% (43) | 2.4% / 11.6% (43) | 2.8% / 5.3% (38) | (14.3% / 0.0% (8)) | loses: too late 11.6% vs Passio 9.3% at 15-20 min |

### collection:no_passio_time:1075 (medium, open)

North; scope: stops=8633|8634|8635;note=all days 19.1% (all lines 11.9%), last 14 days 31.9% (all lines 16.0%), 602 rows on 31 days (not applied: note=all days 19.1% (all lines 11.9%), last 14 days 31.9% (all lines 16.0%), 602 rows on 31 days); 662 samples. Flag: share of the line's non-gps arrival rows with no Passio prediction at any lead 1 to 30 min (predictions.csv, the same bus and stop within 60 s), since Oct 12 noon (percent; all collected days) 19.123 (all lines 11.859).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 662 | 6.9% / 8.3% (337) | 15.0% / 9.6% (114) | 20.0% / 11.4% (88) | 34.6% / 6.9% (102) | (56.2% / 0.0% (21)) | reference |
| deep_q15 | North | 662 | 12.7% / 16.3% (337) | 12.8% / 8.8% (114) | 18.5% / 5.7% (88) | 35.7% / 3.9% (102) | (33.3% / 0.0% (21)) | loses: too late 16.3% vs Passio 8.3% at 0-10 min; band B 12.8% vs Passio 15.0% at 10-15 min |
| deep_safe | North | 662 | 13.4% / 13.1% (337) | 12.0% / 10.5% (114) | 20.4% / 8.0% (88) | 36.2% / 4.9% (102) | (53.3% / 0.0% (21)) | loses: too late 13.1% vs Passio 8.3% at 0-10 min; band B 12.0% vs Passio 15.0% at 10-15 min |

### prediction_miss:stops_without_predictions:1075 (medium, open)

North; scope: stops=8633|8634|8635;lead=0-10;note=a time at any lead 1 to 30 min ahead 33%, before the last 14 days 58% of 718 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 33%, before the last 14 days 58% of 718 arrivals had one 5 min ahead); 337 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.2087 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 337 | 6.9% / 8.3% (337) |  |  |  |  | reference |
| deep_q15 | North | 337 | 12.7% / 16.3% (337) |  |  |  |  | loses: too late 16.3% vs Passio 8.3% at 0-10 min |
| deep_safe | North | 337 | 13.4% / 13.1% (337) |  |  |  |  | loses: too late 13.1% vs Passio 8.3% at 0-10 min |

### transition:timetable_add_missed:1075 (medium, open)

North; scope: hours=21-22;note=before Nov 6 77.778, from Nov 6 100.0 (5 episodes) (not applied: note=before Nov 6 77.778, from Nov 6 100.0 (5 episodes)); 603 samples. Flag: timetable steps up (one more bus per hour) with no bus joining within 45 min, per 100 steps up 81.25 (all lines 42.174).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 603 | 23.5% / 32.2% (180) | 24.5% / 19.8% (162) | 14.5% / 13.8% (145) | 34.5% / 18.2% (99) | (23.1% / 29.4% (17)) | reference |
| deep_q15 | North | 603 | 27.3% / 20.6% (180) | 13.6% / 13.6% (162) | 14.5% / 9.0% (145) | 27.6% / 11.1% (99) | (23.1% / 0.0% (17)) | loses: band B 13.6% vs Passio 24.5% at 10-15 min; band B 27.6% vs Passio 34.5% at 20-30 min |
| deep_safe | North | 603 | 21.7% / 12.8% (180) | 11.2% / 11.7% (162) | 13.0% / 8.3% (145) | 28.4% / 11.1% (99) | (23.1% / 0.0% (17)) | loses: band B 11.2% vs Passio 24.5% at 10-15 min; band B 28.4% vs Passio 34.5% at 20-30 min |

### prediction_miss:worse_when_behind:1075 (medium, open)

North; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 4,891 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.4803 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 4,891 | 23.0% / 32.9% (864) | 21.3% / 22.0% (1,521) | 15.0% / 13.8% (1,418) | 25.9% / 10.4% (1,088) |  | reference |
| deep_q15 | North | 4,891 | 26.0% / 25.3% (864) | 17.6% / 15.3% (1,521) | 13.0% / 9.9% (1,418) | 28.2% / 6.2% (1,088) |  | loses: band B 17.6% vs Passio 21.3% at 10-15 min; band B 13.0% vs Passio 15.0% at 15-20 min |
| deep_safe | North | 4,891 | 25.4% / 18.1% (864) | 15.9% / 14.2% (1,521) | 11.7% / 10.0% (1,418) | 27.8% / 7.4% (1,088) |  | loses: band B 15.9% vs Passio 21.3% at 10-15 min; band B 11.7% vs Passio 15.0% at 15-20 min |

### transition:extra_bus_added:5699 (medium, open)

Red Line/Arts Block; scope: hours=10-14;days=weekday;note=before Nov 6 50.0, from Nov 6 58.824 (10 episodes), top spot Logan Center (14 of 60) (not applied: note=before Nov 6 50.0, from Nov 6 58.824 (10 episodes), top spot Logan Center (14 of 60)); 3,302 samples. Flag: buses joining the line above its listed bus count (no timetable change), per 100 joins that are not a layover 51.282 (all lines 21.236).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 3,302 | 8.0% / 18.7% (1,301) | 0.8% / 0.6% (850) | 0.3% / 0.3% (647) | 0.0% / 0.0% (460) | 0.0% / 0.0% (44) | reference |
| deep_q15 | Red Line/Arts Block | 3,302 | 30.2% / 18.1% (1,301) | 9.7% / 3.8% (850) | 3.5% / 0.5% (647) | 4.0% / 0.0% (460) | 0.0% / 0.0% (44) | loses: too late 3.8% vs Passio 0.6% at 10-15 min |
| deep_safe | Red Line/Arts Block | 3,302 | 27.7% / 14.0% (1,301) | 8.4% / 2.0% (850) | 2.7% / 0.2% (647) | 2.5% / 0.0% (460) | 0.0% / 0.0% (44) | loses: too late 2.0% vs Passio 0.6% at 10-15 min |

### display:ghost_bus_on_map:5699 (medium, open)

Red Line/Arts Block; scope: hours=10-11|19-21;vehicles=4331|4315;note=2026-10-10 to 2026-11-10: 4.1 vs all lines 2.3 (not applied: note=2026-10-10 to 2026-11-10: 4.1 vs all lines 2.3); 442 samples. Flag: percent of map-badge minutes from a bus that logged no arrival on its line within 20 min before or after 4.2 (all lines 1.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 442 | 7.8% / 27.2% (206) | 0.0% / 2.1% (95) | 0.0% / 0.0% (63) | 0.0% / 0.0% (52) | (0.0% / 0.0% (26)) | reference |
| deep_q15 | Red Line/Arts Block | 442 | 24.3% / 29.1% (206) | 13.3% / 7.4% (95) | 12.1% / 4.8% (63) | 0.0% / 0.0% (52) | (0.0% / 0.0% (26)) | loses: too late 29.1% vs Passio 27.2% at 0-10 min; too late 7.4% vs Passio 2.1% at 10-15 min; too late 4.8% vs Passio 0.0% at 15-20 min |
| deep_safe | Red Line/Arts Block | 442 | 25.2% / 21.4% (206) | 13.8% / 1.1% (95) | 18.5% / 0.0% (63) | 0.0% / 0.0% (52) | (0.0% / 0.0% (26)) | holds |

### display:ghost_times_after_leave:5699 (medium, open)

Red Line/Arts Block; scope: hours=10-12|19-22;vehicles=4331|4315;note=2026-10-10 to 2026-11-10: 6.6 vs all lines 4.6 (not applied: note=2026-10-10 to 2026-11-10: 6.6 vs all lines 4.6); 698 samples. Flag: percent of bus-minutes with times on display (1 to 30 min ahead) from a bus that then logged no arrival on the line until 15 min after its last displayed time (shipped rules) 6.5 (all lines 3.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 698 | 8.0% / 29.4% (327) | 0.0% / 1.3% (151) | 0.0% / 0.0% (107) | 0.0% / 0.0% (83) | 0.0% / 0.0% (30) | reference |
| deep_q15 | Red Line/Arts Block | 698 | 28.2% / 27.2% (327) | 9.9% / 4.6% (151) | 6.6% / 2.8% (107) | 0.0% / 0.0% (83) | 0.0% / 0.0% (30) | loses: too late 4.6% vs Passio 1.3% at 10-15 min; too late 2.8% vs Passio 0.0% at 15-20 min |
| deep_safe | Red Line/Arts Block | 698 | 25.8% / 20.8% (327) | 9.2% / 0.7% (151) | 9.4% / 0.0% (107) | 0.0% / 0.0% (83) | 0.0% / 0.0% (30) | holds |

### transition:after_hours:5715 (medium, open)

Regents Express; scope: vehicles=12648;hours=21-22;days=weekday;note=before Nov 6 6.313, from Nov 6 4.243 (5 episodes), top spot Operator garage (5 of 25) (not applied: note=before Nov 6 6.313, from Nov 6 4.243 (5 episodes), top spot Operator garage (5 of 25)); 6 samples. Flag: bus reporting under the line's label more than 15 min after (30 min before) its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 5.97 (all lines 0.491).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 6 | (0.0% / 50.0% (2)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (2)) |  | reference |
| deep_q15 | Regents Express | 6 | (100.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (2)) |  | too few rows |
| deep_safe | Regents Express | 6 | (100.0% / 0.0% (2)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (2)) |  | too few rows |

### collection:gps_only_rows:5715 (medium, open)

Regents Express; scope: stops=8643;days=weekday;vehicles=12648|4326;note=all days 15.0% (all lines 8.8%), last 14 days 11.1% (all lines 9.9%), 127 rows on 25 days (not applied: note=all days 15.0% (all lines 8.8%), last 14 days 11.1% (all lines 9.9%), 127 rows on 25 days); 19 samples. Flag: share of the line's arrival rows the GPS sweep logged alone (source gps: Passio's next stop for the bus was frozen or wrong; such a row has no Passio time, previous stop, segment or dwell, and a blank trip_id when the feed was frozen) (percent; all collected days) 15.047 (all lines 8.827).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 19 | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | Regents Express | 19 | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | too few rows |
| deep_safe | Regents Express | 19 | (0.0% / 0.0% (4)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (5)) | (0.0% / 0.0% (4)) | too few rows |

### collection:listed_time_no_bus:5715 (medium, open)

Regents Express; scope: hours=17-19;days=weekday;note=all days 13.9% (all lines 7.8%), last 14 days 13.6% (all lines 7.7%), 70 empty bins on 23 days, 23 more bins had the route driven under another label (not counted) (not applied: note=all days 13.9% (all lines 7.8%), last 14 days 13.6% (all lines 7.7%), 70 empty bins on 23 days, 23 more bins had the route driven under another label (not counted)); 1,004 samples. Flag: share of the line's listed 10-min bins with no bus of the line reporting or logged, while the collector polled and the feed had other buses (percent; all collected days) 13.917 (all lines 7.770).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 1,004 | 12.7% / 28.4% (261) | 7.0% / 5.4% (240) | 5.6% / 0.8% (240) | 1.2% / 0.5% (208) | 0.0% / 0.0% (55) | reference |
| deep_q15 | Regents Express | 1,004 | 19.8% / 23.4% (261) | 5.0% / 5.0% (240) | 3.1% / 0.0% (240) | 0.5% / 0.5% (208) | 0.0% / 0.0% (55) | loses: band B 5.0% vs Passio 7.0% at 10-15 min; band B 3.1% vs Passio 5.6% at 15-20 min; band B 0.5% vs Passio 1.2% at 20-30 min |
| deep_safe | Regents Express | 1,004 | 18.2% / 19.2% (261) | 4.6% / 3.8% (240) | 1.4% / 0.0% (240) | 0.0% / 0.5% (208) | 0.0% / 0.0% (55) | loses: band B 4.6% vs Passio 7.0% at 10-15 min; band B 1.4% vs Passio 5.6% at 15-20 min; band B 0.0% vs Passio 1.2% at 20-30 min |

### collection:rows_outside_hours:5715 (medium, open)

Regents Express; scope: hours=21-22;days=weekday;note=all days 3.9% (all lines 0.70%), last 14 days 3.4% (all lines 0.81%), 32 rows on 24 days (not applied: note=all days 3.9% (all lines 0.70%), last 14 days 3.4% (all lines 0.81%), 32 rows on 24 days); 43 samples. Flag: share of the line's arrival rows more than 15 min after the end or 30 min before the start of its listed hours (or on a day it is not listed) (percent; all collected days) 3.941 (all lines 0.703).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 43 | (11.1% / 40.0% (15)) | (0.0% / 10.0% (10)) | (0.0% / 0.0% (9)) | (0.0% / 0.0% (9)) |  | reference |
| deep_q15 | Regents Express | 43 | (20.0% / 26.7% (15)) | (0.0% / 0.0% (10)) | (0.0% / 0.0% (9)) | (0.0% / 0.0% (9)) |  | too few rows |
| deep_safe | Regents Express | 43 | (30.0% / 20.0% (15)) | (0.0% / 0.0% (10)) | (0.0% / 0.0% (9)) | (0.0% / 0.0% (9)) |  | too few rows |

### prediction_miss:stops_without_predictions:5715 (medium, open)

Regents Express; scope: stops=8643;lead=0-10;note=a time at any lead 1 to 30 min ahead 36%, before the last 14 days 67% of 36 arrivals had one 5 min ahead (not applied: note=a time at any lead 1 to 30 min ahead 36%, before the last 14 days 67% of 36 arrivals had one 5 min ahead); 36 samples. Flag: share of arrivals at the scope's stops with a Passio time on display 5 min ahead, last 14 service days 0.1515 (all lines 0.6594).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 36 | 3.3% / 2.8% (36) |  |  |  |  | reference |
| deep_q15 | Regents Express | 36 | 13.3% / 5.6% (36) |  |  |  |  | loses: too late 5.6% vs Passio 2.8% at 0-10 min |
| deep_safe | Regents Express | 36 | 10.0% / 2.8% (36) |  |  |  |  | holds |

### collection:gps_only_rows:1076 (medium, open)

South; scope: stops=8630|161849;vehicles=4326|4314;note=all days 15.9% (all lines 8.8%), last 14 days 19.0% (all lines 9.9%), 918 rows on 35 days (not applied: note=all days 15.9% (all lines 8.8%), last 14 days 19.0% (all lines 9.9%), 918 rows on 35 days); 346 samples. Flag: share of the line's arrival rows the GPS sweep logged alone (source gps: Passio's next stop for the bus was frozen or wrong; such a row has no Passio time, previous stop, segment or dwell, and a blank trip_id when the feed was frozen) (percent; all collected days) 15.880 (all lines 8.827).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 346 | 6.6% / 55.4% (92) | 23.4% / 25.3% (91) | 21.3% / 3.7% (81) | 16.7% / 0.0% (59) | (0.0% / 0.0% (23)) | reference |
| deep_q15 | South | 346 | 25.6% / 28.3% (92) | 6.5% / 4.4% (91) | 0.0% / 2.5% (81) | 0.0% / 0.0% (59) | (0.0% / 0.0% (23)) | loses: band B 6.5% vs Passio 23.4% at 10-15 min; band B 0.0% vs Passio 21.3% at 15-20 min; band B 0.0% vs Passio 16.7% at 20-30 min |
| deep_safe | South | 346 | 30.0% / 19.6% (92) | 8.5% / 4.4% (91) | 2.3% / 1.2% (81) | 0.0% / 0.0% (59) | (0.0% / 0.0% (23)) | loses: band B 8.5% vs Passio 23.4% at 10-15 min; band B 2.3% vs Passio 21.3% at 15-20 min; band B 0.0% vs Passio 16.7% at 20-30 min |

### transition:off_route_drive:1076 (medium, open)

South; scope: hours=22-1;note=before Nov 6 6.566, from Nov 6 2.826 (4 episodes), top spot Regents Park Apartments (11 of 54) (not applied: note=before Nov 6 6.566, from Nov 6 2.826 (4 episodes), top spot Regents Park Apartments (11 of 54)); 2,999 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 6.149 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 2,999 | 15.2% / 44.8% (1,142) | 17.8% / 24.0% (729) | 14.1% / 13.1% (581) | 25.8% / 14.4% (478) | 42.9% / 13.0% (69) | reference |
| deep_q15 | South | 2,999 | 28.1% / 17.9% (1,142) | 14.9% / 11.1% (729) | 11.3% / 7.9% (581) | 26.3% / 10.3% (478) | 32.4% / 1.4% (69) | loses: band B 14.9% vs Passio 17.8% at 10-15 min; band B 11.3% vs Passio 14.1% at 15-20 min; band B 32.4% vs Passio 42.9% at 30-45 min |
| deep_safe | South | 2,999 | 21.5% / 15.4% (1,142) | 12.5% / 11.2% (729) | 11.3% / 7.6% (581) | 24.5% / 11.3% (478) | 34.3% / 1.4% (69) | loses: band B 12.5% vs Passio 17.8% at 10-15 min; band B 11.3% vs Passio 14.1% at 15-20 min; band B 34.3% vs Passio 42.9% at 30-45 min |

### display:planner_recommends_leaving_bus:1076 (medium, open)

South; scope: hours=17-24;note=after the rules shipped (2026-11-06 to 2026-11-10): 9.2 vs all lines 5.7, 195 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 9.2 vs all lines 5.7, 195 events); 11,562 samples. Flag: percent of the planner's live bus legs (sampled stop pairs every 5 min, core/planner.js plan()) whose bus never boarded on the line or logged no arrival near the rider's stop (left the line first) 10.8 (all lines 7.1).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 11,562 | 18.5% / 39.1% (3,940) | 19.1% / 19.9% (2,804) | 17.3% / 9.3% (2,385) | 35.7% / 8.9% (1,983) | 28.7% / 2.2% (450) | reference |
| deep_q15 | South | 11,562 | 34.3% / 18.0% (3,940) | 18.3% / 8.2% (2,804) | 16.1% / 5.7% (2,385) | 41.9% / 6.0% (1,983) | 11.1% / 0.2% (450) | loses: band B 11.1% vs Passio 28.7% at 30-45 min |
| deep_safe | South | 11,562 | 29.3% / 13.4% (3,940) | 16.1% / 7.8% (2,804) | 15.1% / 4.9% (2,385) | 41.5% / 6.9% (1,983) | 13.8% / 0.2% (450) | loses: band B 16.1% vs Passio 19.1% at 10-15 min; band B 15.1% vs Passio 17.3% at 15-20 min; band B 13.8% vs Passio 28.7% at 30-45 min |

### collection:feed_skipped_stops:5716 (medium, open)

South Loop Shuttle; scope: stops=9593|141882;note=all days 31.3% (all lines 7.9%), last 14 days 34.7% (all lines 8.8%), 86 rows on 10 days (not applied: note=all days 31.3% (all lines 7.9%), last 14 days 34.7% (all lines 8.8%), 86 rows on 10 days); 125 samples. Flag: share of the line's arrival rows for stops Passio's feed never named as the bus's next stop (source pass: timed at the GPS track's closest approach) (percent; all collected days) 31.273 (all lines 7.869).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 125 | 28.6% / 87.5% (32) | (40.0% / 60.7% (28)) | 0.0% / 59.4% (32) | (50.0% / 31.6% (19)) | (66.7% / 14.3% (14)) | reference |
| deep_q15 | South Loop Shuttle | 125 | 22.2% / 87.5% (32) | (25.0% / 60.7% (28)) | 0.0% / 59.4% (32) | (33.3% / 21.1% (19)) | (0.0% / 7.1% (14)) | loses: band B 22.2% vs Passio 28.6% at 0-10 min |
| deep_safe | South Loop Shuttle | 125 | 25.0% / 87.5% (32) | (45.5% / 67.9% (28)) | 0.0% / 59.4% (32) | (12.5% / 26.3% (19)) | (12.5% / 7.1% (14)) | loses: band B 25.0% vs Passio 28.6% at 0-10 min |

### transition:linger_not_in_service:5716 (medium, open)

South Loop Shuttle; scope: stops=8579;note=before Nov 6 8.335, from Nov 6 5.195 (1 episodes), top spot Reynolds Club (6 of 13) (not applied: note=before Nov 6 8.335, from Nov 6 5.195 (1 episodes), top spot Reynolds Club (6 of 13)); 79 samples. Flag: bus still for 5 min or more on the map but not in service (E28 break, end of shift, garage return, never served), per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 7.672 (all lines 2.528).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 79 | (7.1% / 27.8% (18)) | (25.0% / 20.0% (15)) | (0.0% / 29.4% (17)) | (0.0% / 33.3% (15)) | (20.0% / 35.7% (14)) | reference |
| deep_q15 | South Loop Shuttle | 79 | (0.0% / 33.3% (18)) | (7.7% / 20.0% (15)) | (0.0% / 29.4% (17)) | (16.7% / 26.7% (15)) | (14.3% / 7.1% (14)) | too few rows |
| deep_safe | South Loop Shuttle | 79 | (0.0% / 33.3% (18)) | (18.2% / 20.0% (15)) | (0.0% / 29.4% (17)) | (0.0% / 33.3% (15)) | (25.0% / 14.3% (14)) | too few rows |

### collection:no_passio_time:5716 (medium, open)

South Loop Shuttle; scope: stops=9593;note=all days 26.5% (all lines 11.9%), last 14 days 40.0% (all lines 16.0%), 61 rows on 8 days (not applied: note=all days 26.5% (all lines 11.9%), last 14 days 40.0% (all lines 16.0%), 61 rows on 8 days); 39 samples. Flag: share of the line's non-gps arrival rows with no Passio prediction at any lead 1 to 30 min (predictions.csv, the same bus and stop within 60 s), since Oct 12 noon (percent; all collected days) 26.522 (all lines 11.859).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 39 | (66.7% / 25.0% (4)) | (28.6% / 0.0% (8)) | (0.0% / 0.0% (10)) | (50.0% / 22.2% (9)) | (71.4% / 12.5% (8)) | reference |
| deep_q15 | South Loop Shuttle | 39 | (33.3% / 50.0% (4)) | (28.6% / 0.0% (8)) | (0.0% / 0.0% (10)) | (33.3% / 0.0% (9)) | (0.0% / 0.0% (8)) | too few rows |
| deep_safe | South Loop Shuttle | 39 | (66.7% / 25.0% (4)) | (57.1% / 12.5% (8)) | (0.0% / 0.0% (10)) | (16.7% / 11.1% (9)) | (16.7% / 0.0% (8)) | too few rows |

### transition:off_route_drive:5716 (medium, open)

South Loop Shuttle; scope: vehicles=4538;hours=22-2;note=before Nov 6 9.724, from Nov 6 10.39 (2 episodes), top spot Operator garage (7 of 19) (not applied: note=before Nov 6 9.724, from Nov 6 10.39 (2 episodes), top spot Operator garage (7 of 19)); 0 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 9.864 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 0 |  |  |  |  |  | no rows |
| deep_q15 | South Loop Shuttle | 0 |  |  |  |  |  | no rows |
| deep_safe | South Loop Shuttle | 0 |  |  |  |  |  | no rows |

### display:planner_recommends_leaving_bus:5716 (medium, open)

South Loop Shuttle; scope: hours=00-01|18-24;vehicles=4324|4327;note=after the rules shipped (2026-11-06 to 2026-11-10): 1.6 vs all lines 5.7, 3 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 1.6 vs all lines 5.7, 3 events); 31 samples. Flag: percent of the planner's live bus legs (sampled stop pairs every 5 min, core/planner.js plan()) whose bus never boarded on the line or logged no arrival near the rider's stop (left the line first) 14.5 (all lines 7.1).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 31 | (0.0% / 62.5% (8)) | (0.0% / 50.0% (6)) | (0.0% / 50.0% (6)) | (0.0% / 16.7% (6)) | (50.0% / 0.0% (5)) | reference |
| deep_q15 | South Loop Shuttle | 31 | (0.0% / 62.5% (8)) | (0.0% / 50.0% (6)) | (0.0% / 50.0% (6)) | (0.0% / 16.7% (6)) | (0.0% / 0.0% (5)) | too few rows |
| deep_safe | South Loop Shuttle | 31 | (0.0% / 62.5% (8)) | (0.0% / 50.0% (6)) | (0.0% / 50.0% (6)) | (0.0% / 16.7% (6)) | (33.3% / 0.0% (5)) | too few rows |

### collection:listed_time_no_bus:5702 (low, watch)

Apostolic; scope: hours=5-6;days=weekday;note=all days 6.1% (all lines 7.8%), last 14 days 10.3% (all lines 7.7%), 33 empty bins on 10 days (last 14 days) (not applied: note=all days 6.1% (all lines 7.8%), last 14 days 10.3% (all lines 7.7%), 33 empty bins on 10 days (last 14 days)); 1,777 samples. Flag: share of the line's listed 10-min bins with no bus of the line reporting or logged, while the collector polled and the feed had other buses (percent; last 14 service days) 10.312 (all lines 7.737).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic | 1,777 | 31.8% / 20.8% (504) | 22.2% / 3.6% (364) | 19.9% / 1.6% (367) | 39.6% / 0.2% (417) | 55.6% / 0.0% (125) | reference |
| deep_q15 | Apostolic | 1,777 | 33.5% / 25.0% (504) | 24.9% / 22.8% (364) | 29.2% / 19.1% (367) | 42.4% / 8.2% (417) | 32.8% / 0.0% (125) | loses: too late 25.0% vs Passio 20.8% at 0-10 min; too late 22.8% vs Passio 3.6% at 10-15 min; too late 19.1% vs Passio 1.6% at 15-20 min; too late 8.2% vs Passio 0.2% at 20-30 min; band B 32.8% vs Passio 55.6% at 30-45 min |
| deep_safe | Apostolic | 1,777 | 30.3% / 20.6% (504) | 24.2% / 19.8% (364) | 32.0% / 17.4% (367) | 42.6% / 12.0% (417) | 45.5% / 1.6% (125) | loses: too late 19.8% vs Passio 3.6% at 10-15 min; too late 17.4% vs Passio 1.6% at 15-20 min; too late 12.0% vs Passio 0.2% at 20-30 min; band B 45.5% vs Passio 55.6% at 30-45 min; too late 1.6% vs Passio 0.0% at 30-45 min |

### collection:report_gaps:6126 (low, watch)

Apostolic/Drexel; scope: days=weekday;vehicles=4322;note=all days 2.6% (all lines 1.8%), last 14 days 1.3% (all lines 1.4%), 238 gaps on 24 days (not applied: note=all days 2.6% (all lines 1.8%), last 14 days 1.3% (all lines 1.4%), 238 gaps on 24 days); 525 samples. Flag: share of the line's labeled bus time inside report gaps over 2 min while the bus drove on (200 m or more) and the feed had other buses (percent; all collected days) 2.600 (all lines 1.838).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Apostolic/Drexel | 525 | 13.4% / 35.0% (200) | 4.6% / 21.2% (151) | 3.2% / 12.5% (88) | 17.1% / 1.6% (63) | (7.1% / 0.0% (23)) | reference |
| deep_q15 | Apostolic/Drexel | 525 | 20.5% / 28.5% (200) | 15.9% / 13.9% (151) | 18.7% / 9.1% (88) | 15.7% / 1.6% (63) | (5.3% / 0.0% (23)) | holds |
| deep_safe | Apostolic/Drexel | 525 | 22.0% / 17.5% (200) | 14.7% / 9.3% (151) | 14.9% / 8.0% (88) | 15.7% / 1.6% (63) | (5.3% / 0.0% (23)) | holds |

### display:false_hide_idle_serving_bus:1078 (low, watch)

Central; scope: hours=20-22;stops=8579;note=after the rules shipped (2026-11-06 to 2026-11-10): None vs all lines 37.0, 0 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): None vs all lines 37.0, 0 events); 347 samples. Flag: percent of minutes core/idle.js hid a still bus that then logged an arrival on the line within 15 min 36.3 (all lines 23.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 347 | 1.8% / 3.6% (110) | 0.0% / 1.9% (104) | 1.3% / 2.4% (83) | 0.0% / 0.0% (46) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | Central | 347 | 11.8% / 3.6% (110) | 19.6% / 22.1% (104) | 20.3% / 8.4% (83) | 16.7% / 0.0% (46) | (0.0% / 0.0% (4)) | loses: too late 22.1% vs Passio 1.9% at 10-15 min; too late 8.4% vs Passio 2.4% at 15-20 min |
| deep_safe | Central | 347 | 10.0% / 0.9% (110) | 23.8% / 17.3% (104) | 19.2% / 10.8% (83) | 14.3% / 0.0% (46) | (0.0% / 0.0% (4)) | loses: too late 17.3% vs Passio 1.9% at 10-15 min; too late 10.8% vs Passio 2.4% at 15-20 min |

### collection:report_gaps:1078 (low, watch)

Central; scope: hours=16-20;days=weekday;vehicles=4322;note=all days 2.2% (all lines 1.8%), last 14 days 2.1% (all lines 1.4%), 56 gaps on 14 days (last 14 days) (not applied: note=all days 2.2% (all lines 1.8%), last 14 days 2.1% (all lines 1.4%), 56 gaps on 14 days (last 14 days)); 470 samples. Flag: share of the line's labeled bus time inside report gaps over 2 min while the bus drove on (200 m or more) and the feed had other buses (percent; last 14 service days) 2.098 (all lines 1.440).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Central | 470 | 7.2% / 70.1% (134) | 14.5% / 22.3% (94) | 4.9% / 6.4% (94) | 19.8% / 8.3% (108) | 3.2% / 0.0% (40) | reference |
| deep_q15 | Central | 470 | 23.8% / 33.6% (134) | 13.5% / 18.1% (94) | 7.1% / 9.6% (94) | 21.6% / 10.2% (108) | 0.0% / 0.0% (40) | loses: too late 9.6% vs Passio 6.4% at 15-20 min; too late 10.2% vs Passio 8.3% at 20-30 min; band B 0.0% vs Passio 3.2% at 30-45 min |
| deep_safe | Central | 470 | 20.2% / 32.1% (134) | 10.2% / 17.0% (94) | 7.1% / 9.6% (94) | 22.5% / 11.1% (108) | 0.0% / 0.0% (40) | loses: band B 10.2% vs Passio 14.5% at 10-15 min; too late 9.6% vs Passio 6.4% at 15-20 min; too late 11.1% vs Passio 8.3% at 20-30 min; band B 0.0% vs Passio 3.2% at 30-45 min |

### display:ghost_bus_on_map:5704 (low, watch)

Downtown Campus Connector; scope: note=after the rules shipped (2026-11-06 to 2026-11-10): 3.0 vs all lines 1.9, 387 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 3.0 vs all lines 1.9, 387 events); 26,852 samples. Flag: percent of map-badge minutes from a bus that logged no arrival on its line within 20 min before or after 3.9 (all lines 2.3).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 26,852 | 6.5% / 37.4% (4,831) | 10.3% / 26.8% (5,289) | 12.1% / 20.0% (5,524) | 12.4% / 6.2% (5,656) | 5.7% / 2.3% (5,552) | reference |
| deep_q15 | Downtown Campus Connector | 26,852 | 21.5% / 14.1% (4,831) | 16.0% / 12.2% (5,289) | 13.8% / 9.8% (5,524) | 15.5% / 5.0% (5,656) | 8.7% / 1.0% (5,552) | holds |
| deep_safe | Downtown Campus Connector | 26,852 | 19.0% / 12.4% (4,831) | 15.8% / 11.5% (5,289) | 13.2% / 10.0% (5,524) | 15.4% / 6.3% (5,656) | 10.6% / 2.4% (5,552) | holds |

### collection:listed_time_no_bus:5704 (low, watch)

Downtown Campus Connector; scope: hours=22-24;days=weekday;note=all days 9.9% (all lines 7.8%), last 14 days 10.6% (all lines 7.7%), 240 empty bins on 23 days (not applied: note=all days 9.9% (all lines 7.8%), last 14 days 10.6% (all lines 7.7%), 240 empty bins on 23 days); 36 samples. Flag: share of the line's listed 10-min bins with no bus of the line reporting or logged, while the collector polled and the feed had other buses (percent; all collected days) 9.856 (all lines 7.770).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Downtown Campus Connector | 36 | (15.4% / 33.3% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | reference |
| deep_q15 | Downtown Campus Connector | 36 | (14.3% / 4.2% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | too few rows |
| deep_safe | Downtown Campus Connector | 36 | (7.1% / 0.0% (24)) | (0.0% / 0.0% (8)) | (0.0% / 0.0% (4)) |  |  | too few rows |

### display:ghost_bus_on_map:5701 (low, watch)

Drexel; scope: hours=09-11;vehicles=4324;note=2026-10-10 to 2026-11-10: 0.5 vs all lines 2.3 (not applied: note=2026-10-10 to 2026-11-10: 0.5 vs all lines 2.3); 146 samples. Flag: percent of map-badge minutes from a bus that logged no arrival on its line within 20 min before or after 3.0 (all lines 1.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 146 | 15.4% / 47.3% (74) | 33.3% / 25.8% (31) | 29.4% / 21.2% (33) | (50.0% / 0.0% (7)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | Drexel | 146 | 19.2% / 43.2% (74) | 19.0% / 32.3% (31) | 13.6% / 27.3% (33) | (50.0% / 0.0% (7)) | (0.0% / 0.0% (1)) | loses: band B 19.0% vs Passio 33.3% at 10-15 min; too late 32.3% vs Passio 25.8% at 10-15 min; band B 13.6% vs Passio 29.4% at 15-20 min; too late 27.3% vs Passio 21.2% at 15-20 min |
| deep_safe | Drexel | 146 | 16.9% / 44.6% (74) | 22.2% / 29.0% (31) | 14.3% / 27.3% (33) | (50.0% / 0.0% (7)) | (0.0% / 0.0% (1)) | loses: band B 22.2% vs Passio 33.3% at 10-15 min; too late 29.0% vs Passio 25.8% at 10-15 min; band B 14.3% vs Passio 29.4% at 15-20 min; too late 27.3% vs Passio 21.2% at 15-20 min |

### prediction_miss:large_late_miss:5701 (low, watch)

Drexel; scope: lead=5-45;stops=8611;note=last 14 days 62.9%, before them 49.4% (worse) (not applied: note=last 14 days 62.9%, before them 49.4% (worse)); 1,028 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.6287 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 1,028 | 0.0% / 0.5% (192) | 0.0% / 0.3% (369) | 0.0% / 0.0% (299) | 0.0% / 0.0% (78) | 0.0% / 0.0% (90) | reference |
| deep_q15 | Drexel | 1,028 | 1.6% / 1.0% (192) | 0.0% / 0.3% (369) | 0.0% / 0.0% (299) | 2.3% / 0.0% (78) | 0.0% / 0.0% (90) | holds |
| deep_safe | Drexel | 1,028 | 0.0% / 0.5% (192) | 0.0% / 0.3% (369) | 0.0% / 0.0% (299) | 0.0% / 0.0% (78) | 0.0% / 0.0% (90) | holds |

### prediction_miss:other_trip_times:5701 (low, watch)

Drexel; scope: stops=8609;lead=0-10;note=stop positions 6, 19 of 50 times the bus came later than shown (not applied: note=stop positions 6, 19 of 50 times the bus came later than shown); 345 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.4000 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 345 | 40.7% / 19.4% (345) |  |  |  |  | reference |
| deep_q15 | Drexel | 345 | 46.6% / 30.7% (345) |  |  |  |  | loses: too late 30.7% vs Passio 19.4% at 0-10 min |
| deep_safe | Drexel | 345 | 48.5% / 22.3% (345) |  |  |  |  | loses: too late 22.3% vs Passio 19.4% at 0-10 min |

### transition:staying_bus_late_after_drop:5701 (low, watch)

Drexel; scope: hours=9-10;days=weekday;note=staying bus 8.8 min vs 5.2 min at other times, 44 times from 19 drops, late by 3 min or more 88.6 vs 45.1 percent, top spot Midway Plaisance & Cottage Grove (1 of 4) (not applied: note=staying bus 8.8 min vs 5.2 min at other times, 44 times from 19 drops, late by 3 min or more 88.6 vs 45.1 percent, top spot Midway Plaisance & Cottage Grove (1 of 4)); 965 samples. Flag: mean absolute error of the staying bus's Passio times 10 to 20 min ahead in the 45 min after a 2-to-1 drop, divided by the line's at other times 1.688 (all lines 0.956).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 965 | 24.4% / 21.8% (496) | 18.8% / 12.9% (194) | 13.3% / 11.3% (194) | 18.8% / 0.0% (68) | (0.0% / 0.0% (13)) | reference |
| deep_q15 | Drexel | 965 | 27.8% / 24.4% (496) | 15.2% / 14.4% (194) | 11.3% / 11.9% (194) | 22.2% / 1.5% (68) | (0.0% / 0.0% (13)) | loses: too late 24.4% vs Passio 21.8% at 0-10 min; band B 15.2% vs Passio 18.8% at 10-15 min; too late 14.4% vs Passio 12.9% at 10-15 min; band B 11.3% vs Passio 13.3% at 15-20 min; too late 1.5% vs Passio 0.0% at 20-30 min |
| deep_safe | Drexel | 965 | 28.1% / 21.6% (496) | 14.2% / 14.4% (194) | 10.0% / 11.3% (194) | 14.7% / 2.9% (68) | (0.0% / 0.0% (13)) | loses: band B 14.2% vs Passio 18.8% at 10-15 min; too late 14.4% vs Passio 12.9% at 10-15 min; band B 10.0% vs Passio 13.3% at 15-20 min; band B 14.7% vs Passio 18.8% at 20-30 min; too late 2.9% vs Passio 0.0% at 20-30 min |

### transition:unscheduled_leave:5701 (low, watch)

Drexel; scope: hours=9-10;days=weekday;note=before Nov 6 85.0, from Nov 6 100.0 (3 episodes), top spot Burton-Judson Courts (NE Corner) (6 of 20) (not applied: note=before Nov 6 85.0, from Nov 6 100.0 (3 episodes), top spot Burton-Judson Courts (NE Corner) (6 of 20)); 965 samples. Flag: lasting leaves the timetable does not have that leave the line below its listed bus count for 15 min, per 100 lasting leaves 86.957 (all lines 51.913).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Drexel | 965 | 24.4% / 21.8% (496) | 18.8% / 12.9% (194) | 13.3% / 11.3% (194) | 18.8% / 0.0% (68) | (0.0% / 0.0% (13)) | reference |
| deep_q15 | Drexel | 965 | 27.8% / 24.4% (496) | 15.2% / 14.4% (194) | 11.3% / 11.9% (194) | 22.2% / 1.5% (68) | (0.0% / 0.0% (13)) | loses: too late 24.4% vs Passio 21.8% at 0-10 min; band B 15.2% vs Passio 18.8% at 10-15 min; too late 14.4% vs Passio 12.9% at 10-15 min; band B 11.3% vs Passio 13.3% at 15-20 min; too late 1.5% vs Passio 0.0% at 20-30 min |
| deep_safe | Drexel | 965 | 28.1% / 21.6% (496) | 14.2% / 14.4% (194) | 10.0% / 11.3% (194) | 14.7% / 2.9% (68) | (0.0% / 0.0% (13)) | loses: band B 14.2% vs Passio 18.8% at 10-15 min; too late 14.4% vs Passio 12.9% at 10-15 min; band B 10.0% vs Passio 13.3% at 15-20 min; band B 14.7% vs Passio 18.8% at 20-30 min; too late 2.9% vs Passio 0.0% at 20-30 min |

### collection:report_gaps:1077 (low, watch)

East; scope: hours=16-19|20-21;vehicles=4322;note=all days 2.4% (all lines 1.8%), last 14 days 2.0% (all lines 1.4%), 108 gaps on 33 days (not applied: note=all days 2.4% (all lines 1.8%), last 14 days 2.0% (all lines 1.4%), 108 gaps on 33 days); 727 samples. Flag: share of the line's labeled bus time inside report gaps over 2 min while the bus drove on (200 m or more) and the feed had other buses (percent; all collected days) 2.390 (all lines 1.838).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 727 | 11.1% / 60.1% (193) | 8.3% / 18.0% (178) | 7.9% / 7.9% (164) | 22.9% / 4.9% (144) | 10.8% / 0.0% (48) | reference |
| deep_q15 | East | 727 | 26.4% / 24.9% (193) | 15.9% / 13.5% (178) | 14.3% / 14.6% (164) | 25.2% / 10.4% (144) | 11.1% / 0.0% (48) | loses: too late 14.6% vs Passio 7.9% at 15-20 min; too late 10.4% vs Passio 4.9% at 20-30 min |
| deep_safe | East | 727 | 30.6% / 15.5% (193) | 16.0% / 10.7% (178) | 12.3% / 14.0% (164) | 25.0% / 13.2% (144) | 13.6% / 0.0% (48) | loses: too late 14.0% vs Passio 7.9% at 15-20 min; too late 13.2% vs Passio 4.9% at 20-30 min |

### collection:service_under_other_label:1077 (low, watch)

East; scope: hours=17-20;vehicles=12643|4318;note=all days 3.1% (all lines 1.6%), last 14 days 1.6% (all lines 1.4%), 8 episodes on 33 days, labels used South, North, 53rd Street Express (not applied: note=all days 3.1% (all lines 1.6%), last 14 days 1.6% (all lines 1.4%), 8 episodes on 33 days, labels used South, North, 53rd Street Express); 187 samples. Flag: bus time this line's route was driven by a bus labeled with another line (the same test), as a share of the line's own labeled bus time (percent; all collected days) 3.105 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | East | 187 | 7.4% / 73.2% (56) | 10.5% / 36.7% (49) | 6.5% / 18.6% (43) | 17.9% / 31.4% (35) | (0.0% / 0.0% (4)) | reference |
| deep_q15 | East | 187 | 33.9% / 37.5% (56) | 20.8% / 24.5% (49) | 17.1% / 14.0% (43) | 27.6% / 25.7% (35) | (0.0% / 0.0% (4)) | holds |
| deep_safe | East | 187 | 30.4% / 30.4% (56) | 18.8% / 18.4% (49) | 11.1% / 16.3% (43) | 24.1% / 25.7% (35) | (0.0% / 0.0% (4)) | holds |

### prediction_miss:worse_near_transitions:5700 (low, watch)

Friend Center/Metra; scope: lead=5-30;note=transitions = data/labeled/transitions/transitions.csv (E29) (not applied: note=transitions = data/labeled/transitions/transitions.csv (E29)); 17,994 samples. Flag: large-miss rate (goal leads) within 30 min of a change in the line's bus count divided by the rate otherwise on the same line, all days 1.1971 (all lines 1.1718).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 17,994 | 22.0% / 26.7% (2,825) | 19.8% / 27.5% (5,175) | 21.2% / 26.6% (5,046) | 37.5% / 24.7% (4,948) |  | reference |
| deep_q15 | Friend Center/Metra | 17,994 | 30.3% / 24.2% (2,825) | 22.6% / 20.2% (5,175) | 22.6% / 17.3% (5,046) | 40.6% / 14.2% (4,948) |  | holds |
| deep_safe | Friend Center/Metra | 17,994 | 27.5% / 18.7% (2,825) | 20.9% / 19.0% (5,175) | 20.8% / 17.2% (5,046) | 39.8% / 17.6% (4,948) |  | holds |

### prediction_miss:worse_when_behind:5700 (low, watch)

Friend Center/Metra; scope: lead=5-30;note=delay_s > 600 in the forecast table (not applied: note=delay_s > 600 in the forecast table); 17,994 samples. Flag: large-miss rate (goal leads) while the bus ran more than 10 min behind the timetable divided by the rate otherwise on the same line, all days 1.2317 (all lines 1.2148).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 17,994 | 22.0% / 26.7% (2,825) | 19.8% / 27.5% (5,175) | 21.2% / 26.6% (5,046) | 37.5% / 24.7% (4,948) |  | reference |
| deep_q15 | Friend Center/Metra | 17,994 | 30.3% / 24.2% (2,825) | 22.6% / 20.2% (5,175) | 22.6% / 17.3% (5,046) | 40.6% / 14.2% (4,948) |  | holds |
| deep_safe | Friend Center/Metra | 17,994 | 27.5% / 18.7% (2,825) | 20.9% / 19.0% (5,175) | 20.8% / 17.2% (5,046) | 39.8% / 17.6% (4,948) |  | holds |

### collection:wrong_line_label:5700 (low, watch)

Friend Center/Metra; scope: hours=18-21;days=weekday;vehicles=4325|4313;note=all days 2.5% (all lines 1.6%), last 14 days 3.2% (all lines 1.4%), 7 episodes on 23 days, lines driven Apostolic/Drexel, 155 rows filed under this line meanwhile (not applied: note=all days 2.5% (all lines 1.6%), last 14 days 3.2% (all lines 1.4%), 7 episodes on 23 days, lines driven Apostolic/Drexel, 155 rows filed under this line meanwhile); 231 samples. Flag: share of the line's labeled bus time a bus spent driving another line's route (DC-024's test all day: 10-min bins with under 30% of the moving reports on the label's line and 85% or more on one other, 30 min or more) (percent; all collected days) 2.518 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Friend Center/Metra | 231 | 2.9% / 49.2% (61) | 6.7% / 68.0% (50) | 16.7% / 40.7% (54) | 39.3% / 35.1% (37) | (28.6% / 6.9% (29)) | reference |
| deep_q15 | Friend Center/Metra | 231 | 7.5% / 52.5% (61) | 9.3% / 66.0% (50) | 13.2% / 40.7% (54) | 16.7% / 8.1% (37) | (0.0% / 0.0% (29)) | loses: too late 52.5% vs Passio 49.2% at 0-10 min; band B 13.2% vs Passio 16.7% at 15-20 min; band B 16.7% vs Passio 39.3% at 20-30 min |
| deep_safe | Friend Center/Metra | 231 | 10.9% / 47.5% (61) | 7.3% / 62.0% (50) | 13.2% / 40.7% (54) | 19.4% / 8.1% (37) | (4.8% / 0.0% (29)) | loses: band B 13.2% vs Passio 16.7% at 15-20 min; band B 19.4% vs Passio 39.3% at 20-30 min |

### display:false_hide_gone_serving_bus:5703 (low, watch)

Midway Metra; scope: hours=10-11|18-20;vehicles=12646|12648;stops=8655;note=after the rules shipped (2026-11-06 to 2026-11-10): 65.4 vs all lines 9.9, 17 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 65.4 vs all lines 9.9, 17 events); 28 samples. Flag: percent of minutes core/transition.js GONE dropped a bus's times (no report for 15 min) and the bus then logged an arrival on the line within 15 min 48.0 (all lines 16.3).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 28 | (30.0% / 10.0% (10)) | (37.5% / 0.0% (8)) | (37.5% / 0.0% (8)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | Midway Metra | 28 | (40.0% / 40.0% (10)) | (37.5% / 0.0% (8)) | (37.5% / 0.0% (8)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | too few rows |
| deep_safe | Midway Metra | 28 | (50.0% / 30.0% (10)) | (37.5% / 0.0% (8)) | (12.5% / 12.5% (8)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | too few rows |

### prediction_miss:large_late_miss:5703 (low, watch)

Midway Metra; scope: lead=10-45;note=last 14 days 63.4%, before them 69.9% (same) (not applied: note=last 14 days 63.4%, before them 69.9% (same)); 12,917 samples. Flag: share of Passio's times 5 to 30 min ahead that the bus came later than by more than the large-miss threshold (2 min at 5 to 15 min ahead, 4 at 20, 5 at 30), last 14 service days 0.6341 (all lines 0.5529).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 12,917 |  | 10.4% / 7.3% (5,872) | 9.2% / 5.0% (4,680) | 7.5% / 1.4% (1,762) | 4.3% / 0.8% (603) | reference |
| deep_q15 | Midway Metra | 12,917 |  | 18.7% / 13.5% (5,872) | 18.8% / 7.8% (4,680) | 7.6% / 0.5% (1,762) | 0.3% / 0.0% (603) | loses: too late 13.5% vs Passio 7.3% at 10-15 min; too late 7.8% vs Passio 5.0% at 15-20 min; band B 0.3% vs Passio 4.3% at 30-45 min |
| deep_safe | Midway Metra | 12,917 |  | 16.3% / 11.3% (5,872) | 17.9% / 7.6% (4,680) | 6.9% / 0.5% (1,762) | 0.0% / 0.2% (603) | loses: too late 11.3% vs Passio 7.3% at 10-15 min; too late 7.6% vs Passio 5.0% at 15-20 min; band B 0.0% vs Passio 4.3% at 30-45 min |

### transition:service_start_late:5703 (low, watch)

Midway Metra; scope: hours=15-16;days=weekday;note=before Nov 6 26.316, from Nov 6 33.333 (2 episodes) (not applied: note=before Nov 6 26.316, from Nov 6 33.333 (2 episodes)); 1,216 samples. Flag: listed spans whose first bus came more than 15 min after the listed start, per 100 spans 27.273 (all lines 16.894).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Midway Metra | 1,216 | 15.5% / 62.0% (395) | 26.5% / 11.9% (344) | 23.3% / 3.8% (317) | 56.2% / 0.8% (123) | 33.3% / 8.1% (37) | reference |
| deep_q15 | Midway Metra | 1,216 | 28.0% / 49.9% (395) | 19.6% / 19.8% (344) | 29.1% / 12.0% (317) | 28.2% / 0.8% (123) | 4.2% / 0.0% (37) | loses: band B 19.6% vs Passio 26.5% at 10-15 min; too late 19.8% vs Passio 11.9% at 10-15 min; too late 12.0% vs Passio 3.8% at 15-20 min; band B 28.2% vs Passio 56.2% at 20-30 min; band B 4.2% vs Passio 33.3% at 30-45 min |
| deep_safe | Midway Metra | 1,216 | 29.5% / 40.8% (395) | 19.0% / 16.6% (344) | 27.5% / 12.3% (317) | 27.3% / 1.6% (123) | 0.0% / 2.7% (37) | loses: band B 19.0% vs Passio 26.5% at 10-15 min; too late 16.6% vs Passio 11.9% at 10-15 min; too late 12.3% vs Passio 3.8% at 15-20 min; band B 27.3% vs Passio 56.2% at 20-30 min; band B 0.0% vs Passio 33.3% at 30-45 min |

### display:false_hide_idle_serving_bus:1075 (low, watch)

North; scope: hours=18-19|23-24;vehicles=4313|4317;stops=8579;note=after the rules shipped (2026-11-06 to 2026-11-10): 69.4 vs all lines 37.0, 43 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 69.4 vs all lines 37.0, 43 events); 130 samples. Flag: percent of minutes core/idle.js hid a still bus that then logged an arrival on the line within 15 min 61.6 (all lines 23.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | North | 130 | 5.6% / 8.1% (37) | 6.2% / 25.0% (36) | 3.6% / 12.9% (31) | (13.0% / 12.0% (25)) | (0.0% / 0.0% (1)) | reference |
| deep_q15 | North | 130 | 8.1% / 10.8% (37) | 14.3% / 22.2% (36) | 6.7% / 9.7% (31) | (25.0% / 0.0% (25)) | (0.0% / 0.0% (1)) | loses: too late 10.8% vs Passio 8.1% at 0-10 min |
| deep_safe | North | 130 | 2.7% / 10.8% (37) | 17.1% / 16.7% (36) | 20.0% / 0.0% (31) | (16.7% / 4.0% (25)) | (0.0% / 0.0% (1)) | loses: band B 2.7% vs Passio 5.6% at 0-10 min; too late 10.8% vs Passio 8.1% at 0-10 min |

### display:false_hide_gone_serving_bus:5699 (low, watch)

Red Line/Arts Block; scope: hours=15-18|21-22;vehicles=12648|4319;note=2026-10-10 to 2026-11-10: 8.9 vs all lines 16.3 (not applied: note=2026-10-10 to 2026-11-10: 8.9 vs all lines 16.3); 1,388 samples. Flag: percent of minutes core/transition.js GONE dropped a bus's times (no report for 15 min) and the bus then logged an arrival on the line within 15 min 23.6 (all lines 9.9).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 1,388 | 4.3% / 19.5% (405) | 4.3% / 11.2% (348) | 4.5% / 11.9% (312) | 6.7% / 9.3% (269) | 0.0% / 3.7% (54) | reference |
| deep_q15 | Red Line/Arts Block | 1,388 | 26.5% / 19.8% (405) | 12.3% / 6.0% (348) | 4.9% / 8.7% (312) | 9.7% / 3.7% (269) | 0.0% / 0.0% (54) | holds |
| deep_safe | Red Line/Arts Block | 1,388 | 26.6% / 11.9% (405) | 9.1% / 4.3% (348) | 4.6% / 8.3% (312) | 8.2% / 4.1% (269) | 0.0% / 0.0% (54) | holds |

### prediction_miss:first_stop_next_trip_times:5699 (low, watch)

Red Line/Arts Block; scope: stops=67599|8650|67600;lead=0-10;note=stop positions 1 2 3, 112 of 246 times the bus came later than shown (not applied: note=stop positions 1 2 3, 112 of 246 times the bus came later than shown); 2,109 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.5325 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 2,109 | 11.0% / 54.1% (2,109) |  |  |  |  | reference |
| deep_q15 | Red Line/Arts Block | 2,109 | 30.8% / 36.3% (2,109) |  |  |  |  | holds |
| deep_safe | Red Line/Arts Block | 2,109 | 32.5% / 27.2% (2,109) |  |  |  |  | holds |

### collection:row_time_off_gps:5699 (low, watch)

Red Line/Arts Block; scope: stops=69624;days=weekday;note=all days 2.3% (all lines 0.54%), last 14 days 2.4% (all lines 0.56%), 295 visits on 23 days (not applied: note=all days 2.3% (all lines 0.54%), last 14 days 2.4% (all lines 0.56%), 295 visits on 23 days); 2,259 samples. Flag: share of the logged stop visits whose row is more than 2 min from the GPS track's pass of the stop (percent; all collected days) 2.314 (all lines 0.542).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 2,259 | 0.0% / 1.3% (708) | 1.7% / 2.6% (660) | 2.8% / 3.2% (503) | 6.0% / 1.6% (367) | (0.0% / 0.0% (21)) | reference |
| deep_q15 | Red Line/Arts Block | 2,259 | 31.2% / 17.4% (708) | 10.9% / 8.5% (660) | 7.4% / 6.4% (503) | 8.6% / 1.1% (367) | (0.0% / 0.0% (21)) | loses: too late 17.4% vs Passio 1.3% at 0-10 min; too late 8.5% vs Passio 2.6% at 10-15 min; too late 6.4% vs Passio 3.2% at 15-20 min |
| deep_safe | Red Line/Arts Block | 2,259 | 27.6% / 10.9% (708) | 7.7% / 6.7% (660) | 6.5% / 4.8% (503) | 6.9% / 1.1% (367) | (0.0% / 0.0% (21)) | loses: too late 10.9% vs Passio 1.3% at 0-10 min; too late 6.7% vs Passio 2.6% at 10-15 min; too late 4.8% vs Passio 3.2% at 15-20 min |

### collection:wrong_line_label:5699 (low, watch)

Red Line/Arts Block; scope: hours=15-17|20-22;days=weekday;vehicles=4331|12648;note=all days 2.3% (all lines 1.6%), last 14 days 1.7% (all lines 1.4%), 18 episodes on 26 days, lines driven Apostolic/Drexel, Friend Center/Metra, Downtown Campus Connector, 5 rows filed under this line meanwhile (not applied: note=all days 2.3% (all lines 1.6%), last 14 days 1.7% (all lines 1.4%), 18 episodes on 26 days, lines driven Apostolic/Drexel, Friend Center/Metra, Downtown Campus Connector, 5 rows filed under this line meanwhile); 1,326 samples. Flag: share of the line's labeled bus time a bus spent driving another line's route (DC-024's test all day: 10-min bins with under 30% of the moving reports on the label's line and 85% or more on one other, 30 min or more) (percent; all collected days) 2.337 (all lines 1.597).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 1,326 | 7.8% / 20.3% (390) | 5.3% / 8.1% (346) | 4.9% / 9.2% (306) | 6.5% / 7.9% (252) | 0.0% / 6.2% (32) | reference |
| deep_q15 | Red Line/Arts Block | 1,326 | 26.7% / 20.5% (390) | 13.7% / 5.5% (346) | 6.4% / 4.6% (306) | 7.2% / 2.8% (252) | 0.0% / 0.0% (32) | holds |
| deep_safe | Red Line/Arts Block | 1,326 | 25.8% / 12.3% (390) | 8.7% / 4.3% (346) | 4.1% / 4.9% (306) | 5.6% / 2.8% (252) | 0.0% / 0.0% (32) | loses: band B 4.1% vs Passio 4.9% at 15-20 min; band B 5.6% vs Passio 6.5% at 20-30 min |

### transition:wrong_line_label:5699 (low, watch)

Red Line/Arts Block; scope: hours=15-21;days=weekday;note=before Nov 6 0.517, from Nov 6 0.436 (2 episodes), top spot 59th & Ellis (2 of 17) (not applied: note=before Nov 6 0.517, from Nov 6 0.436 (2 episodes), top spot 59th & Ellis (2 of 17)); 7,827 samples. Flag: bus labeled this line while it drove another line's road for 30 min or more, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 0.506 (all lines 0.301).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Red Line/Arts Block | 7,827 | 7.6% / 22.6% (2,663) | 3.3% / 7.2% (1,980) | 4.7% / 8.0% (1,696) | 8.9% / 6.0% (1,302) | 0.0% / 1.1% (186) | reference |
| deep_q15 | Red Line/Arts Block | 7,827 | 27.9% / 22.3% (2,663) | 12.3% / 7.2% (1,980) | 6.6% / 5.1% (1,696) | 7.1% / 1.8% (1,302) | 0.0% / 0.0% (186) | loses: band B 7.1% vs Passio 8.9% at 20-30 min |
| deep_safe | Red Line/Arts Block | 7,827 | 25.7% / 16.0% (2,663) | 9.0% / 5.6% (1,980) | 5.6% / 5.3% (1,696) | 5.9% / 2.2% (1,302) | 0.0% / 0.0% (186) | loses: band B 5.9% vs Passio 8.9% at 20-30 min |

### display:false_hide_gone_serving_bus:5715 (low, watch)

Regents Express; scope: hours=20-22;vehicles=12648;stops=8643;note=after the rules shipped (2026-11-06 to 2026-11-10): 100.0 vs all lines 9.9, 5 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 100.0 vs all lines 9.9, 5 events); 12 samples. Flag: percent of minutes core/transition.js GONE dropped a bus's times (no report for 15 min) and the bus then logged an arrival on the line within 15 min 89.2 (all lines 16.3).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 12 | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | reference |
| deep_q15 | Regents Express | 12 | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | too few rows |
| deep_safe | Regents Express | 12 | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | too few rows |

### display:false_hide_offroute_serving_bus:5715 (low, watch)

Regents Express; scope: hours=18-19|21-22;vehicles=4322|12648;stops=8643;note=after the rules shipped (2026-11-06 to 2026-11-10): 0.0 vs all lines 24.4, 0 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 0.0 vs all lines 24.4, 0 events); 11 samples. Flag: percent of minutes core/offroute.js hid a bus (and its times) that then logged an arrival on the line within 15 min 37.8 (all lines 19.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 11 | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) |  | reference |
| deep_q15 | Regents Express | 11 | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) |  | too few rows |
| deep_safe | Regents Express | 11 | (0.0% / 0.0% (3)) | (0.0% / 0.0% (3)) | (0.0% / 0.0% (2)) | (0.0% / 0.0% (3)) |  | too few rows |

### collection:no_passio_time:5715 (low, watch)

Regents Express; scope: stops=8643;days=weekday;note=all days 14.2% (all lines 11.9%), last 14 days 20.3% (all lines 16.0%), 68 rows on 10 days (last 14 days) (not applied: note=all days 14.2% (all lines 11.9%), last 14 days 20.3% (all lines 16.0%), 68 rows on 10 days (last 14 days)); 157 samples. Flag: share of the line's non-gps arrival rows with no Passio prediction at any lead 1 to 30 min (predictions.csv, the same bus and stop within 60 s), since Oct 12 noon (percent; last 14 service days) 20.299 (all lines 16.031).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 157 | 3.3% / 2.8% (36) | 0.0% / 5.6% (36) | 3.6% / 2.8% (36) | 0.0% / 3.0% (33) | (33.3% / 0.0% (16)) | reference |
| deep_q15 | Regents Express | 157 | 13.3% / 5.6% (36) | 3.6% / 8.3% (36) | 3.4% / 2.8% (36) | 5.0% / 3.0% (33) | (0.0% / 0.0% (16)) | loses: too late 5.6% vs Passio 2.8% at 0-10 min; too late 8.3% vs Passio 5.6% at 10-15 min |
| deep_safe | Regents Express | 157 | 10.0% / 2.8% (36) | 3.6% / 5.6% (36) | 0.0% / 2.8% (36) | 0.0% / 3.0% (33) | (0.0% / 0.0% (16)) | loses: band B 0.0% vs Passio 3.6% at 15-20 min |

### transition:off_route_drive:5715 (low, watch)

Regents Express; scope: hours=21-22;days=weekday;stops=8661;note=before Nov 6 6.313, from Nov 6 4.243 (2 episodes), top spot Cottage Grove & 63rd (12 of 17) (not applied: note=before Nov 6 6.313, from Nov 6 4.243 (2 episodes), top spot Cottage Grove & 63rd (12 of 17)); 0 samples. Flag: bus more than 250 m from its line and its learned corridor (45 s, 2 reports) inside its listed hours, per 10 bus-hours inside transition windows (30 min around a bus count change, a shift change, a listed start or end, a timetable step) 5.97 (all lines 3.487).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 0 |  |  |  |  |  | no rows |
| deep_q15 | Regents Express | 0 |  |  |  |  |  | no rows |
| deep_safe | Regents Express | 0 |  |  |  |  |  | no rows |

### collection:thin_line_days:5715 (low, watch)

Regents Express; scope: days=weekday;dates=2026-10-20|2026-11-02;note=all days 8.3% (all lines 1.3%), last 14 days 10.0% (all lines 0.65%), 2 thin days on 24 days, rows vs median 2026-10-20 13/30, 2026-11-02 9/40 (not applied: note=all days 8.3% (all lines 1.3%), last 14 days 10.0% (all lines 0.65%), 2 thin days on 24 days, rows vs median 2026-10-20 13/30, 2026-11-02 9/40); 12 samples. Flag: listed service days with under half the line's median rows for that weekday, % of the line's listed days (percent; all collected days) 8.333 (all lines 1.344).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | Regents Express | 12 | (33.3% / 66.7% (6)) | (0.0% / 100.0% (2)) | (0.0% / 100.0% (2)) | (0.0% / 0.0% (1)) | (100.0% / 0.0% (1)) | reference |
| deep_q15 | Regents Express | 12 | (50.0% / 0.0% (6)) | (0.0% / 50.0% (2)) | (0.0% / 50.0% (2)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | too few rows |
| deep_safe | Regents Express | 12 | (33.3% / 0.0% (6)) | (0.0% / 50.0% (2)) | (0.0% / 50.0% (2)) | (0.0% / 0.0% (1)) | (0.0% / 0.0% (1)) | too few rows |

### prediction_miss:first_stop_next_trip_times:1076 (low, watch)

South; scope: stops=8631;lead=0-10;note=stop positions 0 16, 12 of 39 times the bus came later than shown (not applied: note=stop positions 0 16, 12 of 39 times the bus came later than shown); 253 samples. Flag: share of the times a screen showed only under another trip id of the same bus 5 min ahead (no own-trip time) that were large misses (more than 2 min either way), last 14 service days 0.5641 (all lines 0.5822).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 253 | 7.3% / 47.0% (253) |  |  |  |  | reference |
| deep_q15 | South | 253 | 33.2% / 16.2% (253) |  |  |  |  | holds |
| deep_safe | South | 253 | 28.0% / 12.3% (253) |  |  |  |  | holds |

### collection:listed_stops_not_driven:1076 (low, watch)

South; scope: stops=8658|8624;note=8658 59th St & Metra 14 rows (line median 437), closest 222 m, 8624 Stony Island Parking Lot 20 rows (line median 437), closest 334 m, 2 of 16 stops, 33 days (not applied: note=8658 59th St & Metra 14 rows (line median 437), closest 222 m, 8624 Stony Island Parking Lot 20 rows (line median 437), closest 334 m, 2 of 16 stops, 33 days); 262 samples. Flag: share of the line's stops (its route order) that its buses do not come within 120 m of on most days and that get under a quarter of the line's median rows per stop (percent; all collected days) 12.500 (all lines 1.266).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 262 | 31.4% / 41.7% (72) | 7.9% / 6.2% (65) | 9.8% / 3.3% (60) | 22.6% / 3.6% (55) | (0.0% / 0.0% (10)) | reference |
| deep_q15 | South | 262 | 38.9% / 23.6% (72) | 23.1% / 18.5% (65) | 10.7% / 8.3% (60) | 46.2% / 9.1% (55) | (0.0% / 0.0% (10)) | loses: too late 18.5% vs Passio 6.2% at 10-15 min; too late 8.3% vs Passio 3.3% at 15-20 min; too late 9.1% vs Passio 3.6% at 20-30 min |
| deep_safe | South | 262 | 41.7% / 22.2% (72) | 18.8% / 26.2% (65) | 18.2% / 6.7% (60) | 50.0% / 12.7% (55) | (0.0% / 0.0% (10)) | loses: too late 26.2% vs Passio 6.2% at 10-15 min; too late 6.7% vs Passio 3.3% at 15-20 min; too late 12.7% vs Passio 3.6% at 20-30 min |

### transition:unscheduled_leave:1076 (low, watch)

South; scope: hours=21-23;days=weekday;note=before Nov 6 92.857, from Nov 6 100.0 (1 episodes), top spot Midway Plaisance & Cottage Grove (3 of 14) (not applied: note=before Nov 6 92.857, from Nov 6 100.0 (1 episodes), top spot Midway Plaisance & Cottage Grove (3 of 14)); 1,515 samples. Flag: lasting leaves the timetable does not have that leave the line below its listed bus count for 15 min, per 100 lasting leaves 93.333 (all lines 51.913).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South | 1,515 | 17.7% / 42.4% (661) | 17.9% / 22.7% (343) | 18.0% / 7.7% (260) | 40.8% / 6.5% (214) | 36.4% / 0.0% (37) | reference |
| deep_q15 | South | 1,515 | 38.3% / 12.6% (661) | 12.0% / 4.4% (343) | 14.1% / 4.2% (260) | 43.3% / 5.1% (214) | 10.0% / 0.0% (37) | loses: band B 12.0% vs Passio 17.9% at 10-15 min; band B 14.1% vs Passio 18.0% at 15-20 min; band B 10.0% vs Passio 36.4% at 30-45 min |
| deep_safe | South | 1,515 | 31.7% / 9.4% (661) | 14.6% / 3.2% (343) | 12.4% / 3.8% (260) | 42.7% / 5.6% (214) | 9.1% / 0.0% (37) | loses: band B 14.6% vs Passio 17.9% at 10-15 min; band B 12.4% vs Passio 18.0% at 15-20 min; band B 9.1% vs Passio 36.4% at 30-45 min |

### display:false_hide_offroute_serving_bus:5716 (low, watch)

South Loop Shuttle; scope: hours=18-23;vehicles=4538;stops=8621;note=after the rules shipped (2026-11-06 to 2026-11-10): 0.0 vs all lines 24.4, 0 events (not applied: note=after the rules shipped (2026-11-06 to 2026-11-10): 0.0 vs all lines 24.4, 0 events); 2 samples. Flag: percent of minutes core/offroute.js hid a bus (and its times) that then logged an arrival on the line within 15 min 42.7 (all lines 19.6).

| model | line | slice samples | 0-10 min | 10-15 min | 15-20 min | 20-30 min | 30-45 min | verdict vs Passio |
|---|---|---:|---|---|---|---|---|---|
| passio | South Loop Shuttle | 2 |  |  |  | (100.0% / 0.0% (1)) | (100.0% / 0.0% (1)) | reference |
| deep_q15 | South Loop Shuttle | 2 |  |  |  | (0.0% / 0.0% (1)) | (100.0% / 0.0% (1)) | too few rows |
| deep_safe | South Loop Shuttle | 2 |  |  |  | (100.0% / 0.0% (1)) | (100.0% / 0.0% (1)) | too few rows |

