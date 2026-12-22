-- Run in a test schema. Each state change is rolled back.
set serveroutput on
whenever sqlerror exit failure rollback

declare
  l_session_id number;
begin
  select min(id) into l_session_id from wmg_tournament_sessions;
  if l_session_id is null then
    raise_application_error(-20010, 'Test requires a tournament session');
  end if;

  for i in 1 .. 4 loop
    savepoint registration_guard_test;
    update wmg_tournament_sessions
       set registration_closed_flag = case when i = 1 then 'Y' end
         , rooms_defined_flag = case when i = 2 then 'Y' end
         , rooms_open_flag = case when i = 3 then 'Y' end
         , completed_ind = case when i = 4 then 'Y' else 'N' end
     where id = l_session_id;
    begin
      -- NULL player ensures a missed guard fails before registration is changed.
      wmg_util.process_registration(l_session_id, null, 'SIGNUP', '02:00', 'API');
      raise_application_error(-20011, 'Expected registration rejection');
    exception
      when others then
        if sqlcode <> -20004 then
          raise;
        end if;
    end;
    rollback to registration_guard_test;
  end loop;
  dbms_output.put_line('PASS: closed, assigned, open, and completed signup guards');
exception
  when others then
    rollback;
    raise;
end;
/
