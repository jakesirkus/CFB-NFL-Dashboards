#!/bin/bash
# Weeks 13-14 build (Dec 12 2026): out10 (published Weeks 1-12) + Week 13 (69 FBS-involved games) -> out11, + Week 14 (10 games,
# conference championship week) -> out12. Raw: combined_raw_w1_14.pkl = combined_raw_w1_12.pkl + CFBD /plays weeks 13-14 (completed
# FBS-involved games only, cfbd_to_csvfmt.convert). Finals: official_finals.json (CFBD /games); 3 scoring fixes in score_overrides.json.
# Feed fix in the raw pkl: 401870804642 (WKU-KSU Q3) clock 15:00 -> 1:35 per its text. PFF: ../pff_fetch.py cfb 2026 13 14 17 (PFF week 17 = CCG). Predictions: PRED_WEEK=14 (championship week, finals shown; no Sunday opener snapshot -> Bovada open).
# (Week 12 notes follow.)
# Raw data: combined_raw_w1_12.pkl = combined_raw_w1_11.pkl + CFBD API /plays week 12 (/home/claude/data/cfbd/w12), converted to the
# CSV-export layout. Verified finals: official_finals.json (CFBD game scores, tally = max checked by w10_finals.py);
# scoring fixes: score_overrides.json (7 Week 10 entries: review-text PATs, Iowa KR TD, MTSU final-play TD). make_tables also retypes 'Field Goal Good' plays whose text says NO GOOD.
# PFF line data: run ../pff_fetch.py cfb 2026 10 first.
set -e -o pipefail
cd "$(dirname "$0")"
python3 -I make_tables.py combined_raw_w1_14.pkl
python3 -I full_pipeline.py >/dev/null && python3 -I winloss_and_radar.py >/dev/null && python3 -I finalize_radar.py >/dev/null
rm -rf out11 out12
python3 -I build_week.py 13 w13_gids.txt out10 out11 | tail -1
python3 -I polish_charts.py out11 13 | tail -1
python3 -I build_week.py 14 w14_gids.txt out11 out12 | tail -1
for p in patch_offsched_ui patch_early_sr_ui patch_oppadj_ui patch_rankings_ui patch_schedule_ui patch_matchup_ui patch_lines_ui patch_bigplays_ui patch_pace_ui patch_fourth_ui; do
  python3 -I ../$p.py out12/index.html >/dev/null; done           # idempotent (out9 already has them)
python3 -I polish_charts.py out12 14 | tail -1
python3 -I chart_overrides.py out12
python3 -I sync_scores.py out12/index.html out12/index.html | tail -1
python3 -I ../add_ppo.py out12/index.html out12/index.html | tail -1
python3 -I ../add_early_sr.py cfb out12
python3 -I ../add_offsched.py cfb out12 prepped_to.pkl
python3 -I ../add_bigplays.py cfb out12 prepped_to.pkl     # box-score big plays 20+/30+/40+ with hover lists (Nov 1)
python3 -I ../add_pace.py cfb out12 prepped_to.pkl         # pace stats (Nov 2)
python3 -I ../add_xpts.py cfb out12/index.html out12/index.html --all   # every game (deserved score v3 / option 4, Nov 3; reads prepped_to.pkl)
python3 -I ../patch_xpts_text.py cfb out12/index.html
python3 -I ../add_totals.py cfb out12/index.html out12/index.html   # projected score / total for the Matchup tab (Nov 2)
python3 -I ../add_line_stats.py cfb out12/index.html out12/index.html
# SP+ offense/defense ratings for the unit-strength opponent adjustment (refreshed every build; key never written to the repo)
curl -sS -H "Authorization: Bearer $(cat /home/claude/.secrets/cfbd_key)" "https://api.collegefootballdata.com/ratings/sp?year=2026" -o /home/claude/data/cfbd/sp_2026.json
python3 -I ../opp_adjust.py cfb out12/index.html out12/index.html --blend 0.25
# Predictions tab (Nov 8 2026; opener + line-move columns Nov 9): user's power ratings vs the market for the UPCOMING week (public, user's call). Refresh the inputs first:
#   CFBD /games?year=2026&week=$PW -> /home/claude/data/cfbd/games_w$PW.json, /lines?year=2026&week=$PW -> lines_w$PW.json
PW=${PRED_WEEK:-14}
python3 -I ../patch_predictions_ui.py out12/index.html
python3 -I ../add_predictions.py out12/index.html $PW /home/claude/data/cfbd/games_w$PW.json /home/claude/data/cfbd/lines_w$PW.json /home/claude/data/cfbd/lines_w${PW}_open.json   # opener = Sunday snapshot
