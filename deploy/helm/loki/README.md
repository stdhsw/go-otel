# loki

Grafana Loki 차트 (SingleBinary 모드). 로그(log) 데이터를 받아 저장하고 LogQL 로 질의할 수
있게 해 주는 백엔드를 한 개의 파드(StatefulSet replicas=1)로 띄운다.

## Loki 란?

**Loki 는 Grafana Labs 가 만든 오픈소스 "로그 집계 백엔드"** 이다.
한 마디로 *"Prometheus 처럼 동작하는 로그 저장소"* 라고 부른다.

### 일반 로그 시스템과의 차이

ELK(Elasticsearch + Logstash + Kibana) 같은 전통적인 시스템은 로그 본문 전체를
인덱싱한다. 검색은 강력하지만 저장/연산 비용이 매우 크다.

Loki 는 정반대 접근을 한다.
- **로그 본문은 인덱싱하지 않고**, 압축해서 그대로 보관한다.
- 대신 Prometheus 와 같은 **레이블(label) 만 인덱싱**한다 (예: `app="payment"`,
  `namespace="apps"`).
- 질의할 때는 먼저 레이블로 후보 로그 스트림을 좁히고, 그 안에서 본문을 grep 한다.

이 덕분에 Prometheus 와 동일한 라벨 모델을 공유할 수 있어, **메트릭에서 본 라벨로
바로 로그를 조회**할 수 있다 (Grafana 에서 "Metric → Log" 점프).

### OpenTelemetry 와의 관계

OpenTelemetry(OTel) 는 trace/metric/log 를 **계측·수집·전송하는 표준** 이고,
Loki 는 그 log 를 받아 **저장·조회하는 백엔드** 이다. Tempo(trace), Prometheus(metric)
와 같은 위치에 선다.

```
[Go 앱: OTel SDK / slog]
       │  OTLP logs (gRPC/HTTP)
       ▼
[OpenTelemetry Collector]
       │  Loki exporter (HTTP /loki/api/v1/push)
       ▼
[Loki]   ←── Grafana 에서 LogQL 로 조회
```

OTel Collector 의 `loki` exporter 가 OTel log 레코드를 Loki 의 push API 형식으로
변환해 전달한다. 본 차트의 `values.yaml` 에서는 `auth_enabled: false` 로 두었기
때문에 Collector 는 멀티테넌시 헤더(`X-Scope-OrgID`) 없이 직접 push 할 수 있다.

### 이 프로젝트에서의 역할

- Phase 5 의 3-tier 서비스(api-gateway → order → payment) 가 출력한 구조화 로그를
  저장한다.
- Phase 9 (`Log` 실습) 와 Phase 10 (`Correlation` 실습) 에서, 로그 본문에 주입된
  `trace_id` 를 통해 **로그 → trace 점프** 의 로그 측 백엔드를 담당한다.
- SingleBinary 모드로 띄우므로 SimpleScalable/Distributed 모드 대비 리소스가 가볍고,
  객체 스토리지(MinIO/S3) 없이 로컬 파일시스템만으로 동작한다.

## 출처

- Repo: `https://grafana.github.io/helm-charts`
- ArtifactHub: `https://artifacthub.io/packages/helm/grafana/loki`
- 버전: `7.0.0` (app `3.6.7`)

## 재현

```bash
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update grafana
helm pull grafana/loki \
  --version 7.0.0 \
  --destination deploy/helm/loki
```
