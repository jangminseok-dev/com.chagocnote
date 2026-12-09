import { readFileSync } from 'node:fs'

import { expect, test, type Page } from '@playwright/test'

type Links = { long: string; training: string; trainingLong: string; longFieldLabel: string }
const links: Links = JSON.parse(readFileSync('test-results/e2e-links.json', 'utf8'))

/** 화면을 눈으로 보려 할 때만(SHOTS_DIR 가 있을 때) 한 장 찍는다. */
async function shoot(page: Page, name: string) {
  if (process.env.SHOTS_DIR) await page.screenshot({ path: `${process.env.SHOTS_DIR}/${name}.png`, fullPage: true })
}

test('교육 줄만 있는 알림장은 머리 아래에 교육 부분이 보인다', async ({ page }) => {
  const errors: string[] = []
  page.on('console', (msg) => msg.type() === 'error' && errors.push(msg.text()))
  page.on('pageerror', (error) => errors.push(error.message))
  await page.setViewportSize({ width: 390, height: 900 })

  const res = await page.goto(links.training)
  expect(res?.status()).toBe(200)
  const training = page.locator('[data-section="training"]')
  await expect(training).toBeVisible()
  for (const text of [
    '오늘의 교육', '입질 없는 미용 · 1회차', '드라이 30초 버티기', '매트 · 욕조', '목욕', '드라이',
    '아이가 싫어해서 멈췄어요', '저녁마다 발 만지기 연습', '쉬는 시간', '10분',
  ]) {
    await expect(training).toContainText(text)
  }
  // 그날 전체 긴장 정도(4)와 상황별(3·2)은 서로 다른 줄에서 본다 — 한쪽만 있어도 통과하는 일이 없게.
  await expect(training.locator('[data-line="tension"]')).toContainText('4 심함')
  await expect(training.locator('[data-line="reactions"]')).toContainText('3 많이 긴장')
  await expect(training.locator('[data-line="reactions"]')).toContainText('2 긴장')
  const extras = page.locator('[data-section="extras"]')
  await expect(extras).toContainText('쓴 샴푸')
  await expect(extras).toContainText('저자극')
  await expect(page.locator('[data-section="hero"]')).toHaveCount(0)
  await expect(page.locator('[data-section="note"]')).toHaveCount(0)
  await page.waitForLoadState('networkidle')
  expect(errors).toEqual([])
  await shoot(page, 'training-390')
})

test('내부 글은 화면 어디에도 없다', async ({ page }) => {
  await page.goto(links.training)
  await expect(page.locator('[data-section="training"]')).toBeVisible()
  const html = await page.content()
  expect(html).not.toContain('e2e-내부-메모')
  expect(html).not.toContain('e2e-다음에-할-것')
  expect(html).not.toContain('e2e-프로그램-목표')
  expect(html).not.toContain('e2e-시작-상태')
  // 첫 HTML(하이드레이션 전)에도 없다.
  const first = await (await page.request.get(links.training)).text()
  expect(first.includes('e2e-내부-메모'), '첫 HTML 에 내부 메모가 있다').toBe(false)
  expect(first.includes('e2e-다음에-할-것'), '첫 HTML 에 다음에 할 것이 있다').toBe(false)
  expect(first.includes('e2e-프로그램-목표'), '첫 HTML 에 프로그램의 목표가 있다').toBe(false)
  expect(first.includes('e2e-시작-상태'), '첫 HTML 에 시작할 때의 상태가 있다').toBe(false)
})

test('집에서 해 볼 것의 줄바꿈이 보인다', async ({ page }) => {
  await page.goto(links.training)
  const height = (selector: string) =>
    page.locator(selector).evaluate((el) => el.getBoundingClientRect().height)
  await expect(page.locator('[data-line="homework"] p')).toBeVisible()
  expect(await height('[data-line="homework"] p')).toBeGreaterThan(await height('[data-line="goal"] p'))
})

test('교육 부분이 없는 알림장에는 교육 구역이 없다', async ({ page }) => {
  await page.goto(links.long)
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('두부의 미용 알림장')
  await expect(page.locator('[data-section="training"]')).toHaveCount(0)
  await expect(page.locator('[data-section="extras"]')).toHaveCount(0)
})

for (const width of [320, 390]) {
  test(`긴 글의 교육 알림장이 옆으로 밀리지 않는다(폭 ${width})`, async ({ page }) => {
    await page.setViewportSize({ width, height: 800 })
    await page.goto(links.trainingLong)
    await expect(page.locator('[data-section="training"]')).toContainText('가'.repeat(50))
    await expect(page.locator('[data-section="extras"]')).toContainText('다'.repeat(50))
    await expect(page.locator('[data-section="extras"]')).toContainText(links.longFieldLabel)
    await expect(page.locator('[data-section="extras"]')).toContainText('라'.repeat(50))
    const { scroll, inner } = await page.evaluate(() => ({
      scroll: document.documentElement.scrollWidth,
      inner: window.innerWidth,
    }))
    expect(inner).toBe(width)
    expect(scroll).toBeLessThanOrEqual(inner)
    await shoot(page, `training-long-${width}`)
  })
}
