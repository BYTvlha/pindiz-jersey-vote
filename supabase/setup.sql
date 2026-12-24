-- Pindiz jersey vote. Run once in the Supabase SQL editor.
create table public.votes (
  id bigint generated always as identity primary key,
  voter uuid not null unique,                         -- random id kept on the voter's device
  name text not null check (char_length(name) between 2 and 30),
  jersey smallint not null check (jersey between 1 and 13),
  created_at timestamptz not null default now()
);

-- No visitor can read or edit rows directly. They can only use the two functions below.
alter table public.votes enable row level security;
revoke all on public.votes from anon, authenticated;

-- Totals plus the 30 newest votes. Never returns the voter id.
create function public.get_results() returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'totals', (select coalesce(json_object_agg(t.jersey, t.n), '{}'::json)
               from (select jersey, count(*) as n from public.votes group by jersey) t),
    'latest', (select coalesce(json_agg(l order by l.id desc), '[]'::json)
               from (select id, name, jersey, created_at as at from public.votes order by id desc limit 30) l));
$$;

-- A vote is final. A second vote from the same device is ignored and the first one is returned.
create function public.cast_vote(p_voter uuid, p_name text, p_jersey int) returns json
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_name text := btrim(regexp_replace(coalesce(p_name, ''), '[[:space:][:cntrl:]]+', ' ', 'g'));
  v_new int;
  v_jersey int;
begin
  if p_voter is null or p_jersey is null or p_jersey not between 1 and 13
     or char_length(v_name) not between 2 and 30 then
    raise exception 'Invalid vote';
  end if;
  insert into public.votes (voter, name, jersey) values (p_voter, v_name, p_jersey)
  on conflict (voter) do nothing;
  get diagnostics v_new = row_count;
  select jersey into v_jersey from public.votes where voter = p_voter;
  return json_build_object('saved', v_new = 1, 'jersey', v_jersey, 'results', public.get_results());
end;
$$;

revoke all on function public.get_results() from public;
revoke all on function public.cast_vote(uuid, text, int) from public;
grant execute on function public.get_results() to anon, authenticated;
grant execute on function public.cast_vote(uuid, text, int) to anon, authenticated;
