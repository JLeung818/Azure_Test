TF_DIR=terraform
ENV?=terraform/envs/stage1-password.tfvars

init:
	cd $(TF_DIR) && terraform init

plan:
	cd $(TF_DIR) && terraform plan -var-file=$(ENV)

apply:
	cd $(TF_DIR) && terraform apply -auto-approve -var-file=$(ENV)

destroy:
	cd $(TF_DIR) && terraform destroy -auto-approve -var-file=$(ENV)

fmt:
	cd $(TF_DIR) && terraform fmt -recursive

validate:
	cd $(TF_DIR) && terraform validate
