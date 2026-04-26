# go-otel 실습용 Makefile
#
# 모든 타겟은 내부적으로 scripts/*.sh 또는 kubectl/helm 명령을 호출한다.
# 전체 초기화는 `make all`, 관측 스택만 올리려면 `make setup`,
# 앱만 재배포하려면 `make deploy` 를 사용한다.
#
# 클러스터: Docker Desktop Kubernetes (context: docker-desktop)
#   - 클러스터 자체의 기동/중지는 Docker Desktop GUI 에서 수행한다.
#   - 본 Makefile 은 클러스터가 이미 떠 있다고 가정한다.
#
# ─────────────────────────────────────────────────────────────────────────────
# 작업 순서 (처음부터 끝까지 / 새 환경에서 재현할 때 이 순서대로)
# ─────────────────────────────────────────────────────────────────────────────
#
# [Phase 0] 사전 준비 (사용자 직접)
#   1. Docker Desktop GUI → Settings → Kubernetes → "Enable Kubernetes" 체크
#   2. kubectl config use-context docker-desktop
#
# [Phase 1] 클러스터 환경 구성
#   3. make cluster-up      # metrics-server 설치 + --kubelet-insecure-tls 패치
#   4. make helm-repos      # prometheus-community / grafana / open-telemetry repo 등록
#   5. make namespace       # observability / apps 네임스페이스 생성
#
# [Phase 2] 관측 백엔드 설치 (순서 중요 — kps 먼저, 뒤에 tempo/loki)
#   6. make install-kps     # kube-prometheus-stack (Prometheus + Grafana + kube-state-metrics 등)
#                           # 첫 설치는 2~5분 소요 (--wait --timeout 10m)
#   7. make install-tempo   # Tempo (single-binary). OTLP :4317/:4318, HTTP query :3200
#   8. make install-loki    # Loki (single-binary). HTTP :3100, gRPC :9095
#                           # auth_enabled=false, replication_factor=1
#
#   * 또는 6~8 + collector 를 한 번에: make install-stack
#
# [Phase 2-4] Grafana 접속 + datasource 연결 확인
#   9. make ui              # Grafana 포트포워딩 (백그라운드)
#                           # Docker Desktop K8s 는 NodePort 를 호스트로 자동 노출하지 않으므로 필요.
#                           # 중단은 make ui-down, 상태는 make ui-status.
#  10. http://localhost:30080 접속 (admin/admin)
#      → Connections → Data sources → Prometheus / Tempo / Loki 각각 "Save & Test"
#      (values.yaml 에 provisioning 으로 자동 등록되어 있음 — 동작만 확인)
#
# [Phase 3] OpenTelemetry Collector 설치 (예정)
#  11. make install-collector — opentelemetry-collector (contrib)
#                              # receiver: OTLP, exporter: prometheus(:8889 pull) / otlp/tempo / otlphttp/loki
#                              # ServiceMonitor 가 자동 생성되어 kps Prometheus 가 메트릭을 가져간다.
#
# [Phase 4~5] Go 앱 개발
#   11. go mod init / internal/{otel,httpx,grpcx,config} 작성
#   12. cmd/{api-gateway,order-service,payment-service} 구현
#
# [Phase 6] 컨테이너 빌드 & 배포
#   13. make build-images   # 로컬 docker build
#   14. make deploy-apps    # kubectl apply -f deploy/k8s/apps/
#       (또는 13~14 한 번에: make deploy)
#
# [Phase 7~10] 실습
#   15. Trace / Metric / Log / Correlation 확인 (Grafana)
#
# 한 줄 요약:
#   make cluster-up && make helm-repos && make namespace && make install-stack
#   → (앱 개발 후) make deploy
#
# 자세한 단계별 진행 상황은 ./CLAUDE_PLAN.md 를 참고한다.
# ─────────────────────────────────────────────────────────────────────────────

SHELL := /usr/bin/env bash

# 프로젝트 루트 기준 경로
SCRIPTS_DIR := scripts
K8S_DIR     := deploy/k8s

.PHONY: help setup all \
        cluster-up helm-repos namespace install-stack install-kps install-tempo install-loki install-collector \
        ui ui-down ui-status \
        build-images deploy-apps deploy \
        clean

## help: 타겟 목록 출력
help:
	@echo "사용 가능한 타겟:"
	@echo "  setup         - 클러스터 점검 → Helm repo → 네임스페이스 → 관측 스택 설치 (Phase 1~3)"
	@echo "  all           - setup + deploy (전체 초기화, Phase 1~6)"
	@echo "  cluster-up    - Docker Desktop K8s 사전 점검 + addon(metrics-server) 설치 (1-1, 1-2)"
	@echo "  helm-repos    - Helm repo 등록 (1-3)"
	@echo "  namespace     - 네임스페이스 생성 (1-4)"
	@echo "  install-stack - 관측 스택 설치 (Phase 2~3)"
	@echo "  install-kps   - kube-prometheus-stack 단독 설치 (2-1)"
	@echo "  install-tempo - tempo (single-binary) 단독 설치 (2-2)"
	@echo "  install-loki  - loki (single-binary) 단독 설치 (2-3)"
	@echo "  install-collector - opentelemetry-collector 단독 설치 (3-1)"
	@echo "  ui            - Grafana 포트포워딩 시작 → http://localhost:30080"
	@echo "  ui-down       - Grafana 포트포워딩 중단"
	@echo "  ui-status     - Grafana 포트포워딩 상태 확인"
	@echo "  build-images  - 서비스 이미지 빌드 (6-2, 로컬 docker)"
	@echo "  deploy-apps   - 앱 매니페스트 배포 (6-4)"
	@echo "  deploy        - build-images + deploy-apps (Phase 6)"
	@echo "  clean         - 앱 리소스 제거"

## setup: 관측 스택까지 기동 (Phase 1~3)
setup: cluster-up helm-repos namespace install-stack

## all: 전체 초기화 (Phase 1~6)
all: setup deploy

## cluster-up: Docker Desktop K8s 사전 점검 + addon 설치
cluster-up:
	@bash $(SCRIPTS_DIR)/cluster-up.sh

## helm-repos: Helm repo 등록
helm-repos:
	@bash $(SCRIPTS_DIR)/helm-repos.sh

## namespace: 관측/앱 네임스페이스 생성
namespace:
	@kubectl apply -f $(K8S_DIR)/namespace.yaml

## install-stack: 관측 스택 설치 (kube-prometheus-stack → tempo → loki → collector)
install-stack:
	@bash $(SCRIPTS_DIR)/install-stack.sh

## install-kps: kube-prometheus-stack 단독 설치 (2-1)
install-kps:
	@bash $(SCRIPTS_DIR)/install-kube-prometheus-stack.sh

## install-tempo: tempo (single-binary) 단독 설치 (2-2)
install-tempo:
	@bash $(SCRIPTS_DIR)/install-tempo.sh

## install-loki: loki (single-binary) 단독 설치 (2-3)
install-loki:
	@bash $(SCRIPTS_DIR)/install-loki.sh

## install-collector: opentelemetry-collector (contrib) 단독 설치 (3-1)
install-collector:
	@bash $(SCRIPTS_DIR)/install-opentelemetry-collector.sh

## ui: Grafana 포트포워딩 시작 (백그라운드) — Docker Desktop K8s NodePort 미노출 우회
ui:
	@bash $(SCRIPTS_DIR)/port-forward.sh up

## ui-down: Grafana 포트포워딩 중단
ui-down:
	@bash $(SCRIPTS_DIR)/port-forward.sh down

## ui-status: Grafana 포트포워딩 상태
ui-status:
	@bash $(SCRIPTS_DIR)/port-forward.sh status

## build-images: 로컬 docker 기반 서비스 이미지 빌드
build-images:
	@bash $(SCRIPTS_DIR)/build-images.sh

## deploy-apps: 앱 매니페스트 배포
deploy-apps:
	@bash $(SCRIPTS_DIR)/deploy-apps.sh

## deploy: 이미지 빌드 + 앱 배포
deploy: build-images deploy-apps

## clean: 앱 리소스 제거 (네임스페이스 apps 하위)
clean:
	@kubectl delete -f $(K8S_DIR)/apps --ignore-not-found=true || true
