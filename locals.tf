
locals {
  # Get the latest AMI ID from the JoindevOps AMI data source
  ami_id = data.aws_ami.ami.id

  # Get my public IP address and append /32 for a single IP
  my_ip = "${chomp(data.http.my_public_ip.response_body)}/32"

  # Destination path of the EKS YAML file on the workstation
  eks_yaml = "/home/ec2-user/eks.yaml"

  # Read the selected AWS profile credentials from ~/.aws/credentials
  # aws_profile specifies which profile section to read
  aws_profile_block = regex(
    "(?s)\\[${var.aws_profile}\\]([^\\[]*)",
    file(pathexpand("~/.aws/credentials"))
  )[0]

  # Extract the AWS Access Key ID from the selected profile
  # sensitive() prevents the value from being displayed in normal output
  aws_access_key = sensitive(
    regex("aws_access_key_id\\s*=\\s*(\\S+)", local.aws_profile_block)[0]
  )

  # Extract the AWS Secret Access Key from the selected profile
  # sensitive() marks the value as sensitive
  aws_secret_key = sensitive(
    regex("aws_secret_access_key\\s*=\\s*(\\S+)", local.aws_profile_block)[0]
  )

  # Common tags applied to AWS resources
  common_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = "true"
    Name        = "${var.project}-${var.environment}-eksctl-workstation"
  }
}
