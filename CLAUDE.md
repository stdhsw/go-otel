# 응답 방식
- 모든 응답과 질문은 한국어로 수행한다.

# 환경 정보
- MacOS Tahoe
- Docker Desktop (CPU: 8, RAM: 16GB)
- Docker Desktop Kubernetes (kubectl context: `docker-desktop`)
  - 클러스터 자체의 기동/중지는 Docker Desktop GUI 의 Settings → Kubernetes 에서 수행한다.
  - 현재 (kind 기반) Docker Desktop K8s 는 **NodePort 를 호스트 localhost 로 자동 노출하지 않는다**. UI(Grafana 등) 접근은 `make ui` (= `kubectl port-forward` 헬퍼) 로 우회한다. 자세한 내용은 `docs/issues/nodeport-not-exposed.md` 참고.
  - addon(metrics-server 등) 은 `make cluster-up` 으로 설치한다.

# 작업 권한
- Claude가 직접 실행 가능:
  - 파일 작성/수정, `helm pull`(차트 다운로드), Go 관련 명령(`go mod`, `go build`, `go test` 등), Docker 이미지 관련 명령(build/pull/push 등).
  - read-only 확인 작업 — `kubectl get`, `kubectl describe`, `kubectl logs`, `helm list`, `helm status`, `helm get values`, `docker ps`, `docker images` 등 클러스터/시스템 상태를 읽기만 하는 명령.
- 사용자가 직접 실행: 클러스터/시스템 상태를 변경하는 작업 — install, update, upgrade, delete, modify 류. 예: minikube 기동/중지, `kubectl apply/delete/edit/patch`, `helm install/upgrade/uninstall`, 앱 배포 등.
- 사용자가 실행해야 하는 작업은 Claude가 `scripts/<이름>.sh` 스크립트나 Makefile 타겟으로 만들어 둔다. 사용자는 한 줄 명령으로 실행할 수 있어야 한다.
- 명령 실행 결과(로그, `kubectl get` 출력 등)를 사용자가 알려주면 그 내용을 바탕으로 다음 작업을 진행한다.

# 프로젝트 개요
- golang으로 opentelemetry를 실습하기 위한 프로젝트이다.
- 프로젝트의 구조는 ./CLAUDE_STRUCT.md에 기록하고 참고한다.
- 업무 계획은 ./CLAUDE_PLAN.md에 기록하고 참고한다.
- .envrc에 환경변수를 설정하고 참고한다.

# 개발 방식
- 개발은 서브에이전트를 이용한다.
  - `golang-developer`: Go 언어 개발 (`.claude/agents/golang-developer.md`)
  - `golang-tester`: Go 언어 테스트 작성 및 실행 (`.claude/agents/golang-tester.md`)
  - `golang-refactor`: Go 언어 코드 리팩토링 (`.claude/agents/golang-refactor.md`)

# 학습 노트 정리 (`docs/`)
- **사용자가 명시적으로 "문서로 정리하자" 라고 요청한 경우에만** `docs/` 에 저장한다. Claude 가 먼저 제안하지 않는다.
- 대상은 사용자가 잘 모르는 개념을 질문해서 답변한 내용. 한두 줄짜리 단순 답변은 정리하지 않는다.
- 파일 위치는 `docs/<주제>/<항목>.md` (디렉토리는 주제별 분류 — `cluster/`, `otel/`, `helm/` 등, 파일은 항목 단위).
- 새 문서를 추가하면 `docs/README.md` 인덱스에도 한 줄 추가한다.
- 문서 내용은 한국어, 학습 노트 톤. 명령 예시·다이어그램·표를 적극 사용한다.

