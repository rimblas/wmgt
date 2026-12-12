# Shared (Tied) Scoring for the Top 10

## Summary

Tied players in the **top 10** now **share** points instead of each receiving the
full value of their shared placement. Each tied member receives the **ceiling to
one decimal** of the average of the per-position points the tie group collectively
occupies.

- Solo top-10 ladder is unchanged: 1=25, 2=21, 3=18, 4=16, 5=15, 6=14, 7=13, 8=12, 9=11, 10=10.
- 3 players tied for 1st: `ceil((25 + 21 + 18) / 3, .1)` = **21.4** each (was 25 each).
- 2 players tied for 2nd: `ceil((21 + 18) / 2, .1)` = **19.5** each.
- 2 players tied for 1st: `ceil((25 + 21) / 2, .1)` = **23.0** each.
- Ties **below** the top 10 are unchanged (percent_rank already equalizes them).

### Why this is more correct

Previously a 3-way tie for 1st handed every tied player 25 (75 points total) and
the points for positions 2 and 3 (21, 18) were awarded to nobody. Sharing
distributes exactly the pool of the positions the group occupies (25+21+18=64),
so the point pool is conserved rather than inflated.

## Rollout

- **Clean season boundary.** Deploy between seasons. No historical re-snapshot.
- Prior seasons keep their stored snapshots (`wmg_tournament_players.points`) and
  are unaffected.

## How it works

### `wmg_util.score_points`

New optional parameter `p_tie_count` (default `1`, so existing single-player calls
are unchanged). For a top-10 placement it sums the per-position points over the
occupied span `p_rank .. p_rank + p_tie_count - 1`, averages, and returns
`ceil(avg * 10) / 10`.

- Positions ≤ 10 use the fixed ladder.
- A tie group that **straddles the 10/11 boundary** includes the value a solo
  player would earn at each position beyond 10. For a below-top-10 position the
  value uses the existing rule: `20 - position` for fields < 21 players, otherwise
  the percent_rank band derived from the position's solo percent_rank
  `(position - 11) / (player_count - 11)`.
- `p_rank > 10` returns the unchanged below-top-10 value and ignores `p_tie_count`.

### `wmg_tournament_session_points_v`

Adds `tie_count = count(*) over (partition by week, total_score)` (consistent with
the existing `rank()` over `week` that produces `pos`) and passes it to
`score_points`. `points` is now potentially one decimal. The `total_score = 99`
(no score) guard still forces 0.

### Snapshot / persistence

`wmg_util.snapshot_points` is unchanged: it MERGEs the view's `points` into
`wmg_tournament_players.points` at session close and still honors
`points_override`. The `points` and `points_override` columns are `NUMBER`
(no scale), so one-decimal values persist without truncation.

## Consumer audit (points display / use)

Readers of `wmg_tournament_session_points_v` and `wmg_tournament_players.points`:

| Consumer | Uses points? | Historical source | Action |
|---|---|---|---|
| `wmg_rank_history` (promotion/relegation, season totals) | Yes (sums `tp.points`) | Snapshot column | None. Decimal sums compare fine against integer thresholds. |
| Discard logic (`wmg_util`) | Yes (`tp.points`) | Snapshot column | None. |
| APEX `p00120` season standings (player-facing) | Yes (weekly points + season total) | `coalesce(p.points, sp.points)` → snapshot for closed, live view only when snapshot is NULL | **Manual APEX follow-up**: apply a one-decimal display format (see below). Historical immutability already holds. |
| APEX `p00130` admin grid | Yes (editable `POINTS` Number Field) | Snapshot column | Optional one-decimal format mask. |
| ORDS `tournament.sql` | No (shows `total_score`, `pos`) | n/a | None. |
| `wmg_notification` listaggs | No (shows `total_score`) | n/a | None. |
| Discord bot (`CourseLeaderboardService`, `RaceLeaderboardService`, `MyStatusService`) | No (course scores/strokes, registration status) | n/a | None. The bot does not render tournament ladder points. |
| `sql/update_player_ranks.sql` | Yes (numeric rank calc) | Mixed (view + snapshot) | None. Numeric, decimals safe. |

### Manual APEX follow-up (display formatting)

APEX exports (`apex/f200.sql`, `apex/readable/...`) are generated artifacts and
must be changed in the APEX Builder and re-exported, not hand-edited. The numeric
value stays numeric end-to-end (needed for the `season_total` sums on `p00120`);
only the **display** needs a one-decimal format.

- **Page 120** weekly point columns (`W1_POINTS` … `W12_POINTS`) and the season
  total: these are Plain Text columns rendered via `#Wn_POINTS#`. Apply a
  one-decimal format (format mask `FM999G990D0`, or `to_char(points, 'FM990D0')`
  in the region SQL) so values show consistently (e.g. `21.4`, `23.0`).
- **Page 130** `POINTS` Number Field: optionally set a one-decimal format mask.

Whether to show a trailing `.0` (e.g. `23.0`) or a bare integer (`23`) is a display
preference; the stored value is identical either way.

## Verification (pending a live database)

Run against a dev database:

1. Compile `packages/wmg_util.pks`, `packages/wmg_util.pkb`, then
   `views/wmg_tournament_session_points_v.sql`.
2. Run `tests/test_wmg_score_points.sql` — expects `PASS: N score_points assertions`.
3. Query `wmg_tournament_session_points_v` for a session containing a tie to confirm
   shared decimal points and unchanged solo placements.
4. Close a seeded session and confirm `wmg_tournament_players.points` holds the
   decimal values (and that `points_override` still wins).
5. Confirm a previously closed historical session's snapshot and reports are
   unchanged after deployment.

## Open product decision: rank thresholds

Sharing slightly lowers points on ties relative to the old system, so season totals
trend marginally lower. The promotion/relegation thresholds in `wmg_rank_history`
(season Elite 90+/Pro 64–89/Semi 44–63; mid-season 45/32/22) were tuned under the
old scoring. They remain structurally valid (integer comparisons against decimal
sums), but whether to re-tune them for the new season is a product decision, not a
code change.
