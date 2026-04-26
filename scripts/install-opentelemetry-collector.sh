#!/usr/bin/env bash
# OpenTelemetry Collector (contrib) 를 observability 네임스페이스에 설치한다.
#
# 프로젝트 규약에 따라 차트는 사전 `helm pull` 로 받아 둔
# deploy/helm/opentelemetry-collector/*.tgz 파일을 사용한다 (버전 고정).
#
# 사용 예:
#   make install-collector
#   NAMESPACE=observability bash scripts/install-opentelemetry-collector.sh

set -euo pipefail

RELEASE="${COLLECTOR_RELEASE:-otel-collector}"
NAMESPACE="${NAMESPACE:-observability}"
CHART_DIR="deploy/helm/opentelemetry-collector"
VALUES="${CHART_DIR}/values.yaml"

CHART_TGZ="$(ls -1 ${CHART_DIR}/opentelemetry-collector-*.tgz 2>/dev/null | head -n1 || true)"
if [[ -z "${CHART_TGZ}" ]]; then
  echo "[install-collector] ❌ ${CHART_DIR}/opentelemetry-collector-*.tgz 가 없습니다. 'helm pull' 을 먼저 수행하세요." >&2
  exit 1
fi

echo "[install-collector] release=${RELEASE}, namespace=${NAMESPACE}, chart=${CHART_TGZ}"

helm upgrade --install "${RELEASE}" "${CHART_TGZ}" \
  --namespace "${NAMESPACE}" \
  --create-namespace \
  -f "${VALUES}" \
  --wait --timeout 10m

echo "[install-collector] 완료. 상태 확인:"
kubectl get pods         -n "${NAMESPACE}" -l "app.kubernetes.io/instance=${RELEASE}" || true
kubectl get svc          -n "${NAMESPACE}" -l "app.kubernetes.io/instance=${RELEASE}" || true
kubectl get servicemonitor -n "${NAMESPACE}" -l "app.kubernetes.io/instance=${RELEASE}" || true
