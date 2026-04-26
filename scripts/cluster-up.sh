#!/usr/bin/env bash
# Docker Desktop Kubernetes 클러스터 사전 점검 및 addon 설치.
#
# 전제:
#   - Docker Desktop GUI 의 Settings → Kubernetes 에서 "Enable Kubernetes" 가
#     체크되어 클러스터가 기동되어 있어야 한다.
#   - kubectl context 가 docker-desktop 으로 설정되어 있어야 한다.
#       kubectl config use-context docker-desktop
#
# 본 스크립트가 수행하는 작업:
#   1. kubectl context 가 docker-desktop 인지 확인
#   2. 노드 Ready 상태 확인
#   3. metrics-server 설치 (Docker Desktop 의 self-signed kubelet 인증서를 우회하기 위해
#      --kubelet-insecure-tls 인자를 추가 패치)
#
# 사용 예:
#   make cluster-up
#   bash scripts/cluster-up.sh

set -euo pipefail

EXPECTED_CTX="docker-desktop"

echo "[cluster-up] kubectl context 확인"
CURRENT_CTX="$(kubectl config current-context 2>/dev/null || true)"
if [[ "${CURRENT_CTX}" != "${EXPECTED_CTX}" ]]; then
  echo "[cluster-up] ❌ 현재 context: '${CURRENT_CTX}', 기대: '${EXPECTED_CTX}'." >&2
  echo "[cluster-up]   Docker Desktop → Settings → Kubernetes 가 활성화되어 있는지," >&2
  echo "[cluster-up]   'kubectl config use-context docker-desktop' 를 적용했는지 확인하세요." >&2
  exit 1
fi

echo "[cluster-up] 노드 상태"
kubectl get nodes

echo "[cluster-up] metrics-server 설치 (이미 있으면 갱신만 됨)"
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Docker Desktop K8s 의 kubelet 은 self-signed 인증서를 사용해
# metrics-server 가 기본 설정으로는 통신 실패한다. 인자를 한 번만 추가한다.
echo "[cluster-up] metrics-server --kubelet-insecure-tls 패치 (idempotent)"
ARGS_JSON="$(kubectl -n kube-system get deployment metrics-server -o jsonpath='{.spec.template.spec.containers[0].args}' 2>/dev/null || echo '[]')"
if echo "${ARGS_JSON}" | grep -q -- '--kubelet-insecure-tls'; then
  echo "[cluster-up]   이미 적용되어 있음, 건너뜀"
else
  kubectl -n kube-system patch deployment metrics-server --type='json' \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
fi

echo "[cluster-up] 완료"
