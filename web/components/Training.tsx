import type { Training as TrainingData } from '../lib/report'
import { Pairs } from './Extras'
import styles from './ReportView.module.css'

function Stack({ line, label, text }: { line: string; label: string; text: string }) {
  return (
    <div data-line={line} className={styles.stack}>
      <span>{label}</span>
      <p>{text}</p>
    </div>
  )
}

/** 교육 부분. 온 줄만 그리고, 줄이 하나도 없으면 구역도 없다. 이름은 매장이 바꾼 것을 그대로 쓴다. */
export function Training({ training }: { training: TrainingData }) {
  const { program, goal, activities, tension, reactions, stopped, homework, extras } = training
  const hasActivities = activities !== undefined && activities.items.length > 0
  const hasReactions = reactions !== undefined && reactions.items.length > 0
  const hasExtras = extras !== undefined && extras.length > 0
  if (!program && !goal && !hasActivities && !tension && !hasReactions && !stopped && !homework && !hasExtras) return null
  return (
    <section data-section="training">
      <div className={styles.label}>
        <i className={styles.serif}>Training</i>
        <span>오늘의 교육</span>
      </div>
      <div className={`${styles.card} ${styles.training}`}>
        {program && (
          <p data-line="program" className={styles.program}>
            {program}
          </p>
        )}
        {goal && <Stack line="goal" label={goal.label} text={goal.text} />}
        {hasActivities && <Stack line="activities" label={activities.label} text={activities.items.join(' · ')} />}
        {tension && (
          <div data-line="tension">
            <Pairs rows={[{ label: tension.label, value: `${tension.level} ${tension.name}` }]} />
          </div>
        )}
        {hasReactions && (
          <div data-line="reactions" className={styles.stack}>
            <span>{reactions.label}</span>
            <Pairs rows={reactions.items.map((item) => ({ label: item.label, value: `${item.level} ${item.name}` }))} />
          </div>
        )}
        {stopped && <Stack line="stopped" label={stopped.label} text={stopped.text} />}
        {homework && <Stack line="homework" label={homework.label} text={homework.text} />}
        {hasExtras && (
          <div data-line="extras">
            <Pairs rows={extras} />
          </div>
        )}
      </div>
    </section>
  )
}
