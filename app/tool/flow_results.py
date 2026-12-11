# -*- coding: utf-8 -*-
"""run_flows.sh 가 부른다 — 결과 표(integration_test/flow_results.md)의 한 줄을 고쳐 쓴다.

    python3 flow_results.py <표 파일> <흐름> <상태> <통과한 확인 수> <걸린 초> <커밋> <비고>

통과하지 못한 실행은 `마지막 통과`·`커밋`·`걸린 시간`을 건드리지 않는다(마지막으로 통과한 때가 남는다).
"""
import datetime
import io
import sys

HEAD = u"""# 시뮬레이터 흐름 결과

`tool/run_flows.sh` 가 고쳐 쓰는 파일이다. 손으로 고치지 않는다(비고를 남기려면 스크립트의 표에 적는다).
실행법과 통과의 뜻은 그 스크립트의 머리에 있다. `커밋`의 `+고침`은 커밋하지 않은 변경이 있는 채로 돌렸다는 뜻이다.

| 흐름 | iOS | 확인 | 마지막 통과 | 커밋 | 걸린 시간 | 마지막 실행 | 안드로이드 | 비고 |
|---|---|---|---|---|---|---|---|---|
"""
COLS = 9


def main():
    path, name, status, steps, seconds, commit, note = sys.argv[1:8]
    rows = {}
    try:
        for line in io.open(path, encoding="utf-8"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) == COLS and cells[0] not in (u"흐름", "---"):
                rows[cells[0]] = cells
    except IOError:
        pass
    today = datetime.date.today().isoformat()
    row = rows.get(name, [name, "", "", "", "", "", "", u"돌리지 않음", ""])
    row[1] = status
    row[8] = note.replace("|", "/")
    if status == u"통과":
        took = int(seconds)
        row[2], row[3], row[4] = steps, today, commit
        row[5] = u"%d분 %02d초" % (took // 60, took % 60)
    if status in (u"통과", u"실패"):
        row[6] = today
    rows[name] = row
    with io.open(path, "w", encoding="utf-8") as out:
        out.write(HEAD)
        for key in sorted(rows):
            out.write(u"| " + u" | ".join(rows[key]) + u" |\n")


main()
