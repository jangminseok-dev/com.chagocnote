import { CONSENT_PARTS, type ConsentPart, type OpenIntake } from './form'

/** 자주 쓰는 품종 — 고르면 글자를 치지 않는다. 없으면 `직접 적기`. */
export const BREEDS: Record<'dog' | 'cat', string[]> = {
  dog: ['말티즈', '푸들', '포메라니안', '비숑 프리제', '시츄', '요크셔테리어', '치와와', '말티푸', '믹스'],
  cat: ['코리안 숏헤어', '페르시안', '러시안 블루', '브리티시 숏헤어', '랙돌', '믹스'],
}

export type ConditionDraft = { code: string; customLabel: string; note: string }

/** 화면에 적힌 그대로. 글자 칸은 문자열, 고르는 칸은 고르기 전이 빈 문자열이다. */
export type IntakeDraft = {
  guardianName: string
  guardianPhone: string
  petName: string
  species: '' | 'dog' | 'cat'
  breed: string
  sex: '' | 'female' | 'male'
  neutered: '' | 'yes' | 'no'
  birthKind: '' | 'date' | 'year' | 'unknown'
  birthDate: string // YYYY-MM-DD
  birthYear: string
  weight: string
  weightUnknown: boolean
  noConditions: boolean // 없어요
  conditions: ConditionDraft[]
  dislikes: string
  style: string
  extras: Record<number, string> // 질문 ID → 답
  agreed: boolean
  // 끝의 동의서(⑪-C1b) — 동의서가 붙는 답일 때만 묻는다.
  signerName: string
  signature: string | null // 그린 서명의 PNG(base64)
  consentAgreed: boolean
}

export function emptyDraft(): IntakeDraft {
  return {
    guardianName: '', guardianPhone: '', petName: '', species: '', breed: '', sex: '', neutered: '',
    birthKind: '', birthDate: '', birthYear: '', weight: '', weightUnknown: false, noConditions: false,
    conditions: [], dislikes: '', style: '', extras: {}, agreed: false, signerName: '', signature: null, consentAgreed: false,
  }
}

export type Problem = { field: string; message: string }

/** 한 줄 칸의 글 — 앞뒤 공백을 없애고, 붙여넣은 줄바꿈·탭은 빈칸으로 바꾸고, 그 밖의 제어 문자는 걷어 낸다(서버가 받지 않는다). */
function line(value: string): string {
  return value.replace(/\s+/g, ' ').replace(/\p{Cc}/gu, '').trim()
}

// 백엔드 `phone_number.py` 의 규칙과 같다 — 휴대전화, 서울, 지역 번호, 인터넷 전화.
const PHONE = /^(01[016789]\d{7,8}|02\d{7,8}|0[3-6][1-5]\d{7,8}|070\d{8})$/
const OLDEST_BIRTH_YEAR = 1990

/** 숫자만 남긴 번호. 나라 번호(+82)는 0 으로 바꾼다 — 자동 채움이 그렇게 넣는다. 번호의 모양이 아니면 null. */
function phoneDigits(value: string): string | null {
  let digits = value.replace(/\D/g, '')
  if (digits.startsWith('82') && !PHONE.test(digits)) digits = `0${digits.slice(2)}`
  return PHONE.test(digits) ? digits : null
}

/** 보낼 번호 — 적은 그대로 보내되, 나라 번호가 붙어 있으면 0 으로 바꾼 숫자를 보낸다. */
function sentPhone(value: string): string {
  const typed = line(value)
  return PHONE.test(typed.replace(/\D/g, '')) ? typed : (phoneDigits(typed) ?? typed)
}

/** 로컬 날짜의 YYYY-MM-DD — `toISOString` 은 UTC 라 한국의 새벽에는 어제가 된다. */
export function localDay(date: Date): string {
  const pad = (n: number) => String(n).padStart(2, '0')
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
}

function weightOf(value: string): number | null {
  const text = value.trim()
  if (!/^\d{1,3}(\.\d)?$/.test(text)) return null
  const kg = Number(text)
  return kg > 0 ? kg : null
}

const OTHER = 'other'

/** 그날의 나이 — 백엔드 `pet_age.age_years` 와 같다. 생일을 알면 만 나이, 태어난 해만 알면 해의 차이, 모르면 null. */
function ageOn(draft: IntakeDraft, today: Date): number | null {
  if (draft.birthKind === 'date' && /^\d{4}-\d{2}-\d{2}$/.test(draft.birthDate)) {
    const [year, month, day] = draft.birthDate.split('-').map(Number)
    const beforeBirthday = today.getMonth() + 1 < month || (today.getMonth() + 1 === month && today.getDate() < day)
    return today.getFullYear() - year - (beforeBirthday ? 1 : 0)
  }
  if (draft.birthKind === 'year' && /^\d{4}$/.test(draft.birthYear.trim())) return today.getFullYear() - Number(draft.birthYear)
  return null
}

/** 개인정보 안내에 적는 아이의 칸 — 문진표에 나오는 차례다. 이름과 지병(건강 상태)은 늘 묻는다. */
const PET_ITEMS: [string, string][] = [
  ['species', '종류'], ['breed', '품종'], ['sex', '성별'], ['neutered', '중성화 여부'], ['birth', '나이'], ['weight', '몸무게'],
]

/** 개인정보 안내의 "받는 것" 가운데 아이 쪽(미룬 것 482). 이 링크의 켜진 칸 그대로다 — 매장이 끈 칸은 받지 않는다. */
export function petItemsOf(fields: readonly string[]): string {
  const items = ['이름', ...PET_ITEMS.filter(([code]) => fields.includes(code)).map(([, label]) => label), '건강 상태']
  return items.join('·')
}

/**
 * 끝의 동의서에 붙는 토막(⑪-C1b). 빈 목록이면 동의서가 없다 — 백엔드 `intake_consent.consent_parts` 와 같은 규칙이다.
 * 노령(매장의 노령 나이 이상)이거나 지병을 골랐거나 매장이 `모든 아이에게` 를 켰을 때. 나이 칸을 껐거나 모르면 노령이 아니다.
 */
export function consentPartsOf(form: OpenIntake, draft: IntakeDraft, today: Date = new Date()): ConsentPart[] {
  const age = form.fields.includes('birth') ? ageOn(draft, today) : null
  const senior = age !== null && age >= form.consent.senior_age
  const condition = !draft.noConditions && draft.conditions.length > 0
  if (!(form.consent.all || senior || condition)) return []
  return CONSENT_PARTS.filter((part) => part === 'basic' || (part === 'senior' && senior) || (part === 'condition' && condition))
}

/**
 * 처음 걸리는 칸 하나(화면의 위에서부터). 없으면 null — 있으면 보내지 않고 그 칸을 짚는다.
 * 백엔드의 규칙과 같다: 켜진 칸은 필수, 끈 칸은 보지 않는다, 다시 받기(update)는 전부 선택.
 */
export function problemOf(form: OpenIntake, draft: IntakeDraft, today: Date = new Date()): Problem | null {
  const required = form.mode !== 'update'
  const shown = (code: string) => form.fields.includes(code)
  const need = (field: string, message: string): Problem => ({ field, message })

  if (form.guardian_needed) {
    if (line(draft.guardianName) === '') return need('guardianName', '보호자 이름을 적어 주세요')
    if (line(draft.guardianPhone) === '') return need('guardianPhone', '전화번호를 적어 주세요')
    if (phoneDigits(draft.guardianPhone) === null) return need('guardianPhone', '전화번호를 다시 확인해 주세요')
  }
  if (required && line(draft.petName) === '') return need('petName', '아이 이름을 적어 주세요')
  if (required && shown('species') && draft.species === '') return need('species', '강아지인지 고양이인지 골라 주세요')
  if (required && shown('breed') && line(draft.breed) === '') return need('breed', '품종을 고르거나 적어 주세요')
  if (required && shown('sex') && draft.sex === '') return need('sex', '성별을 골라 주세요')
  if (required && shown('neutered') && draft.neutered === '') return need('neutered', '중성화했는지 골라 주세요')
  if (shown('birth')) {
    if (required && draft.birthKind === '') return need('birth', '생일을 고르거나 몰라요를 골라 주세요')
    if (draft.birthKind === 'date') {
      if (draft.birthDate === '') return need('birth', '생일을 골라 주세요')
      // 서버의 범위와 같다 — 앞날과 치다 만 연도(0020-…)를 여기서 짚는다.
      if (!/^\d{4}-\d{2}-\d{2}$/.test(draft.birthDate) || draft.birthDate < `${OLDEST_BIRTH_YEAR}-01-01` || draft.birthDate > localDay(today)) {
        return need('birth', '생일을 다시 확인해 주세요')
      }
    }
    if (draft.birthKind === 'year') {
      if (!/^\d{4}$/.test(draft.birthYear.trim())) return need('birth', '태어난 해를 골라 주세요')
      const year = Number(draft.birthYear)
      if (year < OLDEST_BIRTH_YEAR || year > today.getFullYear()) return need('birth', '태어난 해를 다시 확인해 주세요')
    }
  }
  if (shown('weight') && !draft.weightUnknown) {
    if (draft.weight.trim() === '') {
      if (required) return need('weight', '몸무게를 적거나 모르겠어요를 골라 주세요')
    } else if (weightOf(draft.weight) === null) {
      return need('weight', '몸무게를 3.2처럼 숫자로 적어 주세요')
    }
  }
  const picked = draft.conditions.length > 0
  if (required && !draft.noConditions && !picked) return need('conditions', '지병을 고르거나 없어요를 골라 주세요')
  if (picked && draft.conditions.some((c) => c.code === OTHER && line(c.customLabel) === '')) {
    return need('conditions', '기타 지병의 이름을 적어 주세요')
  }
  if (required) {
    for (const question of form.questions) {
      if (question.required && line(draft.extras[question.question_id] ?? '') === '') {
        return need(`extra-${question.question_id}`, '꼭 답해야 하는 질문이 남아 있어요')
      }
    }
  }
  if (consentPartsOf(form, draft, today).length > 0) {
    if (line(draft.signerName) === '') return need('signerName', '서명하는 분의 이름을 적어 주세요')
    if (draft.signature === null) return need('signature', '서명해 주세요')
    if (!draft.consentAgreed) return need('consentAgreed', '미용 동의서에 동의해 주세요')
  }
  if (!draft.agreed) return need('agreed', '개인정보 수집·이용 안내에 동의해 주세요')
  return null
}

type Json = Record<string, unknown>

/** 보낼 본문. 끈 칸은 싣지 않고, 빈 글은 null 이다. 다시 받기는 적은 것만 싣는다. 동의서가 붙으면 서명을 함께 싣는다. */
export function bodyOf(form: OpenIntake, draft: IntakeDraft, done: boolean, today: Date = new Date()): { guardian: Json | null; pet: Json; extras: Json[]; privacy_agreed: boolean; done: boolean; consent?: Json } {
  const update = form.mode === 'update'
  const shown = (code: string) => form.fields.includes(code)
  const text = (value: string) => (line(value) === '' ? null : line(value))
  const pet: Json = {}
  /** 다시 받기는 적은 칸만 싣는다 — 나머지는 "바뀌지 않음"이다. */
  const put = (key: string, value: unknown, written: boolean) => {
    if (!update || written) pet[key] = value
  }

  put('name', text(draft.petName), line(draft.petName) !== '')
  if (shown('species')) put('species', draft.species === '' ? null : draft.species, draft.species !== '')
  if (shown('breed')) put('breed', text(draft.breed), line(draft.breed) !== '')
  if (shown('sex')) put('sex', draft.sex === '' ? null : draft.sex, draft.sex !== '')
  if (shown('neutered')) put('neutered', draft.neutered === '' ? null : draft.neutered === 'yes', draft.neutered !== '')
  if (shown('birth') && (!update || draft.birthKind !== '')) {
    pet.birth_date = draft.birthKind === 'date' ? draft.birthDate : null
    pet.birth_year = draft.birthKind === 'year' ? Number(draft.birthYear) : null
    pet.birth_unknown = draft.birthKind === 'unknown'
  }
  if (shown('weight') && (!update || draft.weightUnknown || draft.weight.trim() !== '')) {
    pet.weight_kg = draft.weightUnknown ? null : weightOf(draft.weight)
    if (!update || draft.weightUnknown) pet.weight_unknown = draft.weightUnknown
  }
  const picked = draft.conditions.length > 0
  if (!update || draft.noConditions || picked) {
    pet.no_known_conditions = !picked
    pet.conditions = draft.conditions.map((c) => ({
      type_code: c.code,
      custom_label: c.code === OTHER ? text(c.customLabel) : null,
      note: text(c.note),
    }))
  }
  if (shown('dislikes')) put('dislikes', text(draft.dislikes), line(draft.dislikes) !== '')
  if (shown('style')) put('style', text(draft.style), line(draft.style) !== '')

  const parts = consentPartsOf(form, draft, today)
  return {
    ...(parts.length > 0
      ? { consent: { digest: form.consent.digest, parts, signer_name: line(draft.signerName), signature_png: draft.signature } }
      : {}),
    guardian: form.guardian_needed
      ? { name: line(draft.guardianName), phone: sentPhone(draft.guardianPhone) }
      : null,
    pet,
    extras: form.questions
      .map((question) => ({ question_id: question.question_id, body: line(draft.extras[question.question_id] ?? '') }))
      .filter((extra) => extra.body !== ''),
    privacy_agreed: draft.agreed,
    done,
  }
}
