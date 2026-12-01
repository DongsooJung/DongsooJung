# CLAUDE.md

이 저장소에서 작업하는 Claude Code 세션의 공통 지시문입니다.

## 저장소 성격

GitHub 프로필(`README.md`)과 저장소 운영 문서의 허브입니다. **4개 운영 도메인의 배포 원본이 아닙니다.**

| 경로 | 내용 |
|---|---|
| `README.md` | GitHub 프로필 페이지 |
| `DOMAIN_SOURCES.md` | 도메인별 운영 원본 저장소 (단일 기준) |
| `ARCHIVED_REPOS.md` | 저장소 통합·아카이브 현황 |
| `repos/` | 다른 저장소의 참조용 스냅숏 (약 34MB, 대부분 생성된 데이터) |
| `consolidation/` | 통합용 git 번들과 배포 스크립트 |
| `scripts/` | 미러 브랜치 스크립트, 하네스 검증(`verify.sh`) |
| `.claude/` | 권한·훅 설정, 스킬 |

## 반드시 지킬 규칙

1. 운영 사이트 변경은 `DOMAIN_SOURCES.md` 에 적힌 운영 원본 저장소에서만 합니다.
   `repos/*` 스냅숏이나 `mirror/*` 브랜치를 운영 저장소에 덮어쓰거나 배포하지 않습니다.
2. 다음 스크립트는 다른 저장소에 push 하거나 저장소 상태를 바꿉니다. Claude 는 실행하지 않고,
   필요하면 사용자에게 실행을 요청합니다: `scripts/deploy-mirrors.sh`, `scripts/sync-mirrors.sh`,
   `consolidation/publish-all.sh`, `scripts/patches/*.sh`.
3. 저장소 아카이브·삭제·가시성 변경은 별도 승인 후 사용자가 직접 합니다.
4. `main` 에 직접 push 하지 않습니다. 작업 브랜치 → PR 순서로 진행합니다. force push 금지.
5. 시크릿은 커밋하지 않습니다. 예시 파일에는 자리표시자만 둡니다.
6. 운영 원본이 바뀌면 `DOMAIN_SOURCES.md`, `scripts/deploy-mirrors.sh` 의 `is_protected_target`,
   `.claude/hooks/guard-bash.sh` 의 `PROTECTED` 를 같은 변경에서 함께 고칩니다.

규칙 2~4 는 `.claude/hooks/guard-bash.sh` 가 실행 전에 차단합니다. 차단되면 우회하지 말고 사용자에게 알립니다.

## 검증

```bash
bash scripts/verify.sh
```

스크립트 구문, 설정 JSON/YAML, git 번들, 운영 저장소 보호 규칙의 일치, 시크릿 패턴, 훅 자체 테스트를 확인합니다.
읽기 전용이며 네트워크와 토큰이 필요 없습니다. 커밋 전에 실행하고, PR 에서는 `Harness Check` 워크플로가 같은 스크립트를 돌립니다.
실패한 검사를 끄거나 약화시켜 통과시키지 않습니다.

## 작업 방식

- `repos/` 는 크고 대부분 생성물입니다. 전체를 읽지 말고 필요한 하위 경로만 검색합니다.
- `repos/` 안의 파일을 고쳐도 운영 사이트에는 반영되지 않습니다. 반영이 목적이면 운영 원본 저장소에서 작업합니다.
- 문서의 날짜·상태 표기는 확인한 사실만 적습니다. 확인하지 않은 저장소 상태를 "완료"로 쓰지 않습니다.
- 커밋 메시지는 기존 이력 형식을 따릅니다: `type(scope): 요약` (`docs`, `feat`, `fix`, `ci`, `chore`), 요약은 한국어 가능.
- 사용자에게는 존댓말로 답합니다.

## 하네스 구성

| 파일 | 역할 |
|---|---|
| `.claude/settings.json` | 권한 allow/deny, 훅 등록 |
| `.claude/hooks/guard-bash.sh` | PreToolUse(Bash): 배포 스크립트 실행, 운영 저장소·`main` push, force push, 아카이브·삭제 API 차단 |
| `.claude/hooks/check-edit.sh` | PostToolUse(Write\|Edit): 수정한 `.sh`·`.json`·`.yml`·`.py` 구문 검사 |
| `.claude/skills/repo-check/` | `/repo-check`: 검증 실행과 보고 절차 |
| `scripts/verify.sh` | 로컬·CI 공용 검증 |
| `.github/workflows/harness-check.yml` | PR·`main` push 시 검증 실행 |

훅은 heredoc 등 명령 문자열 안의 텍스트에도 반응할 수 있습니다. 차단 패턴이 들어간 파일은 셸 heredoc 대신 파일 쓰기 도구로 작성합니다.
