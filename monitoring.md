# monitoring.md: ground-truth collection runbook

For Claude. When the owner says **"run monitoring.md"**: do **Run it** top to bottom, fix what it finds,
then **Report back**. Paths assume the repo at `%USERPROFILE%\Documents\straight-bussing` (Bash: `~/Documents/straight-bussing`);
on any other PC use that clone's folder (see **Run the stopgap on another PC**).

## What is running
- **CI collector** `.github/workflows/collect.yml` on **main** (schedules only run from the default branch;
  it also checks out main's `tools/`). Each run logs 70 min and **starts its own successor 40 min in**
  (`tools/collect_chain.py`; GitHub drops most scheduled runs), so runs overlap by ~30 min. The **:07 / :37**
  cron is only a backstop that restarts the chain. At most 2 collect runs ever run at once (slots a/b).
  A failed dispatch (GitHub's API answering 5xx) is tried up to 10 times, 1, 2, 4, then 5 min apart (DC-023: on
  Nov 5, 2026 three tries in two minutes all failed and nothing collected for 2 hours); `dispatch failed (10/10)` in a
  run's Self-chain line means the API was down for over half an hour: dispatch by hand once it answers.
  A dispatch that went through is then followed until the new run's job starts (state `confirming`, up to 10 min):
  GitHub can accept the call and end the new run without a job (`startup_failure`, or `failure` with no job; it
  stopped the data repo's sync chain for 2 h 35 min on Nov 9 and 5 h 12 min on Nov 11, 2026, DC-027), and such a run
  counts as a failed try and is dispatched again. The data repo's sync chain does the same (it watches the new run for
  6 min). `the run it started never ran` in a Self-chain line = this happened and was handled.
  GitHub can also keep a dispatched run **queued** for over an hour (75 min on Nov 16, 2026: nothing logged 12:02 to
  12:47 PM, DC-028). Since then a run holds (collect_chain.py rule 7): from 65 min on its watcher checks every minute
  whether another collect run is running (any run whose job started: an idle run too), and if none is, the logger keeps
  going past its 70 min until one
  is, at most 90 min more (job limit 185 min). The run summary then says `held N min past the 70 (why)`, with a notice.
  Off switch: repo variable `COLLECT_CHAIN=off`, or Disable workflow. A run's summary says `Self-chain: done:dispatched`. Each run merges its rows with `tools/merge_arrivals.py`
  (drops overlap duplicates) into `data/ground_truth/arrivals.csv` on the orphan **`data`** branch, refreshes
  `web/data/learned.json` there, and re-enables itself (60-day idle rule). Schema and details: `docs/DATA.md`.
  Since 2026-10-12 each run also writes Passio's prediction 1 to 30 min before every arrival and merges it into
  `data/ground_truth/predictions.csv` (`tools/merge_predictions.py`; the arrivals file is unchanged), and keeps every
  prediction update as the artifact `pred-updates-<run>` (90 days) next to `raw-polls-<run>`.
  Since 2026-10-14 each run also polls Passio's **serviceAlerts** (at start, then every 5 min, own thread: never delays
  the arrival loop) and merges one row per alert version into `data/ground_truth/alerts.csv` (`tools/merge_alerts.py`;
  the local fallback does the same); the run summary ends `alerts: N versions, F of P polls failed`, and a
  `Service alerts not collected` warning means the alerts feed failed that run (arrivals unaffected).
- **Daily archive** `.github/workflows/archive.yml` (cron 10:41 UTC, 4:41 AM CST / 5:41 AM CDT, but GitHub fires it 6
  to 13 hours late (5:39 PM on Nov 30, 2026), so yesterday is often archived only in the afternoon; it catches up
  the last 85 days): turns the 90-day artifacts into one file per service day (`pred-updates`, `raw-polls`, the 10%-rule table `eta-<day>.csv.gz`,
  the GTFS zip) on the GitHub Release `data-archive-YYYY-MM`, and merges the day's pass rates into
  `data/eta/summary.csv` on the data branch. Check: Releases page, or `gh release view data-archive-2026-10`. If CI
  was down for a whole day, the local collector's logs (kept 14 days) can fill it in from this PC:
  `python tools/archive_day.py --day YYYY-MM-DD --local --replace --gtfs <google_transit.zip>`.
- **Local fallback** `tools/monitor.py local`: the same pipeline from this PC (30-min overlapping chunks,
  same merge + push to `data`, predictions included: each chunk reloads the last hour of prediction updates from
  `data/monitor/predlog/`; prediction logs and position polls (`data/monitor/raw/`) are kept 14 days for the archive).
  Safe to run next to CI. State lives in `data/monitor/` (git-ignored).
  After a collector code change, restart it (`python tools/monitor.py stop`, then `resume`) so it runs the new code.
- **Only while buses run** (since 2026-10-18, `tools/service_gate.py`; docs/DATA.md "When the collector runs"): a
  collect run's logger stops once no bus has reported for 30 min and no route starts within 45 min (summary
  `logger: N min (stopped early, no bus running: ...)`), and the next run is an **idle run** (run name "Collector idle:
  no buses running"): it logs nothing, reads the feed every 2 min and the alerts every 10 min, and starts a collect run
  when a bus reports, an alert changes or a scheduled start is 45 min away (its summary: `Idle run: N min,
  done:dispatched ...`). Idle runs last up to 5 h 40 min, then hand over to the next one. `status` lists them as
  `idle (no bus)` and prints `idle  no bus running ...` and a `plan` line (collect or idle now, and why); coverage
  counts idle time as covered and shows the collecting share. Weekday nights about 1 to 4:15 AM and weekends until
  3:15 PM are normally idle. Force collecting: `gh workflow run collect.yml -f slot=a -f mode=collect`.
- No rows overnight is normal: no shuttles run, and the collector is idle then, so there are no commits either.
- **Safety nets** (since 2026-11-01, DC-021; docs/DATA.md "Safety nets"): every run self-tests main's collector code first
  (`tools/collector_selftest.py`) and collects with the last good code (git tag `collector-ok`) if main's is broken;
  `tools/check_merge.py` stops a push that would lose rows (the run's files stay as the artifact `unmerged-<run>`);
  `tools/health.py` keeps **one GitHub issue labeled `collector-health`** up to date (it opens for a new problem and
  closes itself when all is clear: check it first, it is the quickest verdict; a data gap stays listed until its day is
  more than 2 days old, because the data check covers the last 2 finished days, so after a gap the issue closes about 2
  days later by itself), and the data repo's sync chain runs
  `health.py watchdog` from outside (an issue in straight-bussing-data when buses run but nothing collects them). Each
  run records its timetable in `data/ground_truth/gtfs_versions.csv`. Repo variable `HEALTH_ISSUES=off` silences the
  issues (annotations stay).

## Run it
1. `cd ~/Documents/straight-bussing && python tools/monitor.py status` (exit 0 HEALTHY, 1 DEGRADED, 2 DOWN), and look
   at the open `collector-health` issues: `gh issue list -l collector-health` here and with `-R blobberus/straight-bussing-data`.
   Then the flagged lines: `python tools/flag_lines.py --check` (exit 0), and for each high flag in `docs/FLAGGED-LINES.md` whether its line's data is complete this time; say so in the Checkups line (`data/labeled/flags/README.md`).
   Then the outside watchdog's chain: `gh run list -R blobberus/straight-bussing-data -w sync.yml -L 20` should show a
   run about every 25 min (`workflow_dispatch`); only `schedule` runs hours apart = its chain stopped and the watchdog
   in it runs that seldom. Nothing else reports this: from Nov 25 to 30, 2026 a sync run GitHub left `queued` blocked
   the chain for 5 days (DC-032; fix-table row).
2. HEALTHY: go to **Report back**. For a full checkup (or before an analysis) also run the whole-database audit:
   `python tools/db_audit.py --mirror <clone of blobberus/straight-bussing-data>` (`git fetch origin data` first; exit 1
   = an error, listed under ERROR; findings this log already explains are listed as notes; `--days` prints the per-day
   table). It reads every file of the data branch and every archive asset, all days (docs/DATA.md "Safety nets").
   Holes between runs: `python tools/monitor.py holes --days 7` (exit 1 = a gap between two logging runs; the
   20 to 50 s hand-overs next to an idle run, while no bus runs, are listed, not counted) reads every run's logging step;
   `status`'s coverage uses job windows (which overlap by the setup and the merge) and ignores gaps under 2 min, so
   it never showed the 49 to 148 s without a logger at seven morning starts (DC-027 item 9).
   Then **every bus line** (owner 2026-11-13, DC-027 item 3 is the form): one row per line of `web/data/routes.json`
   with what is wrong, since when, the numbers and the status (open / fixed / accepted / Passio's side): arrivals
   against the same weekday's median, the stops logged against the line's stop list, minutes of listed service with
   no bus of the line in the feed, Passio's times, buses filed under another line. Build the stop lists from the
   timetable the collector used (`python tools/build_gtfs.py --zip <the data branch's gtfs/gtfs-<version>.zip> --out
   <dir> --patterns <dir>/route_patterns.json`): the committed `web/data` can be older than the timetable (on Nov 13,
   2026 it lacked the two stops added on Oct 26). The audit's line rule flags only a line under half its median, so
   compare each line yourself, and recheck the open per-line rows of the last checkup. Rows of every `source` count as
   logged, `approach` too (since 2026-11-18, DC-030: South's Logan Center, Regents Express's Regents Park Apartments
   get theirs that way, written 10 min after Passio moves on; a day of those two stops with none while the line ran
   is worth a look).
3. DEGRADED / DOWN: for each `[warn]` / `[DOWN]` line, apply the matching row of the fix table.
4. If it is DOWN and not fixed within ~10 min, **take over locally** (below), and tell the owner.
5. Run `status` again.
6. Log it in `docs/DATA-COLLECTION-LOG.md`: one Checkups line (verdict, coverage, rows), and a `DC-NNN` entry for
   every error found (what, impact on the rows, cause, fix or status). Commit it with the fixes, then report.

Git Bash gotcha: it rewrites `rev:path` arguments (`git show origin/data:data/...`); prefix such commands with `MSYS_NO_PATHCONV=1`.

## Fix table
| Status says | Likely cause | Do |
|---|---|---|
| `workflow is disabled_...` | 60-day idle rule or someone disabled it | Ask the owner to open https://github.com/blobberus/straight-bussing/actions/workflows/collect.yml and press **Enable workflow** (or, with a token: `curl -X PUT -H "Authorization: Bearer $GITHUB_TOKEN" https://api.github.com/repos/blobberus/straight-bussing/actions/workflows/collect.yml/enable`). Then dispatch. |
| `no scheduled run has fired yet` / `no run started for ...` | The self-chain stopped (read the last run's **Self-chain** summary line / `::warning::`) and the cron backstop hasn't fired; GitHub delays or drops scheduled runs under load | `python tools/monitor.py dispatch` (uses `GITHUB_TOKEN` or the logged-in `gh` CLI; otherwise it prints the manual steps for the owner). One dispatch restarts the chain. If the chain keeps stopping: `python tools/test_chain.py`, check `vars.COLLECT_CHAIN` is not `off` (`gh variable list`). Check the workflow is on main: `git fetch -q origin && git ls-tree --name-only origin/main .github/workflows/` (must list `collect.yml`). Over 2 h with no run: take over locally, recheck in an hour. |
| a run's Self-chain line `done:error: dispatch failed (10/10)` (or `(3/3)` before 2026-11-06) | GitHub's workflow-dispatch API failed for over half an hour (DC-023: 500 / 502 on Nov 5 2026), and the cron backstop may be silent for hours too | `python tools/monitor.py dispatch` as soon as the API answers; check https://www.githubstatus.com; log the gap (DC entry). |
| `a run failed` / `the last 3 runs failed` | Python error, GTFS download, git push | Steps of a run: `curl -s https://api.github.com/repos/blobberus/straight-bussing/actions/runs/<run_id>/jobs` (run id is in the URL that status prints; shows each step's conclusion). Full logs need auth: ask the owner to open the run URL, or read it with Claude in Chrome. Reproduce locally: `python tools/truth_logger.py --once`, `python tools/test_truth.py`, `python tools/test_merge.py`. Fix, then **Update the collector**. |
| `push failed after 5 attempts` (in a run's Merge step) | Many runs racing, or a file > 100 MB | One lost run is covered by the overlap. If repeated: `git fetch origin data && git log --oneline -5 origin/data`; the CSV rotates to `archive/` at 40 MB, so check that the rotation still works. |
| `N bus(es) reporting live but only an idle run is active` | The idle run's next feed check (every 2 min) has not seen them yet, or Passio sent one odd answer | Wait 5 min and rerun `status`. If it persists: read the idle run's log (`idle run ...` lines), then `gh workflow run collect.yml -f slot=a -f mode=collect`; check `python tools/service_gate.py` and `python tools/test_gate.py`. |
| `Passio feed unreachable` | Passio outage | Nothing to fix. Note the time. If it lasts > 1 day, check that the feed URL in .claude/rules/project.md still works. |
| `buses are running but no new arrivals merged for 3 h` | Detector or static data broken (GTFS changed) | During service hours: `python tools/truth_logger.py --duration 120 --out "$TEMP/t.csv"`. `skip row` on stderr means stops are missing from `web/data` (CI rebuilds GTFS each run; check main's `tools/build_gtfs.py`). |
| `N local run file(s) were never pushed` | Local collector was killed | `python tools/monitor.py resume --hours 0.01` (merges and pushes them, then exits). |
| `GitHub API unavailable` | Rate limit (60/h unauthenticated) or offline | Wait, or `gh auth login` once (monitor.py then uses its token), or set `GITHUB_TOKEN` for that one command. Never commit a token. |
| monitor.py itself crashes | Bug | `python tools/test_monitor.py` (about 1 min, hermetic), fix, rerun. |
| issue: `main's collector code failed its pre-flight self-test` (code) | A push to main broke a collector part | Runs are collecting with the `collector-ok` code meanwhile. `python tools/collector_selftest.py` names the failing suite; fix it on main. The next healthy run moves the tag and closes the problem. |
| a run's warning `collector-ok not moved`, or the tag far behind main (`git ls-remote origin refs/tags/collector-ok`) | GitHub refuses the run's token a tag move that has to send a workflow file (no `workflows` permission; DC-028). That happens when main moved past the run's commit during the run, after a change of `.github/workflows`: the run's shallow checkout then sends its whole tree. Since then the step tags a commit with main's files and the old tag's `.github/` instead (its message names the main commit), so this should not recur | Move it by hand from this PC (your login has the permission): `git fetch origin && git push -f origin origin/main:refs/tags/collector-ok`, only when main's last runs were healthy; log it. New options in collect.yml must be passed only to tools that know them (`--help` check, as for `--hold-*`), because the fallback's tools can be older than the workflow file. |
| issue: `No working collector code` | Main and the tag both fail | Urgent: fix main now (runs try main's code anyway); take over locally if no rows come. |
| issue: `Passio's vehicle feed could not be read for N min` (run outage) | Passio down or unreachable from GitHub | Nothing to fix if it ends; note the window in the log. If it repeats daily, check from this PC (`python tools/truth_logger.py --once`) and run the local collector. |
| issue: `No arrival on any route ... a collection gap` (data gap) | A feed outage, a stopped chain, or every run failing | Read the runs of that window (`gh run list -w collect.yml`); log a DC entry. A gap is not recoverable unless the local collector ran. |
| issue: `Only N arrivals`, `<route> logged N arrivals` | Service cut, a detector or stop-data break, a chain gap | Check the operator's alerts first (a route that did not run is fine), then the day's runs. |
| issue: `Buses were in the feed ... but the run logged no arrival` | Detector or web/data broken (since DC-032 it counts only buses that moved 150 m during the run, `moving_polls`; before, a bus parked on a trip at a stop raised it, Nov 25, 2026) | `python tools/truth_logger.py --duration 120 --out "$TEMP/t.csv"` during service; check `tools/build_gtfs.py`. |
| issue: `unexpected shape` (schema) | Passio changed its feed format | Compare a fresh feed with `truth_logger.reports()` / `feed_shape()`; update the reader; replay the affected days from the raw polls if they parse. |
| issue: `The no-rows-lost guard ... stopped this run's push` | A merge bug | Do not push by hand. Reproduce with the artifact `unmerged-<run>` and `tools/check_merge.py`; fix the merge; then merge the artifact's run files (`python tools/merge_arrivals.py --into ... --add run.csv`, same for predictions) and push. |
| issue: `The daily archive lacks files for N day(s)` | The archive job failed or did not fire | `gh workflow run archive.yml` (catches up 85 days); a day with only some files: `gh workflow run archive.yml -f day=YYYY-MM-DD -f replace=true`. Before the artifacts expire (the issue says how many days are left). |
| data repo: sync runs only from its cron (`schedule`, hours apart), and one sync run has been `queued` for hours with no job | GitHub left a dispatched run behind; each later run saw "a sync is already waiting" and dispatched nothing (Nov 25 to 30, 2026, DC-032) | Since `6a816f25` (data repo) a run queued over 2 h is not counted (warning `waited over 2 h without a job`), so the next run relinks the chain; dispatch one to relink at once: `gh workflow run sync.yml -R blobberus/straight-bussing-data`. Cancel the stuck run in the data repo's Actions tab (needs the owner if Claude may not cancel runs). The collect chain has the same guard since `2837f4f1` (a collect run queued 3 h is not counted). |
| data-repo issue: `the collector looks stopped` (watchdog) | The self-chain and the cron backstop both stopped | `python tools/monitor.py dispatch`; then find why (the last run's Self-chain line). |
| a run (here or in the data repo) with conclusion `startup_failure`, or `failure` with no job, right after a chain dispatch | GitHub accepted the dispatch and never ran the job (DC-025, DC-027) | Nothing, if the chain went on (since 2026-11-13 both chains watch the new run and dispatch again: Self-chain line `the run it started never ran`). If it did not (`gh run list -w collect.yml` / `-R blobberus/straight-bussing-data -w sync.yml` shows nothing newer): `python tools/monitor.py dispatch` (data repo: `gh workflow run sync.yml -R blobberus/straight-bussing-data`); log it. |
| `run N has waited X in GitHub's queue` | GitHub accepted the run but gives it no runner (DC-028: 75 min on Nov 16, 2026, the only one of 460 since Oct 28) | Nothing while a run logs: the older run holds past its 70 min (next rows). Check https://www.githubstatus.com. Over 90 min (the hold's limit): cancel the queued run in the Actions tab, then `python tools/monitor.py dispatch`; log it. |
| `no run started for X, but run N is still logging (held past its 70 min ...)` | The run before the queued one is holding (rule 7): no gap | Nothing; the queued-run row above. It is DOWN only when no run logs. |
| status line `held      run N logged ..., X past its 70 min`, a run's summary `held N min past the 70 (...)` / notice `Logger held past 70 min` | No other run was running at its 70 min: the run it started sat in GitHub's queue (DC-028), its dispatch failed, or the API failed | Nothing if the next run then started (the hold bridged it). Several in a row, or `held 90 min`: check https://www.githubstatus.com and `gh run list -w collect.yml` for a run stuck in `queued`; `python tools/monitor.py holes --days 1`; log it. A run that held while another run was running = a bug in `collect_chain.py other_running` (`python tools/test_chain.py`). |
| status line `posted    University's schedule page checked ...: CHANGED` / `the University's posted shuttle schedule changed (posted-check.yml)` | The Monday check (`tools/check_posted.py`) no longer finds a route's listing or final departure on https://safety-security.uchicago.edu/en/transportation/shuttle-services word for word, or the page lists another number of shuttles. The app keeps showing the old posted schedule (riders' hours, the route page, "Leave at" plans) | Read the run's summary (it names the routes), then docs/POSTED-SCHEDULE.md "Re-checking the page" steps 1 to 5: edit `data/posted_schedule.json`, `python tools/test_posted.py`, `python tools/build_gtfs.py --posted`, commit both with `web/data`; log it (DC entry). `no check of the posted schedule page for N days`: run Posted schedule check by hand (Actions tab). A cancelled run or an unreadable page (a `::warning`, exit 0) is no page change. |

## Take over locally
Start it with the **Bash tool, `run_in_background: true`**:
```
cd ~/Documents/straight-bussing && python tools/monitor.py local --hours 0
```
- Check: `python tools/monitor.py status` (line `local RUNNING pid ...`) and `tail -5 data/monitor/monitor.log`.
- Stop: `python tools/monitor.py stop` (finishes and pushes the current rows, forces after 90 s).
- It pushes to `data` with the owner's git login (blobberus); commits say `(local monitor ...)`. A second `local` while one is running is a no-op.
- Limits: it only runs while this Claude Code session, the PC, and the network are up. To survive reboots, **only if the owner asks**,
  add an hourly watchdog with the PowerShell tool (`resume` exits at once if one is already running):
  `schtasks /Create /TN SBMonitor /SC HOURLY /F /TR "$env:LOCALAPPDATA\Programs\Python\Python311\pythonw.exe $env:USERPROFILE\Documents\straight-bussing\tools\monitor.py resume"`
  (no inner quotes needed while neither path has spaces)
  Remove it with `schtasks /Delete /TN SBMonitor /F`. Check the pythonw path first: `python -c "import sys; print(sys.executable)"`.

## Run the stopgap on another PC
For the owner (by hand) or Claude Code on that PC. Any Windows, macOS or Linux machine works; several PCs plus CI
can run at once (the merge drops duplicates). Each PC keeps its own state in its clone's `data/monitor/`.

**1. One-time setup**
- Install **Git** (https://git-scm.com; on Windows keep "Git Credential Manager" checked) and **Python 3.11+**
  (https://python.org; on Windows tick "Add python.exe to PATH"). No pip packages are needed.
- Sign in with a GitHub account that can push to `blobberus/straight-bussing` (blobberus, or a collaborator).
  The first push opens a browser sign-in (Windows/macOS Credential Manager). Linux / headless: use a
  fine-grained personal access token with **Contents: read and write** on this repo as the password.
- Clone and check:
  ```
  git clone https://github.com/blobberus/straight-bussing.git
  cd straight-bussing
  python tools/build_gtfs.py           # fresh stop/route data (CI does this every run)
  python tools/test_merge.py           # ok 7/7 tests
  python tools/truth_logger.py --once  # "done: N rows appended" (0 at night is fine)
  git push --dry-run origin HEAD:refs/heads/data-permission-check   # must not say 403 / denied (dry run: nothing is pushed)
  python tools/monitor.py status
  ```
  macOS/Linux: use `python3` if `python` is missing.

**2. Start it so it survives closing the terminal** (pick your OS; run from the clone folder)
- Windows (PowerShell):
  ```
  git pull; Start-Process pythonw -ArgumentList 'tools\monitor.py','local' -WorkingDirectory (Get-Location) -WindowStyle Hidden
  ```
- macOS / Linux:
  ```
  git pull && nohup python3 tools/monitor.py local > /dev/null 2>&1 &
  ```
- Claude Code on that PC: same as **Take over locally** above, with this clone's path instead of `~/Documents/straight-bussing`.

**3. Keep it running**
- The PC must stay awake and online. Windows: Settings > System > Power > Sleep: Never (while plugged in).
  macOS: run `caffeinate -dis &` (or System Settings > Battery > prevent sleep). A laptop with the lid shut sleeps.
- Optional watchdog that restarts it after a reboot or crash (`resume` is a no-op while one is running):
  - Windows (PowerShell, from the clone folder):
    ```
    $py = (Get-Command pythonw).Source; $m = Join-Path (Get-Location) 'tools\monitor.py'
    schtasks /Create /TN SBMonitor /SC HOURLY /F /TR "`"$py`" `"$m`" resume"
    ```
    Remove: `schtasks /Delete /TN SBMonitor /F`.
  - macOS / Linux: `crontab -e`, add (fix the path):
    `7 * * * * cd $HOME/straight-bussing && /usr/bin/env python3 tools/monitor.py resume > /dev/null 2>&1`

**4. Check and stop**
- `python tools/monitor.py status` shows `local RUNNING pid ...`, rows merged and the last push. Log: `data/monitor/monitor.log`.
- Stop: `python tools/monitor.py stop` (pushes the rows it has first). Delete the watchdog too if you added one.
- Before pulling a new version: stop, `git pull`, start again. If it was killed instead of stopped, step 2 with `resume`
  instead of `local` (or the watchdog) pushes the leftover rows first.

## Back up off GitHub
Every copy of the data lives on one GitHub account (DC-021). Every week or two, and before anything risky with the
repository, run `python tools/backup.py` (incremental: the data branch's files plus every archive release asset into
`~/StraightBussing-backup`, 542 MB on Nov 30, 2026, growing about 9 MB a day; `--to` another folder or drive;
`--check` verifies against its MANIFEST.json). Tell the owner where it is; only schedule it (schtasks) if the owner asks.

## Resume after a stop
Same background command, with `resume`:
```
cd ~/Documents/straight-bussing && python tools/monitor.py resume
```
It first merges and pushes every leftover `data/monitor/runs/run-*.csv`, printing `recovering: N unmerged run file(s) ...;
last session ended cleanly | was interrupted`, then keeps collecting. Only the time when nothing ran is lost. CI resumes by
itself: every run seeds from the tail of the `data` branch CSV.
State: `data/monitor/state.json` (totals, last push, last error), `monitor.log`, `logger.log`, `runs/` (not yet pushed),
`merged/` (pushed, kept 7 days), `databranch/` (scratch worktree, branch `monitor-data`; rebuilt on every push).

## Update the collector
Pushing to main is outward-facing: confirm with the owner first unless they asked for the update.
1. Edit on `v2-rewrite`: `.github/workflows/collect.yml`, `tools/{truth_logger,arrival_detector,arrivals_lib,merge_arrivals,merge_predictions,alerts_lib,merge_alerts,refresh_model,model_core,model_segments,model_quantile,model_kalman,backtest,monitor,collect_chain,collector_selftest,check_merge,gtfs_versions,health}.py`, `docs/DATA.md`.
2. Test: `python tools/collector_selftest.py && python tools/test_collect_yml.py && python tools/test_models.py && python tools/test_monitor.py && python tools/truth_logger.py --once` (the self-test runs every suite a run depends on; collector-tests.yml runs them on the push too).
3. Commit only those paths on v2-rewrite (`git commit --only -m "..." -- <paths>`; the owner may have other uncommitted work), then `git push origin v2-rewrite`.
4. Bring the same files to main through a worktree (the method used in commit `a466886`):
   ```
   W="$TEMP/sb-mainwt"; git worktree add "$W" main
   cd "$W" && git checkout v2-rewrite -- <same paths> && python tools/test_merge.py && python tools/test_truth.py \
     && git commit -m "Collector: <what changed>" && git push origin main
   cd ~/Documents/straight-bussing && git worktree remove "$W"
   ```
   A push to main also redeploys Pages (main's current site; harmless). After v2-rewrite is merged into main this step is just that merge.
5. `python tools/monitor.py dispatch`, or wait for the next :07/:37, then `status`.

## Replay a day after a detector fix
`python tools/replay_day.py --day YYYY-MM-DD --out "$TEMP/replay" --compare` rebuilds the day's rows with the
current code from the run artifacts (90 days) and reports what would change against `origin/data` (`git fetch origin
data` first). Read-only; writing the result to the data branch is a separate step the owner approves
(`tools/apply_replay.py --dry-run` first, then without). docs/DATA.md "Replaying a day".

## Report back to the owner
- Verdict and why, in one line.
- Coverage % and the biggest gap since the reported start; `arrivals.csv` rows and newest arrival.
- What you did (dispatch, local takeover started and how to stop it, fixes pushed).
- What needs the owner: enabling the workflow, a token for dispatch, the reboot watchdog.
- New or still-open `DC-NNN` entries from `docs/DATA-COLLECTION-LOG.md`, and any open `collector-health` issue.
- When the last off-GitHub backup was made (`python tools/backup.py --check`).
