#!/usr/bin/env bash
# Grafana port-forward 헬퍼 (Docker Desktop K8s NodePort 우회용)
#
# Docker Desktop K8s (kind 기반) 는 NodePort 를 호스트로 자동 노출하지 않는다.
# 그래서 로컬 브라우저에서 Grafana 를 보려면 kubectl port-forward 가 필요한데,
# 이 스크립트가 백그라운드 실행/중단/상태 조회를 한 번에 처리한다.
#
# 사용:
#   make ui           # 백그라운드 실행
#   make ui-down      # 중단
#   make ui-status    # 상태 확인
#
# 직접 호출도 가능:
#   bash scripts/port-forward.sh {up|down|status}

set -euo pipefail

ACTION="${1:-up}"

# 포트포워딩 대상 (지금은 Grafana 단일)
NS="observability"
SVC="kps-grafana"
LOCAL_PORT=30080      # 호스트 → 사용자가 브라우저에서 접근할 포트
REMOTE_PORT=80        # Grafana Service 포트

# 백그라운드 프로세스 PID/로그 보관 위치
PID_FILE="${TMPDIR:-/tmp}/go-otel-grafana.pid"
LOG_FILE="${TMPDIR:-/tmp}/go-otel-grafana.log"

# is_running  현재 port-forward 프로세스가 살아있는지 확인
is_running() {
  [[ -f "${PID_FILE}" ]] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null
}

case "${ACTION}" in
  up)
    if is_running; then
      echo "[ui] 이미 실행 중 (pid=$(cat "${PID_FILE}")) → http://localhost:${LOCAL_PORT}"
      exit 0
    fi
    nohup kubectl -n "${NS}" port-forward "svc/${SVC}" "${LOCAL_PORT}:${REMOTE_PORT}" \
      >"${LOG_FILE}" 2>&1 &
    echo $! > "${PID_FILE}"
    sleep 1
    if is_running; then
      echo "[ui] Grafana → http://localhost:${LOCAL_PORT}  (admin/admin)"
      echo "[ui] pid=$(cat "${PID_FILE}")  log=${LOG_FILE}"
    else
      echo "[ui] 기동 실패 — 로그 확인: ${LOG_FILE}" >&2
      rm -f "${PID_FILE}"
      exit 1
    fi
    ;;
  down)
    if is_running; then
      pid="$(cat "${PID_FILE}")"
      kill "${pid}" 2>/dev/null || true
      rm -f "${PID_FILE}"
      echo "[ui] 중단됨 (pid=${pid})"
    else
      echo "[ui] 실행 중이 아님"
      rm -f "${PID_FILE}"
    fi
    ;;
  status)
    if is_running; then
      echo "[ui] UP    pid=$(cat "${PID_FILE}")  http://localhost:${LOCAL_PORT}"
    else
      echo "[ui] DOWN"
    fi
    ;;
  *)
    echo "Usage: $0 {up|down|status}" >&2
    exit 1
    ;;
esac
