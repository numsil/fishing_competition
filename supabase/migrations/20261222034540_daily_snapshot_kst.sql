-- 관리자 하루 기록(daily_active_snapshots)을 한국 하루(0시~24시) 기준으로 찍는다.
-- 지금은 세계 표준시 하루라 한국 아침 9시에 날짜가 바뀌고, 크론도 한국 아침 8시 55분에 돈다.
-- 크론은 한국 밤 11시 55분(세계 표준시 14:55, cron.timezone = GMT)으로 옮긴다.
-- 지난 기록 줄은 그대로 둔다. 시험: supabase/tests/daily_snapshot_kst_test.sql

CREATE OR REPLACE FUNCTION public.record_daily_snapshot()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_today date := (now() AT TIME ZONE 'Asia/Seoul')::date;
  v_day_start timestamptz := v_today::timestamp AT TIME ZONE 'Asia/Seoul';
  v_day_end   timestamptz := (v_today + 1)::timestamp AT TIME ZONE 'Asia/Seoul';
  v_total int;
  v_dau int;
  v_wau int;
  v_mau int;
  v_new int;
  v_posts int;
BEGIN
  SELECT COUNT(*) INTO v_total
    FROM users WHERE is_deleted = false AND role = 'user';

  SELECT COUNT(*) INTO v_dau
    FROM users
    WHERE is_deleted = false
      AND last_seen_at >= now() - interval '24 hours';

  SELECT COUNT(*) INTO v_wau
    FROM users
    WHERE is_deleted = false
      AND last_seen_at >= now() - interval '7 days';

  SELECT COUNT(*) INTO v_mau
    FROM users
    WHERE is_deleted = false
      AND last_seen_at >= now() - interval '30 days';

  SELECT COUNT(*) INTO v_new
    FROM users
    WHERE is_deleted = false AND role = 'user'
      AND created_at >= v_day_start
      AND created_at <  v_day_end;

  SELECT COUNT(*) INTO v_posts
    FROM posts
    WHERE COALESCE(is_deleted, false) = false
      AND created_at >= v_day_start
      AND created_at <  v_day_end;

  INSERT INTO public.daily_active_snapshots
    (snapshot_date, total_users, dau, wau, mau, new_signups, posts_today)
    VALUES (v_today, v_total, v_dau, v_wau, v_mau, v_new, v_posts)
    ON CONFLICT (snapshot_date) DO UPDATE
      SET total_users = EXCLUDED.total_users,
          dau = EXCLUDED.dau,
          wau = EXCLUDED.wau,
          mau = EXCLUDED.mau,
          new_signups = EXCLUDED.new_signups,
          posts_today = EXCLUDED.posts_today;
END;
$function$;

-- 한국 밤 11시 55분 = 세계 표준시 14시 55분
SELECT cron.alter_job(
  job_id := (SELECT jobid FROM cron.job WHERE jobname = 'record_daily_snapshot_job'),
  schedule := '55 14 * * *'
);
