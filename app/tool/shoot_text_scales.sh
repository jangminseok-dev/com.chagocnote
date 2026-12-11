#!/usr/bin/env bash
# 큰 글자 그림 — 다섯 화면(하루 목록·방문 상세·기록·예약 등록 ②·반려동물 상세)을 글자 배율 1.0·1.3·2.0 으로 찍는다.
# app/ 에서 실행: tool/shoot_text_scales.sh
# 그림 15장과 넘침 기록(overflows.txt)이 app/build/screens/scale/ 에 남는다(gitignore 안). 비교하지 않는다.
# 로컬에서만 돌린다 — CI 에 넣지 않는다(보통의 flutter test 에서는 이 테스트들이 등록되지 않는다).
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build/screens/scale; mkdir -p build/screens/scale
flutter test --no-pub --dart-define=SHOOT_SCALES=true --plain-name '큰 글자 그림' \
  test/features/visit/screens/day_screen_test.dart \
  test/features/visit/screens/visit_detail_screen_test.dart \
  test/features/visit/screens/record_screen_test.dart \
  test/features/visit/screens/register_visit_screen_test.dart \
  test/features/customer/screens/pet_detail_screen_test.dart | tail -3
echo "그림 $(ls build/screens/scale/*.png | wc -l | tr -d ' ')장 — $PWD/build/screens/scale"
sort -o build/screens/scale/overflows.txt build/screens/scale/overflows.txt
cat build/screens/scale/overflows.txt
