variable "prefix" {
  type        = string
  default     = "playnet"
  description = "Name prefix for all resources."
}

variable "location" {
  type        = string
  default     = "uksouth"
}

variable "vm_size" {
  type        = string
  default     = "Standard_B1s"
}

variable "admin_username" {
  type        = string
  default     = "azureuser"
}

variable "disable_password_authentication" {
  type        = bool
  description = "false = password SSH, true = SSH key"
}

variable "admin_password" {
  type        = string
  description = "Only used when disable_password_authentication=false"
  sensitive   = true
  default     = null
}

variable "ssh_public_key" {
  type        = string
  description = "Public key text (ssh-ed25519/ssh-rsa). Used when disable_password_authentication=true"
  default     = ""
}

variable "ssh_private_key_path" {
  type        = string
  description = "Path to the private key for provisioner connection when key auth is enabled"
  default     = "~/.ssh/id_ed25519"
}

variable "allowed_ssh_cidrs" {
  type        = list(string)
  description = "CIDRs allowed to SSH in NSG."
  default     = ["0.0.0.0/0"]
}
