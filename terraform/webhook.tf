# GitHub Webhook for CodePipeline
resource "aws_codepipeline_webhook" "github_webhook" {
  count = var.enable_github_webhook ? 1 : 0

  name            = "${var.project_name}-github-webhook"
  authentication  = "GITHUB_HMAC"
  target_action   = "Source"
  target_pipeline = aws_codepipeline.main.name

  authentication_configuration {
    secret_token = var.github_webhook_secret
  }

  filter {
    json_path    = "$.ref"
    match_equals = "refs/heads/{Branch}"
  }

  tags = {
    Name = "${var.project_name}-github-webhook"
  }
}

# Alternative: S3 Event for automatic pipeline trigger
resource "aws_s3_bucket_notification" "codepipeline_trigger" {
  count = var.enable_s3_trigger ? 1 : 0

  bucket = var.source_bucket_name

  lambda_function {
    lambda_function_arn = aws_lambda_function.codepipeline_trigger[0].arn
    events              = ["s3:ObjectCreated:*"]
    filter_suffix       = ".zip"
  }

  depends_on = [aws_lambda_permission.allow_s3]
}

# Lambda function to trigger CodePipeline
resource "aws_lambda_function" "codepipeline_trigger" {
  count = var.enable_s3_trigger ? 1 : 0

  filename         = "lambda_function.zip"
  function_name    = "${var.project_name}-codepipeline-trigger"
  role             = aws_iam_role.lambda_codepipeline_role[0].arn
  handler          = "lambda_function.lambda_handler"
  source_code_hash = data.archive_file.lambda_zip[0].output_base64sha256
  runtime          = "python3.9"
  timeout          = 60

  environment {
    variables = {
      PIPELINE_NAME = aws_codepipeline.main.name
    }
  }

  tags = {
    Name = "${var.project_name}-codepipeline-trigger"
  }
}

# Lambda deployment package
data "archive_file" "lambda_zip" {
  count = var.enable_s3_trigger ? 1 : 0

  type        = "zip"
  output_path = "lambda_function.zip"
  source {
    content = templatefile("${path.module}/lambda_function.py", {
      pipeline_name = aws_codepipeline.main.name
    })
    filename = "lambda_function.py"
  }
}

# IAM role for Lambda
resource "aws_iam_role" "lambda_codepipeline_role" {
  count = var.enable_s3_trigger ? 1 : 0

  name = "${var.project_name}-lambda-codepipeline-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-lambda-codepipeline-role"
  }
}

# IAM policy for Lambda
resource "aws_iam_policy" "lambda_codepipeline_policy" {
  count = var.enable_s3_trigger ? 1 : 0

  name        = "${var.project_name}-lambda-codepipeline-policy"
  description = "Policy for Lambda to trigger CodePipeline"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "codepipeline:StartPipelineExecution"
        ]
        Resource = aws_codepipeline.main.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-lambda-codepipeline-policy"
  }
}

resource "aws_iam_role_policy_attachment" "lambda_codepipeline_policy_attachment" {
  count = var.enable_s3_trigger ? 1 : 0

  role       = aws_iam_role.lambda_codepipeline_role[0].name
  policy_arn = aws_iam_policy.lambda_codepipeline_policy[0].arn
}

# Lambda permission for S3
resource "aws_lambda_permission" "allow_s3" {
  count = var.enable_s3_trigger ? 1 : 0

  statement_id  = "AllowExecutionFromS3Bucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.codepipeline_trigger[0].arn
  principal     = "s3.amazonaws.com"
  source_arn    = "arn:aws:s3:::${var.source_bucket_name}"
}

# Lambda function for EC2 deployment updates
resource "aws_lambda_function" "ec2_deploy" {
  count = var.enable_ec2_deploy_lambda ? 1 : 0

  filename         = "lambda_deploy.zip"
  function_name    = "${var.project_name}-ec2-deploy"
  role             = aws_iam_role.lambda_deploy_role[0].arn
  handler          = "lambda_deploy.lambda_handler"
  source_code_hash = data.archive_file.lambda_deploy_zip[0].output_base64sha256
  runtime          = "python3.9"
  timeout          = 300

  environment {
    variables = {
      AUTOSCALING_GROUP_NAME = aws_autoscaling_group.main.name
      LAUNCH_TEMPLATE_NAME   = aws_launch_template.main.name
    }
  }

  tags = {
    Name = "${var.project_name}-ec2-deploy"
  }
}

# Lambda deployment package for EC2 deploy
data "archive_file" "lambda_deploy_zip" {
  count = var.enable_ec2_deploy_lambda ? 1 : 0

  type        = "zip"
  output_path = "lambda_deploy.zip"
  source {
    content  = file("${path.module}/lambda_deploy.py")
    filename = "lambda_deploy.py"
  }
}

# IAM role for Lambda deployment function
resource "aws_iam_role" "lambda_deploy_role" {
  count = var.enable_ec2_deploy_lambda ? 1 : 0

  name = "${var.project_name}-lambda-deploy-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-lambda-deploy-role"
  }
}

# IAM policy for Lambda deployment function
resource "aws_iam_policy" "lambda_deploy_policy" {
  count = var.enable_ec2_deploy_lambda ? 1 : 0

  name        = "${var.project_name}-lambda-deploy-policy"
  description = "Policy for Lambda to update Auto Scaling Group"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:UpdateAutoScalingGroup",
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:StartInstanceRefresh",
          "autoscaling:DescribeInstanceRefreshes",
          "ec2:DescribeLaunchTemplates",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:CreateLaunchTemplateVersion"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-lambda-deploy-policy"
  }
}

resource "aws_iam_role_policy_attachment" "lambda_deploy_policy_attachment" {
  count = var.enable_ec2_deploy_lambda ? 1 : 0

  role       = aws_iam_role.lambda_deploy_role[0].name
  policy_arn = aws_iam_policy.lambda_deploy_policy[0].arn
}
