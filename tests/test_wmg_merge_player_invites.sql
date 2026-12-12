-- Run in an FHIT test schema after compiling wmg_discord.pkb.
-- Verify invite preservation with both source-player removal options.
-- All test data changes are rolled back.
set serveroutput on
whenever sqlerror exit failure rollback

declare
  l_from_player_id wmg_players.id%type;
  l_into_player_id wmg_players.id%type;
  l_invite_id fhit_player_invites.id%type;
  l_existing_invite_id fhit_player_invites.id%type;
  l_count number;
begin
  savepoint before_merge_invites_test;

  for i in 1 .. 2 loop
    insert into wmg_players (account) values (null)
      returning id into l_from_player_id;
    insert into wmg_players (account) values (null)
      returning id into l_into_player_id;

    insert into fhit_player_invites (player_id, invite_ind, notes)
      values (l_from_player_id, 'Y', 'Merge regression test')
      returning id into l_invite_id;
    insert into fhit_player_invites (player_id, invite_ind)
      values (l_into_player_id, 'Y')
      returning id into l_existing_invite_id;

    wmg_discord.merge_players(
        p_from_player_id => l_from_player_id
      , p_into_player_id => l_into_player_id
      , p_remove_from_player => i = 1
    );

    select count(*) into l_count
      from fhit_player_invites
     where id = l_invite_id
       and player_id = l_into_player_id
       and invite_ind = 'Y'
       and notes = 'Merge regression test';
    if l_count <> 1 then
      raise_application_error(-20002, 'Source invite was not preserved and moved');
    end if;

    select count(*) into l_count
      from fhit_player_invites
     where id = l_existing_invite_id and player_id = l_into_player_id;
    if l_count <> 1 then
      raise_application_error(-20003, 'Destination invite was not preserved');
    end if;

    select count(*) into l_count
      from wmg_players where id = l_from_player_id;
    if l_count <> i - 1 then
      raise_application_error(-20004, 'Unexpected source-player removal behavior');
    end if;

    rollback to before_merge_invites_test;
  end loop;

  dbms_output.put_line('PASS: invites preserved with source removed and retained');
exception
  when others then
    rollback to before_merge_invites_test;
    raise;
end;
/
