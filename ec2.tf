# 1. 최신 Amazon Linux 2023 AMI ID 가져오기
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

# 2. EC2 인스턴스 생성
resource "aws_instance" "api_server" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.micro"             # dev 환경용 가성비 스펙 (필요시 t3.small 등으로 변경)
  subnet_id              = aws_subnet.public_a.id # 퍼블릭 서브넷 A에 배치
  key_name               = var.ec2_key_pair_name
  iam_instance_profile   = aws_iam_instance_profile.api_server.name
  vpc_security_group_ids = [aws_security_group.api_sg.id]

  # User Data: install runtime tooling, Caddy, and the SSM-triggered deploy target.
  user_data = <<-EOF
              #!/bin/bash
              set -euxo pipefail

              dnf update -y
              dnf install -y docker dnf-plugins-core awscli amazon-ssm-agent
              systemctl start docker
              systemctl enable docker
              usermod -aG docker ec2-user
              systemctl enable amazon-ssm-agent
              systemctl restart amazon-ssm-agent

              # Docker Compose v2 설치
              mkdir -p /usr/local/lib/docker/cli-plugins/
              curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 -o /usr/local/lib/docker/cli-plugins/docker-compose
              chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

              # Caddy reverse proxy with automatic Let's Encrypt certificates.
              dnf config-manager --add-repo https://dl.cloudsmith.io/public/caddy/stable/rpm.repo
              dnf install -y caddy

              cat > /etc/caddy/Caddyfile <<'CADDY'
              ${var.api_domain_name} {
                reverse_proxy 127.0.0.1:${var.api_upstream_port}
              }
              CADDY

              systemctl enable caddy
              systemctl restart caddy

              # Docker Compose deployment target. SSM runs /opt/app/deploy.sh with an image tag.
              mkdir -p /opt/app
              cat > /opt/app/docker-compose.yml <<'COMPOSE'
              services:
                api:
                  image: $${API_IMAGE}
                  restart: unless-stopped
                  ports:
                    - "127.0.0.1:$${API_PORT}:3000"
                  env_file:
                    - /opt/app/api.env
              COMPOSE

              cat > /opt/app/api.env <<'ENV'
              # Add API runtime environment variables here.
              ENV

              cat > /opt/app/.env <<'ENV'
              API_IMAGE=${aws_ecr_repository.api.repository_url}:${var.api_image_tag}
              API_PORT=${var.api_upstream_port}
              ENV

              cat > /opt/app/deploy.sh <<'DEPLOY'
              #!/bin/bash
              set -euxo pipefail

              AWS_REGION="ap-northeast-2"
              ECR_REPOSITORY_URL="${aws_ecr_repository.api.repository_url}"
              ECR_REGISTRY="${split("/", aws_ecr_repository.api.repository_url)[0]}"
              IMAGE_TAG="$${1:-${var.api_image_tag}}"

              aws ecr get-login-password --region "$${AWS_REGION}" | docker login --username AWS --password-stdin "$${ECR_REGISTRY}"

              cat > /opt/app/.env <<ENV
              API_IMAGE=$${ECR_REPOSITORY_URL}:$${IMAGE_TAG}
              API_PORT=${var.api_upstream_port}
              ENV

              docker compose -f /opt/app/docker-compose.yml --env-file /opt/app/.env pull api
              docker compose -f /opt/app/docker-compose.yml --env-file /opt/app/.env up -d api
              docker image prune -f
              DEPLOY

              chmod +x /opt/app/deploy.sh
              chown -R ec2-user:ec2-user /opt/app
              EOF

  tags = {
    Name = "dev-api-server"
  }
}

# 3. 고정 IP (Elastic IP) 할당 및 EC2 연결
resource "aws_eip" "api_eip" {
  instance = aws_instance.api_server.id
  domain   = "vpc"

  tags = {
    Name = "api-server-eip"
  }
}

# 4. 출력 데이터: API 서버의 고정 IP 주소
output "api_server_public_ip" {
  description = "Public IP address of the API server"
  value       = aws_eip.api_eip.public_ip
}

output "api_server_url" {
  description = "HTTPS URL for the API server"
  value       = "https://${var.api_domain_name}"
}
