#!/usr/bin/env bash
# kube-prometheus-stack 을 observability 네임스페이스에 설치한다.
#
# 프로젝트 규약에 따라 차트는 사전 `helm pull` 로 받아 둔
# deploy/helm/kube-prometheus-stack/*.tgz 파일을 사용한다 (버전 고정).
#
# 사용 예:
#   make install-kps
#   NAMESPACE=observability bash scripts/install-kube-prometheus-stack.sh

set -euo pipefail

RELEASE="${KPS_RELEASE:-kps}"
NAMESPACE="${NAMESPACE:-observability}"
CHART_DIR="deploy/helm/kube-prometheus-stack"
VALUES="${CHART_DIR}/values.yaml"

# 버전 고정된 차트 tgz 자동 탐색
CHART_TGZ="$(ls -1 ${CHART_DIR}/kube-prometheus-stack-*.tgz 2>/dev/null | head -n1 || true)"
if [[ -z "${CHART_TGZ}" ]]; then
  echo "[install-kps] ❌ ${CHART_DIR}/kube-prometheus-stack-*.tgz 가 없습니다. 'helm pull' 을 먼저 수행하세요." >&2
  exit 1
fi

echo "[install-kps] release=${RELEASE}, namespace=${NAMESPACE}, chart=${CHART_TGZ}"

# 네임스페이스가 없으면 helm 이 생성하도록 --create-namespace 부여
helm upgrade --install "${RELEASE}" "${CHART_TGZ}" \
  --namespace "${NAMESPACE}" \
  --create-namespace \
  -f "${VALUES}" \
  --wait --timeout 10m

echo "[install-kps] 완료. 상태 확인:"
kubectl get pods -n "${NAMESPACE}" -l "release=${RELEASE}" || true
kubectl get svc  -n "${NAMESPACE}" -l "release=${RELEASE}" || true
