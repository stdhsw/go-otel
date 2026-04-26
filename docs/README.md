# docs

go-otel 실습을 진행하면서 학습한 내용과 마주친 이슈를 주제별로 정리한 문서 모음.

## 디렉토리 구성

| 디렉토리 | 주제 |
|---|---|
| [cluster/](./cluster/) | Kubernetes 클러스터 환경 (Docker Desktop K8s, addon 등) |
| [issues/](./issues/) | 실습 중 마주친 문제와 진단/해결 기록 |

## 문서 목록

### cluster

- [make-cluster-up.md](./cluster/make-cluster-up.md) — `make cluster-up` 타겟이 수행하는 작업 분해
- [metrics-server.md](./cluster/metrics-server.md) — metrics-server 의 역할, 동작 구조, Prometheus 와의 차이

### issues

- [nodeport-not-exposed.md](./issues/nodeport-not-exposed.md) — Docker Desktop K8s 에서 NodePort 가 localhost 로 노출되지 않는 문제 (2026-04-25)
