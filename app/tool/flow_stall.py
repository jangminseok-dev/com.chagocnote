# -*- coding: utf-8 -*-
"""run_flows.sh 가 부른다 — 시간 제한에 걸린 흐름이 어느 단계에서 멈췄는지 한 줄로 말한다.

    python3 flow_stall.py <drive.log>

단계는 차례로 돈다. 로그의 `STEP <번호> 시작 — <이름>` 가운데 마지막 것이 멈춘 단계이고, 그 뒤에
`STEP <번호> 통과`·`STEP <번호> 실패:` 가 찍혔으면 그 단계는 끝났고 다음 단계가 시작되기 전에 멈춘 것이다.
적는 것은 단계의 번호와 이름(테스트 코드에 적힌 글), 그 단계에서 찍힌 NOTE 의 수뿐이다 —
NOTE 와 실패 문구에는 화면의 글·주소가 들 수 있어 옮기지 않는다.
"""
import io
import re
import sys

START = re.compile(u"flutter: STEP (\\S+) 시작(?: — (.*))?")
END = re.compile(u"flutter: STEP (\\S+) (?:통과|실패:)")


def stalled(lines):
    step, title, ended, notes = None, u"", False, 0
    for line in lines:
        line = line.rstrip(u"\r\n")
        started = START.search(line)
        if started:
            step, title, ended, notes = started.group(1), (started.group(2) or u"").strip(), False, 0
        elif step is not None and not ended:
            finished = END.search(line)
            if finished and finished.group(1) == step:
                ended = True
            elif u"flutter: NOTE " in line:
                notes += 1
    if step is None:
        return u"첫 단계가 시작되기 전에 멈췄다(빌드·설치·앱 켜기)"
    name = u"%s 단계(%s)" % (step, title) if title else u"%s 단계" % step
    if ended:
        return u"%s가 끝난 뒤 다음 단계가 시작되기 전에 멈췄다" % name
    return u"%s에서 멈췄다(그 단계의 NOTE %d줄 뒤)" % (name, notes)


def main():
    try:
        with io.open(sys.argv[1], encoding="utf-8", errors="replace") as log:
            print(stalled(log))
    except IOError:
        print(u"로그가 없다")


main()
