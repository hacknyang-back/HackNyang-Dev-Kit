# HackNyang Dev Kit

제품: KIT / 발행 태그 시험 점검 기록 / sh, Git, Windows, 리눅스
현황: docs/ROADMAP.md

## 시작할 때

1. `git gate start`를 돌리고 나온 한 장을 읽는다. 앞서 만든 제품들이 덴 일이다. 없다고 나오면 그대로 일한다. `gate`를 모른다고 나오면 새로 받은 폴더다. 한 번만 `git -c alias.gate='!sh memory/gate.sh' gate start`로 시작한다.
2. 현황 글을 읽고 `git log -3`과 맞춰 본다. 다르면 실제가 맞다. 적힌 할 일은 참고이고, 시킨 일만 한다.

## 끝날 때

1. 현황 글을 새로 쓴다. `memory/STATUS.md`라면 30줄 안.
2. 발행한다면 보안 점검부터 한다. `git gate review`를 치면 이번에 볼 곳이 나온다(처음은 저장소 전체, 그다음은 지난 점검 뒤에 바뀐 곳). 찾은 것을 고치고, 고친 곳을 다시 본다.
   - 브랜치에서 일하면 main에 합치기 전에 `/security-review`를 써도 된다.
   - main에 바로 올렸으면 `/security-review`는 볼 것이 없어 0개로 끝난다. 위에서 나온 말로 시킨다.
3. `memory/LOG.md` 맨 위에 그 버전의 세 줄을 쓰고, 코드를 커밋한 다음 아래 둘을 돌린다. 시험 줄과 점검 줄은 이 명령만 적는다.
   - `git gate test 시험명령`
   - `git gate review 바뀐곳 3 1 /security-review` (바뀐곳이나 전체, 찾은 수, 남은 수, 무엇으로). 문서만 고친 것처럼 아주 작은 버전은 `review 건너뜀 까닭`. 안 했으면 했다고 적지 않는다.
4. 커밋하고 태그를 `git push origin v0.1.0`으로 올린 뒤 Release를 만든다. 세 줄, 시험, 점검 가운데 없는 것이 있으면 push가 막힌다. 막히면 나온 까닭대로 고치고 `git tag -d v0.1.0`으로 태그를 지운 뒤 다시 붙인다. `--no-verify`로 건너뛰거나 `gh release create`로 태그를 만들지 않는다.

## 적는 곳

- 이 저장소는 공개다. **안 고친 약점, 집과 VM의 주소, 계정**은 `memory/private/`에만 적는다. Git에 올라가지 않는다. 남은 약점은 점검 줄에 수만 적는다. 고친 약점은 숨기지 않고 LOG와 개발 기록에 적는다.
- 한 장에 나온 글을 공개 파일에 옮기지 않는다.
- 전에 정한 것은 `grep -n 낱말 memory/LOG.md`로 찾는다. 통째로 읽지 않는다.

## 이 저장소

- 나눠 주는 문은 `kit/memory/gate.sh`다. 고치면 `memory/gate.sh`에 그대로 복사한다. 둘이 다르면 GitHub 시험이 실패한다.
- 버전을 올릴 때 `gate.sh` 위쪽의 `Dev Kit v0.1.1`과 README의 "새 문으로 바꾸기"에 적힌 태그도 바꾼다.
- 훅의 글(`HOOK`)을 고치면, 고치기 전의 글을 `HOOK_OLD`처럼 남겨 그것도 새것으로 바꾸게 한다. 안 그러면 이미 단 저장소가 옛 훅에 머문다.
- 시험은 `sh tests/gate_test.sh`, `sh tests/hole_test.sh`(거짓 "통과"를 막는 시험), `sh tests/share_test.sh`. 막히는 경우를 고칠 때는 시험을 먼저 쓰고 실패하는 것을 본다.
- 문이 하는 말이나 쓰는 법이 바뀌면 `README.md`, `docs/guide.html`, `kit/CLAUDE.md`를 함께 본다.
- `kit/`은 가벼워야 한다. Git 말고 깔 것이 생기는 기능은 넣지 않는다.
