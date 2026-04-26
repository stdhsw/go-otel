---
name: helm-chart-add
description: Helm 차트를 프로젝트의 deploy/helm/ 아래에 패키지별 디렉토리로 추가한다. 사용자가 "helm 추가", "헬름 추가", "헬름 차트 추가하자", "<이름> 차트 가져와줘", "차트 추가해줘", "관측 백엔드 추가" 같은 표현을 쓰면 반드시 이 스킬을 사용한다. ArtifactHub에서 신뢰할 수 있는 차트를 찾아 helm pull로 .tgz를 받고 values.yaml과 README.md를 함께 생성한다. 사용자가 "Helm"이라고 명시하지 않아도 Kubernetes 차트/패키지 추가 의도가 보이면 적극적으로 트리거한다.
---

# helm-chart-add

Helm 차트를 `deploy/helm/<패키지>/` 디렉토리로 추가한다. ArtifactHub에서 신뢰할 수 있는 차트를 찾아 버전을 고정하여 `.tgz`로 보관하고, 프로젝트에서 사용할 `values.yaml`(override 전용)과 `README.md`를 작성한다.

## 핵심 원칙

- **차트는 ArtifactHub에서 찾는다.** 가능하면 `Official` 또는 `Verified Publisher` 배지가 있는 차트를 선택한다. 같은 이름의 차트가 여러 개라면 다운로드 수가 많고 활발히 유지보수되는 것을 우선한다.
- **버전은 항상 고정한다.** `helm pull` 시 반드시 `--version`을 지정한다. latest 추적 금지 — 추후 재현성을 잃는다.
- **차트는 `.tgz`로 보관한다.** `--untar` 옵션을 쓰지 않는다. 압축본을 그대로 두어야 변경 감지와 버전 관리가 쉽다.
- **values.yaml은 override 전용.** 차트 기본값을 그대로 복사해 두지 않는다. 우리가 실제로 바꿀 키만 적는다.
- **사용자가 차트 이름을 알려주면 그것을 우선**하되, 신뢰할 수 있는 출처가 아니면 더 적합한 대안을 한 번 제안한 뒤 사용자의 결정을 따른다.

## 디렉토리 구조

각 차트는 `deploy/helm/<차트명>/` 디렉토리 하나에 모아 둔다.

```
deploy/helm/
└── <차트명>/
    ├── values.yaml          # override 전용 — 우리가 바꿀 값만
    ├── README.md            # 소개 + repo URL + 버전 + 재현 명령
    └── <차트명>-<버전>.tgz   # helm pull로 받은 차트 패키지
```

## 작업 절차

### 1. 차트 정보 확인

사용자가 차트 이름(예: "tempo", "loki", "kube-prometheus-stack")을 알려주면 다음을 확정한다.

- **ArtifactHub에서 검색**: `https://artifacthub.io/packages/search?ts_query_web=<이름>&kind=0` 을 WebFetch로 조회하여 후보를 찾는다. (또는 사용자가 이미 repo URL을 알려준 경우 그것을 사용)
- **선정 기준** (우선순위 순):
  1. `Official` 배지
  2. `Verified Publisher` 배지
  3. 다운로드 수 / 최근 릴리스 빈도
- **확정할 정보**: 차트 이름, repo 이름, repo URL, 사용할 버전(보통 최신 stable), ArtifactHub 페이지 URL
- **모호하면 묻는다.** 후보가 여러 개면 사용자에게 어느 것을 쓸지 짧게 확인한다.

### 2. 디렉토리 생성

```bash
mkdir -p deploy/helm/<차트명>
```

### 3. helm repo 등록 후 차트 다운로드

이미 등록된 repo면 `helm repo add` 단계는 건너뛴다 (`helm repo list`로 확인).

```bash
helm repo add <repo이름> <repo URL>
helm repo update <repo이름>
helm pull <repo이름>/<차트명> \
  --version <버전> \
  --destination deploy/helm/<차트명>
```

`--untar`는 쓰지 않는다. 결과로 `deploy/helm/<차트명>/<차트명>-<버전>.tgz`가 생성된다.

명령 실행 전 사용자에게 어떤 차트와 버전을 받을지 명확히 알리고, 대규모 다운로드라면 한 번 확인을 받는다.

### 4. values.yaml 작성 (override 전용)

빈 파일 또는 주석만 있는 파일로 시작한다. 차트 기본값을 통째로 복사하지 않는다 — 어떤 값을 우리가 실제로 바꿨는지가 보이지 않게 된다.

처음 추가 시 템플릿:

```yaml
# <차트명> values override
# 차트 기본값은 helm show values <repo>/<차트명> --version <버전> 로 확인.
# 여기에는 기본값에서 변경하거나 명시적으로 지정할 키만 작성한다.
```

이후 사용자가 바꿀 값이 정해지면 그 키만 추가한다.

### 5. README.md 작성

해당 차트가 무엇이고 어디서 왔는지를 짧게 설명한다. 다음 항목을 포함한다.

- **간단한 소개**: 한두 문장. 이 차트가 프로젝트에서 어떤 역할을 하는지.
- **Repo URL**: helm repo URL
- **ArtifactHub URL**: 차트 페이지 (선택, 알고 있으면 포함)
- **버전**: 현재 보관 중인 .tgz 버전
- **재현 명령**: `helm repo add` + `helm pull` 명령 (다른 사람이 같은 .tgz를 받을 수 있도록)

템플릿:

```markdown
# <차트명>

<한두 문장 소개 — 이 차트가 무엇이고 프로젝트에서 어떤 용도로 쓰이는지>

## 출처

- Repo: `<repo URL>`
- ArtifactHub: `<artifacthub 페이지 URL>`
- 버전: `<버전>`

## 재현

```bash
helm repo add <repo이름> <repo URL>
helm repo update <repo이름>
helm pull <repo이름>/<차트명> \
  --version <버전> \
  --destination deploy/helm/<차트명>
```
```

### 6. 결과 보고

다음을 사용자에게 알린다.
- 추가한 차트 이름과 버전
- 생성된 파일 목록 (`.tgz`, `values.yaml`, `README.md`)
- 다음에 사용자가 할 일 (예: `values.yaml`에 override 값 작성, install-stack 스크립트에 등록 등)

## 차트 업그레이드 / 교체

사용자가 "<차트> 버전 올려줘" 같이 요청하면:

1. 새 버전을 ArtifactHub에서 확인
2. 기존 `.tgz`를 삭제하고 새 버전을 `helm pull`
3. `README.md`의 버전과 재현 명령을 갱신
4. `values.yaml`은 손대지 않는다 (override 값은 사용자 의도이므로 보존)
5. 차트의 변경사항(특히 values 스키마 변경)이 있으면 사용자에게 경고

## 하지 말아야 할 것

- 임의로 ArtifactHub에 없는 출처 불명의 차트를 끌어오지 않는다.
- 버전을 비워둔 채 `helm pull` 하지 않는다 (재현성 손실).
- `--untar`로 차트를 풀어버리지 않는다.
- 차트의 기본 `values.yaml` 전체를 복사해 넣지 않는다.
- 사용자 확인 없이 같은 디렉토리의 기존 `.tgz`를 덮어쓰지 않는다.
- helm 명령 실패를 그냥 넘기지 않는다 — 원인을 보고하고 사용자 판단을 받는다.
