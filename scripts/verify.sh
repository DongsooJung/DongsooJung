#!/usr/bin/env bash
# 하네스 검증: 읽기 전용. 네트워크·토큰 불필요. 로컬과 CI 에서 동일하게 실행합니다.
# 사용법: bash scripts/verify.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass+1)); }
bad() { echo "FAIL  $1"; [[ -n "${2:-}" ]] && echo "$2" | sed 's/^/      /'; fail=$((fail+1)); }

# 운영 원본 저장소: DOMAIN_SOURCES.md 의 도메인 표에서 추출
mapfile -t CANON < <(grep -E '^\| `[a-z.]+\.stargateedu\.co\.kr`' DOMAIN_SOURCES.md \
  | grep -oE 'DongsooJung/[A-Za-z0-9._-]+' | sed 's#DongsooJung/##' | sort -u)

echo "== 1. 셸 스크립트 구문 =="
while IFS= read -r f; do
  if out="$(bash -n "$f" 2>&1)"; then ok "$f"; else bad "$f" "$out"; fi
done < <(git ls-files --cached --others --exclude-standard -- 'scripts/*.sh' 'consolidation/*.sh' '.claude/hooks/*.sh')

echo "== 2. 설정 파일 구문 =="
f=.claude/settings.json
if out="$(jq -e '.hooks.PreToolUse[0].hooks[0].command and .hooks.PostToolUse[0].hooks[0].command' "$f" 2>&1)"; then
  ok "$f"; else bad "$f" "$out"; fi
for h in .claude/hooks/*.sh; do
  if [[ -x "$h" ]]; then ok "$h 실행 권한"; else bad "$h 에 실행 권한이 없습니다 (chmod +x)"; fi
done
if python3 -c 'import yaml' 2>/dev/null; then
  for f in .github/workflows/*.yml; do
    if out="$(python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1], encoding="utf-8"))' "$f" 2>&1)"; then
      ok "$f"; else bad "$f" "$out"; fi
  done
else
  echo "SKIP  워크플로 YAML (PyYAML 없음)"
fi

echo "== 3. git 번들 =="
for b in consolidation/bundles/*.bundle; do
  if out="$(git bundle verify "$b" 2>&1)"; then ok "$b"; else bad "$b" "$out"; fi
done

echo "== 4. 운영 저장소 보호 규칙 =="
if [[ ${#CANON[@]} -lt 4 ]]; then
  bad "DOMAIN_SOURCES.md 에서 운영 원본 4개를 읽지 못했습니다" "${CANON[*]:-없음}"
fi
for r in "${CANON[@]}"; do
  esc="${r//./\\.}"
  if sed -n '/^is_protected_target()/,/^}/p' scripts/deploy-mirrors.sh | grep -qE "(^|[|[:space:]])${esc}([|)]|$)"; then
    ok "deploy-mirrors.sh 보호 대상: $r"
  else
    bad "deploy-mirrors.sh 의 is_protected_target 에 $r 누락"
  fi
  if grep -E '^PROTECTED=' .claude/hooks/guard-bash.sh | grep -qF -- "$esc"; then
    ok "guard-bash.sh 보호 대상: $r"
  else
    bad "guard-bash.sh 의 PROTECTED 에 $r 누락"
  fi
done
# 워크플로가 배포 스크립트를 부르거나 운영 저장소를 참조하면 안 됩니다.
pat='deploy-mirrors\.sh|publish-all\.sh'
for r in "${CANON[@]}"; do pat="$pat|DongsooJung/${r//./\\.}"; done
if out="$(grep -nE "$pat" .github/workflows/*.yml)"; then
  bad "워크플로에 교차 저장소 배포 참조가 있습니다" "$out"
else
  ok "워크플로에 교차 저장소 배포 없음"
fi

echo "== 5. 시크릿 스캔 (추적 파일) =="
SECRET_RE='ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|gho_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|sk-ant-[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{20,}|-----BEGIN [A-Z ]*PRIVATE KEY-----'
# 자리표시자(PRIVATE KEY-----\n...\n) 는 제외
out="$(git grep -nIE -e "$SECRET_RE" -- . ':!scripts/verify.sh' | grep -vE 'PRIVATE KEY-----(\\n)?\.\.\.' | cut -c1-120)"
if [[ -n "$out" ]]; then bad "시크릿으로 보이는 문자열" "$out"; else ok "시크릿 패턴 없음"; fi
out="$(git ls-files | grep -E '(^|/)\.env(\.[^/]*)?$' | grep -vE '\.(example|sample|template)$')"
if [[ -n "$out" ]]; then bad ".env 파일이 추적되고 있습니다" "$out"; else ok "추적 중인 .env 없음"; fi

echo "== 6. 훅 자체 테스트 =="
G=.claude/hooks/guard-bash.sh
t() { # t <기대 종료코드> <명령>
  jq -n --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$G" >/dev/null 2>&1
  local rc=$?
  if [[ $rc -eq $1 ]]; then ok "guard rc=$1: $2"; else bad "guard 기대 rc=$1, 실제 rc=$rc: $2"; fi
}
t 2 './scripts/deploy-mirrors.sh'
t 2 'GH_TOKEN=x bash consolidation/publish-all.sh'
t 2 'cd /tmp && bash scripts/sync-mirrors.sh'
t 2 'bash scripts/patches/apply-wordpress-feed-to-blog-hub.sh'
t 2 'git push https://github.com/DongsooJung/stargate-main.git HEAD:feature'
t 2 'git push origin main'
t 2 'git push -u origin HEAD:main'
t 2 'git push --force origin feature'
t 2 'gh api -X PATCH repos/DongsooJung/stargate-lp -f archived=true'
t 2 'gh api -X DELETE repos/DongsooJung/stargate-lp'
t 2 'gh repo archive DongsooJung/stargate-lp'
t 0 'bash -n scripts/deploy-mirrors.sh'
t 0 'cat scripts/sync-mirrors.sh'
t 0 'git push -u origin feature/maintenance'
t 0 'git push --force-with-lease origin feature'
t 0 'git commit -m "docs: deploy-mirrors.sh 설명 보강"'
t 0 'gh api repos/DongsooJung/DongsooJung/pulls'
t 0 'gh api user/repos -f name=x -F private=true'
t 0 'bash scripts/verify.sh'

C=.claude/hooks/check-edit.sh
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
printf '{"a":' > "$tmp/bad.json"; printf 'if then\n' > "$tmp/bad.sh"; printf '{"a":1}\n' > "$tmp/good.json"
e() { # e <기대 종료코드> <파일>
  jq -n --arg f "$2" '{tool_name:"Edit",tool_input:{file_path:$f}}' | bash "$C" >/dev/null 2>&1
  local rc=$?
  if [[ $rc -eq $1 ]]; then ok "check-edit rc=$1: $(basename "$2")"; else bad "check-edit 기대 rc=$1, 실제 rc=$rc: $(basename "$2")"; fi
}
e 2 "$tmp/bad.json"; e 2 "$tmp/bad.sh"; e 0 "$tmp/good.json"; e 0 "$ROOT/README.md"

echo
echo "결과: PASS $pass / FAIL $fail"
[[ $fail -eq 0 ]]
