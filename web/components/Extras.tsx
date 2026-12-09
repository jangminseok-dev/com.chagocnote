import styles from './ReportView.module.css'

/** 짝 줄 — 이름 왼쪽·값 오른쪽. 이름이 겹칠 수 있어 key 는 순서다. */
export function Pairs({ rows }: { rows: { label: string; value: string }[] }) {
  return (
    <ul className={styles.pairs}>
      {rows.map((row, index) => (
        <li key={index}>
          <span>{row.label}</span>
          <span>{row.value}</span>
        </li>
      ))}
    </ul>
  )
}

/** 미용 부분의 매장 칸. 제목이 없고, 빈 배열이면 구역도 없다. */
export function Extras({ extras }: { extras: { label: string; value: string }[] }) {
  if (extras.length === 0) return null
  return (
    <section data-section="extras" className={styles.extras}>
      <div className={styles.card}>
        <Pairs rows={extras} />
      </div>
    </section>
  )
}
