# Infrastructure as Code (Terraform) 설정 가이드

이 디렉토리는 AWS 네트워크(VPC)와 데이터베이스(RDS PostgreSQL) 인프라를 프로비저닝하기 위한 테라폼 코드를 포함하고 있습니다. 이후 Nest.js API 서버(EC2)와 Next.js 웹 프론트엔드(SST) 배포를 위한 기반이 됩니다.

## 🚀 사전 준비 (Prerequisites)

1. **Terraform 설치:**
   - macOS 환경인 경우 Homebrew를 통해 쉽게 설치할 수 있습니다:
     ```bash
     brew tap hashicorp/tap
     brew install hashicorp/tap/terraform
     ```
2. **AWS CLI 구성:**
   - 터미널에서 `aws configure` 명령어를 실행하여 AWS Access Key, Secret Key, 기본 리전(`ap-northeast-2`)을 설정합니다.

## ⚠️ 직접 수정해야 할 필수 항목 (Action Required)

`terraform apply`를 실행하기 전에 아래 항목들을 본인의 프로젝트에 맞게 반드시 수정하세요.

1. **`rds.tf` 내 데이터베이스 자격 증명**
   - `terraform.tfvars.example`을 참고해서 `terraform.tfvars` 파일을 만들고, `db_password`에 안전한 비밀번호를 입력하세요.
   - `terraform.tfvars`는 Git에 커밋하지 않습니다.
   - 초기 데이터베이스 이름(`db_name = "node_db"`)을 원하는 이름으로 변경하셔도 됩니다.

2. **`security_group.tf` 내 SSH 접근 제어**
   - API 서버 보안 그룹(`api_sg`)의 22번 포트(SSH) `cidr_blocks`가 `["0.0.0.0/0"]`으로 열려 있습니다.
   - 운영 보안을 위해 이를 본인이 사용하는 Mac의 Public IP 주소(예: `["123.45.67.89/32"]`)로 제한하는 것이 좋습니다.

## ✅ 개발 테스트 배포 전 확인할 항목

현재 설정은 개인 계정에서 짧게 테스트하기 위한 dev 기본값입니다. 실제 개발 테스트 환경으로 계속 올려둘 예정이라면 아래 값들을 먼저 조정하세요.

- **SSH 접근:** `security_group.tf`의 22번 포트를 본인/팀의 고정 IP 대역으로 제한하거나, SSH 대신 AWS Systems Manager Session Manager 사용을 검토하세요.
- **RDS 삭제/백업 정책:** `rds.tf`의 `backup_retention_period = 1`, `deletion_protection = false`, `skip_final_snapshot = true`는 빠른 테스트/삭제에 맞춘 값입니다. 공유 dev 환경이라면 백업 보관일을 늘리고, 삭제 보호와 final snapshot 정책을 다시 정하세요.
- **비용:** EC2, RDS, Elastic IP는 켜져 있는 동안 과금됩니다. 장기간 유지할 dev 환경이라면 인스턴스 크기와 중지/삭제 정책을 정하세요.
- **비밀값:** `terraform.tfvars`와 Terraform state에는 민감 정보가 포함될 수 있습니다. 팀 환경에서는 로컬 state 대신 암호화된 remote backend와 접근 제어를 사용하세요.

## 🛠️ 실행 방법 (How to Run)

1. **초기화:**

- 테라폼 프로바이더와 플러그인을 다운로드합니다.

```bash
terraform init
```

2. **비밀값 파일 생성**

```bash
cp terraform.tfvars.example terraform.tfvars
```

생성한 `terraform.tfvars`에서 `db_password` 값을 실제 비밀번호로 변경합니다.

3. **계획 확인**

- 실제로 생성될 AWS 리소스들을 미리 확인합니다.

```bash
terraform plan
```

4. **적용(프로비저닝)**

- 인프라 생성을 실행합니다. `yes`를 입력하여 승인합니다. (RDS 생성에는 약 5-10분이 소요됩니다.)

```bash
terraform apply
```

5. **데이터베이스 URL 확인**

- 배포가 완료되면 Nest.js 환경변수(`.env`)에 넣을 DB 주소를 확인합니다.

```bash
terraform output -raw database_url
```

## 🗑️ 리소스 삭제 (Cleanup)

테스트가 끝난 후 과금을 방지하기 위해 모든 리소스를 한 번에 삭제하려면 다음 명령어를 사용합니다.

```bash
terraform destroy
```
