-- Pindiz jersey vote. Run once in the Supabase SQL editor.
create table public.votes (
  id bigint generated always as identity primary key,
  voter uuid not null unique,                         -- random id kept in the voter's browser
  jersey smallint not null check (jersey between 1 and 13),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- No visitor can read or edit rows directly. They can only use the two functions below.
alter table public.votes enable row level security;
revoke all on public.votes from anon, authenticated;

create function public.get_results() returns json
language sql stable security definer set search_path = '' as $$
  select coalesce(json_object_agg(jersey, n), '{}'::json)
  from (select jersey, count(*) as n from public.votes group by jersey) t;
$$;

create function public.cast_vote(p_voter uuid, p_jersey int) returns json
language plpgsql volatile security definer set search_path = '' as $$
begin
  if p_voter is null or p_jersey is null or p_jersey not between 1 and 13 then
    raise exception 'Invalid vote';
  end if;
  insert into public.votes (voter, jersey) values (p_voter, p_jersey)
  on conflict (voter) do update set jersey = excluded.jersey, updated_at = now();
  return public.get_results();
end;
$$;

revoke all on function public.get_results() from public;
revoke all on function public.cast_vote(uuid, int) from public;
grant execute on function public.get_results() to anon, authenticated;
grant execute on function public.cast_vote(uuid, int) to anon, authenticated;
