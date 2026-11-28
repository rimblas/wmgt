create or replace function normalize_to_nfkc(p_input in varchar2) 
return varchar2 
is
begin
    -- Applies compatibility decomposition, then canonical composition
    return compose(decompose(p_input, 'COMPATIBILITY'));
end;
/
