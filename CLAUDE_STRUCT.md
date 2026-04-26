# 프로젝트 구조

## 개요

Go 언어로 OpenTelemetry 실습을 수행하는 프로젝트. 3-tier 마이크로서비스를 Docker Desktop Kubernetes 에 배포하고, OpenTelemetry Collector를 통해 세 가지 시그널(Trace/Metric/Log)을 수집하여 Grafana에서 상관관계(Correlation)까지 확인한다.

## 관측 스택

| 계층 | 구성 요소 | 비고 |
|---|---|---|
| Instrumentation | OpenTelemetry Go SDK | 앱 코드에서 직접 초기화 (Operator 미사용) |
| Pipeline | OpenTelemetry Collector | OTLP 수신 → 백엔드별 export |
| Trace Backend | Grafana Tempo | single-binary 모드 |
| Metric Backend | Prometheus | kube-prometheus-stack 포함 |
| Log Backend | Grafana Loki | single-binary 모드 |
| UI | Grafana | Datasource: Prometheus, Tempo, Loki |

## 데이터 흐름

```
[api-gateway] ──HTTP──> [order-service] ──gRPC──> [payment-service]
      │                      │                          │
      └──────── OTLP ────────┴──────────────────────────┘
                             │
                             ▼
                   [OpenTelemetry Collector]
                             │
               ┌─────────────┼─────────────┐
               ▼             ▼             ▼
          [Prometheus]   [Tempo]        [Loki]
               └─────────────┴─────────────┘
                             │
                             ▼
                        [Grafana]
```

## 서비스 구성

| 서비스 | 역할 | 통신 |
|---|---|---|
| api-gateway | 외부 HTTP 요청 수신, 주문 시작점 | HTTP in → gRPC out |
| order-service | 주문 처리, 결제 호출 | gRPC in → gRPC out |
| payment-service | 결제 처리 (최종 서비스) | gRPC in |

3-tier 체인을 통해 trace context propagation을 체감할 수 있도록 구성.

## 배포 방식

- Docker Desktop Kubernetes 단일 클러스터 (kubectl context: `docker-desktop`)
- 관측 백엔드는 **Helm 차트**로 설치 (차트는 `helm pull`로 받은 `.tgz`를 `deploy/helm/<패키지>/`에 보관하여 버전 고정)
- 앱과 네임스페이스는 **raw YAML manifest**로 관리
- 이미지는 로컬 `docker build` 로 만들고, Pod 매니페스트는 `imagePullPolicy: IfNotPresent` 로 로컬 이미지를 그대로 사용 (레지스트리 없음)
- NodePort 서비스는 `localhost:<nodePort>` 로 호스트에서 직접 접근 가능 (Docker Desktop 의 호스트 ↔ K8s 네트워크 브릿지)

## 네임스페이스

| 네임스페이스 | 용도 |
|---|---|
| observability | Collector, Prometheus, Tempo, Loki, Grafana |
| apps | api-gateway, order-service, payment-service |

## 사용 Helm 차트

| 차트 | Repo | 용도 |
|---|---|---|
| kube-prometheus-stack | prometheus-community | Prometheus + Grafana |
| tempo | grafana | Trace backend (single-binary) |
| loki | grafana | Log backend (single-binary) |
| opentelemetry-collector | open-telemetry | OTLP 파이프라인 |

## 디렉토리 구조

```
go-otel/
├── cmd/                                      # 서비스 진입점
│   ├── api-gateway/
│   ├── order-service/
│   └── payment-service/
│
├── internal/                                 # 공유 패키지
│   ├── otel/                                 # TracerProvider/MeterProvider/LoggerProvider 초기화
│   ├── httpx/                                # otelhttp 미들웨어
│   ├── grpcx/                                # otelgrpc 인터셉터
│   └── config/                               # 환경변수 로딩
│
├── deploy/
│   ├── helm/                                 # Helm 차트 패키지별 디렉토리 (helm pull로 .tgz 보관)
│   │   ├── kube-prometheus-stack/
│   │   │   ├── values.yaml                   # 차트 설정값
│   │   │   ├── README.md                     # 패키지 설명 (용도/버전/주요 옵션)
│   │   │   └── kube-prometheus-stack-*.tgz   # helm pull로 받은 차트 패키지
│   │   ├── tempo/
│   │   │   ├── values.yaml
│   │   │   ├── README.md
│   │   │   └── tempo-*.tgz
│   │   ├── loki/
│   │   │   ├── values.yaml
│   │   │   ├── README.md
│   │   │   └── loki-*.tgz
│   │   └── opentelemetry-collector/
│   │       ├── values.yaml
│   │       ├── README.md
│   │       └── opentelemetry-collector-*.tgz
│   │
│   ├── k8s/                                  # Helm 외 직접 관리 리소스
│   │   ├── namespace.yaml
│   │   └── apps/                             # 서비스 Deployment/Service/ConfigMap
│   │
│   └── grafana-dashboards/                   # JSON 대시보드 (ConfigMap provisioning)
│
├── build/
│   └── Dockerfile                            # 공용 멀티스테이지 빌드
│
├── scripts/
│   ├── cluster-up.sh                         # Docker Desktop K8s 사전 점검 + addon(metrics-server) 설치
│   ├── helm-repos.sh                         # helm repo add
│   ├── install-kube-prometheus-stack.sh      # kps 단독 설치
│   ├── install-tempo.sh                      # tempo 단독 설치
│   ├── install-loki.sh                       # loki 단독 설치
│   ├── install-stack.sh                      # 관측 스택 통합 설치 (예정)
│   ├── build-images.sh                       # 로컬 docker 기반 이미지 빌드 (예정)
│   └── deploy-apps.sh                        # kubectl apply deploy/k8s/apps (예정)
│
├── docs/                                     # 주제별 학습 노트 (대화 중 정리한 설명을 주제별 디렉토리로 분류)
│   ├── README.md                            # docs 인덱스
│   └── <주제>/                              # 예: cluster/, otel/, helm/ ...
│       └── <항목>.md                        # 예: metrics-server.md, make-cluster-up.md
├── go.mod
├── Makefile
├── CLAUDE.md
└── CLAUDE_STRUCT.md
```

## 설치 순서

0. Docker Desktop GUI → Settings → Kubernetes → "Enable Kubernetes" 활성화 (사용자 직접)
1. `make cluster-up` — kubectl context 점검 + metrics-server 설치/패치
2. `make helm-repos` — Helm repo 등록
3. `make namespace` — 네임스페이스 생성
4. `make install-stack` — 관측 스택 설치
   1. kube-prometheus-stack (Prometheus + Grafana)
   2. tempo
   3. loki
   4. opentelemetry-collector (exporter가 tempo/loki/prometheus를 가리키도록 설정)
5. Grafana datasource/dashboard 는 helm values 의 provisioning 으로 관리 (수동 적용 불필요)
6. `make build-images` — 서비스 이미지 빌드
7. `make deploy-apps` — 앱 배포

## Makefile 사용법

스크립트는 모두 `Makefile`을 통해 실행한다. 내부적으로 `scripts/*.sh`를 호출한다.

| 타겟 | 동작 | 관련 Phase |
|---|---|---|
| `make setup` | 클러스터 점검 → Helm repo → 네임스페이스 → 관측 스택(Collector 포함) 설치 | Phase 1~3 |
| `make cluster-up` | Docker Desktop K8s 사전 점검 + metrics-server 설치 | 1-1, 1-2 |
| `make helm-repos` | Helm repo 등록 | 1-3 |
| `make namespace` | 네임스페이스 생성 | 1-4 |
| `make install-stack` | 관측 스택 설치 (kube-prometheus-stack → tempo → loki → collector) | Phase 2~3 |
| `make install-kps` | kube-prometheus-stack 단독 설치/업그레이드 | 2-1 |
| `make install-tempo` | tempo 단독 설치/업그레이드 | 2-2 |
| `make install-loki` | loki 단독 설치/업그레이드 | 2-3 |
| `make build-images` | 서비스 이미지 빌드 (로컬 `docker build`) | 6-2 |
| `make deploy-apps` | 앱 매니페스트 배포 | 6-4 |
| `make deploy` | `build-images` + `deploy-apps` | Phase 6 |
| `make all` | `setup` + `deploy` (전체 초기화) | Phase 1~6 |
| `make clean` | 앱 리소스 제거 | - |
| `make help` | 타겟 목록 출력 | - |

> 클러스터 자체의 기동/중지는 Docker Desktop GUI 의 Settings → Kubernetes 에서 수행한다 (Makefile 에 `down` 타겟 없음).

### 권장 흐름

```bash
make setup        # 관측 스택까지 기동
# ... 앱 개발 완료 후 ...
make deploy       # 앱 빌드 + 배포
```

## 실습 범위

1. Trace — 3-tier 체인 간 context propagation, span attribute, event
2. Metric — RED (Rate, Error, Duration) 메트릭, custom counter/histogram
3. Log — 구조화 로그 + trace_id 주입, Grafana에서 trace ↔ log 점프
4. Correlation — Grafana에서 Metric → Trace → Log 연결 흐름 확인

## 작업 계획

작업 계획(Phase별 체크리스트)은 `./CLAUDE_PLAN.md`를 참조한다.
