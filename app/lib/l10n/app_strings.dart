/// 앱 전체에서 쓰는 사용자 노출 문자열. 전부 한국어다.
///
/// 화면은 이 파일의 상수만 쓰고, 문자열을 직접 쓰지 않는다. 오류 문구는
/// `messageFor`(`core/error/error_messages.dart`)를 대신 쓴다.
class AppStrings {
  const AppStrings._();

  static const appName = '차곡노트';
  static const retry = '다시 시도';
  static const back = '뒤로';
  static const goBack = '돌아가기';

  // 로그인
  static const continueWithKakao = '카카오로 계속하기';
  static const continueWithGoogle = 'Google로 계속하기';
  static const continueWithApple = 'Apple로 계속하기';
  static const devNameLabel = '이름';
  static const devSignIn = '개발용 로그인';
  static const devNameRequired = '이름을 입력해 주세요.';
  static const sessionExpiredBanner = '보안을 위해 다시 로그인해 주세요.';

  // 초대 코드
  static const inviteCodeLabel = '초대 코드';
  static const inviteCodeRequired = '초대 코드를 적어 주세요.';
  static const inviteSubmit = '참여하기';
  static const accountSettings = '계정 설정';
  static const logout = '로그아웃';

  // 매장 선택
  static const selectShopTitle = '매장 선택';
  static const roleOwner = '사장';
  static const roleStaff = '직원';

  // 홈 셸
  static const settingsLabel = '설정';
  static const tabCalendar = '달력';
  static const tabCustomers = '고객';
  static const tabSales = '매출';

  // 설정 허브
  static const settingsSectionShop = '매장';
  static const settingsSectionOtherShops = '다른 매장';
  static const settingsSectionAccount = '계정';
  static const settingsMembers = '멤버';
  static const settingsShopInfo = '매장 정보';
  static const settingsSwitchShop = '매장 바꾸기';
  static const settingsJoinByInvite = '초대 코드로 참여';
  static const settingsAccount = '계정';

  // 멤버
  static const createInvite = '초대 코드 만들기';
  static String inviteExpiresAt(String at) => '$at까지';
  static const copy = '복사';
  static const promoteToOwner = '사장으로 변경';
  static const demoteToStaff = '직원으로 변경';
  static const removeMember = '내보내기';
  static const removeMemberConfirmTitle = '정말 내보낼까요?';
  static const cancel = '취소';

  // 매장 정보
  static const shopName = '매장 이름';
  static const shopPhone = '전화번호';
  static const shopAddress = '주소';
  static const save = '저장';
  static const saved = '저장했어요';
  static const shopNameRequired = '매장 이름을 적어 주세요.';

  // 계정
  static const providerKakao = '카카오';
  static const providerGoogle = 'Google';
  static const providerApple = 'Apple';
  static const providerDev = '개발용';
  static const accountLinkedMethods = '로그인 수단';
  static const accountAddMethod = '로그인 수단 추가';
  static const unlink = '해제';
  static const unlinkOnlyOneCaption = '마지막 로그인 수단은 해제할 수 없어요.';
  static const unlinkConfirmMessage = '해제하면 다른 모든 기기에서 로그아웃돼요.';
  static const withdraw = '회원 탈퇴';

  // 재인증
  static const reauthPromptTitle = '보안을 위해 다시 로그인해 주세요';
  static const reauthMismatch = '다른 계정이에요. 이 계정에 연결된 로그인 수단으로 다시 로그인해 주세요.';

  // 회원 탈퇴
  static const withdrawNoticeIrreversible = '되돌릴 수 없어요.';
  static const withdrawNoticeShopRecordsStay = '매장의 기록은 매장에 남아요.';
  static const withdrawNoticeMembershipGone = '소속과 초대 코드는 사라져요.';
  static const withdrawNoticeNewAccount = '같은 소셜 계정으로 다시 가입하면 새 계정이 돼요.';
  static const withdrawConfirmCheckbox = '안내를 확인했어요';
  static const withdrawSubmit = '탈퇴하기';
  static const withdrawShopCloseTitle = '혼자 운영하는 매장도 함께 닫혀요';
  static const withdrawShopCloseConfirm = '매장을 닫고 탈퇴';
  static const goToMembers = '멤버 관리로 이동';

  // 고객·반려동물
  static const speciesDog = '강아지';
  static const speciesCat = '고양이';
  static const sexFemale = '여아';
  static const sexMale = '남아';
  static const neutered = '중성화';

  static const edit = '수정';
  static const delete = '삭제';
  static const more = '더 보기';
  static const none = '없음';
  static const petTabBasic = '기본';
  static const petTabConditions = '질병';
  static const petTabOwner = '보호자';
  static const petTabRecords = '기록';
  static const petRecordsEmpty = '아직 끝난 미용 기록이 없어요';
  static const loadMore = '더 보기';
  static const restingBadge = '쉬는 아이';
  static const markResting = '쉬는 아이로 두기';
  static const unmarkResting = '쉬는 아이에서 되돌리기';
  static const markRestingConfirm =
      '쉬는 아이로 둘까요? 목록에서 숨기고 예약과 연락을 멈춰요. 기록은 그대로 남아요.';
  static String restingAutoLine(int months) =>
      '$months개월 동안 방문이 없어 쉬는 아이로 두었어요. 예약을 잡으면 돌아와요.';
  static const revisitAutoRestLabel = '오래 오지 않은 아이는 쉬는 아이로';
  static const revisitAutoRestNote =
      '쉬는 아이는 고객 목록과 다시 올 때가 된 아이에서 빠져요. 예약을 잡으면 돌아와요.';
  static const revisitRestMonthsLabel = '마지막 방문 뒤';
  static String monthsUnit(int n) => '$n개월';
  static String revisitRestMonthsNote(int months) =>
      '$months개월 동안 방문도 예약도 없으면 쉬는 아이가 돼요';
  static String revisitRestShortNote(int weeks) =>
      '기본 간격 $weeks주보다 짧아요. 다시 올 때가 되기 전에 쉬는 아이가 돼요.';
  static const deletePet = '반려동물 삭제';
  static const deletePetConfirm =
      '잘못 등록한 반려동물을 삭제할까요? 질병 기록도 함께 지워지고 되돌릴 수 없어요.';
  static const birthDateLabel = '생일';
  static const birthYearLabel = '태어난 해';
  static const ageUnknown = '모름';
  static const weightLabel = '몸무게';
  static const petMemoLabel = '특이사항';
  static const noKnownConditions = '질병 없음';
  static const noKnownConditionsConfirmed = '질병 없음 확인함';
  static const siblingsLabel = '같은 보호자의 아이';
  static const ownerNameLabel = '이름';
  static const ownerPhoneLabel = '전화번호';
  static const ownerPhoneAltLabel = '보조 연락처';
  static const marketingConsentLabel = '마케팅 수신';
  static const marketingAgreed = '동의';
  static const marketingDeclined = '거부';
  static const customerMemoLabel = '메모';
  static const editOwner = '보호자 수정';
  static const addPet = '반려동물 추가';

  static String conditionCount(int count) => '질병 $count';
  static String birthYearText(int year) => '$year년생';

  static const customersTitle = '고객';
  static const viewAsList = '목록으로 보기';
  static const viewAsGrid = '격자로 보기';
  static const sortRecent = '최근순';
  static const sortName = '가나다순';
  static const sortLastVisit = '최근 방문순';
  static const upcomingVisitsLabel = '다가오는 예약';
  static const noUpcomingVisits = '없음';
  static const includeResting = '쉬는 아이 포함';
  static const customerSearchHint = '보호자나 아이 이름, 초성, 번호 뒷자리';
  static const customersEmpty = '등록된 고객이 없어요';
  static const customersEmptyCaption = '+ 버튼으로 첫 고객을 등록해 보세요.';
  static const customersOnlyResting = '쉬는 아이만 있어요';
  static const customersOnlyRestingCaption = "'쉬는 아이 포함'을 켜면 보여요.";
  static const customersNoMatch = '찾는 고객이 없어요';
  static const conditionsBadge = '질병';

  static String petCountText(int count) => '$count마리';

  static const petNameLabel = '이름';
  static const speciesLabelText = '종류';
  static const breedLabel = '품종';
  static const sexLabelText = '성별';
  static const neuteredYes = '중성화했어요';
  static const neuteredNo = '안 했어요';
  static const ageLabel = '나이';
  static const ageByBirthDate = '생일';
  static const ageByBirthYear = '태어난 해';
  static const birthDateHint = '예: 2021.03.15';
  static const birthYearHint = '예: 2021';
  static const weightHint = '예: 3.2';
  static const weightUnit = 'kg';
  static const conditionsLabel = '질병';
  static const conditionOther = '기타';
  static const conditionOtherHint = '질병 이름';
  static const conditionNoteHint = '메모 (선택)';
  static const removeCondition = '이 질병 빼기';
  static const petMemoHint = '특이사항 (선택)';
  static const petNameRequired = '이름을 적어 주세요.';
  static const speciesRequired = '종류를 골라 주세요.';
  static const breedRequired = '품종을 적어 주세요.';
  static const sexRequired = '성별을 골라 주세요.';
  static const neuteredRequired = '중성화했는지 골라 주세요.';
  static const ageRequired = '나이를 골라 주세요.';
  static const birthDateInvalid = '생일을 2021.03.15처럼 적어 주세요. 40년 전부터 오늘까지 돼요.';
  static const birthYearInvalid = '태어난 해는 40년 전부터 올해까지 돼요.';
  static const weightInvalid = '3.2처럼 숫자로 적어 주세요.';
  static const healthRequired = '질병을 고르거나 "질병 없음"을 눌러 주세요.';
  static const otherLabelRequired = '기타 질병의 이름을 적어 주세요.';
  static const addPetTitle = '반려동물 추가';
  static const editPetTitle = '반려동물 수정';

  /// 품종 입력 칸 아래에 보이는 추천(누르면 채운다).
  static const dogBreeds = [
    '말티즈',
    '푸들',
    '포메라니안',
    '비숑',
    '시츄',
    '요크셔테리어',
    '치와와',
    '믹스',
  ];
  static const catBreeds = [
    '코리안 숏헤어',
    '러시안 블루',
    '페르시안',
    '브리티시 숏헤어',
    '스코티시 폴드',
    '믹스',
  ];

  static const ownerNameHint = '예: 김민지, 콩이 보호자';
  static const phoneHint = '예: 010-1234-5678';
  static const phoneAltHint = '보조 연락처 (선택)';
  static const customerMemoHint = '메모 (선택)';
  static const ownerNameRequired = '이름을 적어 주세요.';
  static const phoneInvalid = '전화번호를 확인해 주세요.';
  static const phoneAltInvalid = '보조 연락처를 확인해 주세요.';
  static const consentRequired = '마케팅 수신 동의 여부를 골라 주세요.';
  static const editOwnerTitle = '보호자 수정';
  static const deleteCustomer = '고객 삭제';
  static const deleteCustomerConfirm =
      '고객을 삭제할까요? 보호자의 이름, 전화번호, 메모와 반려동물의 이름, 질병 기록이 지워지고 되돌릴 수 없어요.';

  static const registerCustomer = '고객 등록';
  static const registerStepPhone = '전화번호';
  static const registerStepOwner = '보호자';
  static const registerStepPet = '반려동물';
  static const next = '다음';
  static const addPetToExisting = '이 보호자에게 반려동물 추가';

  static String registerStepTitle(String step, int index) => '$step $index / 3';
  static String lookupFound(String name, List<String> petNames) =>
      petNames.isEmpty
      ? '이미 등록된 번호예요. $name'
      : '이미 등록된 번호예요. $name (${petNames.join(', ')})';

  // 예약·방문
  static const weekdaysShort = ['월', '화', '수', '목', '금', '토', '일'];
  static const noShowNotYet = '예약 시간이 지나야 노쇼로 바꿀 수 있어요.';
  static const statusReserved = '예약';
  static const statusUnknown = '알 수 없음';
  static const statusInProgress = '미용 중';
  static const statusCompleted = '완료';
  static const statusCanceled = '취소';
  static const statusNoShow = '노쇼';
  static const ownerOnly = '보호자만';
  static const deletedCustomer = '삭제된 고객';
  static const noMenu = '메뉴 없음';
  static const reserveWhoTitle = '누구의 예약인가요';
  static const reserveWhenTitle = '언제 오나요';
  static const reserveNoCustomer = '찾는 고객이 없나요?';
  static const registerNewCustomer = '새 고객 등록';
  static const changeCustomer = '바꾸기';
  static const visitDateLabel = '날짜';
  static const visitTimeLabel = '시작';
  static const menuDurationLabel = '메뉴와 소요 시간 (선택)';
  static const menuLabel = '메뉴';
  static const durationLabel = '소요 시간';
  static const shorter = '소요 시간 줄이기';
  static const longer = '소요 시간 늘리기';

  // 숫자 시트의 [−]·[+](⑬).
  static const stepDown = '줄이기';
  static const stepUp = '늘리기';
  static String weeksUnit(int n) => '$n주';
  static String daysUnit(int n) => '$n일';
  static String visitsUnit(int n) => '$n번';

  // ⑬ 예약 설정의 다시 올 때(설계 3.7 — 줄 이름만 읽고 무슨 일이 생기는지 알게).
  static const revisitSectionTitle = '다시 올 때';
  static const revisitDefaultWeeksLabel = '처음 온 아이의 다음 미용은 몇 주 뒤로 잡을까요';
  static String revisitDefaultWeeksNote(int weeks) =>
      "한 번 온 아이는 $weeks주 뒤로 잡고, $weeks주가 지나면 '지남'에 올려요";
  static const revisitSoonDaysLabel = "다시 올 날 며칠 전부터 '곧'에 올릴까요";
  static String revisitSoonDaysNote(int days) => "다시 올 날 $days일 전부터 '곧'에 올려요";
  static String revisitSoonCountNote(int count) => "지금 $count마리가 '곧'에 있어요";
  static const revisitMessageLabel = '다시 올 때가 된 아이에게 보낼 글';
  static const revisitCountUnsentLabel = '알림장을 안 보낸 방문을 남은 일로 세기';
  static const revisitCountUnsentNote = '끄면 하루 목록과 달력에서 세지 않아요';
  static const revisitSampleVisitsLabel = '미용 주기를 계산할 때 최근 몇 번의 방문을 볼까요';
  static String revisitSampleVisitsNote(int visits) =>
      '최근 방문 $visits번의 간격에서 가운데 값을 써요';
  static const revisitMinGapLabel = '며칠 안에 다시 온 방문은 손질로 보고 뺄까요';
  static String revisitMinGapNote(int days) =>
      days == 0 ? '모든 방문을 계산에 넣어요' : '$days일 안에 다시 온 방문은 주기 계산에서 빼요';

  // ⑬ 반려동물 상세의 미용 주기 줄·시트.
  static const cycleLabel = '미용 주기';
  static const cycleHasUpcoming = '다음 예약이 잡혀 있어요';
  static String cycleSheetPreview(DateTime due) => '이렇게 정하면 다음은 ${due.month}월 ${due.day}일쯤이에요';
  static const cycleReset = '계산한 값으로 돌아가기';

  /// 다시 올 때라고 안내한 날 — 오늘이면 `오늘 안내`.
  static String revisitNudgedOn(DateTime day, DateTime today) =>
      day.year == today.year && day.month == today.month && day.day == today.day
      ? '오늘 안내했어요'
      : '${day.month}월 ${day.day}일에 안내했어요';

  // ⑬ 다시 올 때가 된 아이(목록).
  static const revisitsTitle = '다시 올 때가 된 아이';
  static String revisitBanner(int count) => '다시 올 때가 된 아이 $count';
  static String revisitsDueTab(int? count) => count == null ? '지남' : '지남 $count';
  static String revisitsSoonTab(int? count) => count == null ? '곧' : '곧 $count';
  static String revisitSoonHeader(int days) => '$days일 안';
  static const revisitChange = '바꾸기';
  static const revisitsDueEmpty = '다시 올 때가 지난 아이가 없어요';
  static const revisitsSoonEmpty = '곧 올 아이가 없어요';
  static const revisitBook = '예약';
  static const revisitNudge = '안내 보내기';
  static String revisitDueLine(int weeks, int days) => '$weeks주마다, $days일 지남';
  static String revisitSoonLine(int weeks, int days) =>
      days == 0 ? '$weeks주마다, 오늘쯤' : '$weeks주마다, $days일 뒤쯤';
  static String revisitEstimatedLine(int weeksAgo) => '$weeksAgo주 전에 왔어요';
  static const revisitEstimatedNote = '매장 기본 간격으로 예상했어요';
  static const revisitNudgeTitle = '안내 글';
  static const revisitNudgeSend = '보내기';
  static const revisitTemplateLink = '안내 글 바꾸기';
  static const revisitNudgeShareFailed = '공유 창을 열지 못했어요. 다시 눌러 주세요.';

  // ⑬ 남은 일(하루 머리·달력 카드)과 하루 마무리.
  static String remainingUnresolved(int n) => '$markUnresolved $n';
  static String remainingUnpaid(int n) => '결제 안 적음 $n';
  static String remainingReportUnsent(int n) => '알림장 안 보냄 $n';
  static String calendarRemaining(int n) => '남은 일 $n';
  static const wrapUpTitle = '하루 마무리';
  static String wrapUpProgress(int index, int total) => '$total개 중 $index번째';
  static const wrapUpKindUnresolved = '정리 안 된 예약';
  static const wrapUpKindUnpaid = '결제 안 적음';
  static const wrapUpKindReport = '알림장 안 보냄';
  static const wrapUpSkip = '건너뛰기';
  static const wrapUpReportPreview = '미리 보고 보내기';
  static const wrapUpReportSkip = '보내지 않기';
  static const wrapUpStopCounting = '알림장은 앞으로 남은 일로 세지 않기';
  static const wrapUpDoneToday = '오늘 일을 다 마쳤어요';
  static const wrapUpDonePast = '이날 일을 다 마쳤어요';
  static List<String> wrapUpDoneCounts(int completed, int reports) => ['완료 $completed', '알림장 $reports'];
  static String wrapUpSkipped(int n) => '$n개는 남겨 뒀어요';
  static const wrapUpReview = '다시 보기';

  // ⑬ 안내 글.
  static const revisitMessageTitle = '안내 글';
  static const revisitChipPet = '아이 이름';
  static const revisitChipWeeks = '몇 주 지났는지';
  static const revisitChipShop = '매장 이름';
  static const revisitSamplePet = '콩이';
  static const revisitMessageEmpty = '글을 적어 주세요';
  static const revisitMessageTooLong = '글이 300자를 넘었어요.';
  static const revisitMessageSaved = '안내 글을 바꿨어요';
  static const visitMemoHint = '메모 (선택)';
  static const prefilledFromLast = '지난번과 같게 채웠어요.';
  static const pickPetFirst = '반려동물이나 "보호자만"을 골라 주세요';
  static const pickTimeFirst = '시작 시각을 골라 주세요';
  static const startNow = '지금 시작';
  static const prevWeek = '이전 주';
  static const nextWeek = '다음 주';
  static const pickMinuteTitle = '10분 단위로 고르기';
  static const pickMinuteHint = '시간 칸을 길게 누르면 10분 단위로 고를 수 있어요.';
  static const warningOverlap = '이미 예약이 있는 시간이에요';
  static const warningClosedDay = '쉬는 날이에요';
  static const warningOutsideHours = '영업시간 밖이에요';

  // 카톡 예약 초안(③-A3)
  static const pasteFromKakao = '카톡 붙여넣기';
  static const clipboardEmpty = '복사한 글이 없어요';
  static const draftTitle = '카톡으로 예약 만들기';
  static const draftReceivedText = '받은 글';
  static const draftOwnerSection = '보호자';
  static const draftNoCandidates = '찾은 보호자가 없어요';
  static const draftGuessed = '확인해 주세요';
  static const draftEmptyValue = '없음';
  static const draftContinue = '이어서 예약';
  static const draftFindCustomer = '고객 찾기';
  static const draftHint = '저장하기 전에 다음 화면에서 고칠 수 있어요.';

  static const duplicateVisitNotice = '이미 같은 시각에 잡힌 예약이 있어요. 그날 목록을 확인해 주세요.';

  static const editVisitTitle = '예약 수정';
  static const moveTogether = '같이 옮기기';
  static const moveOnlyThis = '이 방문만';

  static String moveTogetherQuestion(String names) => '$names도 같이 옮길까요?';
  static const visitTitleEn = 'Visit';
  static const visitMemoLabel = '메모';
  static const cancelReasonLabel = '취소 사유';
  static const reasonCustomerRequest = '보호자 요청';
  static const reasonShopReason = '매장 사정';
  static const previousVisitLabel = '지난 방문';
  static const groupLabel = '함께 온 아이';
  static const actionStart = '시작';
  static const actionComplete = '완료';
  static const actionCompleteNow = '바로 완료';
  static const actionCancelVisit = '취소';
  static const actionNoShow = '노쇼';
  static const actionRevert = '되돌리기';
  static const actionNextReservation = '다음 예약 잡기';
  static const completeTitle = '미용을 마쳤어요';
  static const close = '닫기';
  static const markClosedDate = '휴무로 바꾸기';
  static const unmarkClosedDate = '휴무 취소';

  /// 완료 시트의 다음 예약 줄(⑬ 설계 3.4) — 간격의 출처([source] — `draftSourceLabel`)를 말한다.
  static String nextDraftLine(int weeks, String when) => '$weeks주 뒤 $when';

  // ⑬ 미용 주기의 말(설계 3.1 의 표 — `core/time/grooming_cycle.dart` 가 고른다).
  static String cycleManual(int weeks) => '$weeks주마다 와요';
  static const cycleManualNote = '직접 정함';
  static String cycleComputed(int weeks) => '보통 $weeks주마다 와요';
  static const cycleComputedNote = '지난 방문에서 계산';
  static String cycleSingle(int weeks) => '지난번에는 $weeks주 만에 왔어요';
  static const cycleOnce = '한 번 왔어요';
  static const cycleSet = '미용 주기 정하기';
  static String cycleEstimateNote(int defaultWeeks) => '다음은 매장 기본 간격($defaultWeeks주)으로 예상해요';
  static String cycleDue(DateTime due, {required bool estimated}) =>
      '다음은 ${due.month}월 ${due.day}일쯤${estimated ? '(예상)' : ''}';
  static const draftSourceComputed = '보통 오는 간격';
  static const draftSourceManual = '직접 정한 간격';
  static const draftSourceEstimated = '매장 기본 간격(예상)';
  static const nextDraftCaption = '같은 요일, 시간, 메뉴로 채워진 예약 화면이 열려요.';
  static const changeInterval = '간격 바꾸기';
  static const changeDefaultInterval = '기본 간격 바꾸기';
  static const cancelReasonTitle = '취소 사유를 골라 주세요';
  static const noShowConfirm = '노쇼로 기록할까요? 보호자의 노쇼 횟수에 더해져요.';

  static String noShowCount(int count) => '노쇼 $count번';

  // 확인할 것(③-B) — 서버가 판정한 항목의 글. 막지 않고 알리기만 한다.
  static const checksTitle = '확인할 것';
  static String checkCount(int count) => '확인 $count';
  static String checkCaution(String reason) => '주의 고객이에요. $reason';
  static String checkNoShow(int count) => '지난 1년 동안 노쇼 $count번';
  static const checkFirstVisit = '처음 오는 아이예요';
  static const consentReasonSenior = '노령';
  static const consentReasonConditions = '지병';
  static String checkConsentMissing(List<String> reasons) => reasons.isEmpty
      ? '미용 동의서를 받아 주세요'
      : '미용 동의서를 받아 주세요 (${reasons.join(', ')})';
  static String checkConsentExpired(DateTime receivedOn) =>
      '미용 동의서를 다시 받아 주세요. 지난번은 ${fullDate(receivedOn)}이에요';
  static const consentPartBasic = '미용 안내';
  static String checkConsentPartial(List<String> parts) => parts.isEmpty
      ? '미용 동의서의 바뀐 부분만 다시 받아 주세요'
      : '미용 동의서의 바뀐 부분만 다시 받아 주세요 (${parts.join(', ')})';
  static String checkConsentSent(String line, DateTime sentOn) =>
      '$line. ${sentOn.month}월 ${sentOn.day}일에 보냈어요';
  static String checkConditions(List<String> labels) =>
      '지병: ${labels.join(', ')}';
  static String checkLongAbsence(int days, DateTime lastVisitOn) =>
      '$days일 만에 와요. 지난 방문은 ${lastVisitOn.month}월 ${lastVisitOn.day}일이에요';
  static String checkConditionNote(String label, String note) =>
      '$label: $note';
  static const consentReceived = '받았어요';

  // --- 전자 동의서(⑪) ---
  static const signaturePadLabel = '서명하는 곳';
  static const signaturePadHint = '여기에 서명해 주세요';
  static const signatureAgain = '다시 쓰기';
  // 서류 설정(⑪-B) — 줄의 이름은 일어나는 일로, 줄 아래에 무슨 일이 생기는지.
  static const settingsForms = '서류';
  static const formSettingsTitle = '서류 설정';
  static const formSectionTexts = '동의서에 적힌 글';
  static const formSectionTextsHint = '아이 상태에 맞는 글만 보호자에게 보여요. 고친 글은 다음 서명부터 보여요.';
  static const formPartWhenBasic = '모든 아이에게 보여요';
  static String formPartWhenSenior(int age) => '$age살 이상인 아이에게 보여요';
  static const formPartWhenCondition = '지병이 있는 아이에게 보여요';
  static const formEdited = '수정함';
  static const formSectionMessages = '보호자에게 보내는 글';
  static const formSectionMessagesHint = '예약을 저장하면 이 글이 준비돼요. 보낼 때 한 번 더 고칠 수 있어요.';
  static const formLinkDaysLabel = '링크를 열 수 있는 기간';
  static const formLinkDaysHint = '앞으로 보내는 링크부터 적용돼요.';
  static const formSeniorAgeLabel = '노령으로 보는 나이';
  static String formSeniorAgeHint(int age) => '$age살부터 노령 안내를 함께 보여 주고 동의를 받아요.';
  static const formConsentDaysLabel = '동의를 다시 받는 기간';
  static String formConsentDaysHint(int days) => '받은 지 $days일이 지나면 다시 받아요.';
  static String formDays(int days) => '$days일';
  static String formAge(int age) => '$age살';
  static String formPeriod(int days) => switch (days) {
    180 => '6개월',
    365 => '1년',
    730 => '2년',
    _ => '$days일',
  };
  static const formCustom = '직접 적기';
  static String formRangeNotice(int low, int high) => '$low부터 $high까지';
  static const formTextReset = '기본 글로 되돌리기';
  static const formTextEmpty = '글을 비워 둘 수 없어요. 기본 글로 되돌릴 수 있어요.';
  static const formPreviewLabel = '보호자가 받는 모습';
  static const formLeaveAsk = '저장하지 않고 나갈까요?';
  static const formLeave = '나가기';
  static const formLeaveStay = '계속 수정';
  static const formTextSaved = '저장했어요. 다음 서명부터 이 글이 보여요.';
  static const formMessageSaved = '저장했어요.';
  static const formSlotsLabel = '넣을 수 있는 자리';
  static const formLinkSlotMissing = '{링크} 자리가 있어야 보호자가 동의서를 열 수 있어요.';
  static const formUnknownSlot = '쓸 수 없는 자리가 있어요. 아래의 자리만 넣을 수 있어요.';
  static const formSampleShop = '우리 매장';
  static const formSamplePet = '초코';
  static const formSampleDay = '11월 17일(화)';
  static const formSampleTime = '오후 2:30';
  static const formSampleMenu = '목욕, 위생미용';
  static const formSampleLink = '(동의서 주소)';

  // 보낼 것 시트(⑪-B) — 한 예약에 보호자에게 보낼 글을 한 번에.
  static const bundleSheetTitle = '보호자에게 보낼 글';
  static const bundlePartReservation = '예약 안내';
  static const bundlePartConsent = '동의서';
  static const bundleRemove = '빼기';
  static const bundleRestore = '다시 넣기';
  static const bundleReset = '처음 글로';
  static const bundleSend = '보내기';
  static const bundleLater = '나중에';
  static const bundleSendAgain = '다시 보내기';
  static const bundleSentHint = '보냈으면 닫아 주세요.';
  static const bundleEmpty = '보낼 글이 없어요. 글을 적거나 다시 넣어 주세요.';
  static const bundleShareFailed = '공유 창을 열지 못했어요. 다시 눌러 주세요.';
  static const bundleLoadFailed = '보낼 글을 불러오지 못했어요. 다시 눌러 주세요.';
  static const bundleNothing = '지금은 보낼 글이 없어요.';
  static const actionSendToGuardian = '보호자에게 보내기';
  static const consentSend = '동의서 보내기';
  static const consentShareAgain = '다시 공유';
  static const consentSignHere = '여기서 서명';
  static const consentSendUpToDate =
      '이미 받은 동의예요. 다시 받으려면 반려동물 화면에서 받은 기록을 삭제해 주세요.';
  static const consentSendUpToDateHere =
      '이미 받은 동의예요. 다시 받으려면 받은 기록을 먼저 삭제해 주세요.';
  static const consentShareFailed = '공유 창을 열지 못했어요. 다시 눌러 주세요.';
  static String groomingConsentSignedOn(DateTime d) => '${fullDate(d)}에 서명 받음';
  static const consentViewSignatures = '서명 보기';
  static const signaturesTitle = '받은 서명';
  static const signaturesEmpty = '받은 서명이 없어요';
  static const signatureViaLink = '링크로';
  static const signatureViaShop = '매장에서';
  static const signatureViaIntake = '문진표에서';
  static String signatureRow(DateTime at, String via, String name) =>
      '$name, $via, ${fullDate(at)}';
  static const signatureDetailTitle = '서명한 동의서';
  static const signatureNoteLink = '링크를 받은 분이 적은 서명이에요';
  static const signatureNoteShop = '매장에서 받은 서명이에요';
  static const signatureNoteIntake = '문진표를 적으며 링크를 받은 분이 적은 서명이에요';
  static String signatureSigner(String name) => '적은 이름: $name';
  static const signatureImageLabel = '서명 그림';
  static String sentFormsEntry(int count) => '보낸 서류 $count';
  static const sentFormsTitle = '보낸 서류';
  static const sentFormsEmpty = '보낸 서류가 없어요';
  /// 새 손님용 문진표에는 보호자가 없다 — 이름 없이 날짜만 적는다.
  static String sentFormMeta(DateTime sent, DateTime expires) =>
      '${sent.month}월 ${sent.day}일에 보냄, ${expires.month}월 ${expires.day}일까지';
  // 문진표(⑪-C) — 보내기.
  static const intakeSendNew = '문진표 링크 보내기';
  static const intakeSendNewHint = '보호자가 적어 보내면 받은 문진표에서 바로 등록할 수 있어요.';
  static const intakeSendAddPet = '새 아이 문진표 보내기';
  static const intakeSendUpdate = '문진표 다시 받기';
  static const intakeSendFailed = '문진표 링크를 만들지 못했어요. 다시 눌러 주세요.';
  static const intakeShareFailed = '공유 창을 열지 못했어요. 보낸 서류에서 다시 공유해 주세요.';
  // 서류 설정의 문진표(⑪-C).
  static const formSectionIntake = '문진표에서 물어볼 것';
  static const formIntakeAlways = '보호자 이름과 전화번호, 아이 이름, 지병, 개인정보 동의는 늘 물어요.';
  static const formIntakeHiddenHint = '끈 칸은 보호자에게 보이지 않아요. 등록할 때 비어 있으면 그때 채울 수 있어요.';
  static const intakeFieldNames = {
    'species': '강아지인지 고양이인지', 'breed': '품종', 'sex': '성별', 'neutered': '중성화', 'birth': '나이(생일)',
    'weight': '몸무게', 'dislikes': '싫어하거나 조심할 것', 'style': '원하는 스타일',
  };
  static String formIntakeQuestions(int count) => count == 0 ? '매장이 추가한 질문' : '매장이 추가한 질문 $count';
  static const formIntakeQuestionsHint = '우리 매장만 묻고 싶은 것, 다섯 개까지';
  static const formIntakeKeepLabel = '확인하지 않은 문진표를 지우는 때';
  static String formIntakeKeepHint(int days) => '받고 $days일 동안 등록하지 않은 문진표는 지워요.';
  static const intakeQuestionsTitle = '매장이 추가한 질문';
  static const intakeQuestionAdd = '질문 추가';
  static const intakeQuestionHint = '질문을 적어 주세요 (예: 산책은 얼마나 하나요?)';
  static const intakeQuestionRequired = '꼭 답하기';
  static const intakeQuestionRemove = '질문 삭제';
  static const intakeQuestionEmpty = '비어 있는 질문이 있어요. 적거나 삭제해 주세요.';
  static const intakeQuestionFull = '질문은 다섯 개까지';
  static const intakeQuestionsNone = '추가한 질문이 없어요.';
  static const intakeQuestionsSaved = '저장했어요. 다음에 여는 문진표부터 보여요.';

  static String petMemoOver(int over) => '특이사항이 500자를 $over자 넘었어요.';
  static String formIntakeKeepShorterAsk(int days) => '$days일로 줄이면 받은 지 $days일이 넘은 문진표는 곧 지워져요.';
  static const formIntakeKeepShorter = '줄이기';
  static const intakePreviewGuardian = '보호자 이름과 전화번호';
  static const intakePreviewPetName = '아이 이름';
  static const intakePreviewConditions = '지병';
  static const intakePreviewPrivacy = '개인정보 안내와 동의';
  // 문진표 끝의 동의서(⑪-C1b).
  static const formIntakeConsentAll = '첫 방문 문진표에서 모든 아이에게 동의서 받기';
  static const formIntakeConsentAllOff = '꺼 두면 나이가 많거나 지병이 있는 아이만 문진표 끝에서 동의서에 서명을 받아요.';
  static const formIntakeConsentAllOn = '문진표 끝에서 모든 아이의 동의서에 서명을 받아요.';
  static const intakePreviewConsentAll = '미용 동의서와 서명';
  static const intakePreviewConsentSome = '미용 동의서와 서명 (나이가 많거나 지병이 있는 아이)';
  static const intakeSectionConsent = '미용 동의서';
  static String intakeConsentSigned(DateTime on) => '${on.month}월 ${on.day}일에 서명했어요';
  static const intakeConsentNote = '등록하면 이 아이의 미용 동의로 남아요.';

  // 받은 문진표(⑪-C) — 다시 치지 않고 등록한다.
  static String receivedIntakeEntry(int count) => '받은 문진표 $count';
  static const receivedIntakeTitle = '받은 문진표';
  static const receivedIntakeEmpty = '받은 문진표가 없어요.';
  static String receivedIntakeMeta(DateTime on) => '${on.month}월 ${on.day}일에 받음';
  static const intakeMatched = '등록된 고객';
  static const intakeModeAddPet = '새 아이';
  static const intakeModeUpdate = '다시 받은 정보';
  static const intakeNoName = '이름 없음';
  static const intakeAnswerTitle = '문진표';
  static const intakeSectionGuardian = '보호자';
  static const intakeSectionPet = '아이';
  static const intakeSectionHealth = '건강';
  static const intakeSectionMore = '미용할 때 알아 둘 것';
  static const intakeDislikes = '싫어하거나 조심할 것';
  static const intakeStyle = '원하는 스타일';
  static const intakeNotAnswered = '적지 않았어요';
  static const intakeNoConditions = '지병 없음';
  static const intakeBirthUnknown = '나이 모름';
  static String intakeBirthYear(int year) => '$year년생';
  static String intakeTargetNew(String guardian) => '$guardian 님을 새 고객으로 등록해요.';
  static String intakeTargetMatched(String customer) => '$customer 님의 새 아이로 등록해요.';
  static String intakeTargetUpdate(String pet) => '$pet의 정보에서 적어 낸 것만 바뀌어요.';
  static String intakeMissing(String fields) => '$fields 칸이 비어 있어요. 등록할 때 채워 주세요.';
  static String intakeMemoOver(int over) => '메모가 $over자 넘쳐요. 등록할 때 줄여 주세요.';
  static const intakeRegisterNow = '이대로 등록';
  static const intakeRegisterEdit = '고쳐서 등록';
  static const intakeFillAndRegister = '빈칸 채우고 등록';
  static const intakeApply = '반영하기';
  static const intakeDelete = '삭제';
  static const intakeDeleteAsk = '이 문진표를 삭제할까요? 보호자가 적은 내용이 사라져요.';
  static const intakeDeleteConfirm = '삭제';
  static const intakeKeep = '그대로 두기';
  static const intakeGone = '이미 등록했거나 삭제한 문진표예요.';
  static const intakeRegistered = '등록했어요.';
  static const intakeApplied = '반영했어요.';
  static String intakePhoneTaken(String customer) => '이 번호의 고객이 이미 있어요. $customer 님의 새 아이로 추가할까요?';
  static const intakeAddToExisting = '새 아이로 추가';
  static const intakeRegisterTitle = '문진표로 등록';
  static const intakeApplyTitle = '문진표 반영';
  static String intakeChangedFields(String fields) => '문진표에서 온 내용: $fields';
  static const intakeFieldLabels = {
    'name': '이름', 'species': '종류', 'breed': '품종', 'sex': '성별', 'neutered': '중성화', 'birth': '나이',
    'weight': '몸무게', 'conditions': '지병', 'memo': '메모', 'dislikes': '싫어하는 것', 'style': '원하는 스타일',
  };
  static const sentFormKindIntake = '문진표';
  static const sentIntakeNew = '새 고객';
  static const sentIntakeAddPet = '새 아이';
  static const sentFormKind = '미용 동의서';
  static const sentFormRevoke = '링크 끊기';
  static const sentFormRevokeAsk = '이 링크를 끊을까요? 받은 분이 더는 열 수 없어요.';
  static const sentFormRevokeConfirm = '끊기';
  static const sentFormKeep = '그대로 두기';
  static const consentSignTitle = '미용 동의서';
  static const consentPartTitleBasic = '미용 안내';
  static const consentPartTitleSenior = '나이가 많은 아이';
  static const consentPartTitleCondition = '지병이 있는 아이';
  static String consentConditions(List<String> labels) =>
      '알려 주신 지병: ${labels.join(', ')}';
  static String consentAppliesTo(List<String> names) =>
      '해당: ${names.join(', ')}';
  static String consentPartialNotice(DateTime previous) =>
      '지난번(${fullDate(previous)})에 동의하신 내용에 더해 바뀐 부분만 확인해 주세요';
  static const consentNameLabel = '이름';
  static const consentSignatureLabel = '서명';
  static const consentAgree = '위 내용을 읽었고 동의해요';
  static const consentSubmit = '동의하고 보내기';
  static const consentNameMissing = '이름을 적어 주세요';
  static const consentSignatureMissing = '서명해 주세요';
  static const consentAgreeMissing = '동의에 체크해 주세요';
  static const consentChanged = '내용이 바뀌었어요. 다시 읽어 주세요';
  static const consentSignatureTooBig = '서명을 조금 간단하게 다시 적어 주세요';
  static const consentDoneTitle = '보냈어요';
  static const consentDoneText = '동의서를 받았어요. 폰을 매장에 돌려주세요.';
  static const consentUpToDateTitle = '이미 받은 동의예요';
  static const consentUpToDateText = '지금은 더 받을 것이 없어요.';
  static const consentUpToDateHint =
      '지금은 더 받을 것이 없어요. 손으로 적은 동의를 서명으로 바꾸려면 반려동물 화면에서 받은 기록을 삭제한 뒤 다시 받아 주세요.';
  static const consentClose = '닫기';
  static const consentLeaveAsk = '서명을 그만둘까요?';
  static const consentLeave = '그만두기';
  static const consentStay = '계속 서명하기';
  static String fullDate(DateTime d) => '${d.year}년 ${d.month}월 ${d.day}일';
  static String monthDay(DateTime d) => '${d.month}월 ${d.day}일';

  // 미용 동의서·주의 고객(③-B) — 반려동물 상세.
  static const groomingConsentLabel = '미용 동의서';
  static const groomingConsentNone = '받지 않았어요';
  static String groomingConsentOn(DateTime d) => '${fullDate(d)}에 받았어요';
  static const groomingConsentMore = '미용 동의서 더 보기';
  static const groomingConsentAgain = '오늘 다시 받았어요';
  static const groomingConsentClear = '받은 기록 삭제';
  static const cautionLabel = '주의 고객';
  /// 가족 카드의 번호 `5678` 을 화면 읽기가 읽는 글.
  static String phoneTailLabel(String tail) => '끝번호 $tail';
  static const cautionMark = '주의';
  static const cautionNone = '표시하지 않았어요';
  static String cautionSuggest(int noShows) => '노쇼가 $noShows번 있어요';
  static String cautionNoShowReason(int noShows) => '노쇼 $noShows번';
  static String cautionUntil(DateTime d) => '${fullDate(d)}까지 보여요';
  static const cautionSet = '표시하기';
  static const cautionMore = '주의 고객 더 보기';
  static const cautionEdit = '사유 수정';
  static const cautionClear = '주의 표시 지우기';
  static const cautionClearConfirm = '주의 표시를 지울까요? 적어 둔 사유도 함께 지워져요.';
  static const cautionSheetTitle = '주의 고객으로 표시해요';
  static const cautionReasonHint = '사유를 한 줄로 적어 주세요';
  static const cautionSheetNote = '우리 매장에서만 보여요. 1년 뒤에 저절로 지워져요.';
  static const noShowCountLabel = '노쇼 횟수';
  static String timesCount(int count) => '$count번';

  // 보호자 계정 연결(⑦-3) — 반려동물 상세의 보호자 탭
  static const guardianLinked = '보호자 계정 연결됨';
  static String guardianLinkedOn(int month, int day) =>
      '$month월 $day일에 보호자 계정 연결됨';
  static const guardianLinkMore = '보호자 연결 더 보기';
  static const endGuardianLink = '연결 끊기';
  static const endGuardianLinkConfirm =
      '보호자가 지난 기록을 더는 볼 수 없어요. 알림장을 다시 보내면 다시 연결할 수 있어요.';
  static const guardianLinkEnded = '보호자 연결을 끊었어요.';
  // 함께 보는 가족(⑫) — 수만 온다.
  static String guardianFamilyCount(int count) => '가족 $count명';
  static const endGuardianLinkConfirmFamily =
      '보호자가 지난 기록을 더는 볼 수 없어요. 함께 보던 가족도 볼 수 없어요. 알림장을 다시 보내면 다시 연결할 수 있어요.';

  // 매출(⑧) — 홈의 매출 탭. 비교·목표 문장은 features/sales/state/sales_rules.dart 가 만든다.
  static const salesOwnerOnly = '매출은 사장님만 볼 수 있어요.';
  static const salesEmptyTitle = '아직 기록한 매출이 없어요';
  static const salesEmptyText = '방문을 완료하고 기록에 금액을 적으면 여기에 쌓여요.';
  static const salesSpanDay = '일';
  static const salesSpanWeek = '주';
  static const salesSpanMonth = '월';
  static const salesSpanYear = '연';
  static const salesPrev = '이전 기간';
  static const salesNext = '다음 기간';
  static const salesWonUnit = '원';
  static String salesAverage(String amount) => '한 번에 평균 $amount원';
  static const salesPayment = '결제 수단';
  static const salesPaymentNone = '안 고름';
  static const salesPaymentOther = '기타';
  static const salesMenu = '메뉴';
  static const salesGuests = '고객';
  static const salesNewPets = '처음 온 아이';
  static const salesReturningPets = '다시 온 아이';
  static const salesRegulars = '단골';
  static String salesTimes(int count) => '$count번';
  static String salesCount(int count) => '$count건';
  static String salesDuePets(int count) => '다시 올 때가 지난 아이 $count마리';
  static const salesBookings = '예약';
  static const salesRemaining = '남은 예약';
  static String salesExpected(String amount) => '정가로 약 $amount';
  static const salesNoShow = '노쇼';
  static const salesCanceled = '취소';
  static const salesWeekday = '요일';
  static const salesReport = '알림장';
  static String salesReportLine(int completed, int sent, int opened) =>
      '완료한 $completed건 가운데 $sent건에 알림장을 보냈고, 보호자가 $opened건을 열어 봤어요.';
  static String salesUnrecorded(int count) => '금액을 적지 않은 완료 방문 $count건';
  static String salesBarLabel(String day, String amount) => '$day $amount원';
  // 매출에서 이어지는 화면(⑧-3)
  static const salesVisitsUnrecorded = '금액을 적지 않은 방문';
  static const salesVisitsNoShow = '노쇼한 방문';
  static const salesVisitsCanceled = '취소한 방문';
  static const salesVisitsMenu = '메뉴의 방문';
  static String salesVisitsOfMenu(String menu) => '$menu 한 방문';
  static const salesVisitsEmpty = '방문이 없어요';
  static const salesShowAllMenus = '모두 보기';
  static const salesSetGoal = '이번 달 목표 정하기';
  static const salesGoalTitle = '이번 달 목표';
  static const salesGoalLabel = '목표 금액';
  static const salesGoalHint = '비워 두면 목표가 없어요';
  static const salesGoalTooBig = '1억 원까지만 돼요.';
  static const salesGoalClear = '목표 지우기';
  static const salesShare = '요약 공유';
  static const salesShareFailed = '공유 창을 열지 못했어요. 다시 눌러 주세요.';
  static const salesUnitHeads = '마리';
  static String salesVisitRowLabel(String who, String date) => '$who $date 방문 보기';
  static String salesMenuRowLabel(String menu) => '$menu 한 방문 보기';
  static String salesFactLabel(String label, int count) => '$label $count건 보기';
  // 영문 장식(구역 이름 옆) — 화면 읽기에서는 뺀다.
  static const salesPaymentEn = 'Payment';
  static const salesMenuEn = 'Menu';
  static const salesGuestsEn = 'Guests';
  static const salesBookingsEn = 'Bookings';
  static const salesWeekdayEn = 'Weekday';
  static const salesReportEn = 'Report';
  static const dayTitleEn = 'Schedule';
  static const viewAsTimeline = '시간표로 보기';
  static const actionCompleteShort = '완료하기';
  static const markOverlap = '시간 겹침';
  // 하루 시간표의 칸은 좁아서 앞말을 뺀다.
  static const markOverlapShort = '겹침';
  static const markUnresolved = '정리 안 됨';
  static const dayEmpty = '예약이 없어요';
  static const dayEmptyCaption = '+ 버튼으로 예약을 잡아 보세요.';
  static const closedDayNote = '휴무일';
  static const addReservation = '예약 추가';

  static String yearMonth(int year, int month) => '$year년 $month월';
  static String gapText(int minutes) => '${durationText(minutes)} 비어요';
  static List<String> dayCountWords({
    required int visits,
    required int completed,
    required int inProgress,
    required int reserved,
    required int canceled,
    required int noShow,
  }) => [
    '$visits마리',
    if (completed > 0) '완료 $completed',
    if (inProgress > 0) '미용 중 $inProgress',
    if (reserved > 0) '예약 $reserved',
    if (canceled > 0) '취소 $canceled',
    if (noShow > 0) '노쇼 $noShow',
  ];
  static const weekdaysLong = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];
  static const calendarWeekHeader = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  static const prevMonth = '이전 달';
  static const nextMonth = '다음 달';
  static const closedShort = '휴무';
  static String moreGroups(int count) => '외 $count건';

  static String unresolvedBanner(int count) => '정리 안 된 예약 $count건';
  static String dayHeading(int day, int weekday) =>
      '$day일 ${weekdaysLong[weekday - 1]}';
  static List<String> previewCounts(int visits, int completed) =>
      ['$visits마리', if (completed > 0) '$completed마리 완료'];
  static const settingsSchedule = '일정';
  static const settingsMenus = '메뉴';
  static const opensAtLabel = '여는 시각';
  static const closesAtLabel = '닫는 시각';
  static const defaultDurationLabel = '기본 소요 시간';
  static const closedWeekdaysLabel = '매주 쉬는 요일';
  static const closedDatesLabel = '임시 휴무';
  static const closedDateHint = '예: 2026.12.25';
  static const closedDateNoteHint = '메모 (선택)';
  static const addClosedDate = '휴무 추가';
  static const closedDateInvalid = '날짜를 2026.12.25처럼 적어 주세요. 오늘부터 돼요.';
  static const closedDatesEmpty = '임시 휴무가 없어요.';
  static const closesBeforeOpens = '닫는 시각은 여는 시각보다 늦어야 해요.';
  static const pickTimeTitle = '시각 고르기';
  static const confirm = '확인';
  static const hourLabel = '시';
  static const minuteLabel = '분';
  static const addMenu = '메뉴 추가';
  static const editMenu = '메뉴 수정';
  static const menuNameHint = '메뉴 이름';
  static const menuNameRequired = '메뉴 이름을 적어 주세요.';
  static const menuDefaultDurationLabel = '기본 소요 시간';
  static const useShopDefault = '매장 기본';
  static const archiveMenu = '보관';
  static const archiveMenuConfirm =
      '이 메뉴를 보관할까요? 지난 방문에는 남고, 새 예약에서는 고를 수 없어요.';
  static const moveUp = '위로';
  static const moveDown = '아래로';
  static const menusEmpty = '메뉴가 없어요. 메뉴 없이도 예약할 수 있어요.';
  static const menuPriceLabel = '정가';
  static const priceUnset = '가격 미정';
  static const wonUnit = '원';
  static const amountTooLarge = '1억 원까지만 돼요.';

  // 미용 기록(④)
  static const recordTitle = '미용 기록';
  static const completeRecordTitle = '미용 기록';
  static const addPhoto = '사진 추가';
  static const takePhoto = '사진 찍기';
  static const pickFromAlbum = '사진 고르기';
  static const pickVideo = '영상 고르기';
  static const takeVideo = '영상 찍기';
  static const videoTrimmed = '앞 60초만 올렸어요.';
  static const videoUnsupported = '이 영상은 올릴 수 없어요.';
  static const videoTooShort = '영상이 너무 짧아요.';
  static const phaseBefore = '전';
  static const phaseAfter = '후';
  static const addPhotoPhaseLabel = '언제 찍었나요?';
  static const uploading = '올리는 중';
  static const uploadWaiting = '대기 중';
  static const uploadStopped = '못 올린 사진';
  static const removeUpload = '올리기 취소';
  static const removePhoto = '사진 빼기';
  static const recordMenusLabel = '메뉴와 금액';
  static const totalLabel = '총액';
  static const paymentLabel = '결제 수단';
  static const paymentCard = '카드';
  static const paymentCash = '현금';
  static const paymentTransfer = '계좌';
  static const careNoteLabel = '보호자에게 전할 말';
  static const careNoteHint = '알림장에 나가요';
  static const internalNoteLabel = '내부 메모';
  static const internalNoteHint = '매장만 봐요';
  static const completeWithRecord = '완료하기';
  static const completeWithoutRecord = '나중에 적을게요';
  static const amountHint = '금액';

  // 말로 기록하기(④-3b).
  static const micLabel = '음성 입력';
  static const dictationUnsupported =
      '이 기기에서는 음성 입력이 안 돼요. 키보드의 마이크를 눌러 주세요.';
  static const dictationDenied = '마이크와 음성 인식 권한이 필요해요.';
  static const dictationNoSpeech = '못 알아들었어요. 다시 말해 주세요.';
  static const dictationFailed = '음성 입력이 안 됐어요. 다시 눌러 주세요.';
  static const openSettings = '설정 열기';

  static const todayCareLabel = '오늘의 케어';
  static const editRecord = '기록 수정';
  static const writeRecord = '기록 쓰기';
  static const deleteRecord = '기록 삭제';
  static const deleteRecordConfirm =
      '이 방문의 미용 기록을 삭제할까요? 사진, 메모, 금액도 지워지고 되돌릴 수 없어요.';

  /// '전 사진 1' — 사진 줄의 타일(접근성 이름).
  static String photoTileLabel(String phase, int index) => '$phase 사진 $index';

  /// '보호자 이수진' — 상세 넘기기 아래 줄.
  static String ownerLine(String name) => '보호자 $name';

  /// '전 사진 1 크게 보기' — 상세 넘기기의 사진(접근성 이름). 사진 줄의 이름과 겹치지 않게 한다.
  static String openPhotoLabel(String phase, int index) =>
      '$phase 사진 $index 크게 보기';

  // 피드(④-2b).
  static const viewAsCalendar = '달력으로 보기';
  static const viewAsFeed = '피드로 보기';
  static const feedTitleEn = 'Feed';
  static const feedEmpty = '아직 끝난 미용이 없어요';
  static const feedEmptyCaption = '미용을 완료하면 사진과 함께 여기에 쌓여요.';
  static String mediaCount(int n) => '사진 $n장';

  // 크게 보기(④-2b).
  static const saveOriginal = '원본 저장';
  static const toAfter = '후로 바꾸기';
  static const toBefore = '전으로 바꾸기';
  static const makeCover = '대표 사진으로';
  static const deletePhoto = '사진 삭제';
  static const deletePhotoConfirm = '이 사진을 삭제할까요? 되돌릴 수 없어요.';
  static const savedToAlbum = '앨범에 저장했어요.';
  static const albumDenied = '사진 보관함 권한이 없어요. 설정에서 켜 주세요.';
  static const playVideo = '영상 재생';
  static const pauseVideo = '일시정지';

  // 미용 알림장 — 보내기 전 미리보기(⑤-3).
  static const reportPreviewTitle = '이렇게 보내요';
  static const reportMediaLabel = '뺄 사진과 영상을 눌러 주세요';
  static const reportNoMedia = '사진과 영상이 없어요.';
  static const reportHiddenMark = '뺌';
  static const reportEditNote = '수정';
  static const reportNoCareNote = '보호자에게 전할 말을 적지 않았어요.';
  static const reportItemsLabel = '함께 보이는 항목';
  static const reportItemsHint = '설정에서 바꿀 수 있어요';
  static const reportItemMenus = '메뉴 이름';
  static const reportItemShopInfo = '매장 정보';
  static const reportItemAmount = '금액';
  static const reportItemWeight = '몸무게';
  static const reportOpenForever = '계속 볼 수 있어요.';
  static const reportReflectsEdits = '보낸 뒤에 기록을 고치면 알림장도 바로 바뀌어요.';
  static const reportSend = '보내기';
  static const reportShareFailed =
      '공유 창을 열지 못했어요. 방문 화면에서 [다시 공유]를 눌러 주세요.';

  /// '5개 중 4개' — 미리보기 머리. 전체 수 중 보호자에게 보이는 수.
  static String reportShownCount(int total, int shown) => '$total개 중 $shown개';

  /// '후 사진 1', 뺀 것은 '후 사진 1 뺌' — 미리보기 격자의 타일(접근성 이름).
  static String reportTileLabel(
    String phase,
    int index, {
    required bool hidden,
  }) => hidden
      ? '${photoTileLabel(phase, index)} $reportHiddenMark'
      : photoTileLabel(phase, index);

  /// '금액 안 보임' — 끈 항목의 칩(접근성 이름. 눈에는 줄을 그어 보인다).
  static String reportItemOff(String item) => '$item 안 보임';

  /// '10월 28일까지 열려요.'
  static String reportOpenUntil(int month, int day) => '$month월 $day일까지 볼 수 있어요.';

  // 미용 알림장 — 방문 상세(⑤-3).
  static const reportLabel = '알림장';
  static const reportNotSent = '아직 안 보냄';
  static const reportNeedsRecord = '기록을 쓰면 보낼 수 있어요';

  /// 방문 상세에서 미리보기를 여는 버튼. 미리보기의 [reportSend]('보내기')가 실제로 보낸다.
  static const reportStart = '알림장 보내기';

  /// '완료 · 알림장 보냄' — 이름 카드의 상태 꼬리표 뒤에 붙는다.
  static const reportSentMark = '알림장 보냄';

  // ⑬ 줄의 낱말(설계 4.4 — 차례는 VisitMark). 남은 일은 낱말이 아니라 머리의 숫자다.
  static const paidMark = '결제 완료';
  static const passUsedMark = '정기권';
  static const depositReceivedMark = '예약금 받음';

  /// 하루 마무리에서 "보내지 않음"으로 넘긴 방문(방문 상세의 알림장 줄).
  static const reportSkipped = '보내지 않기로 했어요';
  static const reportUnskip = '되돌리기';
  static const reportViewed = '보호자가 확인했어요';
  static const reportNotViewed = '아직 안 열었어요';
  static const reportShareAgain = '다시 공유';
  static const reportShareAgainFailed = '공유 창을 열지 못했어요. 다시 눌러 주세요.';
  static const reportPickMedia = '보낼 사진 고르기';
  static const reportRevoke = '링크 끊기';
  static const reportRevokeConfirm = '보호자가 이 알림장을 더는 볼 수 없어요.';

  // 알림톡(⑥-2) — 설정 화면.
  /// 설정 허브의 줄.
  static const settingsNotification = '알림톡';
  static const notificationSettingsTitle = '알림톡 설정';
  static const notificationOwnerOnly = '사장님만 바꿀 수 있어요.';
  static const notificationOwnerLinks = '사장님만 연동할 수 있어요.';
  static const notificationPrepareTitle = '연동하기 전에 준비해 주세요';
  static const notificationPrepare1 = '카카오톡 채널을 만들어 주세요.';
  static const notificationPrepare2 = '채널의 비즈니스 인증을 받아 주세요. 며칠 걸려요.';
  static const notificationPrepare3 = '채널 관리자센터에서 "관리자 추가 인증"을 꺼 주세요.';
  static const notificationSearchIdLabel = '채널 검색 아이디';
  static const notificationSearchIdHint = '@로 시작하는 아이디예요.';
  static const notificationAdminPhoneLabel = '채널 관리자 휴대폰 번호';
  static const notificationAdminPhoneHint = '이 번호의 카카오톡으로 인증번호가 와요.';
  static const notificationCategoryLabel = '업종 카테고리 코드';
  static const notificationCategoryHint = '카카오톡 채널 관리자센터에서 확인해 주세요.';
  static const notificationRequestToken = '인증번호 받기';
  static const notificationTokenLabel = '인증번호 6자리';
  static const notificationTokenHint = '관리자 카카오톡으로 보냈어요.';
  static const notificationLink = '연동하기';
  static const notificationEditInputs = '다시 적기';
  static String notificationLinkedOn(int month, int day) =>
      '$month월 $day일에 연동됨';
  static const notificationUnlink = '연동 해제';
  static const notificationUnlinkConfirm = '연동을 해제할까요? 예정된 알림톡이 모두 취소돼요.';
  static const notificationKindConfirm = '예약 접수';
  static const notificationKindReminder = '전날 안내';
  static const notificationKindChangeCancel = '예약 변경과 취소';
  static const notificationKindReport = '알림장';
  static const notificationKindNextVisit = '다음 예약 제안';
  static const notificationTemplatePending = '심사 중이에요. 보통 1~3일 걸려요.';
  static const notificationTemplateApproved = '승인됨';
  static const notificationTemplateRejected = '반려됐어요. 운영자가 확인하고 있어요.';
  static const notificationReminderTimeLabel = '보내는 시각';
  static const notificationNextVisitWeeksLabel = '지난 미용 뒤';

  /// ⑬ — 알림톡의 고정 주 수보다 아이의 값이 앞선다.
  static const notificationNextVisitWeeksNote = '직접 정한 주기가 있는 아이는 그 주기를 따라요';
  static String notificationWeeks(int weeks) => '$weeks주';
  static const notificationWeeksAuto = '지난 방문 간격대로';
  static const notificationCooldownLabel = '다시 보내지 않는 기간';
  static String notificationDays(int days) => '$days일';
  static const notificationNextVisitHint = '마케팅 수신에 동의한 보호자에게만 보내요.';
  static const notificationSmsFallback = '문자로 대신 보내기';
  static const notificationSmsFallbackHint =
      '알림톡을 못 받는 번호에 문자로 보내요. 문자는 알림톡보다 비싸요.';
  static String notificationSenderNumber(String number) => '발신번호 $number';
  static const notificationSenderTitle = '발신번호 인증';
  static const notificationSenderPhoneLabel = '문자를 보낼 매장 번호';
  static const notificationSenderPhoneHint = '숫자만 적어 주세요.';
  static const notificationSenderCodeLabel = '인증번호 6자리';
  static const notificationSenderConfirm = '확인';

  // 알림톡(⑥-2) — 방문 상세의 내역.
  static const notificationBlockTitle = '알림톡';
  static const notificationRowConfirm = '예약 접수';
  static const notificationRowReminder = '전날 안내';
  static const notificationRowReport = '알림장';
  static const notificationRowChange = '예약 변경';
  static const notificationRowCancel = '예약 취소';
  static const notificationRowNextVisit = '다음 예약 제안';
  static String notificationScheduled(String at) => '$at 예정';
  static const notificationSending = '보내는 중';
  static String notificationSent(String at) => '$at에 보냄';
  static String notificationSentBySms(String at) => '$at에 문자로 보냄';
  static const notificationFailed = '못 보냈어요';
  static const notificationFailedTransient = '잠시 문제가 있었어요';
  static const notificationFailedPermanent = '알림톡을 받을 수 없는 번호예요';
  static const notificationResend = '다시 보내기';
  static const notificationShareInstead = '다른 방법으로 보내기';

  // 알림톡(⑥-2) — 알림장 보내기 뒤.
  static const reportSentByAlimtalk = '알림톡으로 보냈어요.';
  static const reportAlimtalkFailed = '알림톡을 못 보냈어요. 다른 방법으로 보낼 수 있어요.';
  static const reportAlimtalkPending = '알림톡을 보내는 중이에요.';

  // 미용 알림장 — 설정(⑤-3). 항목 이름은 미리보기의 reportItem… 을 함께 쓴다.
  /// 설정 허브의 줄.
  static const settingsReport = '알림장';
  static const reportSettingsTitle = '알림장 설정';
  static const reportSettingsOwnerOnly = '사장님만 바꿀 수 있어요.';
  static const reportLinkDaysLabel = '알림장을 볼 수 있는 기간';
  static const reportLinkDaysHint = '앞으로 보내는 알림장부터 적용돼요.';
  static const reportShowItemsLabel = '알림장에 보여 줄 항목';
  static const reportShowItemsHint =
      '바꾸면 이미 보낸 알림장도 바로 바뀌어요. 사진과 영상, 보호자에게 전할 말은 늘 나가고, '
      '내부 메모와 결제 수단은 절대 나가지 않아요.';
  static const reportItemMenusHint = '기록에 적은 메뉴';
  static const reportItemAmountHint = '메뉴별 금액과 총액';
  static const reportItemWeightHint = '기록에 적은 날만 보여요';
  static const reportItemShopInfoHint = '이름, 전화, 주소';

  // 알림장 설정의 보호자가 받는 모습·리뷰 남기기 줄·가족 수(⑫ 설계 3.3·3.6·8절).
  static const reportGuardianSees = '보호자가 받는 모습';
  static const reportWeightOff = '보호자에게 몸무게와 변화가 안 보여요.';
  static const reportWeightSample = '몸무게 4.2 kg';
  static const reportTail = '차곡노트';
  static const reviewSectionLabel = '알림장 끝에 리뷰 링크 넣기';
  static const reviewSectionHint =
      '네이버 플레이스, 카카오맵처럼 리뷰를 받는 곳의 주소를 붙여 넣어 주세요. 비워 두면 나가지 않아요. '
      '알림장마다 보내기 전에 뺄 수도 있어요.';
  static const reviewUrlHint = 'https:// 로 시작하는 리뷰 주소';
  static const reviewTextHint = '보호자에게 보일 문구';
  static const reviewOpen = '열어 보기';
  static const reviewEmptyPreview = '주소를 넣으면 알림장 끝에 이렇게 나와요';
  static const reviewOpenFailed = '주소를 열지 못했어요. 다시 확인해 주세요.';
  static const familyLabel = '가족과 함께 보기';
  static String familyMaxLine(int count) => '고객 한 명당 $count명까지';
  static const familyLess = '가족 수 줄이기';
  static const familyMore = '가족 수 늘리기';
  static const familyHint =
      '보호자가 가족을 초대하면 같은 알림장과 사진을 함께 봐요. 초대는 하루 동안, 한 사람만 쓸 수 있어요.';
  static const familyKeep = '줄여도 이미 함께 보는 가족은 그대로예요.';
  static const familyNone = '0명이면 보호자가 가족을 초대할 수 없어요.';
  // 보내기 전 미리보기의 리뷰 줄(⑫ 설계 8절 — 알림장마다 뺄 수 있다).
  static const reportReviewSwitch = '리뷰 링크 넣기';
  static const reportReviewSwitchHint = '이 알림장에만 적용돼요. 주소와 문구는 알림장 설정에서 바꿀 수 있어요.';

  // 리뷰 남기기 줄(⑫ 설계 3.6) — 칸 아래의 까닭.
  static const reviewUrlNotHttps = 'https:// 로 시작하는 주소를 넣어 주세요.';
  static const reviewUrlTooLong = '주소가 300자를 넘었어요.';
  static const reviewUrlInvalid = '주소를 다시 확인해 주세요. 띄어쓰기나 @ 가 들어가면 안 돼요.';
  static const reviewTextTooLong = '문구가 60자를 넘었어요.';
  static const reviewTextOneLine = '한 줄로 써 주세요.';
  static const reviewTextNoLink = '문구에는 주소를 넣을 수 없어요.';

  /// 링크 기간 칩 — '7일'·'30일', 기간이 없으면(null) '계속'.
  static String reportLinkDays(int? days) => days == null ? '계속' : '$days일';

  /// 이름 뒤에 받침을 타는 조사를 붙인다 — 끝 글자에 받침이 있으면 [afterFinal], 없으면 [afterVowel].
  /// `withParticle('몽실', '은', '는')` → `몽실은`. 한글이 아닌 글자(영문, 숫자)로 끝나면 받침을 알 수 없어
  /// 받침이 없는 쪽을 붙인다(`Coco는`, `3와`). 조사를 고르는 곳은 여기 하나다.
  static String withParticle(String word, String afterFinal, String afterVowel) {
    final code = word.codeUnitAt(word.length - 1);
    final hasFinal = code >= 0xAC00 && code <= 0xD7A3 && (code - 0xAC00) % 28 != 0;
    return '$word${hasFinal ? afterFinal : afterVowel}';
  }

  /// 숫자 글자를 세 자리마다 쉼표로 끊는다(`3250000` → `3,250,000`). 금액의 쉼표는 모두 여기서 온다 —
  /// [wonText], 매출 탭의 `won`(`sales_rules.dart`), 금액 칸의 `groupDigits`(`amount_input_formatter.dart`).
  static String groupThousands(String digits) {
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  /// 35000 → '35,000원'.
  static String wonText(int amount) => '${groupThousands('$amount')}원';

  static String stepOf(int step, int total) => '$step / $total';
  static String businessHours(String opens, String closes) =>
      '영업 $opens–$closes';
  static String saveReservation(String when) => '$when 예약하기';
  static String monthLabel(int month) => '$month월';
  static String durationText(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m분';
    return m == 0 ? '$h시간' : '$h시간 $m분';
  }

  static String speciesLabel(String species) => switch (species) {
    'dog' => speciesDog,
    'cat' => speciesCat,
    _ => species,
  };

  static String sexLabel(String sex) => switch (sex) {
    'female' => sexFemale,
    'male' => sexMale,
    _ => sex,
  };

  /// 로그인 수단 제공자 코드를 화면에 보여줄 라벨로 바꾼다. 계정 화면과
  /// 재인증 시트(Task 16)가 함께 쓴다.
  static String providerLabel(String provider) => switch (provider) {
    'kakao' => providerKakao,
    'google' => providerGoogle,
    'apple' => providerApple,
    'dev' => providerDev,
    _ => provider,
  };

  // 기록 검색(⑨-1b). "AI"라는 말을 쓰지 않는다 — 찾아 줄 뿐이다.
  static const searchTitle = '기록 찾기';
  static const searchOpen = '기록 찾기';
  static const searchHint = '적어 둔 말로 찾아보세요';
  static const searchIntro = '기록에 적어 둔 말로 찾아보세요';
  static const searchExampleA = '예: 귀 만지면 싫어하는 아이';
  static const searchExampleB = '예: 발톱 짧게';
  static const searchEmpty = '찾은 기록이 없어요';
  static const searchNearest = '비슷한 기록부터 보여 드려요';
  static String searchInPet(String name) => '$name의 기록에서';
  static const searchInThisPet = '이 아이의 기록에서';
  static const petRecordsSearch = '이 아이의 기록에서 찾기';
  static const searchKindCareNote = '보호자에게 전할 말';
  static const searchKindInternalNote = '내부 메모';
  static const searchKindVisitMemo = '예약 메모';
  static const searchKindPetMemo = '특이사항';
  static const searchKindConditionNote = '지병';
  static const searchKindCustomerMemo = '보호자 메모';
  static const searchKindTrainingNote = '교육 기록';
  static const searchKindProgramNote = '교육 프로그램';
  static String searchMeta(String kind, DateTime date) => '$kind, ${monthDay(date)}';
  static String searchRowLabel(String title, String meta, String snippet) => '$title, $meta, $snippet';

  // 교육 기록(⑰)
  static const trainingAdd = '교육 기록 추가';
  static String trainingAddFor(String line) => '$trainingAdd, $line';
  static const trainingTitle = '교육';
  static const trainingRemove = '빼기';
  static const trainingRemoveAsk = '교육 기록을 뺄까요?';
  static const trainingRemoveNote = '적은 내용이 지워져요.';
  static const trainingRemoveConfirm = '교육 기록 빼기';
  static const trainingProgramNone = '연결 안 함';
  /// 버전 충돌로 다시 읽었더니 다른 기기가 이 기록을 교육 프로그램에 이어 두었다(미룬 것 529).
  static const recordProgramLinkedElsewhere = '다른 기기에서 이어 둔 교육 프로그램은 그대로 두었어요.';
  static String trainingSession(int n) => '$n회차';
  static const trainingStoppedText = '아이가 싫어해서 멈췄어요';
  static const levelLegend = '0은 편안함, 5는 공격이에요.';
  static const levelGuideTitle = '긴장 정도의 뜻';
  static const trainingOptionAdd = '항목 추가';
  static const trainingGoesToReport = '알림장에 나가요';
  static const trainingShopOnly = '매장만 봐요';
  static const trainingOptionHint = '이름';
  static const trainingOptionSubmit = '추가';
  static const trainingLoadFailed = '교육 칸을 불러오지 못했어요.';
  static const fieldNumberInvalid = '99999까지, 소수는 한 자리만 돼요.';
  static const trainingMenuSwitch = '교육 기록 사용';
  static const trainingMenuCaption = '이 메뉴를 고르면 기록할 때 교육 칸이 열려요.';
  static const trainingMenuMark = '교육';
  static const trainingProgramLabel = '프로그램';
  static const trainingGoalLabel = '오늘의 목표';
  static const trainingActivitiesLabel = '오늘 한 교육';
  static const trainingReactionsLabel = '상황별 긴장 정도';
  static const trainingTensionLabel = '긴장 정도';
  static const trainingStoppedLabel = '멈춤';
  static const trainingNoteLabel = '교육 메모';
  static const trainingNextPlanLabel = '다음에 할 것';
  static const trainingHomeworkLabel = '집에서 해 볼 것';

  static const programsTitle = '교육 프로그램';
  static const programCreate = '교육 프로그램 만들기';
  static const programCreateShort = '프로그램 만들기';
  static const programView = '프로그램 보기';
  static const programNameHint = '이름';
  static const programNameNote = "비워 두면 '교육 1'처럼 번호로 이름이 붙어요.";
  static String programAttachPast(int n) => '지난 교육 기록 $n개 연결';
  static const programAttachPastNote = '프로그램 없이 적은 교육 기록도 이 프로그램의 회차가 돼요.';
  static const programCreateSubmit = '만들기';
  static String programEndedCount(int n) => '끝난 프로그램 $n개';
  static const programActive = '진행 중';
  static String programStartedOnLine(DateTime d) => '${d.month}월 ${d.day}일 시작';
  static String programEndedLine(DateTime d) => '${d.month}월 ${d.day}일 끝남';
  static const programGoalLabel = '목표';
  static const programBackgroundLabel = '시작할 때 상태';
  static const programStartedOnLabel = '시작한 날';
  static const programBaselineLabel = '처음 긴장 정도';
  static const programProgressTitle = '처음과 지금';
  static String programProgressLine(int first, int? now) => now == null ? '처음 $first' : '처음 $first, 지금 $now';
  static const programSessionsTitle = '회차';
  static const programSessionsEmpty = '아직 연결된 회차가 없어요.';
  static const programSessionsEmptyNote = '기록할 때 이 프로그램을 고르면 회차로 연결돼요.';
  static String programSessionLine(int n, DateTime d) => '${trainingSession(n)}, ${monthDay(d)}';
  static const programFillPrompt = '목표와 시작할 때 상태 적기';
  static const programMore = '더 보기';
  static const programLess = '접기';
  static const programEnd = '끝내기';
  static const programEndTitle = '프로그램을 끝낼까요?';
  static const programEndNoteHint = '끝낸 이유 (선택)';
  static const programReopen = '다시 열기';
  static const programEdit = '수정';
  static const programDelete = '삭제';
  static const programDeleteAsk = '이 프로그램을 삭제할까요?';
  static const programDeleteNote = '회차 기록은 남고 프로그램과 연결만 끊겨요.';
  static const programStartedOnInvalid = '날짜를 2026.12.17처럼 적어 주세요. 오늘까지만 돼요.';
  static const programBaselineUnavailable = '상황 목록을 불러오지 못해 처음 긴장 정도는 지금 고칠 수 없어요.';

  // --- 교육 기록 설정·알림장의 교육 부분(⑰-3c) ---
  static const settingsTraining = '교육 기록';
  static const trainingSettingsTitle = '교육 기록';
  static const trainingSettingsOwnerOnly = '사장님만 바꿀 수 있어요.';
  static const trainingFieldsSection = '기록 칸';
  static const trainingFieldsHint =
      '끈 칸은 기록 화면과 알림장에서 빠지고, 적어 둔 값은 남아요. 이름을 누르면 바꿀 수 있어요.';
  static String trainingFieldDefaultName(String name) => '기본 이름 $name';
  static const trainingFieldNameTitle = '기록 칸 이름';
  static const trainingOptionNameTitle = '항목 이름';
  static const recordFieldEdit = '기록 칸 수정';
  static const trainingFieldNameReset = '기본 이름으로';
  static const trainingLevelsRow = '긴장 정도 단계';
  static const trainingLevelsFixed = '뜻은 모든 매장이 같아서 바꿀 수 없어요.';
  static const trainingListsSection = '고르는 목록';
  static const trainingListActivity = '오늘 한 교육';
  static const trainingListSituation = '상황';
  static String trainingCountLine(String name, int n) => '$name $n개';
  static const trainingRecordFieldsSection = '매장이 추가한 기록 칸';
  static const recordSectionGrooming = '미용 기록';
  static const recordSectionTraining = '교육 기록';
  static const recordFieldsGrooming = '미용 기록 칸';
  static const recordFieldsTraining = '교육 기록 칸';
  static String recordFieldsCountLine(String name, int n) => '$name $n개';
  static const trainingReportLinkRow = '알림장에 나가는 줄은 알림장 설정에서 정할 수 있어요';
  static const trainingOptionsHint =
      '끈 항목은 새 기록에 나오지 않고, 지난 기록에는 남아요. 기본 항목은 끌 수만 있어요. 이름을 누르면 바꾸거나 삭제할 수 있어요.';
  static const trainingOptionRemoveConfirm =
      '이 항목을 삭제할까요? 새 기록에 나오지 않고, 지난 기록에는 남아요.';
  static const trainingOptionLimit = '항목은 60개까지';
  static const trainingRecordFieldsHint = '이름을 누르면 수정하거나 삭제할 수 있어요.';
  static const recordFieldAdd = '기록 칸 추가';
  static const recordFieldKindText = '글';
  static const recordFieldKindNumber = '숫자';
  static const recordFieldKindCheck = '체크';
  static const recordFieldKindFixed = '종류는 만든 뒤 바꿀 수 없어요.';
  static const recordFieldUnit = '단위';
  static const recordFieldUnitHint = '예: 분, 회';
  static const recordFieldReportVisible = '알림장에 넣기';

  /// 매장 칸 한 줄의 설명 — 종류와 그 덧말. [kindCode] 는 서버 글자(`text`·`number`·`check`)다.
  /// 알림장에 나가는지는 다른 종류의 값이라 [recordFieldReportShown] 으로 줄을 나눠 적는다.
  static String recordFieldMeta(String kindCode, {String? unit}) => switch (kindCode) {
    'text' => '$recordFieldKindText, 200자까지',
    'number' => unit == null || unit.isEmpty ? recordFieldKindNumber : '$recordFieldKindNumber, $unit',
    _ => recordFieldKindCheck,
  };
  static const recordFieldReportShown = '알림장에 나가요';

  static const recordFieldRemoveConfirm =
      '이 칸을 삭제할까요? 새 기록과 알림장에서 빠지고, 지난 기록에 적은 값은 남아요.';
  static const recordFieldLimit = '기록 칸은 20개까지';
  static const settingNameEmpty = '이름을 적어 주세요.';
  static const settingNameTooLong = '이름이 30자를 넘었어요.';
  static const settingNameOneLine = '이름은 한 줄로 적어 주세요.';
  static const fieldUnitTooLong = '단위가 10자를 넘었어요.';
  static String moveUpOf(String name) => '$name 위로';
  static String moveDownOf(String name) => '$name 아래로';
  static const reportTrainingSection = '교육';
  static const reportTrainingFieldHidden = '기록에서 끈 칸이에요';
  static const reportTrainingInternalNote = '교육 메모와 다음에 할 것은 매장만 봐요.';
  static const reportTrainingPreviewOff = '교육 기록이 알림장에 나가지 않아요.';
  static const reportTrainingTitle = '오늘의 교육';
  static const reportTrainingSampleProgram = '입질 없는 미용 4회차';
  static const reportTrainingSampleGoal = '드라이 30초 버티기';
  static const reportTrainingSampleStopped = '아이가 싫어해서 멈췄어요';
  static const reportTrainingSampleHomework = '하루 두 번 발 만지기 놀이';
  static const reportTrainingSampleText = '적은 글';
  static const reportTrainingSampleNumber = '3';
  static const reportTrainingSampleCheck = '예';

  // ── 반복 예약(⑭-2) ──
  static const repeatLabel = '반복';
  static const repeatOff = '안 함';
  static String repeatValue(int weeks, int count) => '$weeks주마다, $count번';
  static const repeatSheetTitle = '반복';
  static const repeatInterval = '간격';
  static String repeatEvery(int weeks) => '$weeks주마다';
  static const repeatCount = '횟수';
  static String repeatTimes(int count) => '$count번';
  static const repeatCountNote = '첫 예약까지 세요';
  static const repeatShorter = '간격 줄이기';
  static const repeatLonger = '간격 늘리기';
  static const repeatFewer = '횟수 줄이기';
  static const repeatMore = '횟수 늘리기';
  static String repeatBasisCycle(String pet, int weeks) => '${withParticle(pet, '은', '는')} 보통 $weeks주마다 와요';
  static String repeatBasisCycleClipped(String pet, int weeks, int max) =>
      '${repeatBasisCycle(pet, weeks)}. 반복은 $max주까지라 $max주로 맞췄어요';
  static const repeatBasisShop = '매장 기본 간격이에요';
  static const repeatTurnOff = '반복 안 함';
  static const repeatApply = '이대로 하기';
  static const repeatSkip = '빼기';
  static const repeatRestore = '되돌리기';
  static const repeatTaken = '이미 잡힌 예약이 있어서 뺐어요';
  static String repeatBeyond(int kept) => '1년 안의 $kept번만 잡을 수 있어요';
  static String repeatSave(int count) => '$count번 예약하기';
  static const repeatPreviewFailed = '회차를 불러오지 못했어요.';
  static String repeatSkippedLabel(String when) => '$when, 뺐어요';
  static String withYear(int year, String day) => '$year년 $day';

  static const seriesTitle = '반복 예약';
  static String seriesLine(int weeks, int position, int total) => '$weeks주마다, $total번 중 $position번째';
  static const seriesHere = '지금 보는 예약';

  static const seriesChangeQuestion = '뒤 예약도 함께 바꿀까요?';
  static const seriesCancelQuestion = '뒤 예약도 함께 취소할까요?';
  static const seriesChangeNote = '이후 전부를 고르면 이 예약부터 뒤의 예약이 함께 바뀌어요.';
  static const seriesCancelNote = '이후 전부를 고르면 이 예약부터 뒤의 예약이 함께 취소돼요.';
  static const seriesThisOnly = '이 예약만';
  static const seriesFollowing = '이후 전부';
  static const seriesFamilyChange = '누구의 예약을 바꿀까요?';
  static const seriesFamilyCancel = '누구의 예약을 취소할까요?';
  static String seriesFamilyAll(String names) => '$names 함께';
  static String seriesFamilyOne(String name) => '$name만';

  static const seriesConflictTitle = '옮길 수 없는 예약이 있어요';
  static const seriesConflictTaken = '이미 예약이 있어요';
  static const seriesConflictOutOfRange = '1년 뒤라 잡을 수 없어요';
  static const seriesConflictMidnight = '끝나는 시간이 자정을 넘어요';
  static const seriesConflictOther = '옮길 수 없어요';
  static const seriesSkipOne = '그 회차만 빼고 옮기기';
  static String seriesSkipMany(int n) => '걸린 $n개를 빼고 옮기기';

  static const bundlePartSeriesChange = '바뀐 예약 안내';
  static const bundlePartSeriesCancel = '취소 안내';

  static const upcomingTitle = '다음 예약이 있어요';
  static const completeDone = '완료';
  static String continueSeries(int count) => '같은 조건으로 $count번 더 잡기';
  static String continueSeriesNote(int weeks, String from) => '$weeks주마다, $from부터';
}
