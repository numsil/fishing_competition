#!/bin/sh
# 색을 코드에 손으로 박는 것을 막는다.
#
# 규칙(CLAUDE.md): 색은 AppColors 만 쓴다. Color(0xFF...) 직접 쓰기 금지.
# 글로만 적혀 있던 규칙이라 15군데가 새어 들어갔다 (2026-12-23 정리).
#
# 예외 (여기 적힌 것만):
#   lib/core/theme/      색 이름을 정의하는 곳. 당연히 허용.
#   tier_avatar.dart     등급표 자체가 색 목록이다.
#   splash_screen.dart   그 화면 전용 배경. 다른 데 안 쓰인다.
#
# 예외를 늘리기 전에 먼저 물을 것: 이 색에 '뜻'이 있나? 있으면 AppColors 로.

set -e
cd "$(dirname "$0")/.."

HITS=$(grep -rn --include='*.dart' 'Color(0x' lib \
  | grep -v '^lib/core/theme/' \
  | grep -v 'tier_avatar.dart' \
  | grep -v 'splash_screen.dart' \
  || true)

if [ -n "$HITS" ]; then
  echo ""
  echo "손으로 박은 색이 있습니다. AppColors 의 이름을 쓰세요:"
  echo ""
  echo "$HITS" | sed 's/^/  /'
  echo ""
  echo "  이름이 없으면 lib/core/theme/app_colors.dart 에 먼저 추가하세요."
  echo "  정말 예외라면 tool/check_design_tokens.sh 에 이유와 함께 적으세요."
  echo ""
  exit 1
fi

echo "색: 이상 없음"
