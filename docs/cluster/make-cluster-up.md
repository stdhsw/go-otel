# `make cluster-up`

Docker Desktop Kubernetes 클러스터를 본 프로젝트가 사용할 수 있는 상태로 준비하는 Makefile 타겟. 내부적으로 `scripts/cluster-up.sh` 를 실행한다.

## 전제

- Docker Desktop GUI → Settings → Kubernetes → **Enable Kubernetes** 가 체크되어 클러스터가 이미 기동되어 있어야 한다.
- `kubectl config current-context` 가 `docker-desktop` 이어야 한다.

> 클러스터 자체의 기동/중지는 GUI 에서만 한다. 본 타겟은 "이미 떠 있는 클러스터에 필요한 것을 얹는" 역할만 수행한다.

## 수행 작업

### 1. kubectl context 검증

현재 context 가 `docker-desktop` 이 아니면 즉시 실패한다. 이전에 사용하던 다른 클러스터(예: minikube `go-otel`)에 잘못 설치되는 사고를 방지한다.

```bash
CURRENT_CTX="$(kubectl config current-context)"
if [[ "${CURRENT_CTX}" != "docker-desktop" ]]; then
  exit 1
fi
```

### 2. 노드 Ready 상태 확인

```bash
kubectl get nodes
```

control-plane 노드가 `Ready` 상태인지 눈으로 확인한다.

### 3. metrics-server 설치 + 패치

공식 manifest 를 적용한 뒤, Docker Desktop K8s 의 self-signed kubelet 인증서 문제를 우회하기 위해 `--kubelet-insecure-tls` 인자를 deployment 에 추가한다.

```bash
# 설치 (이미 있으면 갱신)
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# 인증서 우회 인자 추가 (idempotent — 이미 있으면 건너뜀)
kubectl -n kube-system patch deployment metrics-server --type='json' \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

metrics-server 의 역할과 왜 이 패치가 필요한지는 [metrics-server.md](./metrics-server.md) 참고.

## 왜 minikube 와 다르게 직접 설치하나

- **minikube** 는 `minikube addons enable metrics-server` 한 줄이면 된다.
- **Docker Desktop K8s** 는 그런 addon 시스템이 없다. 그래서 공식 manifest 를 직접 `kubectl apply` 하고, 인증서 패치까지 스크립트가 알아서 해 준다.

## 멱등성 (idempotent)

- `kubectl apply` 는 본래 멱등하므로 여러 번 실행해도 안전하다.
- `--kubelet-insecure-tls` 패치는 이미 적용되어 있으면 건너뛴다.
- 따라서 클러스터를 재기동했을 때도 그냥 `make cluster-up` 한 번 더 돌리면 된다.

## 관련 파일

- `Makefile` — `cluster-up` 타겟 정의
- `scripts/cluster-up.sh` — 실제 동작
- `CLAUDE_PLAN.md` — Phase 1-2 항목과 연관
