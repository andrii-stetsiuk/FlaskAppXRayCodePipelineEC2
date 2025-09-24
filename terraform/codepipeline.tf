# CodePipeline
resource "aws_codepipeline" "main" {
  name     = "${var.project_name}-pipeline"
  role_arn = aws_iam_role.codepipeline_role.arn

  artifact_store {
    location = aws_s3_bucket.codepipeline_artifacts.bucket
    type     = "S3"

    encryption_key {
      id   = aws_kms_key.codepipeline_key.arn
      type = "KMS"
    }
  }

  stage {
    name = "Source"

    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "S3"
      version          = "1"
      output_artifacts = ["source_output"]

      configuration = {
        S3Bucket    = var.source_bucket_name
        S3ObjectKey = var.source_object_key
      }
    }
  }

  stage {
    name = "Build"

    action {
      name             = "Build"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]
      version          = "1"

      configuration = {
        ProjectName = aws_codebuild_project.main.name
      }
    }
  }

  stage {
    name = "Deploy"

    action {
      name            = "Deploy"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "S3"
      input_artifacts = ["build_output"]
      version         = "1"

      configuration = {
        BucketName = aws_s3_bucket.codepipeline_artifacts.bucket
        Extract    = true
        ObjectKey  = "deployment-artifacts"
      }
    }
  }

  tags = {
    Name = "${var.project_name}-pipeline"
  }

  depends_on = [
    aws_autoscaling_group.main,
    aws_codebuild_project.main
  ]
}

# KMS Key for CodePipeline artifacts encryption
resource "aws_kms_key" "codepipeline_key" {
  description             = "KMS key for CodePipeline artifacts"
  deletion_window_in_days = 10

  tags = {
    Name = "${var.project_name}-codepipeline-key"
  }
}

resource "aws_kms_alias" "codepipeline_key_alias" {
  name          = "alias/${var.project_name}-codepipeline"
  target_key_id = aws_kms_key.codepipeline_key.key_id
}

# CodePipeline Policy for KMS
resource "aws_iam_policy" "codepipeline_kms_policy" {
  name        = "${var.project_name}-codepipeline-kms-policy"
  description = "KMS policy for CodePipeline"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "kms:DescribeKey",
          "kms:GenerateDataKey*",
          "kms:Encrypt",
          "kms:ReEncrypt*",
          "kms:Decrypt"
        ]
        Resource = aws_kms_key.codepipeline_key.arn
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-codepipeline-kms-policy"
  }
}

resource "aws_iam_role_policy_attachment" "codepipeline_kms_policy_attachment" {
  role       = aws_iam_role.codepipeline_role.name
  policy_arn = aws_iam_policy.codepipeline_kms_policy.arn
}

resource "aws_iam_role_policy_attachment" "codebuild_kms_policy_attachment" {
  role       = aws_iam_role.codebuild_role.name
  policy_arn = aws_iam_policy.codepipeline_kms_policy.arn
}
