# metrics-server

Kubernetes 클러스터에서 노드와 Pod 의 **CPU / 메모리 사용량(리소스 메트릭)** 을 수집·제공하는 공식 애드온.

## 동작 구조

```
kubelet (각 노드)
   │  /metrics/resource 엔드포인트
   ▼
metrics-server  (메모리에 최신값만 저장)
   │  Aggregated API 로 노출
   ▼
Kubernetes API (metrics.k8s.io)
   │
   ├─ kubectl top
   ├─ HPA / VPA
   └─ 스케줄러
```

- 각 노드의 **kubelet** 에 내장된 cAdvisor 가 컨테이너의 CPU/메모리 사용량을 수집한다.
- metrics-server 가 주기적(기본 15초)으로 모든 kubelet 을 긁어와 **메모리에만** 저장한다.
- 그 데이터를 Kubernetes API 의 일부인 `metrics.k8s.io` 라는 **Aggregated API** 로 노출한다.
- 영속 저장소가 없어 과거 이력은 보관하지 않는다 (그건 Prometheus 의 역할).

## metrics-server 가 있어야 동작하는 것들

| 기능 | 설명 |
|---|---|
| `kubectl top node` / `kubectl top pod` | CLI 에서 리소스 사용량 즉시 확인 |
| **HPA** (HorizontalPodAutoscaler) | CPU/메모리 기반 오토스케일링의 기본 데이터 소스 |
| **VPA** (VerticalPodAutoscaler) | Pod 리소스 권장값 계산 |
| 스케줄러의 일부 의사결정 | 리소스 압박 상황 판단 |
| Grafana 의 일부 패널 | "현재 사용량" 형태의 즉석 패널 |

## Prometheus 와의 차이

본 프로젝트는 `kube-prometheus-stack` 으로 Prometheus 도 설치하지만, metrics-server 와는 역할이 다르다.

| 항목 | metrics-server | Prometheus |
|---|---|---|
| 용도 | **Kubernetes 내부 컨트롤** (HPA, top) | **관측·분석·알림** (대시보드, 쿼리) |
| 저장 | 메모리 (최신값만) | 디스크 (시계열 이력) |
| API | `metrics.k8s.io` (k8s API 표준) | PromQL / HTTP |
| 메트릭 종류 | CPU/메모리만 | 무제한 (앱 커스텀 메트릭 포함) |

→ HPA 같은 **컨트롤러**는 metrics-server 가 필요하고, 사람이 보는 **대시보드**는 Prometheus 가 필요하다. 둘 다 설치하는 것이 일반적.

## Docker Desktop K8s 에서의 특이사항

### 1. 직접 설치해야 한다

minikube 의 `minikube addons enable metrics-server` 같은 한 줄 설치가 없다. 공식 manifest 를 직접 적용해야 한다.

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

### 2. self-signed 인증서 우회 패치가 필요하다

Docker Desktop 의 kubelet 은 self-signed 인증서를 사용한다. metrics-server 가 기본 설정으로는 kubelet 과 TLS 핸드셰이크를 못 하므로, deployment 에 다음 인자를 추가해야 한다.

```yaml
args:
  - --kubelet-insecure-tls
```

이 두 작업은 [`make cluster-up`](./make-cluster-up.md) 이 한 번에 처리한다.

## 동작 확인

설치/패치 후 메트릭이 올라오는지 확인:

```bash
kubectl -n kube-system get deployment metrics-server
kubectl -n kube-system get pods -l k8s-app=metrics-server
kubectl top node
kubectl top pod -A
```

`kubectl top` 은 metrics-server pod 가 Ready 가 된 뒤 약 15~30초 정도 지나야 값이 나오기 시작한다.

## 참고

- 공식 저장소: https://github.com/kubernetes-sigs/metrics-server
- 본 프로젝트에서의 설치 위치: `scripts/cluster-up.sh`
