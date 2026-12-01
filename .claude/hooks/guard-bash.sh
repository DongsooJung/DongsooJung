#!/usr/bin/env bash
# PreToolUse(Bash) 가드: 운영 저장소를 건드리는 명령을 실행 전에 차단합니다.
# 입력: stdin 의 훅 JSON. 차단 시 exit 2 + stderr 사유(Claude 에게 전달됨).
set -uo pipefail

cmd="$(jq -r '.tool_input.command // empty')"
[[ -z "$cmd" ]] && exit 0

block() { echo "BLOCKED(harness): $1" >&2; exit 2; }

# 명령 시작 위치(행 처음 또는 ; & | ( 뒤)
S='(^|[;&|(]|\$\()[[:space:]]*((env[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*)'
PROTECTED='dongsoojung\.github\.io|stargate-main|stargate-blog-hub|stargate-shop-redirect|stargateedu-shop'

# 1) 교차 저장소 배포·동기화 스크립트 실행 (bash -n 같은 구문 검사는 허용)
if grep -Eq "${S}((bash|sh|source|\.)[[:space:]]+)?(\./)?(scripts/(deploy|sync)-mirrors\.sh|consolidation/publish-all\.sh|scripts/patches/[^[:space:]]+\.sh)" <<<"$cmd"; then
  block "배포·동기화 스크립트는 사용자가 직접 실행합니다. DOMAIN_SOURCES.md 규칙 2 참조."
fi

if grep -Eq "${S}git[[:space:]]+([^;&|]*[[:space:]])?push([[:space:]]|$)" <<<"$cmd"; then
  # 2) 운영 원본 저장소로의 push
  if grep -Eq "github\.com[:/]DongsooJung/(${PROTECTED})(\.git)?([[:space:]\"']|$)" <<<"$cmd"; then
    block "운영 원본 저장소로의 push 는 금지입니다. 해당 저장소에서 직접 작업하십시오."
  fi
  # 3) force push (--force-with-lease 는 허용)
  if grep -Eq "[[:space:]](--force|-f)([[:space:]]|$)" <<<"$cmd"; then
    block "force push 는 금지입니다. 필요하면 --force-with-lease 를 사용자 승인 후 사용하십시오."
  fi
  # 4) main 직접 push
  if grep -Eq "[[:space:]]([^[:space:]]*:)?(refs/heads/)?main([[:space:]]|$)" <<<"$cmd"; then
    block "main 직접 push 는 금지입니다. 작업 브랜치에 push 후 PR 을 여십시오."
  fi
fi

# 5) 저장소 아카이브·삭제·가시성 변경 API
if grep -Eq "${S}gh[[:space:]]+api[[:space:]]" <<<"$cmd"; then
  if grep -Eq "(-X|--method)[[:space:]]*DELETE[[:space:]]+/?repos/[^/[:space:]]+/[^/[:space:]]+([[:space:]]|$)" <<<"$cmd" \
     || grep -Eq "(archived|visibility|private)=" <<<"$cmd"; then
    case "$cmd" in
      *"user/repos"*|*"orgs/"*"/repos"*) ;;  # 신규 저장소 생성은 대상 아님
      *) block "저장소 아카이브·삭제·가시성 변경은 별도 승인 후 사용자가 직접 수행합니다. ARCHIVED_REPOS.md 참조." ;;
    esac
  fi
fi
if grep -Eq "${S}gh[[:space:]]+repo[[:space:]]+(delete|archive)" <<<"$cmd"; then
  block "저장소 아카이브·삭제는 별도 승인 후 사용자가 직접 수행합니다."
fi

exit 0
