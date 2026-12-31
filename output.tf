
# Display the public IP address of the workstation EC2 instance
output "workstation_public_ip" {
  value = aws_instance.workstation.public_ip
}

# Display the SSH command to connect to the workstation
output "ssh_command" {
  value = "ssh ec2-user@${aws_instance.workstation.public_ip}"
}
