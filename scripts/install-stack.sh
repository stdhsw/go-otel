#!/usr/bin/env bash
# 관측 스택 일괄 설치 스크립트.
#
# 순서가 중요하다 — kube-prometheus-stack 을 먼저 올려서 Prometheus Operator(CRDs: ServiceMonitor 등)
# 가 준비된 뒤에 tempo / loki / opentelemetry-collector 를 설치한다.
# (collector 의 ServiceMonitor 가 ServiceMonitor CRD 부재 시 install 실패하므로)
#
# 사용 예:
#   make install-stack
#   bash scripts/install-stack.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[install-stack] 1/4 kube-prometheus-stack"
bash "${SCRIPT_DIR}/install-kube-prometheus-stack.sh"

echo "[install-stack] 2/4 tempo"
bash "${SCRIPT_DIR}/install-tempo.sh"

echo "[install-stack] 3/4 loki"
bash "${SCRIPT_DIR}/install-loki.sh"

echo "[install-stack] 4/4 opentelemetry-collector"
bash "${SCRIPT_DIR}/install-opentelemetry-collector.sh"

echo "[install-stack] 완료"
