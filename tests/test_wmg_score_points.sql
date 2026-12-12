-- Unit tests for wmg_util.score_points tie-aware scoring.
-- Run after compiling packages/wmg_util.pks and packages/wmg_util.pkb.
--
-- Scoring rules under test:
--   * Top 10 ladder (solo): 1=25, 2=21, 3=18, 4=16, 5=15, 6=14, 7=13, 8=12, 9=11, 10=10
--   * Below top 10 (solo): 20 - rank for fields < 21 players, else percent_rank bands 9..1
--   * Tie groups within / straddling the top 10 share points:
--       each member = ceil( avg(per-position points over the occupied span) * 10 ) / 10
--   * Ties strictly below the top 10 are unchanged (percent_rank already equalizes them)
set serveroutput on
whenever sqlerror exit failure rollback

declare
  l_pass_count pls_integer := 0;

  procedure eq(
      p_label    in varchar2
    , p_actual   in number
    , p_expected in number
  )
  is
  begin
    if p_actual is null
       or p_expected is null
       or p_actual <> p_expected then
      raise_application_error(
          -20001
        , 'FAIL: ' || p_label
            || ' expected=' || to_char(p_expected)
            || ' actual='   || to_char(nvl(to_char(p_actual), 'NULL'))
      );
    end if;
    l_pass_count := l_pass_count + 1;
  end eq;

begin
  ----------------------------------------------------------------------------
  -- Solo top-10 ladder (default tie_count = 1) must be unchanged integers
  ----------------------------------------------------------------------------
  eq('solo pos 1',  wmg_util.score_points(1,  0, 30), 25);
  eq('solo pos 2',  wmg_util.score_points(2,  0, 30), 21);
  eq('solo pos 3',  wmg_util.score_points(3,  0, 30), 18);
  eq('solo pos 4',  wmg_util.score_points(4,  0, 30), 16);
  eq('solo pos 5',  wmg_util.score_points(5,  0, 30), 15);
  eq('solo pos 6',  wmg_util.score_points(6,  0, 30), 14);
  eq('solo pos 7',  wmg_util.score_points(7,  0, 30), 13);
  eq('solo pos 8',  wmg_util.score_points(8,  0, 30), 12);
  eq('solo pos 9',  wmg_util.score_points(9,  0, 30), 11);
  eq('solo pos 10', wmg_util.score_points(10, 0, 30), 10);

  ----------------------------------------------------------------------------
  -- Below top 10, solo, unchanged
  ----------------------------------------------------------------------------
  -- small field (< 21 players): 20 - rank
  eq('small field pos 11', wmg_util.score_points(11, 0, 20), 9);
  eq('small field pos 15', wmg_util.score_points(15, 0, 20), 5);
  -- large field (>= 21 players): percent_rank bands
  eq('band top   pos 11', wmg_util.score_points(11, 0,     30), 9);
  eq('band mid   pos 15', wmg_util.score_points(15, 0.5,   30), 5);
  eq('band last  pos 20', wmg_util.score_points(20, 1,     30), 1);

  ----------------------------------------------------------------------------
  -- Below-top-10 ties are unchanged: passing a tie_count must be ignored
  ----------------------------------------------------------------------------
  eq('below-10 tie ignored',
     wmg_util.score_points(12, 0.2, 30, 3),
     wmg_util.score_points(12, 0.2, 30, 1));

  ----------------------------------------------------------------------------
  -- Tie sharing within the top 10 (ceiling to one decimal)
  ----------------------------------------------------------------------------
  -- 2 tied for 1st: (25+21)/2 = 23.0
  eq('2-tie 1st', wmg_util.score_points(1, 0, 30, 2), 23);
  -- 3 tied for 1st: (25+21+18)/3 = 21.33 -> 21.4
  eq('3-tie 1st', wmg_util.score_points(1, 0, 30, 3), 21.4);
  -- 2 tied for 2nd: (21+18)/2 = 19.5
  eq('2-tie 2nd', wmg_util.score_points(2, 0, 30, 2), 19.5);
  -- 3 tied for 2nd: (21+18+16)/3 = 18.33 -> 18.4
  eq('3-tie 2nd', wmg_util.score_points(2, 0, 30, 3), 18.4);
  -- 2 tied for 3rd: (18+16)/2 = 17.0
  eq('2-tie 3rd', wmg_util.score_points(3, 0, 30, 2), 17);

  ----------------------------------------------------------------------------
  -- Tie groups straddling the 10/11 boundary (average across the boundary)
  ----------------------------------------------------------------------------
  -- 2 tied for 10th, 30 players: pos 10=10, pos 11 -> band top = 9 => (10+9)/2 = 9.5
  eq('straddle 10/11 large', wmg_util.score_points(10, 0, 30, 2), 9.5);
  -- 3 tied for 9th, 30 players: 11 + 10 + 9 = 30 / 3 = 10.0
  eq('straddle 9/10/11 large', wmg_util.score_points(9, 0, 30, 3), 10);
  -- 2 tied for 10th, small field (20 players): pos 11 = 20-11 = 9 => (10+9)/2 = 9.5
  eq('straddle 10/11 small', wmg_util.score_points(10, 0, 20, 2), 9.5);

  dbms_output.put_line('PASS: ' || l_pass_count || ' score_points assertions');
end;
/
