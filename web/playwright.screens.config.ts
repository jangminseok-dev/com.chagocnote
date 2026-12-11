import { defineConfig, devices } from '@playwright/test'

// 보이게 만들기 — 보호자 웹의 화면 여덟을 두 기기로 찍는다(pnpm screens). 비교하지 않고 그림만 남긴다.
// 알림장 링크는 카카오톡 안에서 열리고 아이폰의 카카오톡은 WebKit 으로 그린다 — 그래서 아이폰 크기는 WebKit 이다.
// compose 의 web(next dev)과 개발 스택에 붙는다. 자료는 시연용 매장이다(저장소 루트에서 python3 app/tool/seed_demo_shop.py).
// 로컬에서만 돌린다 — CI 에 넣지 않는다. 그림은 test-results/screens/<기기>/ 에 남는다(gitignore 안).
export default defineConfig({
  testDir: 'tests/screens',
  outputDir: 'test-results/playwright-screens',
  workers: 1, // 두 기기가 같은 보호자 계정을 쓴다 — 차례로 돈다.
  use: { baseURL: 'http://127.0.0.1:3010' },
  projects: [
    { name: 'pixel7', use: { ...devices['Pixel 7'] } },
    { name: 'iphone', use: { ...devices['iPhone 15'] } },
  ],
})
