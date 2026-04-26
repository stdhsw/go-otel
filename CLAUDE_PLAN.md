# 프로젝트 작업 계획

작업 완료 시 체크박스에 표시한다.

## 다음 시작점 (2026-04-25 마감 기준)

### 오늘까지 완료된 것

**클러스터 환경 전환 (minikube → Docker Desktop K8s) 완료 + 관측 백엔드 3종 설치 완료.**

| 항목 | 상태 |
|---|---|
| Docker Desktop Kubernetes 활성화 | ✅ |
| `make cluster-up` (metrics-server 설치 + 패치) | ✅ |
| `make helm-repos` | ✅ |
| `make namespace` (`observability`, `apps`) | ✅ |
| `make install-kps` (kube-prometheus-stack 84.0.0) | ✅ helm release `deployed` |
| `make install-tempo` (Tempo 1.24.3 single-binary) | ✅ |
| `make install-loki` (Loki 7.0.0 SingleBinary) | ✅ |
| `make ui` 헬퍼 (port-forward 우회 — Docker Desktop K8s NodePort 미노출 이슈) | ✅ 작성 완료, 미검증 |

### 다음에 할 일 — Phase 2-4 부터

**즉시 실행할 명령:**
```bash
# 1. 클러스터가 살아있는지 빠르게 확인
kubectl get pods -n observability
# 모두 Running 상태여야 함 (kps-grafana, kps-*, prometheus-..., tempo-0, loki-0)

# 2. Grafana 포트포워딩 시작
make ui
# → http://localhost:30080 (admin/admin)
```

**그 다음 — Phase 2-4 (Grafana datasource 연결 확인):**
1. 브라우저에서 `http://localhost:30080` 접속, `admin/admin` 로그인 (변경 요구되면 Skip)
2. 좌측 메뉴 → Connections → Data sources
3. provisioning 된 3개 datasource 확인:
   - **Prometheus** (uid: `prometheus`)
   - **Tempo** (uid: `tempo`)
   - **Loki** (uid: `loki`)
4. 각각 클릭 → 페이지 맨 아래 **Save & Test** → 모두 ✅ 떠야 정상

### Phase 2-4 진행 시 참고 (values 에 이미 반영됨)
- `kube-prometheus-stack` values 의 `grafana.datasources.datasources.yaml` 에 3개 datasource provisioning, 각각 `uid: prometheus|tempo|loki` 명시.
- Tempo HTTP 포트는 **3200** (3100 아님), Loki HTTP 포트는 **3100**.

### Phase 2-4 완료 후 다음 단계
**Phase 3 — OpenTelemetry Collector 설치** (`deploy/helm/opentelemetry-collector/values.yaml` 작성부터).

---

### 환경 메모
- 호스트: macOS Tahoe, Docker Desktop (CPU 8 / RAM 16GB)
- 클러스터: Docker Desktop Kubernetes (kind 기반), context = `docker-desktop`
- **NodePort 직접 노출 안 됨** — `make ui` 로 port-forward (자세한 내용: `docs/issues/nodeport-not-exposed.md`)

### 백엔드 버전/포트 요약
| 백엔드 | 차트 버전 | 주요 포트 |
|---|---|---|
| kube-prometheus-stack | 84.0.0 | Grafana 80 (NodePort 30080 — 미노출), Prometheus 9090 |
| Tempo | 1.24.3 | OTLP 4317/4318, HTTP query 3200 |
| Loki | 7.0.0 | HTTP 3100, gRPC 9095 |
- Loki: `auth_enabled=false`, filesystem 스토리지, `replication_factor=1`, SimpleScalable(write/read/backend) replicas=0 명시(필수), gateway/chunksCache/resultsCache/lokiCanary/test/minio 비활성.

## Phase 1. 환경 구성
- [x] 1-1. 클러스터 점검/addon 설치 스크립트 작성 (`scripts/cluster-up.sh`) — Docker Desktop K8s 기반
- [x] 1-2. Docker Desktop K8s 활성화 + addon(metrics-server) 설치 — `make cluster-up` 실행 완료 (2026-04-25)
- [x] 1-3. Helm repo 등록 스크립트 작성 (`scripts/helm-repos.sh`)
- [x] 1-4. 네임스페이스 매니페스트 작성 및 적용 (`deploy/k8s/namespace.yaml`)
- [x] 1-5. Makefile 작성 (`setup`, `cluster-up`, `helm-repos`, `namespace`, `install-stack`, `deploy`, `ui` 등)
- [x] 1-6. (추가) port-forward 헬퍼 작성 — Docker Desktop K8s NodePort 미노출 이슈 우회 (`scripts/port-forward.sh` + `make ui`/`ui-down`/`ui-status`)

## Phase 2. 관측 백엔드 설치
- [x] 2-1. kube-prometheus-stack 84.0.0 설치 완료 (helm release `kps` deployed, 2026-04-25)
- [x] 2-2. Tempo 1.24.3 설치 완료 (helm release `tempo` deployed, 2026-04-25)
- [x] 2-3. Loki 7.0.0 설치 완료 (helm release `loki` deployed, 2026-04-25)
- [x] 2-4. Grafana datasource 연결 확인 (Prometheus/Tempo/Loki) — Save & Test 완료 (2026-04-26)

## Phase 3. OpenTelemetry Collector 설치
- [x] 3-1. Collector values 작성 (`deploy/helm/opentelemetry-collector/values.yaml`)
       - receiver: OTLP(gRPC 4317 / HTTP 4318)
       - exporter: prometheus(:8889 pull) / otlp/tempo / otlphttp/loki
       - ServiceMonitor 자동 생성 (kps 가 자동 발견)
- [x] 3-2. Collector 설치 및 헬스 확인 — `otel-collector` release deployed (2026-04-26)
       - Pod 1/1 Running, Service 4317/4318/8888/8889 노출, ServiceMonitor 등록됨
- [x] 3-3. 전체 스택 설치 스크립트 통합 (`scripts/install-stack.sh`)

## Phase 4. Go 프로젝트 기반 구축
- [ ] 4-1. `go mod init` 및 디렉토리 스캐폴딩
- [ ] 4-2. `internal/config` — 환경변수 로딩
- [ ] 4-3. `internal/otel` — TracerProvider/MeterProvider/LoggerProvider 초기화
- [ ] 4-4. `internal/httpx` — otelhttp 미들웨어
- [ ] 4-5. `internal/grpcx` — otelgrpc 인터셉터

## Phase 5. 서비스 개발
- [ ] 5-1. payment-service 구현 (gRPC 서버)
- [ ] 5-2. order-service 구현 (gRPC 서버 + payment 호출 클라이언트)
- [ ] 5-3. api-gateway 구현 (HTTP 서버 + order 호출 클라이언트)
- [ ] 5-4. 로컬 동작 확인

## Phase 6. 컨테이너 이미지 및 배포
- [ ] 6-1. 공용 Dockerfile 작성 (`build/Dockerfile`)
- [ ] 6-2. 이미지 빌드 스크립트 작성 (`scripts/build-images.sh`)
- [ ] 6-3. 앱 k8s 매니페스트 작성 (`deploy/k8s/apps/`)
- [ ] 6-4. 앱 배포 스크립트 작성 (`scripts/deploy-apps.sh`)
- [ ] 6-5. 클러스터 배포 및 동작 확인

## Phase 7. 실습 — Trace
- [ ] 7-1. 3-tier 체인 trace propagation 확인 (Grafana Tempo)
- [ ] 7-2. 커스텀 span attribute / event 추가

## Phase 8. 실습 — Metric
- [ ] 8-1. RED 메트릭 자동 수집 확인
- [ ] 8-2. 커스텀 counter/histogram 추가

## Phase 9. 실습 — Log
- [ ] 9-1. 구조화 로그 + trace_id 주입
- [ ] 9-2. Loki에서 로그 조회 확인

## Phase 10. 실습 — Correlation
> Grafana 대시보드/차트 작업은 앱이 실제로 telemetry 를 내보내기 시작한 뒤(Phase 5~9 완료 후)에 진행한다.
> 데이터가 없는 상태에서 미리 만들지 않는다.
- [ ] 10-1. Grafana 대시보드 작성 (`deploy/grafana-dashboards/`) — 데이터 발생 후 진행
- [ ] 10-2. Metric → Trace → Log 점프 동작 확인 — 데이터 발생 후 진행
