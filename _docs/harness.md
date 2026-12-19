# 검증 장치

백엔드 명령은 `infra/`에서, 앱 명령은 `app/`에서, 웹 명령은 `web/`에서(맥의 node·pnpm) 실행한다.

| 무엇을 | 명령 |
|---|---|
| 단위 테스트 | `docker compose run --rm backend pytest apps tests -q -p no:cacheprovider -m "not integration and not network"` |
| 통합 테스트 (실제 Postgres·Redis) | `docker compose run --rm backend pytest apps tests -q -p no:cacheprovider -m integration` |
| 방문 상태 표 ↔ DB CHECK·부분 색인 대조 | 통합 테스트 안(`tests/integration/test_visit_status_schema.py`) — compare_metadata 가 못 보는 것을 본다 |
| 구조 계약 | `docker compose run --rm --no-deps backend lint-imports --config .importlinter` |
| 린트 (ruff) | `docker compose run --rm --no-deps backend ruff check .` — 설정은 `backend/ruff.toml`, 테스트는 보지 않는다 |
| 형 검사 (pyright) | `docker compose run --rm --no-deps backend pyright` — 설정은 `backend/pyrightconfig.json`(기본 수준), 테스트는 보지 않는다 |
| 라우트 표 | `docker compose run --rm --no-deps auth python scripts/print_routes.py` (인증 프로세스를 import하려면 개인키가 필요해서 `auth` 서비스에서 돌린다) |
| 로그인 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_auth_flow.sh` |
| 매장 개설·합류 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_shop_flow.sh` — 개발 DB에 확인용 매장과 유저가 남는다 |
| 회원 탈퇴 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_account_flow.sh` — 개발 DB에 "탈퇴한 사용자" 행이 남는다 |
| 고객·반려동물 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_customer_flow.sh` — 개발 DB에 확인용 매장·유저와 익명화한 고객이 남는다 |
| 고객 검색 줄 재생성 | `docker compose run --rm backend python scripts/rebuild_customer_search.py` (검색 줄이 원본과 어긋났을 때) |
| 예약·방문 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_visit_flow.sh` — 개발 DB에 확인용 매장·유저·고객·방문이 남는다 |
| 미디어 버킷 준비 | `docker compose run --rm backend python scripts/ensure_media_bucket.py` (버킷 생성 + 원본 수명주기 규칙. MinIO 는 계층 이동을 받지 않아 규칙을 건너뛴다) |
| 사진·기록 흐름 (게이트웨이·MinIO 경유) | `bash ../backend/scripts/check_media_flow.sh` — 버킷 준비 뒤. 서명 URL 로 저장소에 바로 올리고 읽는다. 개발 DB·버킷에 확인용 매장·사진이 남는다 |
| 알림장 흐름 (게이트웨이·MinIO 경유) | `bash ../backend/scripts/check_report_flow.sh` — 버킷 준비 뒤. 설정 → 보내기 → 공개 조회(헤더 `X-Report-Token`) → 열람 신호 → 끊기 → 410 → 다시 보내기 → 내려받기. 토큰과 서명 URL 은 화면에 찍지 않는다. 개발 DB·버킷에 확인용 매장·사진·알림장 링크가 남는다 |
| 알림톡 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_notification_flow.sh` — 채널 연동(토큰 `000000`) → 템플릿 승인(`reregister_templates.py --refresh`) → 발신번호 인증·문자 대체 → 예약 접수·리마인드 → 일정 변경 → 끝 `0000` 번호의 실패와 다시 보내기 → 취소 → 완료와 다음 예약 제안 → 알림장 → 연동 해제. dev 는 가짜 게이트웨이라 실제 발송이 없다. 디스패처가 서버 안에서 돌므로 상태를 몇 초 기다린다(`wait_status`). 번호·알림장 주소·업체 ID 는 화면에 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문·알림 줄이 남는다 |
| 보호자 회원 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_guardian_flow.sh` — 보호자 웹 세션 로그인(`session: web`, 30분·리프레시 없음) → 알림장 보내기 → 받은 링크로 잇기 → 다시 잇기(같은 연결) → 다른 계정 409 → 내 연결·아이들·지난 알림장 목록과 한 장(내부 메모 없음) → 매장이 링크를 끊으면 사라지고 다시 보내면 보임 → 매장이 보는 연결(여부와 날짜뿐)과 끊기 → 다시 잇기 → 보호자가 끊기 → (⑫) 리뷰 주소를 넣으면 알림장 끝에 기본 문구로 나오고 그 알림장만 빼면 칸이 없다 → 모아 보기의 칸·몸무게(켠 매장)·받은 적 없는 아이 404 → 가족 초대(43글자) → 다른 계정이 잇기 → 같은 알림장 → 쓴 초대 404 → 기본 보호자의 가족 한 줄 → 매장은 수만 → 가족은 초대 못 함 → 한 명 끊기 → 매장이 끊으면 가족도. 알림장 토큰·초대 코드는 헤더로만 넘기고 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문·알림장·연결이 남는다 |
| 매출 통계 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_sales_flow.sh` — 어제의 완료 방문 넷(카드·현금·이체 + 금액 없는 하나, 한 건은 항목 합 ≠ 총액)과 노쇼 하나, 지난달 첫날의 완료 방문 하나 → 요약(월)의 숫자를 손으로 센 값과 견줌(매출·방문 수·평균·결제 수단별·메뉴별·조정·처음/다시 온 아이·노쇼·금액 없는 수·앞 기간의 매출·합이 서로 맞는지) → 일·주 요약 → 이어지는 방문 목록 넷 → 금액을 채우면 매출이 늚 → 월 목표 정하기·읽기·요약에 보임·지우기 → 남은 예약 → 직원 403. 요약은 "어제"를 anchor 로 읽어 달의 첫날·월요일에 돌려도 같은 숫자다. 개발 DB 에 확인용 매장·유저·고객·방문·기록이 남는다 |
| 반복 예약 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_repeat_flow.sh` — 알림톡 연동(가짜 업체, 토큰 `000000`) → 간격·횟수 기본값 → 회차 미리 보기 → 가족 6번 잡기(한 묶음) → 알림 줄(접수 한 통·리마인드 회차마다) → 보낼 것 묶음에 회차 여섯 → 이후 전부 옮기기: 걸린 회차 409(`details`)·아무것도 안 바뀜 → 빼고 다시 → 이후 전부 취소(보낼 글에 회차 전부) → 지난 회차로 시작한 묶음의 마지막 회차 완료 → 이어 잡기 초안 → 직원도 반복 등록. 보낼 글은 찍지 않고 줄 수만 센다. 개발 DB 에 확인용 매장·유저·고객·방문·알림 줄이 남는다 |
| 전자 동의서 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_consent_flow.sh` — 노령·지병 아이의 예약에 동의 → 동의서 보내기(다시 보내도 같은 링크) → 로그인 없이 읽고 서명 → 동의가 사라짐 → 지병을 더하면 바뀐 토막만 → 매장에서 바로 서명(받은 날은 그대로) → 서명 보기 → 링크 끊기 → 토큰의 쓰임 → 익명화. 37줄 끝에 ⑪-B 의 열세 줄 — 설정 없이 기본값(14일) → 예약의 보낼 것 묶음(예약 안내 + 동의서 링크, 다시 불러도 같다) → 노령 토막의 글 고치기 → 보호자 화면에 고친 글 → 옛 지문 409 → 노령 나이를 바꾸면 동의가 사라지고 묶음이 예약 안내뿐. 50줄 |
| 문진표 끝의 동의서 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_intake_consent_flow.sh` — 시작에 개발 Redis 의 공개 제출 횟수 키를 지운다 → 새 손님용 링크를 열면 동의서 구역(글 셋·노령 나이·지문) → 노령 아이를 서명 없이 내면 422 `CONSENT_REQUIRED` → 연 뒤 매장이 글을 고치면 옛 지문은 409, 다시 열면 고친 글 → 서명과 함께 내면 맡아 둠(한 장에 요약, 고객 표 그대로) → 지병을 더해 등록하면 받은 날이 서명한 날이고 지병 토막만 남음, 받은 길 `intake` → `모든 아이에게` 를 켜면 어린 아이도 서명. 18줄 |
| 첫 방문 문진표 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_intake_flow.sh` — 설정 없이 새 손님용 링크 → 로그인 없이 열고 아이 둘을 적어 냄(둘째는 보호자 칸 없이, 다 적었어요로 닫힘) → 받은 문진표 둘(고객 표는 그대로) → 한 번에 등록(답이 사라짐, 같은 답으로 두 번은 404) → 등록된 고객의 새 아이 → 다시 받기(아이 이름만, 저절로 반영하지 않음) → 칸 끄기·질문 더하기 → 보낸 서류·끊기 → 익명화 뒤 없음. 40줄 |
| 미용 주기 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_revisit_flow.sh` — 콩이 35일마다·두부 50일마다·보리 한 번의 완료 방문 → 반려동물 상세의 주기를 손계산과 견줌(5주·7주·기본 4주 어림) → 다시 올 때가 된 아이의 곧·지남과 수, 매출 요약의 지난 아이 수 → 직접 정하기(3주 → 지남)·지우기 → 예약을 잡으면 빠짐 → 안내한 날 → 어제 완료한 방문의 남은 일(하루 머리·달력)과 하루 마무리의 장(결제 → 알림장) → 금액을 적으면 `paid` 이고 장이 줄어듦 → 보내지 않음·되돌리기 → 앞날의 하루 마무리는 빔 → 기본 간격을 8주로 바꾸면 어림한 아이가 빠짐 → 직원 403·로그인 없이 401. 36줄. 안내 글은 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문·기록이 남는다 |
| 확인할 것 흐름 (게이트웨이 경유) | `bash ../backend/scripts/check_visit_checks_flow.sh` — 노령·지병 아이의 내일 예약에 첫 방문·동의·지병 → 동의를 적으면 사라짐 → 지병을 더하면 다시 뜸 → 어제 완료·그저께 노쇼인 보호자의 예약에 노쇼만 → 직원이 주의를 달면 상세·하루 목록의 수·고객 목록·반려동물 상세에 보임 → 미리 보기(남의 아이 빠짐·없는 고객 404·범위 밖 422) → 풀면 사라짐 → 확인할 것이 있어도 시작·완료됨 → 다른 매장 404·403. 32줄. 주의 사유·전화번호는 찍지 않는다. 개발 DB 에 확인용 매장·유저·고객·방문이 남는다 |
| 알림톡 템플릿 재등록·심사 상태 조회 | `docker compose run --rm backend python scripts/reregister_templates.py [--shop <id>] [--refresh]` — 기본은 연동된 매장(또는 하나)에서 코드의 `TEXT_VERSION` 과 다르거나 반려된 종류(없는 종류 포함, `next_visit` 은 켠 매장만)를 새 판으로 등록·검수 요청. `--refresh` 는 등록 없이 `pending` 템플릿의 업체 상태만 적는다(디스패처의 10분 주기를 바로 당긴다). 출력은 매장 ID·종류·결과만 |
| 알림 표 ↔ DB CHECK·부분 색인·유일 제약 대조 | 통합 테스트 안(`tests/integration/test_notification_schema.py`) — 0011 의 CHECK 13개·유일 제약·부분 유일 색인(`uq_notification_messages_pending`)을 실제 DB 와 대조한다 |
| 미디어 정리 | `docker compose run --rm backend python scripts/purge_stale_media.py` (하루 넘게 어느 기록도 가져가지 않은 사진·영상 — 운영은 주기적으로) |
| 최근 방문순 키 복구 | `docker compose run --rm backend python scripts/rebuild_last_visit.py` (고객 목록 '최근 방문순'이 방문 기록과 어긋났을 때) |
| 플랫폼 운영자 지정 | `docker compose run --rm backend python scripts/grant_operator.py <user_id>` |
| 백엔드 의존성 고정 | `docker compose run --rm --no-deps backend sh -c "pip install -q --root-user-action=ignore pip-tools && pip-compile -q --strip-extras -o requirements.txt requirements.in"` — 직접 쓰는 패키지는 `backend/requirements.in`(범위)에 적고, 이 명령이 간접 의존성까지 `==`로 고정한 `requirements.txt`를 만든다(이미지는 이것을 설치한다). 이미 고정된 버전은 그대로 두니, 올릴 때는 `pip-compile`에 `--upgrade`(전부)나 `-P <패키지>`를 더한다. 그 뒤 `docker compose build backend`와 테스트 |
| 앱 정적 분석 | `flutter analyze` (`app/`에서, 경고 0) |
| 앱 테스트 (위젯·골든·`ApiClient` 포함) | `flutter test --timeout 30s` (`app/`에서. 화면이 닫히기를 잘못 기다리는 테스트가 기본 10분을 멈추지 않게) |
| 앱 구조 테스트 (기능 폴더 import 방향·라우터 가드 전수) | `flutter test test/design/feature_imports_test.dart test/core/router/app_router_test.dart` (`app/`에서. 전체 테스트에 포함되지만 구조를 건드린 변경은 이 둘을 먼저 돌린다) |
| 앱 골든 갱신 | `flutter test --update-goldens` (`app/`에서, 의도해서 바꿀 때만) |
| 앱 개발용 실행 | `app/tool/run_dev.sh` (백엔드를 `infra/`에서 먼저 띄운 뒤) |
| 앱 흐름 전부 (iOS 시뮬레이터) | `app/tool/run_flows.sh [이름 …]` — 준비·권한·인자까지 맡아 차례로 돌리고 결과 표 `app/integration_test/flow_results.md` 를 고쳐 쓴다(전부 40분쯤). 손으로 돌리는 흐름과 통과의 뜻은 스크립트의 머리에 있다 |
| 앱 흐름 확인 (시뮬레이터 + 실서버) | `SHOTS_DIR=<폴더> flutter drive --driver=test_driver/integration_test.dart --target=integration_test/<파일> -d <기기> --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://127.0.0.1:8080 …` (`app/`에서. 파일 머리 주석에 준비와 추가 `--dart-define`이 있다 — `visit_flow_test.dart`(③-A2), `draft_flow_test.dart`(③-A3 카톡 초안), `record_flow_test.dart`(④-2a 사진·기록·완료 — 준비는 `infra/`에서 `bash ../app/tool/prepare_record_flow.sh`, 실행마다 새로), `photo_flow_test.dart`(④-2b 넘기기·크게 보기·원본 저장·피드·달력·고객 탭 사진 — 준비는 같은 스크립트, 그리고 실행마다 바로 앞에 `xcrun simctl privacy <기기> grant photos-add com.chagocnote.app`: `flutter drive`가 끝날 때 앱을 지워 권한도 사라진다), `error_flow_test.dart`(오류 화면 다듬기 — 띠·처음 실패 문구·인터넷 복귀·대기열 멈춤, 준비는 같은 스크립트), `video_flow_test.dart`(④-3a 영상 — 5초 압축·올리기, 65초 앞 60초 자르기, 크게 보기 재생·원본 저장, 방문당 3편 한도, 회전 메타 세로, 준비는 같은 스크립트, 그리고 표본 폴더 `--dart-define=VIDEO_ASSETS=<절대 경로>/app/integration_test/assets` — 시뮬레이터는 맥 파일을 그대로 읽는다. 에뮬레이터는 맥 파일을 못 읽으니 먼저 `adb push integration_test/assets/. /data/local/tmp/vflow/` 하고 `VIDEO_ASSETS=/data/local/tmp/vflow`를 준다. 앨범 저장은 흐름이 대역으로 바꿔 권한이 필요 없다), `dictation_flow_test.dart`(④-3b 말로 기록하기 — iOS 시뮬레이터. 확인 1은 실제 음성 인식 채널: 시뮬레이터는 availability 는 지원이라 답하지만 시작하면 곧바로 `unsupported`로 끝나 미지원 안내가 뜨는 경로, 확인 2는 인식기 대역으로 커서 자리 받아쓰기·저장·상세. 준비는 같은 스크립트, 그리고 실행마다 바로 앞에 `xcrun simctl privacy <기기> grant microphone com.chagocnote.app` + 음성 인식은 simctl 이 지원하지 않아 시뮬레이터 `data/Library/TCC/TCC.db`의 `access`에 `kTCCServiceSpeechRecognition` 행을 넣고 `launchctl kickstart -k system/com.apple.tccd` — 명령은 파일 머리 주석. 시스템 권한 창이 남아 있으면 스크린샷이 하얗게 찍히니 시뮬레이터를 다시 켠다), `report_flow_test.dart`(⑤-3 알림장 — 보내기·보호자 웹에서 링크 열기·하루 목록과 피드의 표시·되돌리기 거절·다시 공유·설정·끊기·다시 보내기. 준비는 `infra/`에서 `bash ../app/tool/prepare_report_flow.sh`, 실행마다 새로 — 운영자 지정을 `docker compose exec`로 하므로 개발 스택이 떠 있어야 한다. 흐름이 받은 링크를 실제로 열므로 보호자 웹(compose 의 `web`, http://127.0.0.1:3010)도 떠 있어야 하고, 에뮬레이터는 `adb reverse tcp:3010 tcp:3010`도 한다. 공유 시트는 받은 글을 적어 두는 대역이고, 마지막 확인만 실제 채널로 넘겨 OS 공유 시트를 띄운 채 끝난다 — 시트를 닫지 않는다. 링크에는 토큰이 들어 있어 흐름은 주소를 찍지 않고 같다·다르다만 본다), `notification_flow_test.dart`(⑥-2 알림톡 — 새 매장에서 채널 연동(인증번호 `000000`)과 "심사 중", 연동·승인된 매장의 설정(리마인드 시각 바꾸기), 방문 상세의 "예약 접수 · 보냄"과 전날 리마인드 예정, 끝 `0000` 번호의 "못 보냈어요"와 [다른 방법으로 보내기], 알림장을 알림톡으로 보내기, 직원 읽기 전용. 준비는 `infra/`에서 `bash ../app/tool/prepare_notification_flow.sh`, 실행마다 새로 — 매장 둘을 만들고 한쪽은 연동·템플릿 승인(`reregister_templates.py --refresh`)·예약까지 끝낸다. dev 는 가짜 게이트웨이라 실제 발송이 없고, 발송은 서버의 디스패처가 몇 초 뒤에 하므로 흐름이 상세를 다시 읽으며 기다린다. 공유 시트는 받은 글을 적어 두는 대역이고 글(번호·주소가 들 수 있다)은 찍지 않는다), `guardian_link_flow_test.dart`(⑦-3 보호자 계정 연결 — 사장에게 [보호자] 탭의 "보호자 계정 연결됨 · 이은 날", 확인에서 취소하면 그대로, 직원이 끊으면 알리고 줄이 사라지고 다시 열어도 없다. 준비는 `infra/`에서 `bash ../app/tool/prepare_guardian_flow.sh`, 실행마다 새로 — 알림장을 보내고 보호자 계정(웹 세션)으로 이어 둔다. 보호자 웹은 떠 있지 않아도 된다. 알림장 토큰·주소는 찍지 않는다), `sales_tab_flow_test.dart`(⑧-2·⑧-3 매출 탭 — 월 보기의 큰 숫자가 서버의 매출과 같다, 아래로 내리면 결제 수단·조정·손님·예약, [연]의 매출, 금액을 적지 않은 방문 목록 → 방문 상세, 노쇼 목록, 메뉴의 방문 둘, 다시 올 때가 지난 아이 → 반려동물 상세, 목표 바꾸기·지우기, 요약 공유(받은 글에 매출이 있고 이름·번호가 없다 — 공유 시트는 받은 글을 적어 두는 대역), 직원 안내. 준비는 `infra/`에서 `bash ../app/tool/prepare_sales_flow.sh`, 실행마다 새로 — 어제의 완료 방문 넷(사진 둘)과 노쇼, 지난달 방문, 내일 예약, 월 목표, 60일 전에 다녀간 아이 하나를 만들고 화면과 견줄 숫자·메뉴 이름을 서버의 요약에서 읽어 넘긴다. 오늘이 1일이면 `BACK=1` 로 흐름이 ‹ 를 한 번 누르고, 올해 매출이 0 이면(1월 1일) 연 보기 확인을 건너뛴다), `visit_checks_flow_test.dart`(③-B2 확인할 것 — 하루 목록의 `확인 2`, 방문 상세의 묶음과 지병 메모 펼치기, [받았어요] 뒤 동의 줄이 사라지고 서버에도 없다, 반려동물 상세의 받은 날과 주의 표시 시트, 고객 목록의 `주의`, 예약 등록의 묶음에 주의 줄이 떠도 저장된다, 주의 지우기. 준비는 `infra/`에서 `bash ../app/tool/prepare_visit_checks_flow.sh`, 실행마다 새로 — 노령·지병 아이와 내일 예약 하나를 만들고 그 예약의 항목이 첫 방문·동의·지병인지 확인한다. 주의 사유는 흐름이 적는 고정 글이다), `archive_flow_test.dart`(⑫-3 — 알림장 설정의 몸무게가 보이는 모습, 리뷰 주소 저장·[열어 보기](바깥 주소 열기 채널은 받은 주소를 적는 대역 — 브라우저를 띄우지 않는다), 가족 수 [+], 보낸 알림장의 사진 고르기에서 리뷰 줄을 끄고 저장하면 서버의 `show_review` 가 false, 연결 줄의 `· 가족 1명`. 준비는 `infra/`에서 `bash ../app/tool/prepare_archive_flow.sh`, 실행마다 새로 — 알림장을 보내고 보호자 계정(웹 세션)으로 이은 뒤 가족 한 명을 잇는다. 알림장 토큰·초대 코드는 찍지 않는다)). 공용 도구는 `integration_test/flow_kit.dart`. 안드로이드 에뮬레이터는 `-d emulator-5554`로 같은 명령을 쓰되, 먼저 `adb reverse tcp:8080 tcp:8080`과 `adb reverse tcp:9010 tcp:9010`(에뮬레이터 안의 127.0.0.1 을 맥의 게이트웨이·MinIO 로)을 한다 — 앨범 권한은 API 29 넘으면 필요 없다. zsh 에서 준비 결과를 변수로 받으면 `${=D}`로 펼친다 — 그냥 `$D`는 한 인자로 넘어가 `--dart-define`이 비는다 |
| 공유 받기 확인 | 실기기에서 카톡 [공유] → 차곡노트 (시뮬레이터엔 카톡이 없고 App Group 은 서명이 있어야 붙는다) |
| 실기기로 볼 것 | `_docs/device-checks.md` — 시뮬레이터로는 알 수 없는 것의 목록. 배포 전에만 본다. 묶음마다 더한다 |
| 시연용 매장 만들기 | `python3 app/tool/seed_demo_shop.py [--photos <폴더>]` (저장소 루트에서, 개발 스택이 떠 있을 때. 돌릴 때마다 새 매장 — 아이 열둘·석 달의 방문과 매출·전후 그림·알림장·예약·교육. 이름·번호는 한눈에 가짜다. 링크 파일은 `web/test-results/demo-shop.json`) |
| 그림 남기기 — 웹 화면 여덟 × 두 기기 | 시연용 매장을 만든 뒤 `pnpm screens` (`web/`에서. Pixel 7 과 아이폰 크기(WebKit — 처음에 `pnpm exec playwright install webkit`). 비교하지 않는다. 그림은 `web/test-results/screens/`) |
| 그림 남기기 — 앱 다섯 화면 × 글자 배율 셋 | `tool/shoot_text_scales.sh` (`app/`에서. 가짜 서버, 그림과 넘침 기록 `overflows.txt` 는 `app/build/screens/scale/`) |
| 그림 남기기 — 시연용 매장의 앱 화면 | `tool/shoot_demo_screens.sh` (`app/`에서. 새 매장을 만들고 시뮬레이터에서 찍는다. 그림은 `app/build/screens/demo/`) |
| 모음 그림 | `python3 tool/make_screen_sheets.py` (`app/`에서. 위 셋을 화면별로 묶어 `app/build/screens/sheets/` 에. 그림은 전부 gitignore 안이고 로컬에서만 찍는다 — CI 에 넣지 않는다) |
| 웹 준비 | `pnpm install` (`web/`에서. e2e 브라우저는 `pnpm exec playwright install chromium`) |
| 웹 컴포넌트·단위 | `pnpm test` (Vitest) |
| 웹 빌드·형 검사 | `pnpm build` (`tests/**`도 형 검사에 들어간다) |
| 웹 서버 응답 | `pnpm check:server` — `pnpm build` 뒤. 가짜 백엔드와 `next start`를 빈 포트에 띄워 상태 코드·헤더 셋·첫 HTML·백엔드 호출 수·세션과 잇기 쿠키·로그인이 필요한 곳의 이동·기록에 토큰과 쿠키 값이 없는지를 보고 둘 다 끈다(가짜 백엔드가 인증도 맡는다) |
| 웹 개발 서버 | compose 의 `web` (`infra/`에서 `docker compose up -d web`, http://127.0.0.1:3010. 지우기는 `docker compose rm -sf web` — 볼륨은 남는다) |
| 웹 실제 브라우저 흐름 | `pnpm e2e:prepare && pnpm e2e` — 개발 스택과 compose 의 `web`이 떠 있어야 한다. 준비가 게이트웨이로 확인용 매장·방문·사진·알림장과 가로 넘침을 볼 긴 글 알림장을 만들고 링크를 `web/test-results/e2e-links.json`(gitignore)에 쓴다. 보호자 흐름(`guardian.spec.ts`)이 쓸 둘째 고객의 알림장 둘과 로그인 이름도 여기 있다 — compose 의 `web` 에 `DEV_LOGIN=1` 과 루트 `.env` 의 `WEB_SESSION_SECRET` 이 있어야 한다 |
| 웹 동의서 (세 층에 들어 있다) | `pnpm test`(화면·서명 칸·제출) · `pnpm check:server`(동의서 18줄 — 상태 코드·헤더 셋·미리보기에 아이 이름이 없음·제출의 상태 코드·다른 출처 403·큰 본문 413·기록에 이름과 서명이 없음) · `pnpm e2e`(`consent.spec.ts` 8 — 열기·칸 수·빠진 것·읽는 사이 지병이 더해짐·보냈어요·끊은 링크·폭 320·스크립트 끔) |
| CI (GitHub Actions) | 푸시마다 바뀐 영역의 워크플로만 돈다 — `backend.yml`(구조 계약·린트·형 검사·단위·통합), `web.yml`(Vitest·빌드·`check:server`), `app.yml`(analyze·test, 골든 비교 끔). Actions 화면에서 손으로도 돌린다 |

- CI 는 우분투 러너만 쓴다(비공개 저장소라 무료 분이 월 2,000분이고 macOS 는 10배로 깎인다). 작업마다 시간 상한(백엔드 30분·웹과 앱 20분)이 있고 같은 브랜치에 새로 푸시하면 앞선 실행을 취소한다. 백엔드의 `.env`·`.env.auth`는 `generate_dev_env.py`로 실행마다 새로 만드는 일회용이다. 앱 골든은 맥에서 만들어 리눅스와 글꼴 렌더링이 달라서 CI 는 `--dart-define=SKIP_GOLDEN_COMPARE=true`로 비교만 끈다(`app/test/flutter_test_config.dart`) — 골든은 로컬에서 본다. 맥의 Flutter 를 올리면 `app.yml`의 `flutter-version`도, pnpm 은 `web/package.json`의 `packageManager`를 따른다.
- 통합 테스트는 별도 데이터베이스 `chagocnote_test`를 쓴다. 개발 데이터를 건드리지 않는다. pytest가 세션마다 한 번 `scripts/prepare_test_db.py`를 돌려 스키마를 비우고 `alembic upgrade head`로 다시 만든다. 테스트 사이에는 시드 표(`roles`, `permissions`, `role_permissions`, `pet_condition_types`)와 마이그레이션 버전 표(`alembic_version`)를 뺀 모든 표를 비운다.
- 마이그레이션은 손으로 쓴다. `tests/test_schema_drift.py`가 마이그레이션 결과와 ORM이 어긋나면 실패한다. 새 ORM 모듈은 `backend/orm_registry.py`에 등록한다.
- 구조 위반은 테스트가 아니라 import-linter가 잡는다. 구조를 건드린 변경은 테스트와 구조 계약을 둘 다 돌린다. 계약은 6종이다 — 설계 문서가 말하는 5종에 "core는 스포크를 import하지 않는다"를 하네스에서 더했다.
- 라우터를 추가하거나 옮긴 변경은 라우트 표를 변경 전후로 비교한다.
- 앱의 구조 위반은 `test/design/feature_imports_test.dart`(기능 폴더 사이 import 는 `auth` 공용·`home` 껍데기·`visit → customer`만)와 `test/core/router/app_router_test.dart`(열린 경로 목록 밖의 모든 경로는 매장 선택이 없으면 막힌다)가 잡는다. 기능 폴더나 경로를 더한 변경은 이 둘을 돌린다.
- 유스케이스는 스텁 포트로 검증한다. mock 프레임워크보다 스텁 구현을 쓴다. 공용 스텁(`apps/*/tests/helpers/fakes.py`)은 포트 ABC를 상속한다 — 포트에 메서드를 더하고 스텁을 빠뜨리면 인스턴스를 만드는 순간 잡힌다(`apps/*/tests/test_fakes_are_ports.py`). 테스트 파일 안의 부분 스텁(`_Stub*`)은 그 테스트가 부르는 메서드만 가지므로 상속하지 않는다.
- `tests/integration/`은 두 프로세스의 실제 앱 객체에 붙어 프로바이더·DB 커밋·Redis까지 통과한다. 인증 프로세스의 개인키는 테스트마다 새로 만든 키로 바꿔 넣는다.
- 스포크를 새로 만들면 첫 통합 테스트로 "A매장 멤버가 B매장의 경로를 부르면 403"(테넌트 격리)을 둔다. notification 도 그렇게 시작했다(`tests/integration/test_notification_onboarding_wiring.py`·`test_notification_messages_wiring.py`의 첫 테스트).
- 요청 밖(디스패처·운영자 스크립트)에서 `ShopContext`를 만드는 곳은 `hub/app/dtos/shop_context.py`의 `system_context` 하나다(권한 빔). 테스트가 요청 밖 코드를 돌릴 때도 이것을 쓴다 — 가드를 흉내 내는 다른 생성자를 만들지 않는다.
- 디스패처는 테스트에서 루프를 띄우지 않고 `build_dispatcher(session, gateway=FakeGateway(), now=lambda: fixed).run_once()`로 한 번씩 돌린다(`tests/integration/test_notification_dispatcher_wiring.py`). 상한은 `monkeypatch.setattr(dispatcher_provider, "NOTIFICATION_DAILY_CAP", 1)`, 요청 쪽 게이트웨이는 `main.app.dependency_overrides[get_message_gateway] = lambda: fake`(끝나면 pop). `dispatcher_wakeup._event`는 처음 `wait()`한 이벤트 루프에 묶이므로 `wait`를 부르는 테스트 파일은 autouse 픽스처로 새 `asyncio.Event`를 넣는다.
- 통합 테스트 두 세션을 **동시에** 돌리면(전체 + 파일 하나) 같은 테스트 DB 를 TRUNCATE 해 서로 깨진다 — 차례로 돌린다. 대역 서버(테스트 DB 로 흐름 스크립트를 돌리는 임시 서버)도 통합 테스트와 같이 띄우지 않는다.
- 실제 발송 업체(`api.solapi.com`)는 테스트에서 부르지 않는다 — 어댑터 테스트는 `httpx.MockTransport`, 나머지는 `FakeGateway`/`SpyGateway`(`notification/tests/helpers/fakes.py`)다. `.env`의 `SOLAPI_*`가 비어 있으면 dev 는 가짜 게이트웨이다.
- 허브 포트 자리를 새로 만들어도 더할 목록은 없다. `tests/route_inspection.py`가 두 앱의 라우트 의존성 트리를 훑어 ① 채우지 않은 허브 포트 자리 ② `{shop_id}` 경로인데 `get_shop_context`를 거치지 않는 라우트 ③ `/v1/platform/` 경로인데 `require_operator`를 거치지 않는 라우트를 잡는다. API 프로세스는 `tests/test_hub_port_binding.py`가, 인증 프로세스는 `tests/integration/test_route_wiring.py`가 돌린다.
- 권한이나 불변식이 걸린 슬라이스를 계획할 때는 악의적이거나 운 나쁜 시나리오(내보내진 사람이 쥔 것, 같은 요청이 동시에 두 번, 읽기와 쓰기 사이)를 먼저 표로 적고, 각각을 막는 코드와 테스트를 작업에 넣는다. 작업별 검토는 계획서와의 일치가 아니라 그 표를 기준으로 한다.
- 통합 테스트에서 두 번째 로그인 수단이 필요하면 `fake_kakao` 픽스처를 쓴다.
- 통합 테스트는 compose 의 MinIO 도 쓴다(`backend` 서비스가 `minio`에 기댄다). 미디어가 필요한 테스트는 `media_storage` 픽스처를 쓴다 — 테스트 버킷 `chagocnote-test`를 시작 때 비우고(테스트마다 DB ID 가 1부터라 키가 겹친다), 컨테이너 안에서 서명 URL 로 PUT 하도록 공개 주소를 내부 주소로 둔다. 사진 하나를 확인까지 마치는 도우미는 `tests/integration/support.py`의 `ready_photo`다.
- 마이그레이션에 시드 표를 새로 만들면 루트 `conftest.py`의 `_KEEP_TABLES`에 더한다. 빠뜨리면 첫 테스트가 시드를 비워 그다음 테스트부터 실패한다.
- 두 세션 경합 테스트는 막힌 호출을 `asyncio.create_task`로 들고 있다가 앞선 세션이 커밋한 뒤의 결과를 본다. "기다렸다"만으로 판별하지 않는다 — 외래 키의 암묵적 잠금이나 같은 행의 다른 잠금 때문에 잠금 코드가 없어도 기다릴 수 있다. 잠금 코드를 빼는 변이로 테스트가 실패하는지 확인한다.
- 공개 경로(`/v1/public/`)는 `tests/route_inspection.py`의 허용 목록(`_PUBLIC_ROUTES`)에 더한다. 목록에 없는 공개 경로와 로그인·매장 확인을 거치는 공개 경로는 `find_route_violations`가 잡는다.
- 로그인 없이 열리는 경로는 프로세스마다 목록 전체를 못 박는다(`routes_without_login`) — API 프로세스는 `tests/test_hub_port_binding.py`(넷), 인증 프로세스는 `tests/integration/test_route_wiring.py`(다섯). 경로를 열거나 로그인 의존성을 빼면 목록과 달라져 실패한다. 일부러 연 경로는 두 곳(허용 목록, 프로세스별 목록)에 함께 적는다.
- 로그인 없는 경로의 응답은 표식 문자열로 본문 전체를 검사한다. 내부 메모·결제 수단·예약 메모·보호자 이름·전화번호·고객 메모에 표식을 넣고, 모든 항목을 켠 응답의 글자열 어디에도 없는지 본다(`tests/integration/test_public_report_wiring.py`). 칸 이름만 보는 검사로는 값이 다른 칸에 섞이는 것을 놓친다.
- 토큰·서명 URL 이 든 응답을 다루는 통합 테스트가 실패하면 pytest 가 지역 변수를 찍는다. 출력을 옮겨 적을 일이 있으면 `--tb=line`·`--tb=no`로 돌린다.
- 테스트 파일을 골라 돌릴 때 `tests/test_hub_port_binding.py`는 맨 뒤에 두거나 따로 돌린다. 통합 파일 사이에 두면 뒤쪽 통합 파일이 `fixture 'wired' not found`로 멈춘다(전체 실행에는 없다. 원인은 조사하지 않았다).
- 웹의 `check:server`는 `.next`의 빌드를 띄운다. 코드를 고친 뒤 `pnpm build` 없이 돌리면 옛 빌드를 검사한다. 빌드가 없으면 "먼저 `pnpm build` 를 돌린다"로 멈춘다. 응답 헤더 셋은 `next start`로만 본다 — `next dev`는 페이지의 `Cache-Control`을 덮지 못한다.
- dev 와 build 를 오가다 `web/.next`가 꼬이면 지운다. 다만 compose 의 `web`이 떠 있는 동안에는 맥에서 `web/.next`를 지울 수 없다(`Permission denied` — 볼륨의 마운트 자리다). `web`을 지운 뒤에 지운다. 맥의 `pnpm build`는 `web`이 떠 있어도 된다.
- compose 의 `web`은 `node_modules`·`.next`를 볼륨(`web_node_modules`·`web_next`)에 둔다. 맥의 `web/node_modules`(darwin 바이너리)와 컨테이너의 것(linux-musl)이 서로 가린다. pnpm 저장소는 `--store-dir node_modules/.pnpm-store`로 볼륨 안에 둔다 — 빼면 저장소 루트에 수백 MB 의 `.pnpm-store/`가 생긴다. 파일 변경 감지는 폴링 없이 된다(Docker Desktop, 맥).
- e2e 는 돌릴 때마다 먼저 `pnpm e2e:prepare`를 돌린다. 첫 테스트가 "아직 아무도 열지 않은 링크"를 전제하므로 준비 없이 다시 돌리면 그 테스트가 실패한다. `workers: 1`로 적힌 순서대로 돌며, 테스트 하나만 골라 돌리면(`-g`) 이 전제가 깨질 수 있다.
- e2e 준비는 개발 DB 와 버킷에 확인용 매장·유저·고객·방문·사진·알림장 링크를 남긴다. 지우는 스크립트는 없다.
- e2e 는 `next dev`에 붙는다. `next.config.ts`의 `allowedDevOrigins: ['127.0.0.1']`을 빼면 `http://127.0.0.1:3010` 에서 브라우저 쪽 코드가 막혀 크게 보기·열람 신호·404 화면 글자 테스트가 실패한다.
- 웹을 띄운 기록(`next dev`·`next start`)에 토큰이 없어야 한다. `check:server`의 마지막 줄이 `next start`의 기록을 보고, `next dev`는 `logging.incomingRequests: false`로 요청 주소를 찍지 않는다.
- 임베딩 프로세스(`embed/`, compose 의 `embed`)는 백엔드와 다른 이미지다. 테스트는 그 컨테이너에서 돈다 — `infra/`에서 `docker compose run --rm --no-deps embed pytest -q`. `test_encoder.py`는 이미지에 든 실제 모델로 돌고(인터넷이 필요 없다) `test_app.py`는 가짜 인코더로 돈다. 의존성이나 모델 판(`infra/docker/embed.Dockerfile`의 `MODEL_REVISION`)을 바꾸면 `docker compose build embed` 뒤에 다시 돌린다. CI 에는 넣지 않았다(이미지를 지을 때 모델 파일을 받는다) — 로컬에서 확인한다.
- 검색 색인기도 테스트에서 루프를 띄우지 않고 `build_indexer(session, embedder=FakeEmbedder(), now=…).run_once()`로 한 번씩 돌린다(`tests/integration/test_search_indexer_wiring.py`). 미룬 줄을 집게 하려면 `now`를 뒤로 민다. 요청 쪽의 임베딩은 `monkeypatch.setattr(search_wiring, "_embedder", fake)`로 바꾼다(`tests/integration/test_search_wiring.py`). 단위·통합 테스트는 실제 임베딩 프로세스를 부르지 않는다 — CI에 `embed`가 없다.
- 검색의 매장 격리는 **저장소 수준에서도** 본다(`tests/integration/test_search_schema.py`의 후보 질의 테스트). HTTP로만 보면 결과에 이름을 붙이는 단계(`briefs`)가 다른 매장의 줄을 걸러 줘서, 질의의 `shop_id` 조건을 빼는 변이가 살아남는다.
- 검색 품질 확인(`scripts/check_search_quality.py`)과 검색 흐름(`check_search_flow.sh`)은 실제 임베딩 프로세스가 떠 있어야 한다(`docker compose up -d embed`). 품질 확인은 개발 DB의 가짜 매장 번호(9000000001)에 글 60개를 넣고 끝나면 지운다. 흐름은 `embed`를 멈췄다 다시 띄운다 — 중간에 끊기면 `docker compose start embed`. 뜻 검색은 맞는 글이 없어도 가까운 글 몇 개를 주므로 "사라졌다"는 줄 수가 아니라 그 글이 없는지로 본다.
- 검색어·글이 로그에 없는지는 흐름을 돌린 뒤 `docker compose logs backend embed gateway --since 30m | grep -c <검색어>`로 본다(0이어야 한다). 접근 로그에는 `/search?[가림]`만 남는다.
- 앱의 검색 시뮬레이터 흐름(`app/integration_test/search_flow_test.dart`)은 준비(`infra/` 에서 `bash ../app/tool/prepare_search_flow.sh`)가 색인이 끝날 때까지 기다린 뒤 `--dart-define` 을 찍는다 — 개발 스택과 `embed` 가 떠 있어야 한다. 흐름은 글을 바꾸지 않으므로 같은 준비물로 iOS·안드로이드를 이어 돌려도 된다. zsh 에서는 `${=D}` 로 펼친다(안 펼치면 로그인 이름이 비어 로그인 화면에서 멈춘다). **기기에서는 포커스를 내린 입력 칸에 `enterText` 를 다시 하면 글이 들어가지 않는다** — 같은 칸의 두 번째 입력부터는 칸의 컨트롤러로 넣는다(흐름의 `type`). 뜻 검색은 가까운 글을 여럿 줄 수 있으니 줄의 순서가 아니라 제목·종류로 줄을 찾는다(`rowOf`).

- 공개 서류의 제출은 접속 주소당 10분에 10번까지다 — **문진표 흐름 한 번이 8번을 쓴다.** 동의서·문진표 흐름을 10분 안에 이어 돌리면 429 로 실패한다. 기다리거나 개발 Redis 의 `customer:form-writes:*`·`customer:form-hits:*` 키를 지운다(`docker compose exec -T redis redis-cli --scan --pattern 'customer:form-*'`).

- 앱의 동의서 시뮬레이터 흐름(`app/integration_test/consent_flow_test.dart`, 7단계)은 준비(`infra/` 에서 `bash ../app/tool/prepare_consent_flow.sh`)가 노령 아이 둘의 내일 예약을 만들고 `--dart-define` 을 찍는다. **흐름이 서명하고 링크를 내고 끊으므로 기기마다 준비를 새로 돌린다**(검색 흐름과 다르다). 공유 시트는 받은 글을 적어 두는 것으로 갈아 끼운다 — 주소는 찍지 않고 개수와 같다·다르다만 본다. 서명 한 장 화면은 글이 길어 그림이 화면 아래에 있다 — 게으른 목록이라 `reveal` 로 내려서 찾는다.

- 앱의 문진표 시뮬레이터 흐름(`app/integration_test/intake_flow_test.dart`, 6단계)은 준비(`infra/` 에서 `bash ../app/tool/prepare_intake_flow.sh`)가 매장과 **보호자가 미리 낸 답 하나**(12살 — 문진표 끝의 동의서에 서명해 낸다, ⑪-C1b)를 만든다(공개 제출 1번 — 횟수 제한에 든다). 흐름이 그 답을 등록해 없애므로 **기기마다 준비를 새로 돌린다**. 공유 시트는 받은 글을 적어 두는 것으로 갈아 끼운다. 캡처에는 개발 DB 의 가짜 이름·번호가 찍힌다 — 저장소에 넣지 않는다.
- 앱의 서류 시뮬레이터 흐름(`app/integration_test/forms_flow_test.dart`, 6단계)은 준비(`infra/` 에서 `bash ../app/tool/prepare_forms_flow.sh`)가 노령 아이 하나만 만들고, 흐름이 예약을 잡는다 — **기기마다 준비를 새로 돌린다**(예약·설정을 바꾼다). 공유 시트는 받은 글을 적어 두는 것으로 갈아 끼운다. 서류 설정은 게으른 목록이라 아래의 칩은 `reveal` 로 내려서 본다. **예약을 저장하는 흐름은 모두 저장 뒤 보낼 것 시트를 닫아야 한다**(`flow_kit.dart` 의 `closeBundle` — `visit_flow`·`draft_flow` 는 같은 이름의 자체 도우미). 캡처에는 개발 DB 의 서류 주소가 찍힌다 — 저장소에 넣지 않는다.

## 린트와 형 검사 (2026-12-19)

두 도구는 개발용이다 — `backend/requirements-dev.in`(→ `requirements-dev.txt`, 실행 의존성을 제약으로 건다)에 있고 개발 이미지(`infra/docker/Dockerfile`)만 깐다. 실행 의존성 `requirements.txt` 는 그대로다. pyright 는 node 를 휠(`nodejs-wheel-binaries`)로 받고 본체를 패키지에 담고 있어 실행할 때 내려받지 않는다. 판을 올리면 기본 규칙이 바뀌니 올린 뒤 둘을 다시 돌린다.

CI 에는 지금 0 인 규칙만 건다. 무시 주석을 뿌려 0 을 만들지 않고, 개수가 남은 규칙은 설정에서 끈다. 남은 규칙을 0 으로 만들면 설정에서 빼서 건다.

처음 잰 수(ruff 0.17.8 기본 규칙 · 대상 판 3.13, pyright 1.1.414 기본 수준, 테스트를 뺀 백엔드 1587개 파일): ruff 1289, pyright 166. 하나하나 보았고 실행하면 틀리거나 죽는 것은 없었다.

걸지 않은 ruff 규칙(`ruff.toml` 의 `ignore`):

| 규칙 | 수 | 무엇 | 가름 |
|---|---|---|---|
| I001 | 701 | import 차례 | 모양 |
| B008 | 490 | 기본값 자리의 함수 호출 — FastAPI 의 `Depends()` 관용 | 모양 |
| UP017 | 29 | `timezone.utc` 대신 `datetime.UTC` | 모양 |
| C408 | 27 | `dict(...)` 대신 `{}` | 모양 |
| UP037 | 15 | 따옴표 친 형 표기 | 모양 |
| BLE001 | 7 | `except Exception` — 디스패처·색인기 루프와 제공자 해제가 일부러 잡는 곳 | 고치면 좋은 것 |
| RUF100 | 7 | 쓰이지 않는 `noqa` | 모양 |
| B006 | 5 | 기본값 자리의 `[]` — FastAPI 쿼리 칸, 읽기만 한다 | 고치면 좋은 것 |
| UP043 | 2 | 기본값과 같은 형 인자(`AsyncGenerator[…, None]`) | 모양 |
| RUF009 | 1 | dataclass 기본값 자리의 호출 — 얼어 있는 `ConsentPolicy()` 라 나눠 써도 된다 | 고치면 좋은 것 |
| UP035 | 1 | `typing.Sequence` 대신 `collections.abc` | 모양 |
| SIM114 | 1 | 같은 몸통의 `if` 가지 | 모양 |
| RUF007 | 1 | `zip` 대신 `itertools.pairwise` | 모양 |
| B009 | 1 | 상수 이름의 `getattr` | 모양 |
| UP031 | 1 | `%` 문자열 대신 format | 모양 |

걸지 않은 pyright 규칙(`pyrightconfig.json` 의 `"none"`) — 모두 "고치면 좋은 것"이다(형 표기가 실제 값보다 넓거나 좁다):

| 규칙 | 수 | 주로 무엇 |
|---|---|---|
| reportArgumentType | 108 | 저장한 뒤라 있는 id·시각을 `int \| None` 으로 넘김, `**kwargs` 로 펼친 이벤트 칸, `from_attributes` 로 바뀌는 pydantic 칸, SQLAlchemy `any_` 의 형 |
| reportOptionalMemberAccess | 28 | 앞줄의 조건이 지켜 주는 None(`exc.orig.__cause__` 여덟 포함) |
| reportAttributeAccessIssue | 15 | SQLAlchemy `Result.rowcount`(실제로는 `CursorResult`) 열넷, 하위 클래스마다 있는 `family_pet_ids` |
| reportReturnType | 13 | SQL 이 NULL 을 걸러 낸 결과를 `int \| None` 으로 보는 것 |
| reportCallIssue | 2 | 앞에서 None 을 걸러 낸 `sum`·`join` |

