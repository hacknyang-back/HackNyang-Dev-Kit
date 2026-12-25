#!/bin/sh
# 발행 문 시험. sh tests/gate_test.sh [셸]   (셸: sh, dash, bash). 임시 폴더에서만 돌고 인터넷을 쓰지 않는다.
S=${1:-sh}
KIT=$(cd "$(dirname "$0")/../kit" && pwd)
T=$(mktemp -d) && trap 'rm -rf "$T"' EXIT
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1 HKC_DIR=; mkdir -p "$HOME"
git config --global user.name t; git config --global user.email t@example.invalid; git config --global init.defaultBranch main
n=0 bad=0
ok() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "  통과 $1"; else bad=$((bad + 1)); echo "  실패 $1 (기대 $2, 나옴 $3)"; sed 's/^/      /' "$T/out"; fi; }
run() { "$@" >"$T/out" 2>&1; echo $?; }
grep() { LC_ALL=C command grep "$@"; }   # 우분투 22.04의 grep 3.7은 UTF-8에서 점(.)이 "한" 같은 글자를 놓친다
has() { grep -q -- "$1" "$T/out" && echo yes || echo no; }

git init -q --bare "$T/remote.git"; git init -q "$T/p"; cd "$T/p" || exit 1
git remote add origin "$T/remote.git"
cp -R "$KIT/." . && echo 'print(1)' >app.py && printf 'exit 0\n' >t.sh
g="$S memory/gate.sh"
git add -A && git commit -qm first && git push -q origin main
ok "기록 폴더가 없어도 시작된다" 0 "$(run $g start)"
ok "  없다고 말한다" yes "$(has '한 장 없음')"
ok "  .gitignore가 없으면 미리 알려 준다" yes "$(has '.gitignore')"
echo '*.log' >.gitignore; git add -A; git commit -qm ignore; run $g start >/dev/null
ok "  있으면 말하지 않는다" no "$(has '.gitignore')"
ok "  문이 달렸다" yes "$([ -x .git/hooks/pre-push ] && echo yes)"
tag() { git tag -f -a "$1" -m "$1" >/dev/null 2>&1; run git push -q origin "$1"; }
ok "세 줄이 없으면 막는다" 1 "$(tag v0.1.0)"
ok "  까닭을 말한다" yes "$(has "'## v0.1.0' 항목이 없다")"
ok "  막힌 태그를 지우는 법을 보여 준다" yes "$(has 'git tag -d v0.1.0')"
ok "  태그가 올라가지 않았다" "" "$(git ls-remote --tags origin)"
ok "브랜치 push는 막지 않는다" 0 "$(run git push -q origin main)"
ok "항목이 없으면 시험도 적지 않는다" 1 "$(run $g test sh t.sh)"
ok "시작한 뒤에는 어느 창에서나 git gate로 부른다" 0 "$(run git gate review)"
ok "  쓰는 법과 볼 곳이 나온다" yes "$(has '저장소 전체를 보안 점검해 줘')"
entry() { # entry 버전 정한것 덴것 다음
  { sed '/^## v/,$d' memory/LOG.md; printf '## %s · 2026-12-26\n- 정한 것: %s\n- 덴 것: %s\n- 다음 제품에게: %s\n- 시험:\n- 점검:\n\n' "$@"; sed -n '/^## v/,$p' memory/LOG.md; } >"$T/log" && cp "$T/log" memory/LOG.md; }
git tag -d v0.1.0 >/dev/null; cp memory/LOG.md "$T/empty"
entry v0.1.0 '가를 골랐다' '' '나를 먼저 본다'; git add -A; git commit -qm log
ok "한 줄이 비면 막는다" 1 "$(tag v0.1.0)"
ok "  어느 줄인지 말한다" yes "$(has "'덴 것' 줄이 비어 있다")"
ok "  시험도 없다고 한 번에 말한다" yes "$(has '시험 기록이 없다')"
ok "  점검도 없다고 한 번에 말한다" yes "$(has '보안 점검 기록이 없다')"
git tag -d v0.1.0 >/dev/null; cp "$T/empty" memory/LOG.md; git commit -qam empty; entry v0.1.0 '가를 골랐다' '없음' '나를 먼저 본다'
run $g check v0.1.0 >/dev/null
ok "항목을 쓰고 커밋하지 않았으면 그렇게 말한다" "yes no" "$(has '항목을 썼지만 아직 커밋하지 않았다') $(has '항목이 없다')"
ok "  태그를 붙이기 전이면 태그 이야기는 하지 않는다" no "$(has 'git tag -d')"
echo 'print(2)' >app.py
ok "커밋하지 않은 코드로는 시험을 적지 않는다" 1 "$(run $g test sh t.sh)"
git add -A; git commit -qm code
printf 'exit 3\n' >t.sh; git commit -qam badtest
ok "시험이 실패하면 그 코드를 돌려준다" 3 "$(run $g test sh t.sh)"
git commit -qam 'log fail'
ok "실패한 시험으로는 막는다" 1 "$(tag v0.1.0)"
ok "  까닭을 말한다" yes "$(has '마지막 시험이 실패했다')"
git tag -d v0.1.0 >/dev/null; printf 'exit 0\n' >t.sh; git commit -qam goodtest
ok "시험이 통과한다" 0 "$(run $g test "$(command -v sh)" t.sh)"
ok "  프로그램의 폴더는 적지 않는다" yes "$(grep -q '^- 시험: 통과 · [0-9a-f]* · sh t.sh · ' memory/LOG.md && echo yes)"
ok "시험을 적고 커밋하지 않았으면 막는다" 1 "$(run $g check v0.1.0)"
ok "  적었지만 커밋하지 않았다고 말한다" yes "$(has "'시험' 줄을 적었지만 아직 커밋하지 않았다")"
ok "  시험이 없다거나 실패했다고 하지 않는다" "no no" "$(has '시험 기록이 없다') $(has '시험이 실패했다')"
git commit -qam 'log ok'
ok "시험만 있고 점검이 없으면 막는다" 1 "$(tag v0.1.0)"
ok "  까닭을 말한다" yes "$(has '보안 점검 기록이 없다')"
ok "  시험은 탓하지 않는다" no "$(has '시험 기록이 없다')"
ok "막힌 태그가 남은 채로 시험을 적으려 하면 멈춘다" 1 "$(run $g test sh t.sh)"
ok "  태그를 지우라고 알려 준다" yes "$(has 'git tag -d v0.1.0')"
git tag -d v0.1.0 >/dev/null; cp memory/LOG.md "$T/before"
ok "범위를 안 적으면 점검을 적지 않는다" 1 "$(run $g review 3 0 눈으로)"
ok "찾은 수가 수가 아니면 적지 않는다" 1 "$(run $g review 전체 셋 0 눈으로)"
ok "남은 수가 빠지면 적지 않는다" 1 "$(run $g review 전체 3 눈으로)"
ok "무엇으로 점검했는지 없으면 적지 않는다" 1 "$(run $g review 전체 3 0)"
ok "까닭 없이는 건너뛰지 못한다" 1 "$(run $g review 건너뜀)"
echo 'print(9)' >app.py
ok "커밋하지 않은 코드로는 점검을 적지 않는다" 1 "$(run $g review 전체 3 0 눈으로)"
git checkout -q app.py
ok "  LOG는 그대로다" yes "$(cmp -s memory/LOG.md "$T/before" && echo yes)"
mkdir __pycache__; echo x >__pycache__/a.pyc
ok "시험이 만든 파일이 있으면 다음 시험을 멈추고 .gitignore를 알려 준다" "1 yes" "$(run $g test sh t.sh) $(has '.gitignore에 적고')"
ok "  내가 고친 파일이면 .gitignore 이야기를 하지 않는다" no "$(rm -r __pycache__; echo 'print(8)' >app.py; run $g test sh t.sh >/dev/null; git checkout -q app.py; has '.gitignore')"
mkdir __pycache__; echo x >__pycache__/a.pyc
ok "  점검 적기는 막지 않는다. 발행할 커밋에는 없는 파일이다" 0 "$(run $g review 바뀐곳 0 0 눈으로)"
rm -r __pycache__
ok "바뀐 곳만 본 점검도 적기는 한다" 0 "$(run $g review 바뀐곳 0 0 눈으로)"
ok "  main에 아직 없는 코드면 잔소리하지 않는다" no "$(has '이미 main에')"
git commit -qam 'log diff only'
ok "전체를 본 적이 없으면 막는다" 1 "$(tag v0.1.0)"
ok "  까닭을 말한다" yes "$(has '전체를 본 적이 없다')"
git tag -d v0.1.0 >/dev/null
ok "점검을 적는다" 0 "$(run $g review 전체 3 1 /security-review 두 번)"
ok "  범위, 커밋, 수, 도구가 남는다" yes "$(grep -q "^- 점검: 전체 · $(git rev-parse --short HEAD) · 찾음 3 · 남음 1 · /security-review 두 번 · 20" memory/LOG.md && echo yes)"
ok "  남은 것은 숨긴 폴더에 적으라고 알린다" yes "$(has 'memory/private')"
run $g review 바뀐곳 4 1 고친 곳만 다시 >/dev/null
ok "같은 버전에서 전체를 봤으면, 고친 곳만 다시 봐도 전체로 남는다" yes "$(grep -q "^- 점검: 전체 · .* · 찾음 4 · 남음 1 · 고친 곳만 다시 · 20" memory/LOG.md && echo yes)"
run $g review 전체 3 1 /security-review 두 번 >/dev/null
ok "  시험 줄은 그대로다" yes "$(grep -q '^- 시험: 통과 · ' memory/LOG.md && echo yes)"
git commit -qam 'log review'
ok "세 줄과 시험과 점검이 있으면 괜찮다" 0 "$(run $g check v0.1.0)"
echo 'print(3)' >app.py; git commit -qam sneaky
ok "시험한 뒤에 코드가 바뀌면 막는다" 1 "$(tag v0.1.0)"
ok "  바뀐 파일을 말한다" yes "$(has '시험한 뒤에 바뀐 파일이 있다.*app.py')"
git tag -d v0.1.0 >/dev/null; run $g test sh t.sh >/dev/null; run $g check v0.1.0 >/dev/null
ok "  다시 시험하고 커밋하지 않았으면 그렇게 말한다" "yes no" "$(has "'시험' 줄을 적었지만") $(has '시험한 뒤에')"
git commit -qam retest
ok "점검한 뒤에 코드가 바뀌면 시험을 다시 해도 막는다" 1 "$(tag v0.1.0)"
ok "  바뀐 파일을 말한다" yes "$(has '점검한 뒤에 바뀐 파일이 있다.*app.py')"
ok "  시험은 탓하지 않는다" no "$(has '시험한 뒤에')"
git tag -d v0.1.0 >/dev/null; git reset -q --hard HEAD~2; echo 글 >README.md; git add -A; git commit -qm docs
printf -- '- 확인하지 않은 것: 192.168.0.7 에서만 봤다\n' >>memory/STATUS.md; git commit -qam leak
ok "집 주소가 보이면 막는다" 1 "$(tag v0.1.0)"
ok "  값은 되풀이하지 않는다" no "$(has '192.168')"
git tag -d v0.1.0 >/dev/null; git revert --no-edit HEAD >/dev/null
for x in '/c/Users/someone/x' 'C:\Users\someone' '/home/someone' 'me@example.com' 'ghp_abcdefghijklmnopqrstuvwxyz' '172.20.1.9'; do
  printf '%s\n' "- 다음: $x" >>memory/STATUS.md; git commit -qam x; ok "  숨길 것: $x" 1 "$(run $g check v0.1.0)"; git reset -q --hard HEAD~1
done
printf '%s\n' '- 다음: 192.0.2.5, 버전 10.0.26300, actions/checkout@v4' >>memory/STATUS.md; git commit -qam x; ok "  괜찮은 글은 막지 않는다" 0 "$(run $g check v0.1.0)"; git reset -q --hard HEAD~1
sed 's/^현황: .*/현황: docs\/NEXT.md (전부터 쓰던 글)/' CLAUDE.md >"$T/c" && cp "$T/c" CLAUDE.md; mkdir -p docs; echo '- 다음: 192.168.0.7' >docs/NEXT.md; git add -A; git commit -qm next
ok "현황 글이 다른 파일이면 그 파일에서 숨길 것을 찾는다" "1 yes" "$(run $g check v0.1.0) $(has 'docs/NEXT.md 에 숨길 것')"
git reset -q --hard HEAD~1
echo 비밀 >memory/private/x; git add -f memory/private/x; git commit -qm priv
ok "숨긴 폴더가 커밋되면 막는다" 1 "$(tag v0.1.0)"
git tag -d v0.1.0 >/dev/null; git rm -q --cached memory/private/x; git commit -qm unpriv
ok "숨긴 폴더를 커밋했다가 지웠어도, 기록에 남아 있으니 막는다" "1 yes" "$(tag v0.1.0) $(has '전에 커밋된 적이 있다')"
git tag -d v0.1.0 >/dev/null; git reset -q --hard HEAD~2
ok "모두 있으면 지나간다 (문서만 바뀐 것은 괜찮다)" 0 "$(tag v0.1.0)"
ok "  기록 폴더가 없는 사람에게 그 이야기를 하지 않는다" no "$(has '기록 폴더')"
ok "  태그가 올라갔다" yes "$(git ls-remote --tags origin | grep -q 'v0.1.0$' && echo yes)"
ok "  기록이 한 줄 남았다" 1 "$(grep -c '통과 | .* v0.1.0 | 한 장 없음 | 막힌 횟수 20 | 점검 전체 · .* 찾음 3 · 남음 1 · ' memory/private/gate.log)"
ok "이미 발행한 항목에는 시험을 덮어쓰지 않는다" 1 "$(run $g test sh t.sh)"
entry v0.2.0 '가를 골랐다' '없음' '다를 먼저 본다'; git add -A; git commit -qm l2; run $g test sh t.sh >/dev/null; git commit -qam l2t
ok "전에 쓴 줄을 베끼면 막는다" 1 "$(tag v0.2.0)"
ok "  까닭을 말한다" yes "$(has "'정한 것' 줄이 전에 쓴 것과 똑같다")"
git tag -d v0.2.0 >/dev/null; git reset -q --hard HEAD~2
entry v0.2.0 '라를 골랐다' '없음' '다를 먼저 본다'; echo 'print(4)' >app.py; git add -A; git commit -qm small; run $g test sh t.sh >/dev/null
ok "까닭을 적으면 점검을 건너뛴다" 0 "$(run $g review 건너뜀 글자 하나만 고쳤다)"
ok "  까닭과, 지난 점검 뒤에 바뀐 파일 수가 남는다" yes "$(grep -q "^- 점검: 건너뜀 · $(git rev-parse --short HEAD) · 글자 하나만 고쳤다 · 지난 점검 뒤 바뀐 파일 1개 · 20" memory/LOG.md && echo yes)"
git commit -qam l2r
ok "  발행도 지나간다" 0 "$(tag v0.2.0)"
ok "  건너뛰었다고 기록에 남는다" 1 "$(grep -c '통과 | .* v0.2.0 | .* | 점검 건너뜀' memory/private/gate.log)"
entry v0.3.0 '마를 골랐다' '없음' '바를 먼저 본다'; echo 글2 >README.md; git add -A; git commit -qm docs3; run $g test sh t.sh >/dev/null
old=$(grep '^- 점검: 건너뜀' memory/LOG.md) awk '/^- 점검:$/ {print ENVIRON["old"]; next} {print}' memory/LOG.md >"$T/log" && cp "$T/log" memory/LOG.md; git commit -qam copied
ok "지난 점검 줄을 베끼면 막는다" 1 "$(tag v0.3.0)"
ok "  까닭을 말한다" yes "$(has "'점검' 줄이 전에 쓴 것과 똑같다")"
git tag -d v0.3.0 >/dev/null; git push -q origin main
h=$(sed -n 's/^- 점검: 전체 · \([0-9a-f]*\) .*/\1/p' memory/LOG.md)
run $g review >/dev/null
ok "어디부터 볼지 알려 준다 (건너뛴 버전이 아니라 마지막으로 점검한 곳부터)" yes "$(has "git diff $h HEAD")"
run $g review 바뀐곳 0 0 /security-review >/dev/null
ok "이미 main에 올린 코드의 '바뀐곳' 점검은 볼 것이 없었을 수 있다고 알린다" yes "$(has '이미 main에')"
ok "  그럴 때 볼 곳을 알려 준다" yes "$(has "git diff $h HEAD")"
git commit -qam l3
ok "전체를 한 번 본 뒤에는 바뀐 곳만 봐도 지나간다" 0 "$(tag v0.3.0)"
h=$(sed -n 's/^- 점검: 바뀐곳 · \([0-9a-f]*\) .*/\1/p' memory/LOG.md); run $g review >/dev/null
ok "새 항목을 쓰기 전이면 방금 발행한 버전의 점검부터라고 알려 준다" yes "$(has "git diff $h HEAD")"
entry v0.4.0 '바를 골랐다' '없음' '사를 먼저 본다'; sed '1,/^- 점검:$/{/^- 점검:$/d;}' memory/LOG.md >"$T/log" && cp "$T/log" memory/LOG.md
ok "점검 줄 자리가 없으면 알려 준다" 1 "$(run $g review 전체 0 0 눈으로)"
ok "  까닭을 말한다" yes "$(has "'- 점검:' 줄이 없다")"
git checkout -q memory/LOG.md
git clone -q "$T/remote.git" "$T/c2"; cd "$T/c2" || exit 1
ok "새로 받은 폴더에서 한 줄로 시작한다" 0 "$(run git -c alias.gate='!sh memory/gate.sh' gate start)"
ok "  문이 달리고 git gate가 된다" "yes 0" "$([ -x .git/hooks/pre-push ] && echo yes) $(run git gate check v0.1.0)"
mkdir -p a/b; ok "  아래 폴더에서도 된다" 0 "$(cd a/b && run git gate check v0.1.0)"
git config alias.gate status; run $g start >/dev/null
ok "  내가 쓰던 git gate는 덮지 않는다" status "$(git config alias.gate)"
ok "점(.)이 아무 글자로 읽히지 않는다" 1 "$(run $g check v0x1.0)"
entry v0.5.0 '사를 골랐다' '없음' '아를 먼저 본다'; git add -A; git commit -qm l5
run $g test env API_KEY=abc123 sh t.sh "두
줄" >/dev/null
ok "시험 명령에 든 비밀 값은 공개 기록에 적지 않는다" "1 0" "$(grep -c '^- 시험: 통과 · .* · env API_KEY=… sh t.sh 두 줄 · 20' memory/LOG.md) $(grep -c abc123 memory/LOG.md)"
run $g review 바뀐곳 0 0 눈 >/dev/null; git commit -qam l5t; echo '# 고친 문' >>memory/gate.sh; git commit -qam gate
ok "시험한 뒤에 문 자체를 고쳐도 막는다" "1 yes" "$(run $g check v0.5.0) $(has '바뀐 파일이 있다.*memory/gate.sh')"
git reset -q --hard origin/main
rm memory/.gitignore; run $g start >/dev/null
ok "숨긴 폴더를 Git이 보고 있으면, 시작할 때 숨긴다" 0 "$(run git check-ignore -q memory/private/x)"
git checkout -q .; mkdir "$T/shared"; rm .git/hooks/pre-push; git config --global core.hooksPath "$T/shared"
ok "모든 저장소가 함께 쓰는 훅 폴더에는 문을 달지 않는다" "0 yes" "$(run $g start) $([ ! -e "$T/shared/pre-push" ] && has '함께 쓰는 훅 폴더')"
git config --global --unset core.hooksPath
printf '#!/bin/sh\nexit 0\n' >.git/hooks/pre-push
ok "남의 pre-push는 덮지 않고 알린다" yes "$(run $g start >/dev/null; has '다른 pre-push')"
mkdir "$T/plain"; cd "$T/plain" || exit 1; cp -R "$KIT/." .
ok "Git 저장소가 아니면 아무것도 하지 않고 알린다" "1 yes yes" "$(run $g start) $(has 'Git 저장소가 아니다') $([ ! -e memory/private ] && echo yes)"
echo "$S: $n개 가운데 실패 $bad개"
[ $bad = 0 ]
