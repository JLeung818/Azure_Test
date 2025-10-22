# Azure Playnet (Terraform + GitHub Actions)

Spin up a tiny Ubuntu VM in its own VNet to test SSH (password first, then SSH key), and auto-destroy to avoid costs.

## Quick start (local)
```bash
cd terraform
terraform init
terraform apply -var-file=envs/stage1-password.tfvars  # password SSH
# later:
terraform apply -var-file=envs/stage2-ssh.tfvars       # switch to SSH key
terraform destroy -var-file=envs/stage2-ssh.tfvars
