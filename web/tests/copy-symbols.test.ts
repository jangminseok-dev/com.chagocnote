import { readdirSync, readFileSync } from 'node:fs'

import { expect, test } from 'vitest'

// 화면의 글은 기호로 잇지 않는다 — 가운뎃점·줄표·화살표가 글에 들어오면 실패한다.
// 날짜와 시각의 범위를 나타내는 짧은 줄표(–)는 잇는 기호가 아니라서 보지 않는다.
const SYMBOLS = /[·—→]/

const LAW = '개인정보 수집과 이용을 알리는 법적인 글이라 고치지 않는다'
const LAYOUT = '서로 다른 값을 이은 줄 — 배치를 바꾸는 묶음에서 고치고 여기서 지운다'

/** 남겨 둔 줄 — [파일, 줄에 든 글, 까닭]. 고치면 여기서도 지운다(쓰이지 않는 것이 남아 있어도 실패한다). */
const ALLOWED = [
  ['components/IntakeForm.tsx', '개인정보 수집·이용 안내', LAW],
  ['components/IntakeForm.tsx', '받는 것: 보호자 이름·전화번호', LAW],
  ['components/IntakeForm.tsx', '개인정보 수집·이용에 동의해요', LAW],
  ['lib/intake.ts', '개인정보 수집·이용 안내에 동의해 주세요', LAW],
  ['components/IntakeForm.tsx', "shownConditions.join('·')", '화면에 보이지 않는다 — 서명을 다시 받을지 견주는 값이다'],
  ['components/FamilySection.tsx', '가족 {index + 1} · {koreanDate(', LAYOUT],
] as const

/** 주석을 걷어 낸 줄. 주소의 `//` 는 앞에 `:` 가 있어 남는다. */
function codeLines(path: string): string[] {
  return readFileSync(path, 'utf8').replace(/\/\*[\s\S]*?\*\//g, '').split('\n').map((line) => line.replace(/(^|[^:])\/\/.*$/, '$1'))
}

const found = ['app', 'components', 'lib'].flatMap((dir) => readdirSync(dir, { recursive: true, encoding: 'utf8' }).map((name) => `${dir}/${name}`))
  .filter((path) => /\.tsx?$/.test(path))
  .flatMap((path) => codeLines(path).filter((line) => SYMBOLS.test(line)).map((line) => ({ path, line: line.trim() })))

const allows = ([path, text]: (typeof ALLOWED)[number], at: { path: string; line: string }) => at.path === path && at.line.includes(text)

test('화면의 글에 가운뎃점·줄표·화살표가 없다', () => {
  expect(found.filter((at) => !ALLOWED.some((entry) => allows(entry, at)))).toEqual([])
})

test('남겨 둔 줄은 모두 아직 쓰인다', () => {
  expect(ALLOWED.filter((entry) => !found.some((at) => allows(entry, at)))).toEqual([])
})
