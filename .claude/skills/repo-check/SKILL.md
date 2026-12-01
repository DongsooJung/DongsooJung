---
name: repo-check
description: 이 저장소의 하네스 검증(스크립트 구문, 설정 JSON/YAML, 번들, 운영 저장소 보호 규칙, 시크릿, 훅 자체 테스트)을 실행하고 결과를 보고합니다. 커밋·PR 전, 또는 "검증", "점검", "repo check" 요청 시 사용합니다.
---

# repo-check

1. 저장소 루트에서 `bash scripts/verify.sh` 를 실행합니다.
2. `FAIL` 항목이 있으면 원인을 고치고 다시 실행합니다. 검사를 끄거나 약화시켜 통과시키지 않습니다.
3. 운영 원본 목록이 바뀐 경우 `DOMAIN_SOURCES.md`, `scripts/deploy-mirrors.sh` 의 `is_protected_target`,
   `.claude/hooks/guard-bash.sh` 의 `PROTECTED` 세 곳을 함께 수정합니다.
4. 통과·실패 개수와 실패 항목의 출력을 그대로 보고합니다.
