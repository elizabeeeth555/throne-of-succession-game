-- TEL-002 v0.6。適用は開発者が行う。匿名AuthとCronを事前に有効化する。
create table public.telemetry_consents (
  user_id uuid primary key references auth.users(id) on delete cascade,
  enabled boolean not null default false,
  epoch bigint not null default 0 check (epoch >= 0)
);
create table public.telemetry_battles (
  user_id uuid not null references auth.users(id) on delete cascade,
  battle_id text not null,
  epoch bigint not null,
  record jsonb not null,
  first_received_at timestamptz not null default now(),
  primary key (user_id, battle_id)
);
create index telemetry_battles_retention on public.telemetry_battles(first_received_at);

alter table public.telemetry_consents enable row level security;
alter table public.telemetry_battles enable row level security;
revoke all on public.telemetry_consents, public.telemetry_battles from public, anon, authenticated;
grant select on public.telemetry_consents, public.telemetry_battles to authenticated;
create policy own_consent on public.telemetry_consents for select to authenticated
  using ((select auth.uid()) = user_id);
create policy own_battles on public.telemetry_battles for select to authenticated
  using ((select auth.uid()) = user_id);

create function public.set_telemetry(enabled boolean, delete_existing boolean)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  current_epoch bigint;
begin
  if uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if $1 is null or $2 is null then raise exception 'invalid consent'; end if;
  insert into public.telemetry_consents(user_id) values(uid) on conflict do nothing;
  -- save_battleも同じ行をロックする。遅延した旧世代の保存を削除後に通さない。
  select c.epoch into current_epoch from public.telemetry_consents c where c.user_id = uid for update;
  update public.telemetry_consents c set enabled = $1, epoch = current_epoch + 1 where c.user_id = uid;
  if $2 then delete from public.telemetry_battles b where b.user_id = uid; end if;
  return jsonb_build_object('enabled', $1, 'epoch', current_epoch + 1);
end $$;

create function public.save_battle(epoch bigint, record jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  consent public.telemetry_consents%rowtype;
  existing public.telemetry_battles%rowtype;
  battle text;
  started timestamptz;
  count_new integer;
  count_old integer;
begin
  if uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select c.* into consent from public.telemetry_consents c where c.user_id = uid for update;
  if not found or not consent.enabled or consent.epoch <> $1 or $1 is null then
    raise exception 'consent or epoch rejected' using errcode = '42501';
  end if;
  if $2 is null or jsonb_typeof($2) <> 'object' or octet_length($2::text) > 262144
    or ($2->>'schema_version') is distinct from '1'
    or jsonb_typeof($2->'battle_id') is distinct from 'string'
    or length($2->>'battle_id') not between 1 and 128
    or jsonb_typeof($2->'events') is distinct from 'array' then
    raise exception 'invalid battle record';
  end if;
  battle := $2->>'battle_id';
  count_new := jsonb_array_length($2->'events');
  if count_new = 0 or ($2#>>'{events,0,event_type}') is distinct from 'battle_started'
    or ($2#>>'{events,0,battle_id}') is distinct from battle
    or exists (select 1 from jsonb_array_elements($2->'events') e where (e->>'battle_id') is distinct from battle)
    or ($2#>>'{events,0,payload,started_at}') is null then
    raise exception 'invalid battle events';
  end if;
  started := ($2#>>'{events,0,payload,started_at}')::timestamptz;
  if not isfinite(started) then raise exception 'invalid battle time'; end if;
  select b.* into existing from public.telemetry_battles b where b.user_id = uid and b.battle_id = battle;
  if found then
    if existing.epoch <> $1 or existing.first_received_at <= now() - interval '90 days' then
      raise exception 'expired battle';
    end if;
    if existing.record = $2 then return; end if;
    count_old := jsonb_array_length(existing.record->'events');
    if count_new <= count_old or exists (
      select 1 from jsonb_array_elements(existing.record->'events') e where e->>'event_type' = 'battle_finished'
    ) then raise exception 'stale or finished battle'; end if;
    -- 初回受信日時を更新しない。厳密なイベントprefix比較は仕様の対象外。
    update public.telemetry_battles b set record = $2 where b.user_id = uid and b.battle_id = battle;
  else
    -- 未来の許容幅5分。7日超のログの新規登録をサーバーでも拒否する。
    if started <= now() - interval '7 days' or started > now() + interval '5 minutes' then
      raise exception 'battle start outside retry window';
    end if;
    insert into public.telemetry_battles(user_id, battle_id, epoch, record) values(uid, battle, $1, $2);
  end if;
end $$;
revoke all on function public.set_telemetry(boolean, boolean), public.save_battle(bigint, jsonb) from public, anon;
grant execute on function public.set_telemetry(boolean, boolean), public.save_battle(bigint, jsonb) to authenticated;
