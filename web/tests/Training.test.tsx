import { render } from '@testing-library/react'
import { expect, test } from 'vitest'

import { Extras } from '../components/Extras'
import { Training } from '../components/Training'
import { makeTraining } from './report-fixture'

const INJECTION = '<img src=x onerror=alert(1)>'

function lines(container: HTMLElement) {
  return [...container.querySelectorAll('[data-line]')].map((el) => el.getAttribute('data-line'))
}
function line(container: HTMLElement, name: string) {
  return container.querySelector<HTMLElement>(`[data-line="${name}"]`)
}

test('교육 부분은 제목과 여덟 줄을 순서대로 그린다', () => {
  const { container } = render(<Training training={makeTraining()} />)

  const section = container.querySelector('[data-section="training"]')
  expect(section).toHaveTextContent('Training')
  expect(section).toHaveTextContent('오늘의 교육')
  expect(lines(container)).toEqual(['program', 'goal', 'activities', 'tension', 'reactions', 'stopped', 'homework', 'extras'])
  expect(line(container, 'program')).toHaveTextContent('입질 없는 미용 · 4회차')
  expect(line(container, 'goal')).toHaveTextContent('오늘의 목표')
  expect(line(container, 'goal')).toHaveTextContent('드라이 30초 버티기')
  expect(line(container, 'activities')).toHaveTextContent('오늘 한 교육')
  expect(line(container, 'activities')).toHaveTextContent('매트, 욕조, 놀이')
  expect(line(container, 'tension')).toHaveTextContent('긴장 정도')
  expect(line(container, 'tension')).toHaveTextContent('2 긴장')
  for (const text of ['상황별 긴장 정도', '목욕', '3 많이 긴장', '드라이', '2 긴장']) {
    expect(line(container, 'reactions')).toHaveTextContent(text)
  }
  expect(line(container, 'stopped')).toHaveTextContent('멈춤')
  expect(line(container, 'stopped')).toHaveTextContent('아이가 싫어해서 멈췄어요')
  for (const text of ['집에서 해 볼 것', '저녁마다 발 만지기 연습', '간식은 작게 잘라 주세요']) {
    expect(line(container, 'homework')).toHaveTextContent(text)
  }
  expect(line(container, 'extras')).toHaveTextContent('쉬는 시간')
  expect(line(container, 'extras')).toHaveTextContent('10분')
})

test('온 줄만 그린다 — 기본 설정의 네 줄', () => {
  const { program, goal, activities, homework } = makeTraining()
  const { container } = render(<Training training={{ program, goal, activities, homework }} />)

  expect(lines(container)).toEqual(['program', 'goal', 'activities', 'homework'])
})

test('프로그램에 잇지 않은 교육 부분에는 프로그램 줄이 없다', () => {
  const { container } = render(<Training training={makeTraining({ program: undefined })} />)

  expect(line(container, 'program')).toBeNull()
})

test('줄이 하나도 없으면 구역이 없다', () => {
  const { container } = render(<Training training={{}} />)

  expect(container).toBeEmptyDOMElement()
})

test('빈 목록의 줄은 없다', () => {
  const { goal } = makeTraining()
  const { container } = render(
    <Training
      training={{
        activities: { label: '오늘 한 교육', items: [] },
        reactions: { label: '상황별 긴장 정도', items: [] },
        extras: [],
        goal,
      }}
    />,
  )

  expect(lines(container)).toEqual(['goal'])
})

test('매장이 바꾼 이름을 그대로 쓴다', () => {
  const { container } = render(<Training training={{ tension: { label: 'FAS', level: 0, name: '편안함' } }} />)

  expect(line(container, 'tension')).toHaveTextContent('FAS')
  expect(line(container, 'tension')).toHaveTextContent('0 편안함')
})

test('매장이 적은 글의 꺾쇠는 글자로 보인다', () => {
  const base = makeTraining()
  const { container } = render(
    <Training
      training={{
        ...base,
        goal: { label: '오늘의 목표', text: INJECTION },
        homework: { label: '집에서 해 볼 것', text: INJECTION },
        extras: [{ label: '쉬는 시간', value: INJECTION }],
        reactions: { label: '상황별 긴장 정도', items: [{ label: INJECTION, level: 1, name: '약간' }] },
      }}
    />,
  )

  expect(container.querySelector('img')).toBeNull()
  expect(line(container, 'goal')).toHaveTextContent(INJECTION)
  expect(line(container, 'homework')).toHaveTextContent(INJECTION)
  expect(line(container, 'extras')).toHaveTextContent(INJECTION)
  expect(line(container, 'reactions')).toHaveTextContent(INJECTION)
})

test('집에서 해 볼 것은 줄바꿈을 살린다', () => {
  const { container } = render(<Training training={makeTraining()} />)

  const text = line(container, 'homework')!.querySelector('p')!
  expect(text.textContent).toBe('저녁마다 발 만지기 연습\n간식은 작게 잘라 주세요')
})

test('미용 부분의 매장 칸은 이름과 값을 한 줄씩 그린다', () => {
  const { container } = render(
    <Extras
      extras={[
        { label: '쓴 샴푸', value: '저자극' },
        { label: '발톱', value: '예' },
      ]}
    />,
  )

  const section = container.querySelector('[data-section="extras"]')!
  expect(section.querySelectorAll('li')).toHaveLength(2)
  for (const text of ['쓴 샴푸', '저자극', '발톱', '예']) expect(section).toHaveTextContent(text)
  expect(section.querySelector('i')).toBeNull()
})

test('매장 칸이 없으면 구역이 없다', () => {
  const { container } = render(<Extras extras={[]} />)

  expect(container).toBeEmptyDOMElement()
})

test('교육 카드의 직계 자식이 곧 줄들이다 — 줄 사이 선을 카드의 규칙 하나로 긋기 위해', () => {
  const { container } = render(<Training training={makeTraining()} />)

  const card = container.querySelector('[data-section="training"]')!.children[1]
  expect([...card.children].map((el) => el.getAttribute('data-line'))).toEqual(lines(container))
})

test('목록 칸이 null 로 와도 던지지 않고 그 줄만 없다', () => {
  const { goal } = makeTraining()
  const broken = { goal, activities: null, reactions: null, extras: null } as unknown as Parameters<typeof Training>[0]['training']
  const { container } = render(<Training training={broken} />)

  expect(lines(container)).toEqual(['goal'])
})
