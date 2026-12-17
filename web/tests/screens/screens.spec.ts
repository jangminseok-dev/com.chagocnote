import { mkdirSync, readFileSync } from 'node:fs'

import { expect, test, type Page } from '@playwright/test'

// 보호자 웹의 화면 아홉 — 알림장, 서류(동의서), 로그인, 내 기록, 지난 알림장 목록, 지난 알림장 한 장, 사진 모아 보기, 가족 초대,
// 서류(문진표 — 처음 모습과, 날짜 칸·선택 칸이 나타난 모습 둘, 품종의 글자 칸과 지병의 칸이 나타난 모습).
// 확인은 "그 화면이 열렸는가"뿐이다. 그림은 사람이 본다(비교하지 않는다).
// 자료는 시연용 매장이다 — 저장소 루트에서 python3 app/tool/seed_demo_shop.py 가 test-results/demo-shop.json 을 쓴다.
// 주소(토큰·초대 코드)는 출력하지 않는다. 그림은 화면의 안쪽만 찍으므로 주소가 찍히지 않는다.

type Demo = { report: string; consent: string; intake: string; guardianLogin: string; petName: string }
const demo: Demo = JSON.parse(readFileSync('test-results/demo-shop.json', 'utf8'))

async function snap(page: Page, project: string, name: string) {
  const dir = `test-results/screens/${project}`
  mkdirSync(dir, { recursive: true })
  await page.waitForLoadState('networkidle')
  // 그림이 다 그려진 뒤에 찍는다.
  await expect.poll(() => page.evaluate(() => Array.from(document.images).every((img) => img.complete))).toBe(true)
  // 그림에서만 손대는 둘 — 화면에는 없는 것이라 검토하는 사람이 헷갈리지 않게 한다.
  // ① next dev 의 개발 표시(왼쪽 아래 동그라미)를 숨긴다. ② 화면에 붙어 있는 바탕(background … fixed)은 긴 그림에서
  //    첫 화면 높이에만 그려져(Chromium) 아래가 하얗게 끊겨 보인다 — 그림을 찍을 때만 바탕이 같이 굴러가게 한다.
  await page.addStyleTag({ content: 'nextjs-portal { display: none !important } html { background-attachment: scroll !important }' })
  await page.screenshot({ path: `${dir}/${name}.png`, fullPage: true })
}

async function signIn(page: Page, name: string) {
  await page.getByLabel('개발용 로그인 이름').fill(name)
  await page.getByRole('button', { name: '로그인' }).click()
}

test('화면 아홉을 찍는다', async ({ page, browser }, info) => {
  test.setTimeout(180_000)
  const project = info.project.name
  await page.addInitScript(() => {
    Object.defineProperty(Navigator.prototype, 'share', { value: undefined, configurable: true })
    Object.defineProperty(navigator, 'clipboard', {
      configurable: true,
      value: { writeText: async (text: string) => void ((window as unknown as { copied?: string }).copied = text) },
    })
  })

  // 1. 알림장 — 로그인 없이
  await page.goto(demo.report)
  await expect(page.getByRole('heading', { level: 1 })).toContainText(demo.petName)
  await snap(page, project, '1-report')

  // 2. 서류 — 노령·지병 아이의 동의서
  await page.goto(demo.consent)
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await snap(page, project, '2-form-consent')

  // 3. 로그인
  await page.goto('/login')
  await expect(page.getByLabel('개발용 로그인 이름')).toBeVisible()
  await snap(page, project, '3-login')

  // 4. 내 기록 — 알림장에서 잇는다(이미 이었으면 같은 연결이다)
  await page.goto(demo.report)
  await page.waitForLoadState('networkidle')
  await page.getByRole('button', { name: '로그인하고 지난 기록 보기' }).click()
  await signIn(page, demo.guardianLogin)
  await expect(page).toHaveURL('/me')
  await snap(page, project, '4-me')

  // 5. 지난 알림장 목록
  await page.getByRole('link', { name: demo.petName }).first().click()
  await expect.poll(() => /^\/me\/\d+$/.test(new URL(page.url()).pathname)).toBe(true)
  await snap(page, project, '5-me-list')
  const listUrl = page.url()

  // 6. 지난 알림장 한 장
  const reports = page.locator('a[href]')
  const hrefs = await reports.evaluateAll((els) => els.map((el) => el.getAttribute('href') ?? ''))
  const index = hrefs.findIndex((href) => /^\/me\/\d+\/\d+$/.test(href))
  expect(index, '지난 알림장 줄이 없다').toBeGreaterThanOrEqual(0)
  await reports.nth(index).click()
  await expect.poll(() => /^\/me\/\d+\/\d+$/.test(new URL(page.url()).pathname)).toBe(true)
  await snap(page, project, '6-me-report')

  // 7. 사진 모아 보기
  await page.goto(listUrl)
  await page.locator('[data-section="tabs"]').getByRole('link', { name: '사진' }).click()
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('사진 모아 보기')
  await snap(page, project, '7-me-photos')

  // 8. 가족 초대 — 내 기록에서 초대 주소를 만들고, 받은 사람의 브라우저(새 쿠키)로 연다
  await page.goto('/me')
  await page.waitForLoadState('networkidle')
  const family = page.locator('[data-section="family"]')
  await family.getByRole('button', { name: '가족과 함께 보기' }).click()
  await expect(family.getByRole('status').filter({ hasText: '초대 주소를 복사했어요' })).toBeVisible()
  const invite = await page.evaluate(() => (window as unknown as { copied?: string }).copied ?? '')
  const context = await browser.newContext({ ...info.project.use })
  const guest = await context.newPage()
  await guest.goto(invite)
  await expect(guest.getByRole('heading', { level: 1 })).toBeVisible()
  await snap(guest, project, '8-family-invite')
  await context.close()

  // 9. 서류 — 첫 방문 문진표. 내지 않는다(링크가 닫히지 않게). 날짜 칸과 선택 칸은 나이를 고르면 나타난다.
  await page.goto(demo.intake)
  await expect(page.getByRole('heading', { name: '문진표' })).toBeVisible()
  await snap(page, project, '9-intake')
  await page.getByRole('button', { name: '생일을 알아요', exact: true }).click()
  await expect(page.getByLabel('생일')).toBeVisible()
  await snap(page, project, '9a-intake-date')
  await page.getByRole('button', { name: '태어난 해만 알아요', exact: true }).click()
  await expect(page.getByLabel('태어난 해')).toBeVisible()
  await snap(page, project, '9b-intake-year')
  await page.getByRole('button', { name: '강아지', exact: true }).click()
  await page.getByRole('button', { name: '직접 적기', exact: true }).click()
  await page.getByRole('button', { name: '심장 질환', exact: true }).click()
  await expect(page.getByLabel('품종', { exact: true })).toBeVisible()
  await snap(page, project, '9c-intake-breed')
})
