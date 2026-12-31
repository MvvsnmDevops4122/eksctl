
# Project name used for resource naming and tagging
variable "project" {
  default = "roboshop"
}

# Environment name (dev, staging, prod, etc.)
variable "environment" {
  default = "dev"
}

# AWS profile from the local ~/.aws/credentials file
# Its credentials are copied to the workstation
variable "aws_profile" {
  type    = string
  default = "default"
}

# Password of the ec2-user account in the JoindevOps AMI
# Terraform uses this password to connect to the workstation through SSH
variable "ssh_password" {
  type    = string
  default = "DevOps321"
}
