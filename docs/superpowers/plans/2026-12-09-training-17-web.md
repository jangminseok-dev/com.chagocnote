# ⑰-2 교육 기록 — 웹(알림장의 교육 부분) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 보호자가 여는 알림장(받은 링크 `/r/<토큰>` 과 로그인한 내 기록의 한 장)에 백엔드가 보내는 교육 부분(`training`)과 미용 부분의 매장 칸(`extras`)을 그린다.

**Architecture:** 백엔드(⑰-1, main)는 공개 알림장 응답에 `training`·`extras` 를 이미 싣는다. 웹은 형(`lib/report.ts`)에 그 칸을 더하고, 서버 컴포넌트 둘(`Training`·`Extras`)이 **온 것만** 그린다 — 숨기는 것은 백엔드다. 새 경로·새 백엔드 호출·브라우저 스크립트는 없다. 로그인한 한 장은 같은 `ReportView` 라 저절로 따라온다.

**Tech Stack:** Next.js 16(App Router)·React 19·TypeScript·CSS Modules, Vitest + Testing Library, `tests/server`(가짜 백엔드 + `next start`), Playwright.

**Spec:** `docs/superpowers/specs/2026-12-08-training-record-design.md` 8절(알림장)·13절·14절. 결정 기록 `_docs/decisions/020-training-record.md` — Ruling 4(공개 응답의 모양)와 "다음 계획에 넘기는 조건"(웹을 앱보다 먼저 내보낸다). 웹의 규칙 `web/CLAUDE.md`.

## Global Constraints

- 항상 한국어 — 주석·테스트 이름·문서·커밋 메시지. 커밋 끝에 `Co-Authored-By` 줄(실제로 쓴 모델). `git add` 는 바꾼 파일만(`git add -A` 금지, 루트의 `.claude/` 는 건드리지 않는다). 푸시하지 않는다.
- **웹은 온 것만 그린다.** 끈 줄은 칸이 없다(`undefined`). 웹이 줄을 숨기거나 골라내지 않는다. 내부 칸(교육 메모·다음에 할 것·프로그램의 목표와 시작할 때의 상태)은 응답에 없으니 형에도 두지 않는다.
- 백엔드가 주는 모양(바꾸지 않는다 — `backend/apps/visit/adapter/inbound/api/schemas/public_report_schema.py`):
  - `training?: { program?: string; goal?: {label, text}; activities?: {label, items: string[]}; homework?: {label, text}; tension?: {label, level, name}; reactions?: {label, items: {label, level, name}[]}; stopped?: {label, text}; extras?: {label, value}[] }` — 없는 줄은 칸째 없다. 나갈 줄이 하나도 없으면 `training` 이 칸째 없다.
  - `extras?: {label, value}[]` — 미용 부분의 매장 칸. 없으면 칸째 없다. `value` 는 보여 줄 글이다(수는 단위가 붙어 오고 체크는 `예`/`아니오`).
  - `label` 은 매장이 바꾼 이름이다 — 웹이 칸 이름을 스스로 적지 않는다.
- 새 폴더·새 경로·새 의존성을 만들지 않는다. `dangerouslySetInnerHTML` 금지 — 매장이 적은 글은 React 가 이스케이프한다. `'use client'` 를 더하지 않는다(두 컴포넌트는 서버 컴포넌트다).
- 토큰·서명 주소·응답 본문을 `console.*` 에 넣지 않는다. 알림장을 열 때 백엔드 조회는 한 번이다(`getReport`).
- **톤**: 긴장 정도에 색·그림·이모지·막대를 쓰지 않는다. `{수} {이름}`(예: `4 심함`) 글자뿐이다. "좋아졌다/나빠졌다"처럼 판정하는 글을 웹이 쓰지 않는다. "AI"라는 말을 쓰지 않는다.
- 화면 문구(웹이 스스로 적는 글)는 구역 제목 둘뿐이다: 영문 장식 `Training`, 한국어 `오늘의 교육`(설계 8절). 미용 부분의 매장 칸 구역에는 제목이 없다.
- 알림장의 제목(`두부의 미용 알림장`)·영문 장식 `Grooming Note`·미리보기(og) 정보는 바꾸지 않는다.
- 명령(`web/` 에서, 맥의 node·pnpm): `pnpm test` · `pnpm build` · `pnpm check:server`(빌드 뒤) · `pnpm e2e:prepare && pnpm e2e`(compose 의 개발 스택과 web 이 떠 있어야 한다 — `infra/` 에서 `docker compose up -d`). 볼륨 삭제·`down -v` 를 하지 않는다.
- 주석·테스트 이름은 한국어 문장이다. `next build` 의 형 검사는 `tests/**` 도 본다.

## Rulings (계획 때 정한 것 — 설계가 만드는 사람에게 맡긴 곳)

1. **교육 부분의 줄 순서**는 프로그램 → 오늘의 목표 → 한 것 → 긴장 정도(그날 전체) → 상황별 긴장 정도 → 멈춤 → 집에서 해 볼 것 → 교육 부분의 매장 칸. 기록 화면(설계 6.5)의 순서를 따르되 그날 전체를 상황별 앞에 둔다(요약 먼저). — 틀리면: 컴포넌트 안의 줄 순서만 바꾸면 된다. ⑰-3 앱의 미리 보기가 같은 순서를 따른다.
2. **구역은 둘이다.** `data-section="extras"`(미용 부분의 매장 칸, 케어 메모 바로 아래, 제목 없음)와 `data-section="training"`(그 아래, 메뉴·금액의 `care` 위). — 틀리면: `ReportView` 의 자리만 바꾼다.
3. **줄의 모양은 둘뿐이다.** (가) 쌓은 줄 — 작은 이름 위, 글 아래(오늘의 목표·한 것·멈춤·집에서 해 볼 것. 글의 줄바꿈을 살린다). (나) 짝 줄 — 이름 왼쪽, 값 오른쪽(긴장 정도·상황별의 한 줄씩·매장 칸). 한 것은 항목을 ` · ` 로 이어 한 줄 글로 쓴다(칩·색 딱지 없음). — 틀리면: CSS 와 마크업 몇 줄.
4. **빈 것은 그리지 않는다**(백엔드가 보내지 않지만 한 번 더): `training` 에 줄이 하나도 없으면 구역이 없고, `activities.items`·`reactions.items`·`extras` 가 빈 배열이면 그 줄이 없다. — 틀리면: 빈 제목만 있는 줄이 보일 뿐이다.
5. **e2e 는 준비 스크립트가 그 매장의 교육 줄 셋(긴장 정도·상황별·멈춤)을 알림장에 켠다.** 다른 e2e 의 알림장에는 교육 부분이 없어 영향이 없다. — 틀리면: 준비 스크립트의 설정 한 줄.

## Review Focus

1. **교육 줄만 있는 알림장**(사진도 케어 메모도 없다 — 020 이 "웹을 먼저 내보낸다"고 한 까닭): 빈 장이 아니라 머리·날짜·제목 아래에 곧바로 `오늘의 교육` 이 보인다. 미리보기 그림은 기본 그림이다.
2. **줄이 일부만 온 교육 부분**(기본 설정 — 프로그램·목표·한 것·집에서 해 볼 것뿐, 또는 프로그램에 잇지 않아 `program` 이 없다, 또는 매장 칸 하나뿐): 온 줄만 있고 빈 제목·빈 카드가 없다.
3. **긴 글과 띄어쓰기 없는 글**(목표 300자, 집에서 해 볼 것 500자와 줄바꿈, 매장 칸 이름 30자·값 200자, 상황 이름 30자): 폭 320·390 에서 화면이 옆으로 밀리지 않는다.
4. **매장이 적은 글에 든 꺾쇠·태그**(`<img onerror=…>`): 글자 그대로 보이고 요소가 생기지 않는다.
5. **교육 부분이 없는 알림장**(지금의 모든 알림장): 구역 열과 첫 HTML 이 지금과 같다 — `training`·`extras` 구역이 없다.

---

### Task 1: 형·컴포넌트 둘·`ReportView` 의 자리

**Files:**
- Modify: `web/lib/report.ts`(형)
- Create: `web/components/Training.tsx`, `web/components/Extras.tsx`
- Modify: `web/components/ReportView.tsx`, `web/components/ReportView.module.css`
- Modify: `web/tests/report-fixture.ts`
- Test: `web/tests/Training.test.tsx`(새로), `web/tests/ReportView.test.tsx`

**Interfaces:**
- Consumes: 지금의 `Report` 형, `ReportView.module.css` 의 `.label`·`.serif`·`.card`·`.rows`.
- Produces(뒤 과제가 쓴다):
  - `lib/report.ts`: `export type Line = { label: string; text: string }`, `ItemList = { label: string; items: string[] }`, `Level = { label: string; level: number; name: string }`, `Reactions = { label: string; items: Level[] }`, `Extra = { label: string; value: string }`, `Training = { program?: string; goal?: Line; activities?: ItemList; homework?: Line; tension?: Level; reactions?: Reactions; stopped?: Line; extras?: Extra[] }`. `Report` 에 `training?: Training`, `extras?: Extra[]`.
  - `components/Training.tsx`: `export function Training({ training }: { training: Training })` — 줄이 없으면 `null`.
  - `components/Extras.tsx`: `export function Extras({ extras }: { extras: Extra[] })` — 빈 배열이면 `null`.
  - `tests/report-fixture.ts`: `export function makeTraining(overrides?: Partial<Training>): Training`(여덟 줄이 모두 있는 교육 부분 — 값은 아래), `export function makeTrainingReport(overrides?: Partial<Report>): Report`(사진·케어 메모 없이 교육 부분만 — `makeReport({ media: [], cover: null, care_note: null, training: makeTraining(), ...overrides })`).

`makeTraining()` 의 값(테스트가 이 글자를 본다):

```ts
{
  program: '입질 없는 미용 · 4회차',
  goal: { label: '오늘의 목표', text: '드라이 30초 버티기' },
  activities: { label: '한 것', items: ['매트', '욕조', '놀이'] },
  tension: { label: '긴장 정도', level: 2, name: '긴장' },
  reactions: { label: '상황별 긴장 정도', items: [
    { label: '목욕', level: 3, name: '많이 긴장' },
    { label: '드라이', level: 2, name: '긴장' },
  ] },
  stopped: { label: '멈춤', text: '아이가 싫어해서 멈췄어요' },
  homework: { label: '집에서 해 볼 것', text: '저녁마다 발 만지기 연습\n간식은 작게 잘라 주세요' },
  extras: [{ label: '쉬는 시간', value: '10분' }],
}
```

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `web/tests/Training.test.tsx`

  `render(<Training training={…} />)`·`render(<Extras extras={…} />)` 로 본다. 테스트 이름과 단언:

  - `교육 부분은 제목과 여덟 줄을 순서대로 그린다` — `[data-section="training"]` 안에 `Training`·`오늘의 교육`. 줄마다 `data-line` 이 있고 그 순서가 `['program', 'goal', 'activities', 'tension', 'reactions', 'stopped', 'homework', 'extras']`. `program` 줄의 글 `입질 없는 미용 · 4회차`, `goal` 줄에 `오늘의 목표`·`드라이 30초 버티기`, `activities` 줄에 `한 것`·`매트 · 욕조 · 놀이`, `tension` 줄에 `긴장 정도`·`2 긴장`, `reactions` 줄에 `상황별 긴장 정도`·`목욕`·`3 많이 긴장`·`드라이`·`2 긴장`, `stopped` 줄에 `멈춤`·`아이가 싫어해서 멈췄어요`, `homework` 줄에 `집에서 해 볼 것`·`저녁마다 발 만지기 연습`·`간식은 작게 잘라 주세요`, `extras` 줄에 `쉬는 시간`·`10분`.
  - `온 줄만 그린다 — 기본 설정의 네 줄` — `{ program, goal, activities, homework }` 만 주면 `data-line` 이 `['program', 'goal', 'activities', 'homework']`.
  - `프로그램에 잇지 않은 교육 부분에는 프로그램 줄이 없다` — `makeTraining({ program: undefined })` → `data-line="program"` 없음.
  - `줄이 하나도 없으면 구역이 없다` — `{}` → `container` 가 비어 있다(`toBeEmptyDOMElement`).
  - `빈 목록의 줄은 없다` — `{ activities: { label: '한 것', items: [] }, reactions: { label: '상황별 긴장 정도', items: [] }, extras: [], goal: … }` → `data-line` 이 `['goal']`.
  - `매장이 바꾼 이름을 그대로 쓴다` — `tension: { label: 'FAS', level: 0, name: '편안함' }` → `FAS`·`0 편안함`(0 도 그린다).
  - `매장이 적은 글의 꺾쇠는 글자로 보인다` — `goal.text`·`homework.text`·`extras[0].value`·`reactions.items[0].label` 에 `<img src=x onerror=alert(1)>` → `container.querySelector('img')` 가 `null` 이고 그 글자가 보인다.
  - `집에서 해 볼 것은 줄바꿈을 살린다` — `homework` 글이 든 요소의 `textContent` 에 `\n` 이 그대로 있다(CSS 가 살린다 — 요소에 `styles.pre` 가 붙었는지는 클래스 이름이 아니라 `textContent` 로 본다).
  - `미용 부분의 매장 칸은 이름과 값을 한 줄씩 그린다` — `<Extras extras={[{label:'쓴 샴푸', value:'저자극'}, {label:'발톱', value:'예'}]} />` → `[data-section="extras"]` 안의 `li` 둘, 글 `쓴 샴푸`·`저자극`·`발톱`·`예`. 제목(`.label`)이 없다 — 구역 안에 `i` 요소가 없다.
  - `매장 칸이 없으면 구역이 없다` — `extras={[]}` → 비어 있다.

- [ ] **Step 2: `ReportView` 의 테스트를 더한다** — `web/tests/ReportView.test.tsx`(지금의 `show` 를 쓴다)

  - `교육 부분과 매장 칸은 케어 메모 아래·오늘의 케어 위에 있다` — `makeFullReport({ training: makeTraining(), extras: [{ label: '쓴 샴푸', value: '저자극' }] })` → 구역 열이 `['head', 'date', 'title', 'hero', 'strip', 'note', 'extras', 'training', 'care', 'save-all', 'shop', 'review', 'claim', 'foot']`.
  - `교육 줄만 있는 알림장은 머리 아래에 곧바로 교육 부분이 있다` — `makeTrainingReport()` → 구역 열이 `['head', 'date', 'title', 'training', 'claim', 'foot']`, `section('training')` 에 `오늘의 교육`.
  - `교육 부분이 없는 알림장에는 두 구역이 없다` — `makeFullReport()` → `section('training')`·`section('extras')` 가 `null`(지금의 첫 테스트가 구역 열을 이미 고정한다 — 그 테스트는 바꾸지 않는다).
  - `로그인한 보호자의 한 장에도 교육 부분이 있다` — `render(<ReportView report={makeTrainingReport()} />)`(`token` 없음) → `training` 구역이 있고 `claim` 이 없다.

- [ ] **Step 3: 테스트가 실패하는지 본다**

  Run(`web/` 에서): `pnpm test -- tests/Training.test.tsx tests/ReportView.test.tsx`
  Expected: `Training`·`Extras`·`makeTraining` 을 찾지 못해 실패한다.

- [ ] **Step 4: 형과 픽스처를 더한다**

  `lib/report.ts` 에 위 Interfaces 의 형을 더한다(`Report` 의 주석 "끈 항목은 칸이 없고" 아래에 두 칸 — 주석으로 "나갈 교육 줄이 있을 때만 온다"·"미용 부분의 매장 칸 — 있을 때만 온다"). `tests/report-fixture.ts` 에 `makeTraining`·`makeTrainingReport`.

- [ ] **Step 5: `components/Extras.tsx`·`components/Training.tsx` 를 쓴다**

  - `Extras`: `<section data-section="extras">` 안에 `<ul className={card + pairs}>` — `li` 마다 `<span>{label}</span><span>{value}</span>`. 제목 없음.
  - `Training`: `<section data-section="training">` — 제목 줄(`<div className={styles.label}><i className={styles.serif}>Training</i><span>오늘의 교육</span></div>`)과 카드 하나. 카드 안에 Ruling 1 의 순서로, 온 것만:
    - `program` → `<p data-line="program">` (잉크색, 굵기 600).
    - 쌓은 줄(`goal`·`activities`·`stopped`·`homework`) → `<div data-line="…">` 안에 이름(`<span>`)과 글(`<p>` — 줄바꿈을 살린다). `activities` 의 글은 `items.join(' · ')`.
    - `tension` → `<ul data-line="tension">` 짝 줄 하나: 이름 / `${level} ${name}`.
    - `reactions` → `<div data-line="reactions">` 안에 이름과 `<ul>` — 상황마다 짝 줄: 상황 이름 / `${level} ${name}`.
    - `extras` → `<ul data-line="extras">` — 칸마다 짝 줄: 이름 / 값.
  - 짝 줄의 마크업은 `Extras` 와 `Training` 이 같은 모양을 쓴다 — 같은 블록을 두 번 적지 않게 `Extras.tsx` 가 `export function Pairs({ rows }: { rows: { label: string; value: string }[] })`(= `<ul>` 과 `li` 들, `data-line` 등 나머지 속성은 받는 쪽이 `<div>` 로 감싼다)를 내보내고 `Training` 이 가져다 쓴다. `key` 는 순서(index)다 — 이름이 겹칠 수 있다.
  - 줄 사이는 가는 선(`#eee`)으로 나눈다 — 지금 `.rows li` 의 선과 같은 색.

- [ ] **Step 6: CSS 를 더한다** — `components/ReportView.module.css`

  새 클래스(이름은 이대로): `.pairs`(짝 줄 목록 — `.rows` 와 같은 글자 크기·선이지만 **값이 줄을 바꾼다**: 이름과 값 모두 `overflow-wrap: anywhere`, 값은 오른쪽 맞춤, 이름이 값을 밀어내지 않게 `flex` 를 나눈다), `.stack`(쌓은 줄 — 이름 `11.5px` `var(--mute)`, 글 `13.5px`, `white-space: pre-wrap`, `overflow-wrap: anywhere`), `.program`(굵기 600, `overflow-wrap: anywhere`), `.extras`(구역의 위 간격 `10px` — 제목이 없어서). 색·그림자·둥근 정도는 지금 `.card` 를 그대로 쓴다. 새 색을 더하지 않는다.

- [ ] **Step 7: `ReportView` 에 놓는다**

  `{report.care_note !== null && <CareNote … />}` 바로 아래에 `{report.extras && <Extras extras={report.extras} />}`, 그 아래 `{report.training && <Training training={report.training} />}`, 그 아래가 지금의 `<TodaysCare … />`. 컴포넌트 머리 주석의 구역 설명은 그대로 둔다.

- [ ] **Step 8: 통과를 본다**

  Run: `pnpm test`
  Expected: 전부 통과(새 테스트 포함, 지금 있던 테스트는 하나도 바뀌지 않는다).

  Run: `pnpm build`
  Expected: 빌드와 형 검사 통과.

- [ ] **Step 9: 커밋**

  ```bash
  git add web/lib/report.ts web/components/Training.tsx web/components/Extras.tsx web/components/ReportView.tsx web/components/ReportView.module.css web/tests/report-fixture.ts web/tests/Training.test.tsx web/tests/ReportView.test.tsx
  git commit -m "feat(web): 교육 기록 — 알림장에 교육 부분과 매장 칸을 그린다"
  ```

---

### Task 2: 서버 응답 검사 — 교육 줄만 있는 알림장과 로그인한 한 장

**Files:**
- Modify: `web/tests/server/fake-backend.mjs`, `web/tests/server/check.mjs`

**Interfaces:**
- Consumes: Task 1 의 화면(구역 `training`·`extras`, 제목 `오늘의 교육`).
- Produces: 가짜 백엔드의 알림장 앞머리 `edu`(교육 줄만 — 사진·케어 메모 없음, `training` 여덟 줄과 미용 부분 `extras` 하나), 보호자 한 장 `GET /v1/me/guardian/links/11/reports/503` 이 같은 본문(`expires_at: null`).

가짜 백엔드의 `edu` 본문(검사가 이 글자를 본다):

```js
const TRAINING_ONLY = {
  ...MINIMAL,
  pet_name: '두부',
  training: {
    program: '입질 없는 미용 · 4회차',
    goal: { label: '오늘의 목표', text: '드라이 30초 버티기' },
    activities: { label: '한 것', items: ['매트', '욕조'] },
    homework: { label: '집에서 해 볼 것', text: '저녁마다 발 만지기 연습' },
    tension: { label: '긴장 정도', level: 2, name: '긴장' },
    reactions: { label: '상황별 긴장 정도', items: [{ label: '목욕', level: 3, name: '많이 긴장' }] },
    stopped: { label: '멈춤', text: '아이가 싫어해서 멈췄어요' },
    extras: [{ label: '쉬는 시간', value: '10분' }],
  },
  extras: [{ label: '쓴 샴푸', value: '<b>저자극</b>' }],
}
```

- [ ] **Step 1: 실패하는 검사를 쓴다** — `web/tests/server/check.mjs`

  지금의 `min`·`vid` 검사 곁에, 같은 도우미(`get`·`token`·첫 HTML 에서 `<!-- -->` 를 걷어 내는 것·`/__stats`)로:

  - `교육 줄만 있는 알림장` — `GET /r/<edu 토큰>` → 200, 헤더 셋(지금 검사와 같은 도우미), 첫 HTML 에 `오늘의 교육`·`입질 없는 미용 · 4회차`·`드라이 30초 버티기`·`매트 · 욕조`·`2 긴장`·`3 많이 긴장`·`아이가 싫어해서 멈췄어요`·`저녁마다 발 만지기 연습`·`쉬는 시간`·`10분`·`쓴 샴푸` 가 있다. `data-section="training"` 과 `data-section="extras"` 가 있고 `data-section="note"`·`data-section="hero"` 가 없다. 이 요청의 백엔드 조회(`/v1/public/report`)는 한 번이다.
  - `매장 칸의 꺾쇠는 이스케이프된다` — 같은 HTML 에 `&lt;b&gt;저자극&lt;/b&gt;` 가 있고 `<b>저자극</b>` 는 없다.
  - `교육 줄만 있는 알림장의 미리보기` — `og:title` 이 `두부의 미용 알림장`, `og:image` 가 `/og-default.png` 로 끝난다(대표가 없다).
  - `교육 부분이 없는 알림장의 첫 HTML 에는 두 구역이 없다` — `GET /r/<ok 토큰>` 의 HTML 에 `data-section="training"`·`data-section="extras"` 가 없다.
  - `로그인한 보호자의 한 장에도 교육 부분이 있다` — 지금의 로그인 도우미로 세션을 만든 뒤 `GET /me/11/503` → 200, HTML 에 `오늘의 교육`·`입질 없는 미용 · 4회차` 가 있고 `data-section="claim"` 이 없다.
  - 토큰 목록(지금 `...['ok', 'min', 'vid', …].map(token)` 으로 기록에 토큰이 없는지 보는 줄)에 `edu` 를 더한다.

- [ ] **Step 2: 실패를 본다**

  Run(`web/` 에서): `pnpm build && pnpm check:server`
  Expected: 새 검사가 실패한다(가짜 백엔드가 `edu` 를 모른다 — 503 또는 404 화면).

- [ ] **Step 3: 가짜 백엔드에 더한다** — `web/tests/server/fake-backend.mjs`

  `REPORTS` 에 `edu: TRAINING_ONLY`, `prefixOf` 의 목록에 `'edu'`, 보호자 API 의 `/reports/503`(연결 11)이 `{ ...TRAINING_ONLY, expires_at: null }` 을 준다(지금 `/reports/501` 줄 곁). 파일 머리의 앞머리 설명 주석에 `edu` 한 줄.

- [ ] **Step 4: 통과를 본다**

  Run: `pnpm check:server`
  Expected: 전부 통과(지금 있던 검사 포함). 마지막 줄의 통과 수가 Step 1 에서 더한 만큼 늘었다.

- [ ] **Step 5: 커밋**

  ```bash
  git add web/tests/server/fake-backend.mjs web/tests/server/check.mjs
  git commit -m "test(web): 교육 기록 — 교육 줄만 있는 알림장과 로그인한 한 장의 서버 응답"
  ```

---

### Task 3: 실제 브라우저(e2e)·문서·전체 확인

**Files:**
- Modify: `web/tests/e2e/prepare.mjs`
- Create: `web/tests/e2e/training.spec.ts`
- Modify: `web/CLAUDE.md`, `_docs/decisions/020-training-record.md`

**Interfaces:**
- Consumes: Task 1 의 화면, 백엔드의 API(main — `GET {S}/training-form`, `PUT {S}/training-form/fields`, `POST {S}/record-fields`, `POST {S}/pets/{pet}/training-programs`, `PUT {S}/visits/{id}/record` 의 `training`·`field_values`, `PUT {S}/visits/{id}/report`). 요청 본문의 본은 `backend/scripts/check_training_flow.sh` 다 — 읽고 같은 모양으로 쓴다.
- Produces: `test-results/e2e-links.json` 에 `training`(교육 줄만 있는 알림장의 주소)·`trainingLong`(긴 글 알림장의 주소) 두 칸.

- [ ] **Step 1: 준비 스크립트에 교육 알림장 둘을 더한다** — `web/tests/e2e/prepare.mjs`

  지금 매장(`S`)·첫 고객의 아이로, 지금 `long` 을 만드는 대목 뒤에:

  1. `GET {S}/training-form` 으로 기본 항목의 ID 를 얻는다(한 것 `매트`·`욕조`, 상황 `목욕`·`드라이`).
  2. 그 매장의 교육 줄 셋을 알림장에 켠다 — `PUT {S}/training-form/fields` 에 `tension`·`reactions`·`stopped` 를 `report_visible: true`(`label: null`, `hidden: false`)로.
  3. 매장 칸 둘 — `POST {S}/record-fields`: 교육 부분의 수 칸 `쉬는 시간`(단위 `분`, `report_visible: true`), 미용 부분의 글 칸 `쓴 샴푸`(`report_visible: true`).
  4. 프로그램 — `POST {S}/pets/{pet}/training-programs` 에 `{ name: '입질 없는 미용' }`.
  5. **교육 줄만 있는 방문**(사진·케어 메모 없음): 방문을 만들어 시작 → `PUT …/record` 에 `training`(`program_id`, 목표 `드라이 30초 버티기`, 한 것 둘, 상황 `목욕` 3·`드라이` 2, 긴장 정도 3, 멈춤, 교육 메모 `e2e-내부-메모`, 다음에 할 것 `e2e-다음에-할-것`, 집에서 해 볼 것 `저녁마다 발 만지기 연습\n간식은 작게 잘라 주세요`)과 `field_values`(쉬는 시간 10, 쓴 샴푸 `저자극`) → 완료 → `PUT …/report` → 주소를 `training` 에.
  6. **긴 글 방문**: 같은 식으로, 목표는 띄어쓰기 없는 300자, 집에서 해 볼 것은 띄어쓰기 없는 500자, 쓴 샴푸 값은 띄어쓰기 없는 200자, 케어 메모 없음 → 주소를 `trainingLong` 에. 상황 이름이 긴 것도 보도록 `POST {S}/training-options` 로 상황 항목 하나(이름 30자, 띄어쓰기 없음)를 더해 긴장 정도를 적는다.
  7. 방문의 날짜는 서로 겹치지 않게(지금 `long` 이 날짜를 고르는 방식을 따른다 — 같은 아이의 같은 시각 방문이 막히면 날을 하루씩 민다). **교육 줄만 있는 방문의 시작 시각이 긴 글 방문보다 앞이어야 한다** — 회차는 시작 시각 순으로 세므로 그래야 앞의 것이 `1회차` 다.

  주소(토큰)는 화면에 찍지 않는다. 파일 머리의 주석에 "교육 흐름(training.spec.ts)이 쓸 알림장 둘도 만든다 — 그 매장의 교육 줄 셋(긴장 정도·상황별·멈춤)을 알림장에 켠다" 한 줄.

- [ ] **Step 2: 흐름을 쓴다** — `web/tests/e2e/training.spec.ts`

  `report.spec.ts` 의 머리(링크 파일 읽기, 오류 모으기)를 본으로. 테스트 이름과 단언:

  - `교육 줄만 있는 알림장은 머리 아래에 교육 부분이 보인다` — `links.training` 을 연다. `[data-section="training"]` 이 보이고 `오늘의 교육`·`입질 없는 미용 · 1회차`·`드라이 30초 버티기`·`매트 · 욕조`·`3 많이 긴장`·`목욕`·`드라이`·`2 긴장`·`아이가 싫어해서 멈췄어요`·`저녁마다 발 만지기 연습`·`쉬는 시간`·`10분` 이 있다. `[data-section="extras"]` 에 `쓴 샴푸`·`저자극`. `[data-section="hero"]`·`[data-section="note"]` 는 없다(`toHaveCount(0)`). 브라우저 오류(`pageerror`·콘솔 오류)가 없다.
  - `내부 글은 화면 어디에도 없다` — 같은 화면의 `page.content()` 에 `e2e-내부-메모`·`e2e-다음에-할-것` 이 없다.
  - `집에서 해 볼 것의 줄바꿈이 보인다` — 그 글의 요소 높이가 한 줄보다 크다(같은 글자 크기의 한 줄짜리 줄 — 오늘의 목표 — 의 글 요소 높이보다 크다).
  - `교육 부분이 없는 알림장에는 교육 구역이 없다` — `links.long`(열람 수를 세는 `links.live` 가 아니다)을 열고 `[data-section="training"]`·`[data-section="extras"]` 가 `toHaveCount(0)`.
  - 폭 320·390 마다 `긴 글의 교육 알림장이 옆으로 밀리지 않는다(폭 N)` — `links.trainingLong` 을 그 폭으로 열고 `document.documentElement.scrollWidth <= clientWidth`(`report.spec.ts` 의 가로 넘침 검사와 같은 식).

- [ ] **Step 3: 돌린다**

  Run(`infra/` 에서 `docker compose up -d` 가 떠 있는 채, `web/` 에서): `pnpm e2e:prepare && pnpm e2e`
  Expected: 지금 있던 흐름과 새 흐름이 모두 통과한다. 실패하면 원인을 찾는다 — 흐름·준비의 잘못이면 고치고, **화면의 결함**(Task 1 의 코드 — 예: 긴 글이 화면을 민다)이면 컴포넌트 테스트로 잡을 수 있는 것은 테스트를 먼저 더해 고치고 **따로 커밋**한다(`fix(web): 교육 기록 — …`). 백엔드의 결함이면 고치지 말고 알린다.

- [ ] **Step 4: 문서**

  - `web/CLAUDE.md`:
    - 머리 문단 아래 "꼭 지킬 것"의 `끈 항목은 칸이 없다` 줄 곁에 한 줄 — **교육 부분과 매장 칸(⑰-2)**: `training`·`extras` 는 올 때만 그린다(`components/Training.tsx`·`components/Extras.tsx`, 서버 컴포넌트). 자리는 케어 메모 → 매장 칸(`extras`) → 교육 부분(`training`) → 오늘의 케어. 칸의 이름은 백엔드가 준 `label` 그대로(매장이 바꾼 이름), 웹이 적는 글은 `Training`·`오늘의 교육` 뿐. 줄 순서(Ruling 1), 긴장 정도는 `{수} {이름}` 글자뿐(색·그림 없음), 내부 칸은 응답에 없다. 사진도 케어 메모도 없는 교육 알림장이 있다 — 머리 아래에 곧바로 교육 부분이다.
    - "폴더" 절의 구역 목록(알림장)에 `extras`·`training` 을 순서에 맞게 넣는다.
    - "테스트 세 층" 아래에 가짜 백엔드 앞머리 `edu`(교육 줄만 있는 알림장, 보호자 한 장은 연결 11 의 503)와 e2e `training.spec.ts`(준비 스크립트가 그 매장의 교육 줄 셋을 켠다) 한 줄씩.
  - `_docs/decisions/020-training-record.md` — "다음 계획에 넘기는 조건" 앞에 `## ⑰-2 웹에서 정한 것 (2026-12-09)` 절: 이 계획의 Rulings 다섯(웹 Ruling 1~5 로 적는다 — 백엔드 Ruling 번호와 겹치지 않게), "알림장의 제목·og 는 바꾸지 않았다(교육만 한 날도 `미용 알림장`)", 그리고 실행 중 정한 것이 있으면 그것. "다음 계획에 넘기는 조건"의 첫 줄(웹을 먼저 내보낸다)에 "— 웹은 2026-12-09 에 main 에 들어갔다(⑰-2)" 를 덧붙이고, 앱(⑰-3)의 미리 보기가 웹 Ruling 1 의 줄 순서를 따른다는 줄을 하나 더한다.

- [ ] **Step 5: 전체 확인**

  Run(`web/` 에서): `pnpm test && pnpm build && pnpm check:server`
  Expected: 셋 다 통과.

- [ ] **Step 6: 커밋**

  ```bash
  git add web/tests/e2e/prepare.mjs web/tests/e2e/training.spec.ts web/CLAUDE.md _docs/decisions/020-training-record.md
  git commit -m "test(web): 교육 기록 — 실제 브라우저 흐름, 문서"
  ```
