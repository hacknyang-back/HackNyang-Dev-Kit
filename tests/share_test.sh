#!/bin/sh
# 두 컴퓨터가 같은 기록을 읽는지 보는 시험. sh tests/share_test.sh [셸]
# 진짜 저장소를 건드릴 길이 없게 한다:
#   - 모든 일은 새로 만든 임시 폴더($T) 안의 절대 경로로만 한다. 경우마다 새 컴퓨터를 만들고, 되돌리지 않는다.
#   - Git 설정은 임시 파일 하나만 쓴다. 이 컴퓨터의 설정은 읽지도 고치지도 않는다.
#   - GIT_ALLOW_PROTOCOL로 임시 폴더와 흉내 프로그램만 허락한다. 진짜 https 주소는 Git이 거절한다.
S=${1:-sh}
KIT=$(cd "$(dirname "$0")/../kit" && pwd) || exit 1
T=$(mktemp -d) && [ -d "$T" ] || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/home" "$T/bin" || exit 1
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file:ask:slow GATE_WAIT=5
C="git config --file $T/gitconfig"
$C user.name t; $C user.email t@example.invalid; $C init.defaultBranch main

n=0 bad=0
ok() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "  통과 $1"; else bad=$((bad + 1)); echo "  실패 $1 (기대 $2, 나옴 $3)"; sed 's/^/      /' "$T/out"; fi; }
run() { "$@" >"$T/out" 2>&1; echo $?; }
grep() { LC_ALL=C command grep "$@"; }
has() { grep -q -- "$1" "$T/out" && echo yes || echo no; }

# 흉내 프로그램: 기록 쪽 파이썬, 로그인 없이 물어본 답, 대답하지 않는 서버
cat >"$T/bin/python3" <<'P'
#!/bin/sh
case "$*" in
  -c*) exit 0 ;;
  *'map card'*) echo '# 한 장'; cat knowledge/records/lessons/*.md 2>/dev/null; exit 0 ;;
  *' fill '*) shift 3; x=$(sed -n 's/^- 다음 제품에게: /- /p' "$3/memory/LOG.md" | head -n 1); f=knowledge/records/lessons/$1.md   # 진짜처럼, 이미 옮긴 것은 건너뛴다
    grep -qxF -- "$x" "$f" 2>/dev/null || echo "$x" >>"$f" ;;
esac
P
printf '#!/bin/sh\ncat "%s/answer" >&2\nexit 128\n' "$T" >"$T/bin/git-remote-ask"
printf '#!/bin/sh\nexec sleep 60\n' >"$T/bin/git-remote-slow"
chmod +x "$T/bin/"* && export PATH="$T/bin:$PATH"

# 가짜 GitHub: https://github.com/x/hkc.git 은 임시 폴더로, .git 없는 주소(로그인 없이 묻는 주소)는 흉내 프로그램으로 간다
U=https://github.com/x/hkc
to() { # to 받고올리는곳 로그인없이묻는곳
  $C --remove-section "url.$was1" 2>/dev/null; $C --remove-section "url.$was2" 2>/dev/null
  was1=$1 was2=$2
  $C --add "url.$1.insteadOf" "$U.git"; $C --add "url.$2.insteadOf" "$U"; }
private="fatal: could not read Username for 'https://github.com': terminal prompts disabled"
normal() { echo "$private" >"$T/answer"; to "$T/hub.git" ask::x; }

git init -q --bare "$T/hub.git" && git init -q "$T/other" && mkdir -p "$T/other/hkcore" "$T/other/knowledge/records/lessons" || exit 1
: >"$T/other/hkcore/kmap.py"; echo '# 기록' >"$T/other/knowledge/gate-log.md"; echo '# 교훈' >"$T/other/knowledge/records/lessons/README.md"
git -C "$T/other" remote add origin "$T/hub.git"; git -C "$T/other" add -A; git -C "$T/other" commit -qm first; git -C "$T/other" push -q origin main
hub() { git -C "$T/hub.git" rev-parse main; }
there() { git -C "$T/hub.git" log --format=%s main | grep -cxF -- "$1"; }   # GitHub에 그 커밋이 몇 개 있나
other() { # 다른 사람이 다른 곳에서 올린 것
  git -C "$T/other" pull -q origin main; echo "$1" >>"$T/other/knowledge/memo.md"; git -C "$T/other" add -A; git -C "$T/other" commit -qm "$1"; git -C "$T/other" push -q origin main; }

g="$S memory/gate.sh"
computer() { # computer 코드: 기록 폴더(H)와 제품 폴더(P)가 있는 새 컴퓨터. 제품 폴더로 들어간다
  H="$T/$1/hkc" P="$T/$1/p"; mkdir -p "$T/$1" || exit 1
  git clone -q "$U.git" "$H" && git init -q --bare "$T/$1/p.git" && git init -q "$P" && cp -R "$KIT/." "$P" && cd "$P" || exit 1
  export HKC_DIR="$H"
  git remote add origin "$T/$1/p.git"
  sed "s/^제품: .*/제품: $1 \/ 가 \/ 나/" "$KIT/CLAUDE.md" >"$P/CLAUDE.md"; echo 1 >"$P/app"; git add -A; git commit -qm first
  $g start >/dev/null 2>&1; }   # 문을 단다
head_() { git -C "$H" rev-parse HEAD; }
release() { # release 버전 다음제품에게
  { sed '/^## v/,$d' memory/LOG.md; printf '## %s · 2026-12-26\n- 정한 것: %s 결정\n- 덴 것: 없음\n- 다음 제품에게: %s\n- 시험:\n- 점검:\n\n' "$1" "$1" "$2"; sed -n '/^## v/,$p' memory/LOG.md; } >"$T/log" && cp "$T/log" memory/LOG.md
  git add -A; git commit -qm l; $g test git --version >/dev/null 2>&1; $g review 전체 0 0 눈 >/dev/null 2>&1; git commit -qam l2; git tag -a "$1" -m x
  run git push -q origin "$1"; }

normal
echo '1. 두 컴퓨터'
computer AAA; other 새글
ok "시작하면 기록을 최신으로 받는다" 0 "$(run $g start)"
ok "  받았다" "$(hub)" "$(head_)"
ok "발행이 지나간다" 0 "$(release v0.1.0 '가가를 조심한다')"
ok "  세 줄을 올렸다고 말한다" yes "$(has 'GitHub에 올렸다')"
ok "  GitHub에 올라갔다" 1 "$(there 'AAA v0.1.0 세 줄')"
computer BBB; run $g start >/dev/null
ok "다른 컴퓨터의 한 장에 그 글이 나온다" yes "$(has '가가를 조심한다')"
other 그사이에
ok "시작한 뒤에 다른 곳에서 올린 것이 있어도, 받고 나서 올린다" 0 "$(release v0.1.0 '나나를 조심한다')"
ok "  둘 다 있다" "1 1" "$(there 'BBB v0.1.0 세 줄') $(there 그사이에)"

echo '2. 비공개가 아니면 올리지 않는다'
computer CCC; echo 'fatal: unable to access: Could not resolve host' >"$T/answer"
ok "비공개인지 모르면, 발행은 지나간다" 0 "$(release v0.1.0 '다다를 조심한다')"
ok "  올리지 않는다" 0 "$(there 'CCC v0.1.0 세 줄')"
ok "  까닭을 말한다" yes "$(has '비공개인지 확인하지 못')"
to "$T/hub.git" "$T/hub.git"
ok "누구나 읽을 수 있으면, 발행은 지나간다" 0 "$(release v0.2.0 '라라를 조심한다')"
ok "  올리지 않는다" 0 "$(there 'CCC v0.2.0 세 줄')"
ok "  까닭을 말한다" yes "$(has '비공개가 아니')"
normal
ok "다음에 시작할 때 밀린 것을 올린다" 0 "$(run $g start)"
ok "  둘 다 올라갔다" "1 1" "$(there 'CCC v0.1.0 세 줄') $(there 'CCC v0.2.0 세 줄')"

computer LLL; printf '#!/bin/sh\nexit 1\n' >"$T/LLL/p.git/hooks/pre-receive"; chmod +x "$T/LLL/p.git/hooks/pre-receive"
ok "문은 지났는데 GitHub이 태그를 받지 않았다" 1 "$(release v0.1.0 '차차를 조심한다')"
rm "$T/LLL/p.git/hooks/pre-receive"
ok "  다시 올리면 지나간다" 0 "$(run git push -q origin v0.1.0)"
ok "  기록에는 한 번만 적힌다" "1 1 1" "$(there 'LLL v0.1.0 세 줄') $(git -C "$T/hub.git" show main:knowledge/gate-log.md | grep -c 'LLL v0.1.0 ') $(git -C "$T/hub.git" show main:knowledge/records/lessons/LLL.md | grep -c 차차)"
ok "  이미 옮겼다고 말한다" yes "$(has '전에 이미 옮겼다')"

echo '3. 사람이 하던 일을 건드리지 않는다'
computer DDD; echo 내메모 >"$H/knowledge/mine.md"; git -C "$H" add -A; git -C "$H" commit -qm '내가 쓰던 글'
ok "사람이 만든 커밋이 있어도 발행은 지나간다" 0 "$(release v0.1.0 '마마를 조심한다')"
ok "  아무것도 올리지 않는다" "0 0" "$(there 'DDD v0.1.0 세 줄') $(there '내가 쓰던 글')"
ok "  까닭을 말한다" yes "$(has '문이 만들지 않은 커밋')"
computer EEE; echo x >>"$H/hkcore/kmap.py"; git -C "$H" commit -qam 'EEE v9.9.9 세 줄'; run $g start >/dev/null
ok "이름이 같아도 다른 파일을 고친 커밋은 올리지 않는다" 0 "$(there 'EEE v9.9.9 세 줄')"
computer FFF; echo 쓰던것 >"$H/knowledge/draft.md"; other 새글2; was=$(head_)
ok "커밋하지 않은 것이 있어도 시작된다" 0 "$(run $g start)"
ok "  폴더를 그대로 둔다" "$was 쓰던것" "$(head_) $(cat "$H/knowledge/draft.md")"
ok "  까닭을 말한다" yes "$(has '커밋하지 않은 것')"
computer GGG; echo '쓰던 줄' >"$H/knowledge/records/lessons/GGG.md"; was=$(head_)
ok "세 줄이 들어갈 파일을 사람이 고치던 중이어도 발행은 지나간다" 0 "$(release v0.1.0 '바바를 조심한다')"
ok "  사람의 글을 커밋하지 않는다" "$was" "$(head_)"
ok "  까닭을 말한다" yes "$(has '커밋하지 못했다')"
computer HHH; echo z >>"$H/knowledge/gate-log.md"; git -C "$H" commit -qam 'HHH v0.0.1 세 줄'; other 갈라짐; was="$(head_) $(hub)"
ok "갈라졌어도 시작된다" 0 "$(run $g start)"
ok "  양쪽 다 그대로 둔다" "$was" "$(head_) $(hub)"
ok "  까닭을 말한다" yes "$(has '갈라졌')"
computer III; git -C "$H" switch -q -c work; other 새글3; was=$(head_); run $g start >/dev/null
ok "다른 가지에서 일하는 중이면 그대로 둔다" "$was" "$(head_)"
ok "  까닭을 말한다" yes "$(has 'main이 아니')"

echo '4. 인터넷이나 GitHub 때문에 발행이 막히지 않는다'
computer JJJ; to "$T/nowhere" ask::x
ok "인터넷이 없어도 시작된다" 0 "$(run $g start)"
ok "  한 장은 가진 것으로 나온다" yes "$(has '가가를 조심한다')"
ok "인터넷이 없어도 발행된다" 0 "$(release v0.1.0 '사사를 조심한다')"
ok "  세 줄은 이 컴퓨터에 커밋돼 있다" 'JJJ v0.1.0 세 줄' "$(git -C "$H" log -1 --format=%s)"
to slow::x ask::x; s=$(date +%s); r=$(run $g start); s=$(($(date +%s) - s))
ok "서버가 대답하지 않아도 시작된다" 0 "$r"
ok "  오래 기다리지 않는다 (${s}초)" yes "$([ $s -lt 20 ] && echo yes)"
normal; printf '#!/bin/sh\nexit 1\n' >"$T/hub.git/hooks/pre-receive"; chmod +x "$T/hub.git/hooks/pre-receive"
ok "GitHub이 거절해도 발행된다" 0 "$(release v0.2.0 '아아를 조심한다')"
ok "  까닭을 말한다" yes "$(has '올리지 못했다')"
rm "$T/hub.git/hooks/pre-receive"; run $g start >/dev/null
ok "  다음에 시작할 때 밀린 둘을 올린다" "1 1" "$(there 'JJJ v0.1.0 세 줄') $(there 'JJJ v0.2.0 세 줄')"
computer KKK; rm -rf "$T/KKK/hkc/.git"; git init -q "$T/KKK"; git -C "$T/KKK" commit -q --allow-empty -m 바깥; was=$(git -C "$T/KKK" rev-parse HEAD)
ok "기록 폴더가 다른 저장소 안에 그냥 놓여 있어도 발행된다" 0 "$(release v0.1.0 '자자를 조심한다')"
ok "  바깥 저장소에 커밋하지 않는다" "$was" "$(git -C "$T/KKK" rev-parse HEAD)"
echo "$S: $n개 가운데 실패 $bad개"
[ $bad = 0 ]
