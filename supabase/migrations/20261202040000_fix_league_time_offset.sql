-- 기존 리그의 start_time / end_time 을 9시간 당긴다.
--
-- 앱이 저장할 때 `.toUtc()` 를 빼먹어서, `toIso8601String()` 이 만든
-- 시간대 표시 없는 `"2026-11-28T07:30:00.000"` 을 timestamptz 컬럼이
-- **UTC 로 간주**해 저장했다. 즉 저장된 UTC 값이 사용자가 입력한 KST
-- 벽시계와 같아졌고, 실제 순간은 9시간 뒤가 되었다.
--
-- 읽을 때도 `.toLocal()` 이 없어 화면은 그 UTC 벽시계를 그대로 찍었다.
-- 두 실수가 상쇄되어 **화면은 맞아 보였고 서버만 틀렸다.** 그래서
-- auto_complete_expired_leagues 의 `end_time < NOW() - 1시간` 이 9시간
-- 늦게 성립했고, 대회가 끝난 뒤로도 9시간 동안 조과 등록 버튼이 살아 있었다
-- (조과 등록의 유일한 관문은 status = 'in_progress' 다).
--
-- 앱은 이 마이그레이션과 함께 양쪽 다 고쳤다(LocalDateTimeConverter,
-- toServerTime). 코드만 고치고 데이터를 두면 기존 리그가 9시간 뒤로
-- 보이므로 반드시 같이 간다.
--
-- 전수 확인: 9개 리그 모두 저장된 UTC 값이 00:00 / 07:30 / 15:00 / 17:00
-- 처럼 사람이 입력한 벽시계였다. 올바르게 저장된 행은 하나도 없었으므로
-- 전부 보정한다. 한국은 서머타임이 없어 상시 +9 다.
--
-- created_at 은 서버가 now() 로 넣으므로 건드리지 않는다.

UPDATE public.leagues
SET start_time = start_time - INTERVAL '9 hours',
    end_time   = end_time   - INTERVAL '9 hours';
