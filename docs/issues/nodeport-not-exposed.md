# Docker Desktop K8s 에서 NodePort 가 localhost 로 노출되지 않는 문제

발생일: 2026-04-25
상태: **대응 완료** (2026-04-25) — `make ui` 포트포워딩 헬퍼로 해결
 ff
## 증상

`make install-kps` 로 kube-prometheus-stack 설치 후, Grafana NodePort `30080` 에 호스트에서 접근이 불가.

```bash
$ curl http://localhost:30080/
curl: (7) Failed to connect to localhost port 30080 after 0 ms: Couldn't connect to server

$ lsof -iTCP:30080 -sTCP:LISTEN -n -P
(아무것도 없음)
```

Prometheus NodePort `30090` 도 동일하게 접근 불가.

## 진단

### 1. 클러스터 내부 리소스는 정상

| 항목 | 값 |
|---|---|
| `kps-grafana` Service | NodePort 80:30080 |
| Endpoints | `10.244.0.9:3000` |
| Pod | `kps-grafana-...` 2/2 Running |

→ 클러스터 안에서는 모든 게 정상. 호스트로 나가는 부분이 문제.

### 2. Docker Desktop K8s 노드 컨테이너의 포트 노출 상태

```bash
$ docker inspect desktop-control-plane --format \
    '{{range $p, $conf := .NetworkSettings.Ports}}{{$p}} -> {{$conf}}{{println}}{{end}}'
6443/tcp -> [{127.0.0.1 49866}]
```

노드 컨테이너가 호스트로 노출하는 포트는 **`6443` (kube API) 하나뿐**. NodePort 범위(30000–32767)는 노출되지 않는다.

### 3. 컨테이너가 일반 docker context 에서 보이지 않음

```bash
$ docker context ls
NAME              DESCRIPTION  ...
default
desktop-linux *   Docker Desktop

$ docker --context=default ps        # 빈 결과
$ docker --context=desktop-linux ps  # 빈 결과
$ docker inspect desktop-control-plane  # 동작함 (?)
```

Docker Desktop K8s 는 K8s 노드를 **Docker Desktop VM 내부의 별도 컨테이너 런타임**에서 돌리며, 사용자의 일반 docker context 에서는 보이지 않는다. (`kind` 기반 아키텍처)

## 원인

이 버전의 Docker Desktop K8s 는 **NodePort 서비스를 호스트 localhost 로 자동 노출하지 않는다.**

기존 (Docker for Mac 시절) Docker Desktop K8s 는 NodePort 가 localhost 에 그대로 노출되었지만, 현재 (kind 기반) 구현은 그 동작을 제공하지 않는다. 호스트에서 클러스터로 들어가는 유일한 자동 경로는 kube API (`localhost:6443`) 뿐.
:w
## 영향 — 잘못된 프로젝트 전제

다음 두 문서에 이 잘못된 전제가 적혀 있음. 정정 필요.

### `CLAUDE.md`
```
- NodePort 서비스는 호스트의 `localhost:<nodePort>` 로 직접 접근된다 (별도 터널 불필요).
```

### `CLAUDE_PLAN.md`
> "Docker Desktop K8s 는 NodePort 가 `localhost:<nodePort>` 로 그대로 노출되어 ... 항상 접근 가능."

→ 위 두 문장은 사실이 아니다. minikube 에서 Docker Desktop K8s 로 환경 전환을 결정한 사유 자체가 흔들리지는 않지만(Docker Desktop K8s 는 별도 VM 관리 부담이 적음), "NodePort 직접 접근" 만큼은 사실이 아니다.

## 해결 방법

### A. `kubectl port-forward` (권장 — 단순/안전)

```bash
kubectl -n observability port-forward svc/kps-grafana 30080:80
```

- **장점**: 즉시 동작, 필요한 서비스만 노출, 보안적으로 깔끔
- **단점**: 프로세스를 띄워둬야 함
- **개선**: `scripts/port-forward-ui.sh` 로 묶어 백그라운드 실행 헬퍼 작성

### B. Service type 을 `LoadBalancer` 로 변경

Docker Desktop K8s 는 LoadBalancer 타입 Service 의 EXTERNAL-IP 를 `localhost` 로 자동 매핑한다.

- **장점**: 한 번 설정하면 영구 노출
- **단점**: 차트별 values 수정 필요, helm upgrade 재실행 필요, 모든 차트가 LoadBalancer 옵션을 지원하지는 않음

### C. Ingress Controller 설치

`ingress-nginx` 등 Ingress Controller 를 LoadBalancer 타입으로 설치하면 그 하나의 진입점을 통해 모든 서비스를 hostname 기반으로 라우팅 가능.

- **장점**: 운영 환경과 가장 가까운 패턴
- **단점**: 본 실습 범위에서는 과한 설정

## 권장 대응

본 프로젝트 단계에서는 **A** 가 가장 적절.

이유:
- UI 접근이 필요한 것은 사실상 **Grafana 하나** (Prometheus/Tempo/Loki 는 Grafana datasource 로 통합 조회).
- 따라서 단일 port-forward 만 띄우면 됨.
- 스크립트 한 개 (`scripts/port-forward-ui.sh`) 로 묶으면 사용자 경험은 NodePort 직접 접근과 거의 차이 없음.

## 후속 작업

- [x] `scripts/port-forward.sh` 작성 (Grafana port-forward 백그라운드 헬퍼, PID 관리)
- [x] `Makefile` 에 `make ui` / `make ui-down` / `make ui-status` 타겟 추가
- [x] `CLAUDE.md` 의 NodePort 직접 접근 문구 정정
- [x] `CLAUDE_PLAN.md` 의 환경 전환 사유 부분 보강 (NodePort 직접 접근 ❌ → port-forward 헬퍼로 우회)

## 사용법 (대응 완료 후)

```bash
make ui          # 포트포워딩 시작 → http://localhost:30080
make ui-down     # 중단
make ui-status   # 상태 확인
```

PID 와 로그는 `/tmp/go-otel-grafana.pid`, `/tmp/go-otel-grafana.log` 에 보관.

## 참고

- 본 이슈는 Docker Desktop 버전에 따라 동작이 다를 수 있음. `desktop-control-plane` 이라는 컨테이너 이름이 보이는 kind 기반 구현에서 발생.
- minikube 의 `minikube tunnel` 처럼 NodePort/LoadBalancer 를 호스트로 자동 노출해 주는 기능은 Docker Desktop K8s 에는 동등 기능이 없다.
