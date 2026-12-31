
# Security Group for the EKS workstation
resource "aws_security_group" "workstation" {
  name        = local.common_tags.Name
  description = "eksctl workstation"

  # Allow SSH access only from my public IP address
  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.my_ip]
  }

  # Allow all outbound traffic from the workstation
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Apply common tags to the Security Group
  tags = local.common_tags
}

# EC2 instance used as the EKS workstation
resource "aws_instance" "workstation" {
  ami                    = local.ami_id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.workstation.id]

  # Install AWS CLI, kubectl, eksctl and other required tools
  # file() is a Terraform built-in function used to read the contents of a file and return it as a string.
  user_data = file("${path.module}/workstation.sh")

  # Replace the EC2 instance if user_data changes
  user_data_replace_on_change = true

  # Configure the root EBS volume
  root_block_device {
    volume_type = "gp3"
    volume_size = 50
    tags        = local.common_tags
  }

  # Apply common tags to the EC2 instance
  tags = local.common_tags
}

# Deletes the EKS cluster before terminating the workstation.
# During terraform destroy, this resource is destroyed first
# because cluster_create depends on cluster_delete.
# The workstation remains available while the cluster is deleted.
resource "terraform_data" "cluster_delete" {
  # Store the connection details and EKS YAML path in Terraform state
  input = {
    host     = aws_instance.workstation.public_ip
    password = var.ssh_password
    eks_yaml = local.eks_yaml
  }

  # Execute this provisioner only during terraform destroy
  provisioner "remote-exec" {
    when = destroy

    inline = [
      # Delete the EKS cluster using the same YAML configuration
      # Wait until cluster deletion is completed
      "eksctl delete cluster -f ${self.input.eks_yaml} --disable-nodegroup-eviction --wait",
    ]

    # SSH connection to the workstation
    connection {
      type     = "ssh"
      user     = "ec2-user"
      password = self.input.password
      host     = self.input.host
    }
  }
}



# Configure AWS credentials and create the EKS cluster
resource "terraform_data" "cluster_create" {

  # Ensure cluster_delete is created before cluster_create.
  # During destruction, cluster_create is destroyed first,
  # followed by cluster_delete.
  depends_on = [terraform_data.cluster_delete]

  # Recreate this resource when:
  # 1. The EC2 workstation is replaced.
  # 2. The eks.yaml file content changes.
  triggers_replace = [
    aws_instance.workstation.id,
    filemd5("${path.module}/eks.yaml"),
  ]

  # SSH connection details for the EC2 workstation
  connection {
    type     = "ssh"
    user     = "ec2-user"
    password = var.ssh_password
    host     = aws_instance.workstation.public_ip
  }

  # Copy the local EKS configuration file to the EC2 workstation
  provisioner "file" {
    source      = "${path.module}/eks.yaml"
    destination = local.eks_yaml
  }



  # Execute commands remotely on the EC2 workstation
  provisioner "remote-exec" {
    inline = [

      # Stop execution if any command fails
      "set -e",

      # Wait until EC2 user_data finishes installing required tools
      "echo 'STEP 1: Waiting for user_data installation'",
      "sudo cloud-init status --wait > /dev/null",

      # Configure AWS CLI credentials
      "echo 'STEP 2: Configuring AWS credentials'",
      "aws configure set aws_access_key_id ${local.aws_access_key}",
      "aws configure set aws_secret_access_key ${local.aws_secret_key}",
      "aws configure set region us-east-1",

      # Verify AWS credentials and identity
      "echo 'STEP 3: Verifying AWS identity'",
      "aws sts get-caller-identity",

      # Verify that all required Kubernetes tools are installed
      "echo 'STEP 4: Checking Kubernetes tools'",
      "eksctl version && kubectl version --client && k9s version --short && command -v kubens",

      # Check whether the EKS cluster exists; create it if missing
      "echo 'STEP 5: Checking EKS cluster'",
      "if aws eks describe-cluster --name roboshop-dev --region us-east-1 >/dev/null 2>&1; then echo 'EKS cluster already exists'; else echo 'Creating EKS cluster'; eksctl create cluster -f ${local.eks_yaml}; fi",

      # Wait until the EKS control plane becomes ACTIVE
      "aws eks wait cluster-active --name roboshop-dev --region us-east-1",

      # Install AWS VPC CNI add-on if it is missing
      "echo 'STEP 6: Checking VPC CNI add-on'",
      "if aws eks describe-addon --cluster-name roboshop-dev --addon-name vpc-cni --region us-east-1 >/dev/null 2>&1; then echo 'VPC CNI add-on already exists'; else echo 'Installing VPC CNI add-on'; aws eks create-addon --cluster-name roboshop-dev --addon-name vpc-cni --region us-east-1; fi",

      # Wait until the VPC CNI add-on becomes ACTIVE
      "aws eks wait addon-active --cluster-name roboshop-dev --addon-name vpc-cni --region us-east-1",

      # Check whether the managed node group exists; create it if missing
      "echo 'STEP 7: Checking managed node group'",
      "if aws eks describe-nodegroup --cluster-name roboshop-dev --nodegroup-name roboshop-dev --region us-east-1 >/dev/null 2>&1; then echo 'Node group already exists'; else echo 'Creating managed node group'; eksctl create nodegroup -f ${local.eks_yaml}; fi",

      # Wait until the managed node group becomes ACTIVE
      "aws eks wait nodegroup-active --cluster-name roboshop-dev --nodegroup-name roboshop-dev --region us-east-1",

      # Retrieve EKS cluster details from AWS and update kubeconfig to connect kubectl to the cluster
      "echo 'STEP 8: Updating kubeconfig'",
      "aws eks update-kubeconfig --region us-east-1 --name roboshop-dev",

      # Wait until all worker nodes become Ready (maximum 15 minutes)
      "echo 'STEP 9: Waiting for worker nodes'",
      "kubectl wait --for=condition=Ready nodes --all --timeout=15m",

      # Verify Kubernetes worker nodes
      "echo 'STEP 10: Checking worker nodes'",
      "kubectl get nodes",
    ]
  }
}
