-- Pindiz jersey vote. Run once in the Supabase SQL editor.
create table public.votes (
  id bigint generated always as identity primary key,
  voter uuid not null,                                -- random id kept on the voter's device
  name text not null check (char_length(name) between 2 and 30),
  jersey smallint not null check (jersey between 1 and 13),
  created_at timestamptz not null default now(),
  unique (voter, jersey)                              -- never the same jersey twice
);

-- No visitor can read or edit rows directly. They can only use the two functions below.
alter table public.votes enable row level security;
revoke all on public.votes from anon, authenticated;

-- Totals, number of voters and the 30 newest voters with their picks. Never returns the voter id.
create or replace function public.get_results() returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'totals', (select coalesce(json_object_agg(t.jersey, t.n), '{}'::json)
               from (select jersey, count(*) as n from public.votes group by jersey) t),
    'people', (select count(distinct voter) from public.votes),
    'latest', (select coalesce(json_agg(l order by l.id desc), '[]'::json)
               from (select max(id) as id, min(name) as name, json_agg(jersey order by id) as picks, max(created_at) as at
                     from public.votes group by voter order by max(id) desc limit 30) l));
$$;

-- Each device submits once: 1 to 3 different jerseys, all together. After that its votes are final.
create or replace function public.submit_votes(p_voter uuid, p_name text, p_jerseys int[]) returns json
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_name text := btrim(regexp_replace(coalesce(p_name, ''), '[[:space:][:cntrl:]]+', ' ', 'g'));
  v_saved boolean := false;
  v_picks json;
begin
  if p_voter is null or char_length(v_name) not between 2 and 30
     or coalesce(cardinality(p_jerseys), 0) not between 1 and 3
     or exists (select 1 from unnest(p_jerseys) j where j is null or j not between 1 and 13)
     or (select count(distinct j) from unnest(p_jerseys) j) <> cardinality(p_jerseys) then
    raise exception 'Invalid vote';
  end if;
  -- One submission at a time per device, so double taps cannot vote twice.
  perform pg_advisory_xact_lock(hashtextextended(p_voter::text, 0));
  if not exists (select 1 from public.votes where voter = p_voter) then
    insert into public.votes (voter, name, jersey)
    select p_voter, v_name, u.j from unnest(p_jerseys) with ordinality as u(j, o) order by u.o;
    v_saved := true;
  end if;
  select json_agg(jersey order by id) into v_picks from public.votes where voter = p_voter;
  return json_build_object('saved', v_saved, 'picks', v_picks, 'results', public.get_results());
end;
$$;

revoke all on function public.get_results() from public;
revoke all on function public.submit_votes(uuid, text, int[]) from public;
grant execute on function public.get_results() to anon, authenticated;
grant execute on function public.submit_votes(uuid, text, int[]) to anon, authenticated;
