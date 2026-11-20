-- Supabase DashboardでCronを有効にしてから適用する。
-- 既存同名ジョブがあれば上書きする。初回受信から90日、日次実行（UTC）。
select cron.schedule(
  'telemetry-retention-daily', '0 3 * * *',
  $$delete from public.telemetry_battles where first_received_at <= now() - interval '90 days'$$
);
