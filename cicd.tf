resource "aws_codecommit_repository" "monorepo" {
  repository_name = var.codecommit_repository_name
  description     = "Monorepo for the dev API deployment pipeline."
}

resource "aws_s3_bucket" "pipeline_artifacts" {
  bucket        = "dev-api-pipeline-artifacts-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_codebuild_project" "api" {
  name         = var.codebuild_project_name
  description  = "Build apps/api, push it to ECR, and deploy it to the dev EC2 instance through SSM."
  service_role = aws_iam_role.codebuild.arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    privileged_mode             = true
    image_pull_credentials_type = "CODEBUILD"

    environment_variable {
      name  = "AWS_DEFAULT_REGION"
      value = data.aws_region.current.name
    }

    environment_variable {
      name  = "ECR_REPOSITORY_URL"
      value = aws_ecr_repository.api.repository_url
    }

    environment_variable {
      name  = "SSM_DOCUMENT_NAME"
      value = aws_ssm_document.deploy_api.name
    }

    environment_variable {
      name  = "DEPLOY_TARGET_TAG_NAME"
      value = "Name"
    }

    environment_variable {
      name  = "DEPLOY_TARGET_TAG_VALUE"
      value = "dev-api-server"
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name = "/aws/codebuild/${var.codebuild_project_name}"
      status     = "ENABLED"
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = <<-BUILDSPEC
      version: 0.2

      phases:
        pre_build:
          commands:
            - ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
            - ECR_REGISTRY="$ACCOUNT_ID.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com"
            - IMAGE_TAG="api-$${CODEBUILD_RESOLVED_SOURCE_VERSION}"
            - aws ecr get-login-password --region "$AWS_DEFAULT_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
        build:
          commands:
            - docker build -f apps/api/Dockerfile -t "$ECR_REPOSITORY_URL:$IMAGE_TAG" -t "$ECR_REPOSITORY_URL:api-dev" .
        post_build:
          commands:
            - docker push "$ECR_REPOSITORY_URL:$IMAGE_TAG"
            - docker push "$ECR_REPOSITORY_URL:api-dev"
            - |
              COMMAND_ID=$(aws ssm send-command \
                --document-name "$SSM_DOCUMENT_NAME" \
                --targets "Key=tag:$DEPLOY_TARGET_TAG_NAME,Values=$DEPLOY_TARGET_TAG_VALUE" \
                --parameters "ImageTag=$IMAGE_TAG" \
                --cloud-watch-output-config "CloudWatchOutputEnabled=true,CloudWatchLogGroupName=/aws/ssm/dev-api-deploy" \
                --query "Command.CommandId" \
                --output text)
              echo "Triggered SSM deploy command: $COMMAND_ID"
      artifacts:
        files:
          - '**/*'
    BUILDSPEC
  }
}

resource "aws_codepipeline" "api" {
  name     = var.codepipeline_name
  role_arn = aws_iam_role.codepipeline.arn

  artifact_store {
    location = aws_s3_bucket.pipeline_artifacts.bucket
    type     = "S3"
  }

  stage {
    name = "Source"

    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeCommit"
      version          = "1"
      output_artifacts = ["source_output"]

      configuration = {
        RepositoryName       = aws_codecommit_repository.monorepo.repository_name
        BranchName           = var.codecommit_branch_name
        PollForSourceChanges = "true"
      }
    }
  }

  stage {
    name = "BuildAndDeploy"

    action {
      name             = "BuildAndDeploy"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]
      version          = "1"

      configuration = {
        ProjectName = aws_codebuild_project.api.name
      }
    }
  }
}

output "codecommit_clone_url_http" {
  description = "HTTPS clone URL for the CodeCommit monorepo"
  value       = aws_codecommit_repository.monorepo.clone_url_http
}

output "codepipeline_name" {
  description = "CodePipeline pipeline name for the dev API"
  value       = aws_codepipeline.api.name
}

output "codebuild_project_name" {
  description = "CodeBuild project name for the dev API"
  value       = aws_codebuild_project.api.name
}
