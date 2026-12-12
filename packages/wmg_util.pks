create or replace package wmg_util
is


--------------------------------------------------------------------------------
--*
--* 
--*
--------------------------------------------------------------------------------

e_not_current_tournament constant number := -20000;
e_not_correct_session    constant number := -20001;

g_must_be_current  boolean := true;


type rec_keyval_type is record(
    key      varchar2(10)
  , val      varchar2(250)
);

type tab_keyval_type is table of rec_keyval_type;


function rooms_set(p_tournament_session_id in wmg_tournament_sessions.id%type )
   return varchar2;

--------------------------------------------------------------------------------
function get_param(
  p_name_key  in wmg_parameters.name_key%TYPE
)
return varchar2;

--------------------------------------------------------------------------------
procedure set_param(
    p_name_key  in wmg_parameters.name_key%TYPE
  , p_value     in wmg_parameters.value%TYPE
);

--------------------------------------------------------------------------------
function extract_hole_from_file(p_filename in varchar2) return number;

--------------------------------------------------------------------------------
procedure assign_rooms(
    p_tournament_session_id  in wmg_tournament_sessions.id%type
);

procedure open_rooms(
    p_tournament_session_id  in wmg_tournament_sessions.id%type
);

procedure reset_room_assignments(
    p_tournament_session_id  in wmg_tournament_sessions.id%type
);

-- Clear assignments for rerandomization before rooms have been opened.
-- Does not commit; the caller controls the transaction.
procedure reset_unopened_room_assignments(
    p_tournament_session_id  in wmg_tournament_sessions.id%type
);


procedure possible_player_match (
    p_discord_account in wmg_players.account%type
  , p_discord_name    in wmg_players.name%type
  , p_discord_id      in wmg_players.discord_id%type
  , x_players_tbl     in out nocopy tab_keyval_type
);

procedure snapshot_badges (
    p_tournament_id         in wmg_tournaments.id%type
  , p_tournament_session_id in wmg_tournament_sessions.id%type
);

procedure close_tournament_session (
    p_tournament_id         in wmg_tournaments.id%type
  , p_tournament_session_id in wmg_tournament_sessions.id%type
);

function is_season_over(
   p_tournament_session_id in wmg_tournament_sessions.id%type
)
return boolean;

function score_points(
    p_rank         in number
  , p_percent_rank in number
  , p_player_count in number
  , p_tie_count    in number default 1
)
return number;

procedure process_registration(
    p_tournament_session_id in wmg_tournament_players.tournament_session_id%type
  , p_player_id   in wmg_tournament_players.player_id%type
  , p_action      in varchar2
  , p_time_slot   in wmg_tournament_players.time_slot%type default null
  , p_source      in wmg_tournament_players.source%type default 'WEB'
);

procedure cast_player_vote(
    p_player_id   in wmg_tournament_players.player_id%type
  , p_course_code in wmg_courses.code%type
  , p_vote        in number
);

function course_combination_play_count(
    p_easy_course_id in wmg_courses.id%type
  , p_hard_course_id in wmg_courses.id%type
  , p_completed_only in varchar2 default 'N'
) return number;

function course_combination_week_list(
    p_easy_course_id in wmg_courses.id%type
  , p_hard_course_id in wmg_courses.id%type
  , p_completed_only in varchar2 default 'N'
) return varchar2;

--------------------------------------------------------------------------------
procedure score_entry_verification(
   p_week      in wmg_rounds.week%type
 , p_player_id in wmg_players.id%type
 , p_course_id in number default null
 , p_remove    in boolean default false
);

procedure set_verification_issue(
   p_player_id  in wmg_players.id%type
 , p_issue_code in varchar2 default null
 , p_operation  in varchar2 default null  -- (S)et | (C)lear
 , p_from_ajax  in boolean default true
);

procedure verify_players_room(
   p_tournament_player_id  in wmg_tournament_players.id%type
);

--------------------------------------------------------------------------------
procedure close_time_slot_time_entry (
    p_tournament_session_id in wmg_tournament_sessions.id%type
  , p_time_slot             in wmg_tournament_players.time_slot%type
);


procedure submit_close_scoring_jobs(
    p_tournament_session_id in wmg_tournament_sessions.id%type
);

----------------------------------------
procedure add_unicorns(
    p_tournament_session_id in wmg_tournament_sessions.id%type
);

procedure unavailable_application (p_message in varchar2 default null);


----------------------------------------
procedure save_stream_scores(
    p_stream_id wmg_streams.id%type
  , p_scores_json in out nocopy varchar2
);

$IF env.kwt $THEN
procedure add_monthly_entries(
    p_tournament_session_id in wmg_tournament_sessions.id%type
);
$END

----------------------------------------
-- Tournament Control Management Procedures
----------------------------------------
procedure set_tournament_control(
    p_tournament_type in wmg_tournament_control.tournament_type_code%type
  , p_tournament_session_id in wmg_tournament_sessions.id%type
);

function get_tournament_control(
    p_tournament_type in wmg_tournament_control.tournament_type_code%type
) return number;

procedure clear_tournament_control(
    p_tournament_type in wmg_tournament_control.tournament_type_code%type
);

procedure validate_tournament_session(
    p_tournament_session_id in wmg_tournament_sessions.id%type
);

end wmg_util;
/
