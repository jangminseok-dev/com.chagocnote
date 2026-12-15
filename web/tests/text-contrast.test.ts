import { readdirSync, readFileSync } from 'node:fs'

import { describe, expect, test } from 'vitest'

// 작은 글자의 권고 기준(WCAG 2.x AA) — 글자와 바탕의 대비 4.5:1. 앱의 text_contrast_test 와 같은 기준이다.
const MINIMUM = 4.5

const globals = readFileSync('app/globals.css', 'utf8')
const sheets = [
  ['app/globals.css', globals] as const,
  ...readdirSync('components').filter((name) => name.endsWith('.css'))
    .map((name) => [`components/${name}`, readFileSync(`components/${name}`, 'utf8')] as const),
]

/** `:root` 의 색 변수. */
function variable(name: string): string {
  const found = new RegExp(`--${name}:\\s*(#[0-9a-fA-F]{6})`).exec(globals)
  if (!found) throw new Error(`--${name} 이 없다`)
  return found[1]
}

/** 글자가 놓이는 바탕 — 화면 바탕(위에서 아래로 옅어지는 회색 셋)과 흰 카드·입력 칸. */
const backgrounds = [...new Set([...(/html\s*\{[^}]*background:[^;]*;/.exec(globals)?.[0].match(/#[0-9a-fA-F]{6}/g) ?? []), '#ffffff'])]

function luminance(hex: string): number {
  const [r, g, b] = [1, 3, 5].map((at) => {
    const c = parseInt(hex.slice(at, at + 2), 16) / 255
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4
  })
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
}

function contrast(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x)
  return (hi + 0.05) / (lo + 0.05)
}

const full = (hex: string) => (hex.length === 4 ? `#${[...hex.slice(1)].map((c) => c + c).join('')}` : hex).toLowerCase()

/** 읽어야 하는 글자의 색 — 바탕 위에서 기준을 넘어야 한다. */
const readable: Record<string, string> = {
  'var(--ink)': variable('ink'),
  'var(--mute)': variable('mute'),
  '#666': '#666666',
  '#555': '#555555',
}

/** 바탕 위의 대비를 보지 않는 색과 그 까닭. 선택자가 이 조건에 맞을 때만 쓸 수 있다. */
const exempt: Record<string, { why: string; allowed: (selector: string) => boolean }> = {
  '#fff': { why: '잉크색·사진 위의 흰 글자', allowed: () => true },
  inherit: { why: '부모의 색을 따른다', allowed: () => true },
  'var(--faint)': { why: '화면 머리의 큰 장식 글자(영문 세리프)', allowed: (selector) => selector.includes('.mark') },
  '#999': { why: '꺼진 입력 칸', allowed: (selector) => selector.includes(':disabled') },
}

/** 스타일 파일의 `color:` 선언 전부 — [파일, 선택자, 값]. */
function textColors(): [string, string, string][] {
  const found: [string, string, string][] = []
  for (const [file, css] of sheets) {
    for (const block of css.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
      for (const declaration of block[2].split(';')) {
        const [property, ...value] = declaration.split(':')
        if (property.trim() === 'color') found.push([file, block[1].trim().replace(/\s+/g, ' '), value.join(':').trim()])
      }
    }
  }
  return found
}

describe('웹의 글자 색', () => {
  test('바탕은 화면 바탕의 회색 셋과 흰색이다', () => {
    expect(backgrounds.map(full)).toEqual(['#f5f5f5', '#efefef', '#ececec', '#ffffff'])
  })

  test('읽어야 하는 글자의 색은 바탕 넷 위에서 모두 4.5:1 을 넘는다', () => {
    for (const [name, color] of Object.entries(readable)) {
      for (const background of backgrounds) {
        expect(contrast(full(color), full(background)), `${name} 이 ${background} 위에서 기준에 못 미친다`).toBeGreaterThanOrEqual(MINIMUM)
      }
    }
  })

  test('스타일 파일의 글자 색은 읽어야 하는 색이거나, 까닭이 적힌 예외다', () => {
    const colors = textColors()
    expect(colors.length).toBeGreaterThan(50)
    for (const [file, selector, value] of colors) {
      if (value in readable) continue
      expect(Object.keys(exempt), `${file} 의 ${selector} — 글자 색 ${value} 는 기준을 보지 않은 색이다`).toContain(value)
      expect(exempt[value].allowed(selector), `${file} 의 ${selector} — ${value} 는 "${exempt[value].why}"에만 쓴다`).toBe(true)
    }
  })

  test('보조 글자의 회색은 기준을 넘는 가장 밝은 값이다 — 한 단계 밝히면 가장 어두운 바탕에서 못 미친다', () => {
    const step = (parseInt(variable('mute').slice(1, 3), 16) + 1).toString(16).padStart(2, '0')
    expect(contrast(`#${step}${step}${step}`, '#ececec')).toBeLessThan(MINIMUM)
  })
})
