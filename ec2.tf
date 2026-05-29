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
  vpc_security_group_ids = [aws_security_group.api_sg.id]

  # 💡 User Data: 서버 가동 즉시 Docker 및 Docker Compose 자동 설치
  user_data = <<-EOF
              #!/bin/bash
              sudo dnf update -y
              sudo dnf install -y docker
              sudo systemctl start docker
              sudo systemctl enable docker
              sudo usermod -aG docker ec2-user

              # Docker Compose v2 설치
              sudo mkdir -p /usr/local/lib/docker/cli-plugins/
              sudo curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 -o /usr/local/lib/docker/cli-plugins/docker-compose
              sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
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
