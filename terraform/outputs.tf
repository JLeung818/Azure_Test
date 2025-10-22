output "vm_public_ip" {
  value = azurerm_public_ip.pip.ip_address
}

output "ssh_cmd_password" {
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.pip.ip_address}"
  description = "Use this when password auth is enabled."
}

output "ssh_cmd_key" {
  value       = "ssh -i ${var.ssh_private_key_path} ${var.admin_username}@${azurerm_public_ip.pip.ip_address}"
  description = "Use this when SSH key auth is enabled."
}
