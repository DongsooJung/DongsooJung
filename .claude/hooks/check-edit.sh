#!/usr/bin/env bash
# PostToolUse(Write|Edit) 검사: 방금 수정한 파일의 구문을 확인합니다.
# 실패 시 exit 2 로 Claude 에게 오류를 되돌려 즉시 고치게 합니다.
set -uo pipefail

f="$(jq -r '.tool_response.filePath // .tool_input.file_path // empty')"
[[ -z "$f" || ! -f "$f" ]] && exit 0

fail() { echo "harness 구문 검사 실패: $f" >&2; echo "$1" >&2; exit 2; }

case "$f" in
  *.sh)
    out="$(bash -n "$f" 2>&1)" || fail "$out" ;;
  *.json)
    out="$(jq empty "$f" 2>&1)" || fail "$out" ;;
  *.yml|*.yaml)
    if python3 -c 'import yaml' 2>/dev/null; then
      out="$(python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1], encoding="utf-8"))' "$f" 2>&1)" || fail "$out"
    fi ;;
  *.py)
    out="$(python3 -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' "$f" 2>&1)" || fail "$out" ;;
esac

case "$f" in
  */repos/*)
    echo '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"repos/ 아래는 참조용 스냅숏입니다. 운영 사이트에 반영하려면 DOMAIN_SOURCES.md 의 운영 원본 저장소에서 같은 변경을 해야 합니다."}}' ;;
esac
exit 0
