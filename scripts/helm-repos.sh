#!/usr/bin/env bash
# 관측 스택 설치에 필요한 Helm repo를 등록한다.
#   - prometheus-community : kube-prometheus-stack (Prometheus + Grafana)
#   - grafana              : tempo, loki
#   - open-telemetry       : opentelemetry-collector
# 차트 자체는 별도로 보관하지 않고 원격 repo에서 직접 가져와 설치한다.

set -euo pipefail

echo "[helm-repos] Helm repo 등록"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add open-telemetry https://open-telemetry.github.io/opentelemetry-helm-charts

echo "[helm-repos] repo 인덱스 업데이트"
helm repo update

echo "[helm-repos] 완료"
