resource "aws_cloudwatch_log_group" "ssm_deploy" {
  name              = "/aws/ssm/dev-api-deploy"
  retention_in_days = 14
}

resource "aws_ssm_document" "deploy_api" {
  name            = "dev-api-deploy"
  document_type   = "Command"
  document_format = "YAML"

  content = yamlencode({
    schemaVersion = "2.2"
    description   = "Deploy the API container from ECR using Docker Compose."
    parameters = {
      ImageTag = {
        type        = "String"
        description = "ECR image tag to deploy."
        default     = var.api_image_tag
      }
    }
    mainSteps = [
      {
        action = "aws:runShellScript"
        name   = "deployApi"
        inputs = {
          runCommand = [
            "/opt/app/deploy.sh '{{ ImageTag }}'"
          ]
        }
      }
    ]
  })
}

output "api_deploy_ssm_document_name" {
  description = "SSM document name used to deploy the API container"
  value       = aws_ssm_document.deploy_api.name
}

output "api_deploy_ssm_log_group_name" {
  description = "CloudWatch log group intended for SSM deploy command output"
  value       = aws_cloudwatch_log_group.ssm_deploy.name
}
