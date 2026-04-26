# tempo

Grafana Tempo single-binary 차트. 분산 추적(trace) 데이터를 받아 저장하고 질의하는
백엔드를 한 개의 파드(StatefulSet replicas=1)로 띄운다.

## Tempo 란?

**Tempo 는 Grafana Labs 가 만든 오픈소스 "분산 추적(distributed tracing) 백엔드"** 이다.
Prometheus 가 메트릭을, Loki 가 로그를 저장하는 것과 같은 역할을 trace 데이터에 대해 수행한다.

### 분산 추적이 필요한 이유

마이크로서비스 환경에서는 사용자 요청 한 건이 여러 서비스(api-gateway → order →
payment …)를 거친다. 어디서 느려졌는지, 어느 서비스에서 에러가 났는지를 파악하려면
요청 단위로 각 서비스의 호출 시간·인과 관계를 묶어 볼 수 있어야 한다. 이것을
"trace" 라 하고, trace 안의 개별 호출 한 건을 "span" 이라 부른다.

Tempo 는 이 trace/span 데이터를 대량으로 받아 저장하고, trace ID 로 빠르게 조회할 수
있게 해 준다.

### OpenTelemetry 와의 관계

OpenTelemetry(OTel) 는 trace/metric/log 를 **계측·수집·전송하는 표준** 이고,
Tempo 는 그 trace 를 받아 **저장·조회하는 백엔드** 이다. 둘은 경쟁 관계가 아니라
파이프라인의 다른 단계를 담당한다.

```
[Go 앱: OTel SDK]
       │  OTLP (gRPC/HTTP)
       ▼
[OpenTelemetry Collector]
       │  OTLP
       ▼
[Tempo]  ←── Grafana 에서 조회
```

Tempo 자체도 OTLP receiver(gRPC :4317, HTTP :4318) 를 가지고 있어, Collector 가
Tempo 로 trace 를 push 하는 구조가 된다. 본 차트의 `values.yaml` 에서는 OTLP 만
켜고 jaeger / opencensus receiver 는 끈다 (이 프로젝트는 OTel 전용이므로).

### 이 프로젝트에서의 역할

- Phase 5 의 3-tier 서비스(api-gateway → order → payment) 가 만든 trace 를 저장한다.
- Grafana 의 datasource 로 연결해, 메트릭에서 trace 로 점프하는 "Metric → Trace"
  상관관계 실습(Phase 10)의 trace 측 백엔드를 담당한다.
- single-binary 모드로 띄우므로 운영용 microservice 모드(`tempo-distributed`)
  대비 리소스가 가볍고, 학습에 충분하다.

## 출처

- Repo: `https://grafana.github.io/helm-charts`
- ArtifactHub: `https://artifacthub.io/packages/helm/grafana/tempo`
- 버전: `1.24.3` (app `2.9.0`)

## 재현

```bash
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update grafana
helm pull grafana/tempo \
  --version 1.24.3 \
  --destination deploy/helm/tempo
```
