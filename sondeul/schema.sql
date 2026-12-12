-- 손들어 실시간 투표: Supabase 테이블과 권한
-- 참여자는 로그인 없이(anon) 세션을 읽고 응답을 넣기만 할 수 있습니다.
-- 세션 저장과 응답 지우기는 발표자 키(host_key)가 맞을 때만 함수로 처리합니다.

create table if not exists public.sd_sessions (
  code text primary key check (code ~ '^[0-9]{6}$'),
  data jsonb not null,
  updated_at timestamptz not null default now()
);

-- 발표자 키는 따로 두고 아무 정책도 주지 않아 바깥에서는 읽을 수 없습니다.
create table if not exists public.sd_hosts (
  code text primary key references public.sd_sessions(code) on delete cascade,
  host_key text not null
);

create table if not exists public.sd_responses (
  id bigint generated always as identity primary key,
  code text not null references public.sd_sessions(code) on delete cascade,
  qid text not null check (length(qid) <= 40),
  voter text not null check (length(voter) <= 40),
  value jsonb not null check (length(value::text) <= 600),
  created_at timestamptz not null default now(),
  unique (code, qid, voter)
);
create index if not exists sd_responses_code_idx on public.sd_responses(code);

alter table public.sd_sessions enable row level security;
alter table public.sd_responses enable row level security;
alter table public.sd_hosts enable row level security;
revoke all on public.sd_hosts from anon, authenticated;

revoke all on public.sd_sessions from anon, authenticated;
grant select on public.sd_sessions to anon, authenticated;
revoke all on public.sd_responses from anon, authenticated;
grant select on public.sd_responses to anon, authenticated;
grant insert (code, qid, voter, value) on public.sd_responses to anon, authenticated;

drop policy if exists sd_sessions_read on public.sd_sessions;
create policy sd_sessions_read on public.sd_sessions for select to anon, authenticated using (true);

drop policy if exists sd_responses_read on public.sd_responses;
create policy sd_responses_read on public.sd_responses for select to anon, authenticated using (true);

-- 응답은 응답을 받는 중인 세션에만 넣을 수 있습니다.
drop policy if exists sd_responses_insert on public.sd_responses;
create policy sd_responses_insert on public.sd_responses for insert to anon, authenticated
  with check (exists (
    select 1 from public.sd_sessions s
    where s.code = sd_responses.code
      and coalesce((s.data->>'lock')::boolean, false) = false
      and coalesce((s.data->>'ended')::boolean, false) = false
  ));

create or replace function public.sd_save_session(p_code text, p_key text, p_data jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_code !~ '^[0-9]{6}$' or length(p_key) < 16 or length(p_data::text) > 60000 then
    raise exception 'invalid';
  end if;
  if exists (select 1 from sd_hosts where code = p_code) then
    if not exists (select 1 from sd_hosts where code = p_code and host_key = p_key) then
      raise exception 'not host';
    end if;
    update sd_sessions set data = p_data, updated_at = now() where code = p_code;
  else
    insert into sd_sessions(code, data) values (p_code, p_data);
    insert into sd_hosts(code, host_key) values (p_code, p_key);
  end if;
end $$;

create or replace function public.sd_clear(p_code text, p_key text, p_qid text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from sd_hosts where code = p_code and host_key = p_key) then
    raise exception 'not host';
  end if;
  delete from sd_responses where code = p_code and qid = p_qid;
end $$;

revoke all on function public.sd_save_session(text, text, jsonb) from public;
revoke all on function public.sd_clear(text, text, text) from public;
grant execute on function public.sd_save_session(text, text, jsonb) to anon, authenticated;
grant execute on function public.sd_clear(text, text, text) to anon, authenticated;

-- 실시간 알림
do $$ begin
  alter publication supabase_realtime add table public.sd_sessions, public.sd_responses;
exception when duplicate_object then null; end $$;
