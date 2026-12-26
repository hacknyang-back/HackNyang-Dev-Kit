#!/bin/sh
# 거짓 "통과"를 막는 시험(v0.1.1). sh tests/hole_test.sh [셸]   임시 폴더에서만 돌고 인터넷을 쓰지 않는다.
S=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd) && KIT=$(cd "$HERE/../kit" && pwd) || exit 1
T=$(mktemp -d) && [ -d "$T" ] || exit 1
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1 HKC_DIR=; mkdir -p "$HOME"
git config --global user.name t; git config --global user.email t@example.invalid; git config --global init.defaultBranch main
n=0 bad=0
ok() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "  통과 $1"; else bad=$((bad + 1)); echo "  실패 $1 (기대 $2, 나옴 $3)"; sed 's/^/      /' "$T/out"; fi; }
run() { "$@" >"$T/out" 2>&1; echo $?; }
grep() { LC_ALL=C command grep "$@"; }
has() { grep -q -- "$1" "$T/out" && echo yes || echo no; }
g="$S memory/gate.sh"
repo() { # repo 이름: 문을 달고 main을 올린 새 저장소로 들어간다
  git init -q --bare "$T/$1.git" && git init -q "$T/$1" && cd "$T/$1" && git remote add origin "$T/$1.git" || exit 1
  cp -R "$KIT/." . && echo 1 >app && printf '*.log\n' >.gitignore && git add -A && git commit -qm first && git push -q origin main || exit 1
  $g start >/dev/null 2>&1; }
entry() { # entry 버전: 세 줄이 다 있는 항목
  { sed '/^## v/,$d' memory/LOG.md; printf '## %s · 2026-12-27\n- 정한 것: %s 가\n- 덴 것: 없음\n- 다음 제품에게: %s 나\n- 시험:\n- 점검:\n\n' "$1" "$1" "$1"; sed -n '/^## v/,$p' memory/LOG.md; } >"$T/log" && cp "$T/log" memory/LOG.md; git add -A; git commit -qm "$1"; }
ready() { entry "$1"; $g test git --version >/dev/null 2>&1; $g review 전체 0 0 눈 >/dev/null 2>&1; git commit -qam "$1 기록"; }
push() { run git push -q origin "$@"; }
on_remote() { git ls-remote "$T/$1.git" "$2" | grep -c .; }

echo '1. 펼친 폴더에 문이 없다'
repo a; old=$(git rev-parse HEAD); ready v0.1.0; git tag v0.1.0; rm memory/gate.sh
ok "커밋에는 문이 있는데 폴더에서 사라졌으면 태그를 막는다" "1 0" "$(push v0.1.0) $(on_remote a refs/tags/v0.1.0)"
ok "  다시 가져오는 명령을 보여 준다" yes "$(has 'git checkout HEAD -- memory/gate.sh')"
ok "  가지는 막지 않는다" 0 "$(push main)"
: >memory/gate.sh
ok "문이 빈 파일이어도 막는다" "1 0" "$(push v0.1.0) $(on_remote a refs/tags/v0.1.0)"
git show HEAD:memory/gate.sh | sed '/^case \$1 in/,$d' >memory/gate.sh
ok "문이 뒤가 잘려 아무 일도 하지 않아도 막는다" "1 0" "$(push v0.1.0) $(on_remote a refs/tags/v0.1.0)"
git checkout -q -- memory/gate.sh
ok "문을 되돌리면 지나간다" "0 1" "$(push v0.1.0) $(on_remote a refs/tags/v0.1.0)"
git switch -q --orphan bare; git commit -q --allow-empty -m bare; git tag v0.0.1; rm -rf memory
ok "문이 없던 커밋을 펼쳐 놓고 태그를 올려도 막는다" "1 0" "$(push v0.0.1) $(on_remote a refs/tags/v0.0.1)"
ok "  문이 없는 가지(gh-pages 같은 것)는 올라간다" 0 "$(push bare)"
mkdir -p memory/private; echo x >memory/private/x; git add -f memory/private/x; git commit -qm priv
ok "  문이 없는 폴더에서도 숨긴 폴더가 든 가지는 막는다" "1 yes" "$(push bare) $(has 'memory/private')"
ok "  태그를 지우는 push는 막지 않는다" 0 "$(push :v0.1.0)"
hook=$(cat "$T/a/.git/hooks/pre-push"); git init -q --bare "$T/n.git"; git init -q "$T/n"; cd "$T/n" || exit 1; git remote add origin "$T/n.git"
printf '%s\n' "$hook" >.git/hooks/pre-push; chmod +x .git/hooks/pre-push; echo 1 >app; git add -A; git commit -qm x; git tag v1.0.0
ok "문을 쓴 적이 없는 저장소의 push는 막지 않는다" "0 1" "$(push main v1.0.0) $(on_remote n refs/tags/v1.0.0)"

echo '2. 점검을 두 번 적는다'
repo b; entry v0.1.0
$g review 전체 3 2 첫눈 >/dev/null 2>&1
ok "남은 수가 줄면 적으면서 알린다" "0 yes" "$(run $g review 바뀐곳 1 0 다시) $(has '남음 2')"
ok "  앞 점검의 수가 남는다" 1 "$(grep -c '^- 점검: 전체 · [0-9a-f]* · 찾음 1 · 남음 0 · 다시 · 20.* · 앞 점검: 찾음 3 남음 2$' memory/LOG.md)"
run $g review 바뀐곳 0 0 또 >/dev/null
ok "  세 번 적어도 모두 남는다" 1 "$(grep -c ' · 또 · 20.* · 앞 점검: 찾음 3 남음 2, 찾음 1 남음 0$' memory/LOG.md)"
run $g review 건너뜀 글만 고침 >/dev/null
ok "  건너뜀으로 바꿔 적어도 남는다" 1 "$(grep -c '^- 점검: 건너뜀 · .* · 앞 점검: 찾음 3 남음 2, 찾음 1 남음 0, 찾음 0 남음 0$' memory/LOG.md)"
run $g review 전체 1 1 끝 >/dev/null; $g test git --version >/dev/null 2>&1; git commit -qam r
ok "  그 줄로도 발행된다" 0 "$(run $g check v0.1.0)"

echo '3. 시험 명령에 든 비밀'
repo c; entry v0.1.0
line() { run $g test "$@" >/dev/null; sed -n 's/^- 시험: [^ ]* · [0-9a-f]* · \(.*\) · 20.*/\1/p' memory/LOG.md; }
ok "띄어 쓴 값을 가린다" 'true --token … -v' "$(line true --token abc123 -v)"
ok "  여러 이름" 'true --api-key … --Password … -ApiKey … x' "$(line true --api-key abc1 --Password abc2 -ApiKey abc3 x)"
ok "  이름이 잇달아 와도 값을 놓치지 않는다" 'true --pass-with-no-tests … … x' "$(line true --pass-with-no-tests --token abc123 x)"
ok "  붙여 쓴 값" 'true --token=… API_KEY=…' "$(line true --token=abc123 API_KEY=abc123)"
ok "  따옴표로 묶은 명령 안" 'true npm test --token …' "$(line true 'npm test --token abc123 --x=1')"
ok "  머리글" 'true -H Authorization:…' "$(line true -H 'Authorization: Bearer abc123')"
ok "  주소에 든 계정" 'true https://…@example.invalid/x' "$(line true https://me:abc123@example.invalid/x)"
ok "  이름:비밀번호" 'true -u … x' "$(line true -u me:abc123 x)"
ok "  모양만 봐도 열쇠인 것" 'true a … b' "$(line true a ghp_abcdefghijklmnopqrstuvwxyz0123 b)"
ok "  숨긴 기록(gate.log)에도 없다" 0 "$(cat memory/private/gate.log memory/LOG.md | grep -c 'abc1\|abc2\|abc3\|ghp_')"
ok "  주소와 이름이 한 줄에 섞여도" 'true curl -u …' "$(line true 'curl -u me:abc123 https://x/oauth/token')"
ok "  붙여 쓴 -u, --proxy-user" 'true -u… --proxy-user …' "$(line true -ume:abc123 --proxy-user me:abc123)"
ok "  로그인 명령의 -p" 'true login … me -p … h' "$(line true login -u me -p abc123 h)"
ok "  mysql -p값" 'true mysql -uroot -p…' "$(line true mysql -uroot -pabc123)"
ok "  이름: 값" 'true --token: … x' "$(line true --token: abc123 x)"
ok "  비밀번호에 골뱅이와 빗금이 있어도" 'true postgres://…@h/db' "$(line true 'postgres://u:abc1/a@abc2@h/db')"
ok "  짧은 이름" 'true GH_PAT=… --otp … https://h/?sig=…' "$(line true GH_PAT=abc123 --otp abc123 'https://h/?sig=abc123')"
ok "  쿠키와 알림 주소" 'true Cookie:… https://hooks.slack.com/services/…' "$(line true 'Cookie: s=abc123' https://hooks.slack.com/services/abc1/abc2)"
ok "  다른 회사의 열쇠" 'true … …' "$(line true AIzaabc1abc1abc1abc1abc1 npm_abc1abc1abc1abc1abc1)"
ok "  낱말만 있는 이름" 'true token … x' "$(line true token abc123 x)"
ok "열쇠 앞글자가 낱말 안에 있는 보통 이름은 그대로 적는다" 'true task-runner-with-a-long-name -p no:cache tests/path=1' "$(line true task-runner-with-a-long-name -p no:cache tests/path=1)"
ok "보통 명령은 그대로 적는다" 'true tests/test_keys.py -q --filter A~B' "$(line true tests/test_keys.py -q --filter A~B)"

echo '4. 숨긴 폴더가 든 가지'
repo d; echo 비밀 >memory/private/x; git add -f memory/private/x; git commit -qm priv
ok "가지를 올릴 때도 막는다" "1 yes" "$(push main) $(has 'memory/private')"
ok "  올라가지 않았다" "$(git rev-parse HEAD~1)" "$(git ls-remote "$T/d.git" refs/heads/main | cut -f1)"
git rm -q --cached memory/private/x; git commit -qm unpriv
ok "  지우는 커밋을 더해도 막는다" 1 "$(push main)"
ok "  새 가지로 올려도 막는다" 1 "$(push HEAD:refs/heads/new)"
git tag other; ok "  버전이 아닌 태그로 올려도 막는다" 1 "$(push other)"
git tag -d other >/dev/null; git init -q --bare "$T/d2.git"; git remote add backup "$T/d2.git"; git push -q --no-verify backup main
ok "  다른 저장소에 이미 올린 커밋이어도, 여기에 올리면 막는다" 1 "$(push main)"
git reset -q --hard HEAD~2
echo 2 >app; git commit -qam ok; ok "빼고 나면 올라간다" 0 "$(push main)"
echo x >memory/private/y; git add -f memory/private/y; git commit -qm old; git push -q --no-verify origin main; echo 3 >app; git rm -q --cached memory/private/y; git commit -qam next
ok "전에 이미 공개된 것 때문에 앞으로의 push가 모두 막히지는 않는다" 0 "$(push main)"

repo k; echo x >memory/private/x; git add -f memory/private/x; git commit -qm priv; git push -q --no-verify origin main; git init -q --bare "$T/pub.git"; git remote set-url origin "$T/pub.git"
ok "원격 주소를 바꾸면, 옛 주소에 올렸던 것을 이미 공개된 것으로 치지 않는다" "1 0" "$(push main) $(on_remote pub refs/heads/main)"
git remote set-url origin "$T/k.git"; git remote set-url --push origin "$T/pub.git"
ok "  받는 주소와 올리는 주소가 달라도 올리는 곳을 본다" "1 0" "$(push main) $(on_remote pub refs/heads/main)"
git config --unset remote.origin.pushurl
ok "  같은 곳에 새 가지로 올리는 것은, 이미 공개된 것이라 막지 않고 알린다" "0 yes" "$(push HEAD:refs/heads/again) $(has '이미 공개')"
git rm -q --cached memory/private/x; git commit -qm unpriv; ready v0.1.0; git tag v0.1.0; git remote set-url origin "$T/pub.git"
ok "  버전 태그도 마찬가지다" "1 0" "$(push v0.1.0) $(on_remote pub refs/tags/v0.1.0)"
ok "  check도 같은 답을 한다" 1 "$(run $g check v0.1.0)"
repo l; echo x >memory/private/x; git add -f memory/private/x; git commit -qm 'leak 0 0'; git tag tree "HEAD^{tree}"
ok "이름에 빈칸이 든 자리에서 올려도 막는다" "1 0" "$(push 'main^{/leak 0 0}:refs/heads/new') $(on_remote l refs/heads/new)"
ok "커밋이 아닌 것을 가리키는 태그도 막는다" "1 0" "$(push tree) $(on_remote l refs/tags/tree)"
git replace HEAD HEAD~1 2>/dev/null; ok "git replace로 바꿔 보이게 한 커밋도 막는다" 1 "$(push main)"; git replace -d HEAD >/dev/null
git reset -q --hard HEAD~1; b=$(echo y | git hash-object -w --stdin); git update-index --add --cacheinfo "100644,$b,memory/Private/y"; git commit -qm case
ok "대소문자만 다른 폴더도 막는다" 1 "$(push main)"
repo m; cp "$HERE/old/gate-0.1.0.sh" memory/gate.sh; echo x >memory/private/x; git add -f memory/private/x; git add -A; git commit -qm leak
ok "옛 문이 든 가지를 펼쳐 놓았어도, 숨긴 폴더가 든 가지는 막는다" 1 "$(push main)"
git reset -q --hard HEAD~1; cp "$HERE/old/gate-0.1.0.sh" memory/gate.sh; git commit -qam oldgate; git tag v9.9.9
ok "  버전 태그는 옛 문이 본다" "1 yes" "$(push v9.9.9) $(has "'## v9.9.9' 항목이 없다")"

echo '5. 확인하지 못했으면 괜찮다고 하지 않는다'
repo e; ready v0.1.0
mkdir "$T/bin"; real=$(command -v git)
broken() { # broken 낱말: 그 낱말이 든 git 명령만 실패하는 컴퓨터를 흉내 낸다
  printf '#!/bin/sh\nfor a; do [ "$a" != "%s" ] || { echo "fatal: broken" >&2; exit 128; }; done\nexec "%s" "$@"\n' "$1" "$real" >"$T/bin/git"; chmod +x "$T/bin/git"; }
with() { PATH="$T/bin:$PATH" "$@"; }
ok "(멀쩡하면 지나간다)" 0 "$(run $g check v0.1.0)"
for x in diff rev-list ls-tree; do broken $x; ok "git $x 이 실패하면 막는다" "1 yes" "$(run with $g check v0.1.0) $(has '확인하지 못했다')"; done
broken status; git tag -d v0.1.0 >/dev/null 2>&1; ok "git status가 실패하면 시험을 적지 않는다" 1 "$(run with $g test git --version)"
ok "없는 명령은 실패로 끝난다" 1 "$([ "$(run $g chekc v0.1.0)" = 0 ] || echo 1)"
awk 'BEGIN {exit 0}'; printf '#!/bin/sh\ncase "$*" in *ENVIRON*) exit 1 ;; esac\nexec "%s" "$@"\n' "$(command -v awk)" >"$T/bin/awk"; chmod +x "$T/bin/awk"; rm "$T/bin/git"
ok "기록을 쓰지 못했으면 적었다고 하지 않는다" "1 no" "$(run with $g test git --version) $(has '에 적었다')"
ok "  점검도" "1 no" "$(run with $g review 전체 0 0 눈) $(has '에 적었다')"
git checkout -q .; rm -f memory/LOG.md.new
sed 's/^현황: .*/현황: docs\/없는글.md/' CLAUDE.md >"$T/claude" && cp "$T/claude" CLAUDE.md; git commit -qam c
ok "현황 글이 커밋에 없으면, 보지 못했다고 막는다" "1 yes" "$(run $g check v0.1.0) $(has '없는글.md')"
git reset -q --hard HEAD~1
sed 's/^현황: .*/현황: NEXT.md/' CLAUDE.md >"$T/claude" && cp "$T/claude" CLAUDE.md; echo '192.168.0.7' >NEXT.md; git add -A; git commit -qm c; cp "$KIT/CLAUDE.md" CLAUDE.md
ok "현황 글 이름은 펼친 폴더가 아니라 발행할 커밋에서 읽는다" "1 yes" "$(run $g check v0.1.0) $(has 'NEXT.md 에 숨길 것')"
git reset -q --hard HEAD~1
printf '1\0009\0002\000.\0001\0006\0008\000.\0000\000.\0007\000\n\000' >memory/STATUS.md; git commit -qam u16
ok "UTF-16으로 저장한 글에서도 숨길 것을 찾는다" "1 yes" "$(run $g check v0.1.0) $(has 'STATUS.md 에 숨길 것')"
git reset -q --hard HEAD~1
repo s; printf '[submodule "lib"]\n\tpath = lib\n\turl = ./lib\n\tignore = all\n' >.gitmodules; mkdir lib; git update-index --add --cacheinfo "160000,$(git rev-parse HEAD),lib"; git add .gitmodules; git commit -qm sub; ready v0.1.0
git update-index --cacheinfo "160000,$(git rev-parse HEAD),lib"; git commit -qm bump
ok "보지 말라고 해 둔 서브모듈이 바뀌어도, 시험한 뒤에 바뀐 것으로 친다" "1 yes" "$(run $g check v0.1.0) $(has '바뀐 파일이 있다.*lib')"
git tag app-v1.0.0; ok "이름이 앞에 붙은 버전 태그도 알린다" "0 yes" "$(push app-v1.0.0) $(has '문을 지나지 않')"
git tag 1.0.0; ok "v로 시작하지 않는 버전 태그는 문을 지나지 않았다고 알린다" "0 yes" "$(push 1.0.0) $(has '문을 지나지 않')"

echo '6. 이미 단 훅을 새것으로 바꾼다'
v010=$(printf '#!/bin/sh\n[ -f memory/gate.sh ] || exit 0\nexec sh memory/gate.sh hook\n')
h=.git/hooks/pre-push
is_new() { grep -q 'hook "\$@"' $h && [ -x $h ] && echo new || echo old; }
repo f; new=$(cat $h); printf '%s\n' "$v010" >$h
ok "start가 v0.1.0의 훅을 바꾼다" "0 $new" "$(run $g start) $(cat $h)"
printf '%s\n' "$v010" >$h; run $g check v0.1.0 >/dev/null
ok "check도 바꾼다" new "$(is_new)"
printf '%s\n' "$v010" >$h; echo 5 >app; git commit -qam 5
ok "start를 잊어도 첫 push 때 바뀐다" "0 new" "$(push main) $(is_new)"
printf '#!/bin/sh\nnpm test\n[ -f memory/gate.sh ] || exit 0\nexec sh memory/gate.sh hook\n' >$h; cp $h "$T/mine"
ok "사람이 고친 훅은 그대로 두고, 바꿀 줄을 알려 준다" "yes yes" "$(run $g start >/dev/null; cmp -s $h "$T/mine" && echo yes) $(has '직접 고친 pre-push')"
printf '#!/bin/sh\nsh memory/gate.sh hook "$@" || exit 1\n' >$h; cp $h "$T/mine"
ok "  제대로 이은 훅이면 아무 말도 하지 않는다" "yes no" "$(run $g start >/dev/null; cmp -s $h "$T/mine" && echo yes) $(has 'pre-push')"
printf '#!/bin/sh\nsh memory/gate.sh hook || exit 1\n' >$h; cp $h "$T/mine"
ok "  올리는 곳을 넘기지 않는 옛 줄이면 알려 준다" "yes yes" "$(run $g start >/dev/null; cmp -s $h "$T/mine" && echo yes) $(has '직접 고친 pre-push')"
printf '#!/bin/sh\ncat >/dev/null\nsh memory/gate.sh hook "$@" || exit 1\n' >$h; echo 6 >app; git commit -qam 6
ok "  앞의 명령이 올릴 목록을 먼저 읽어 버렸으면, 아무것도 보지 못했다고 알린다" yes "$(push main >/dev/null; has '아무것도 보지 못했다')"
printf '#!/bin/sh\nin=$(cat)\nprintf "%%s\\n" "$in" | sh memory/gate.sh hook "$@" || exit 1\nprintf "%%s\\n" "$in" >"%s"\n' "$T/lfs" >$h; echo 7 >app; git commit -qam 7
ok "  알려 준 대로 이으면 문도 다음 명령도 목록을 받는다" "0 no yes" "$(push main) $(has '보지 못했다') $(grep -q refs/heads/main "$T/lfs" && echo yes)"
printf '#!/bin/sh\n# sh memory/gate.sh hook\nexit 0\n' >$h; cp $h "$T/mine"
ok "  주석에만 문이 있는 훅은 문이 안 달렸다고 알린다" "yes yes" "$(run $g start >/dev/null; cmp -s $h "$T/mine" && echo yes) $(has '문을 달지 못했다')"
rm $h; $g start >/dev/null 2>&1; chmod -x $h
if [ ! -x $h ]; then ok "실행 표시가 빠진 훅은 되살린다 (없으면 Git이 말없이 건너뛴다)" "0 new" "$(run $g start) $(is_new)"; else echo '  해당 없음 실행 표시 (Windows에는 없다)'; fi

echo '7. v0.1.0으로 쓴 저장소가 그대로 새 문을 지난다'
repo o; cp "$HERE/old/gate-0.1.0.sh" memory/gate.sh; printf '%s\n' "$v010" >$h; git commit -qam old
entry v0.1.0; $g test git --version >/dev/null 2>&1; $g review 전체 3 1 /security-review 두 번 >/dev/null 2>&1; git commit -qam r1; git tag v0.1.0
ok "옛 문으로 발행한다" 0 "$(push main v0.1.0)"; was=$(sed -n '/^## v0.1.0/,$p' memory/LOG.md)
cp "$KIT/memory/gate.sh" memory/gate.sh; run $g start >/dev/null; git commit -qam new
ok "  옛 발행도 새 문에서 괜찮다고 나온다" 0 "$(run $g check v0.1.0)"
ok "  지난 점검한 곳을 읽는다" yes "$(run $g review >/dev/null; has "git diff $(sed -n 's/^- 점검: 전체 · \([0-9a-f]*\) .*/\1/p' memory/LOG.md) HEAD")"
entry v0.2.0; $g test git --version >/dev/null 2>&1; $g review 바뀐곳 0 0 눈 >/dev/null 2>&1; git commit -qam r2; git tag v0.2.0
ok "  새 문으로 다음 버전을 낸다" 0 "$(push main v0.2.0)"
ok "  옛 기록은 한 글자도 바뀌지 않았다" "$was" "$(sed -n '/^## v0.1.0/,$p' memory/LOG.md)"
printf '*.tmp' >memory/.gitignore; run $g start >/dev/null
ok "끝줄이 바뀌지 않은 .gitignore에도 숨긴 폴더를 바르게 적는다" 0 "$(run git check-ignore -q memory/private/x)"
echo "$S: $n개 가운데 실패 $bad개"
[ $bad = 0 ]
