# Retrieve the latest AMI ID based on the specified owner and filters
data "aws_ami" "ami" {

  most_recent = true             # Select the most recent AMI
  owners      = ["973714476881"] # Specify the AWS account ID of the AMI owner

  # Filter AMIs by name
  filter {
    name   = "name"
    values = ["Redhat-9-DevOps-Practice"]
  }

  # Filter AMIs by virtualization type
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Retrieve the public IP address of my laptop
data "http" "my_public_ip" {
  url = "https://ipv4.icanhazip.com"
}