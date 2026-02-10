terraform {
    required_providers {
      aws = {
        source = "hashicorp/aws",
        version = "~> 5.0"
      }
    } 
}

provider "aws"{
    region = "us-east-1"
}

resource "aws_instance" "web" {
    ami = var.ami_id
    instance_type = "t3.micro"
}

resource "aws_sns_topic" "alerts" {
    name = "restart-alerts"
}

resource "aws_sns_topic_subscription" "email" {
    topic_arn = aws_sns_topic.alerts.arn
    protocol = "email"
    endpoint = var.email
}

resource "aws_iam_role" "lambda" {
    name = "lambda-restart-role"
    assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
            {Effect = "Allow", Action = ["sts:AssumeRole"], Principal = { Service = "lambda.amazonaws.com"}},
        ]
    })
}

resource "aws_iam_role_policy" "lambda" {
    role = aws_iam_role.lambda.id
    policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
            {Effect = "Allow", Action = ["ec2:StopInstances", "ec2:StartInstances"], Resource = aws_instance.web.arn},
            {Effect = "Allow", Action = ["ec2:DescribeInstances", "ec2:DescribeInstanceStatus"], Resource = "*"},
            {Effect = "Allow", Action = ["sns:Publish"], Resource = aws_sns_topic.alerts.arn},
            {Effect = "Allow", Action = ["logs:*"], Resource = "*"},
        ]
    })
}

resource "aws_lambda_function" "restart" {
    filename = "lambda_function.zip"
    function_name = "RestartEC2"
    role = aws_iam_role.lambda.arn
    handler = "lambda_function.lambda_handler"
    runtime = "python3.11"
    timeout = 300
    environment {
        variables = {
            EC2_INSTANCE_ID = aws_instance.web.id
            SNS_TOPIC_ARN = aws_sns_topic.alerts.arn
        }
    }
}

resource "aws_lambda_function_url" "restart" {
    function_name = aws_lambda_function.restart.function_name
    authorization_type = "NONE"
}

variable "ami_id" {}
variable "email" {}

output "lambda_url" {value = aws_lambda_function_url.restart.function_url}
output "instance_id" {value = aws_instance.web.id}