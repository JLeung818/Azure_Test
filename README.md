# Azure Playnet (Terraform + GitHub Actions)

Spin up a tiny Ubuntu VM in its own VNet to test SSH (password **or** SSH key), then tear it down on demand — fully driven by **GitHub Secrets** (no `.tfvars` in the repo).

- **On every push:** the **create** workflow deploys to Azure.
- **Any time:** run the **kill** workflow manually to destroy the stack (not tied to push/pull).

---

## What gets deployed

Terraform builds a minimal, cost-conscious lab:

- **Resource Group**
- **Virtual Network** `10.42.0.0/16` and **Subnet** `10.42.1.0/24`
- **Network Security Group** with inbound **TCP/22** from your chosen CIDR(s)
- **Static Public IP** (Standard SKU)
- **NIC** with NSG association and Public IP
- **Ubuntu 22.04 VM** (`Standard_B1s` by default)
  - Auth mode: **password** *or* **SSH key** (toggle via secret)
  - Simple SSH connectivity check on create (can be removed)

> Switching auth mode (password ↔ SSH) typically **recreates** the VM — fine for an ephemeral lab.

---

## Repository layout

├─ README.md
├─ .gitignore
├─ Makefile
├─ scripts/
│ └─ print-outputs.sh
├─ terraform/
│ ├─ backend.tf
│ ├─ main.tf
│ ├─ outputs.tf
│ ├─ providers.tf
│ └─ variables.tf
└─ .github/
└─ workflows/
├─ create.yml
└─ kill.yml



- **terraform/** — Azure resources (VNet + VM + networking).
- **.github/workflows/** — two pipelines: **create** (apply) & **kill** (destroy).
- **Makefile / scripts/** — local convenience.

---

## One-time setup

### 1) Azure App Registration + OIDC (no long-lived cloud secrets)
- Create an **App Registration** (service principal) in Entra ID (Azure AD).
- Add a **Federated Credential** for your repo/branches (GitHub → Azure OIDC).
- Grant roles to the service principal:
  - Subscription or target RG: **Contributor**
  - Storage account (for state): **Storage Blob Data Contributor**
  - *(Optional)* If the workflow should create the container: **Storage Blob Data Owner** or pre-create the container manually.

### 2) Remote state storage
- Create (or choose) an **Azure Storage Account** and **Container** (e.g., `tfstate`).
- The workflow can create the container if permissions allow.

### 3) GitHub **Secrets** (Repo → Settings → *Secrets and variables* → **Actions**)

**Azure / State**
- `AZURE_CLIENT_ID`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `TF_STATE_RESOURCE_GROUP` — RG that holds the storage account
- `TF_STATE_STORAGE_ACCOUNT` — storage account name
- *(Optional)* `TF_STATE_CONTAINER` — defaults to `tfstate`
- *(Optional)* `TF_STATE_KEY` — override default `playnet/<branch>.tfstate`

**Auth (choose one mode; set both if you want to switch per run)**
- **SSH mode (default)**
  - `VM_AUTH_MODE` = `ssh` *(optional; defaults to ssh)*
  - `VM_SSH_PUBLIC_KEY` — full public key line (e.g., `ssh-ed25519 AAAA... you@host`)
  - `VM_SSH_PRIVATE_KEY` — **private** key text (used only by the workflow’s SSH provisioner)
- **Password mode**
  - `VM_AUTH_MODE` = `password`
  - `VM_ADMIN_PASSWORD` — strong password

**Optional infra knobs**
- `VM_PREFIX` — default `playnet`
- `VM_LOCATION` — default `uksouth`
- `VM_SIZE` — default `Standard_B1s`
- `VM_ADMIN_USERNAME` — default `azureuser`
- `VM_ALLOWED_SSH_CIDRS` — JSON list string (e.g., `["1.2.3.4/32"]`)  
  If unset, NSG allows `["0.0.0.0/0"]` (convenient; tighten ASAP).

---

## How it works (high-level)

- **create.yml**
  1. Logs into Azure with **OIDC** (short-lived token).
  2. Ensures the state container exists; runs `terraform init` with **remote state**.
  3. Exports variables via `TF_VAR_*` from **Secrets** (auth, region, size, etc.).
  4. Runs `terraform plan` → `terraform apply -auto-approve`.
  5. Prints outputs (e.g., `vm_public_ip`).

- **kill.yml**
  1. Manual trigger. You choose the **branch** to target.
  2. Re-inits Terraform with the same **state key**.
  3. Runs `terraform destroy -auto-approve` to remove **everything**.

Terraform keeps a **state file** in Azure Storage so destroy/updates target exactly what was created.

---

## Using it

### Deploy (create)
- Push any commit → **create** runs automatically.
- Or go to **Actions → create → Run workflow** to run it manually (you can pass `auth=ssh|password`).
- Watch logs for:
  - `vm_public_ip`
  - Suggested SSH commands

### Connect to the VM
- **SSH mode**
```bash
ssh -i /path/to/your/private/key azureuser@<vm_public_ip>
```
Use your local private key that matches VM_SSH_PUBLIC_KEY.

- **Password mode**
```bash
ssh azureuser@<vm_public_ip>
# enter the VM_ADMIN_PASSWORD you set in Secrets
```

### Destroy (kill)

Go to Actions → kill → Run workflow

Pick the branch that created the stack (default state key is playnet/<branch>.tfstate)

The workflow runs terraform destroy and removes all resources.

### Customizing via Secrets (no code changes)

Switch auth: set VM_AUTH_MODE=ssh or password (or pass auth when manually running create).

Lock down SSH: set VM_ALLOWED_SSH_CIDRS (e.g., ["203.0.113.10/32"]).

Change region/size: VM_LOCATION, VM_SIZE.

Rename resources / username: VM_PREFIX, VM_ADMIN_USERNAME.

### Local usage (optional)

You can run Terraform locally by exporting TF_VAR_*:
```bash
# Example for SSH mode:
export TF_VAR_disable_password_authentication=true
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519.pub)"
export TF_VAR_ssh_private_key_path="$HOME/.ssh/id_ed25519"   # only needed for provisioner
# Optional:
export TF_VAR_prefix="playnet"
export TF_VAR_location="uksouth"
export TF_VAR_vm_size="Standard_B1s"
export TF_VAR_admin_username="azureuser"
export TF_VAR_allowed_ssh_cidrs='["1.2.3.4/32"]'

cd terraform
terraform init -backend-config="resource_group_name=<rg>" \
               -backend-config="storage_account_name=<acct>" \
               -backend-config="container_name=tfstate" \
               -backend-config="key=playnet/local.tfstate"
terraform apply
# ...
terraform destroy
```

The Makefile has init/plan/apply/destroy/fmt/validate helpers; it relies on your shell TF_VAR_*.



## Security notes

Prefer SSH mode and set VM_ALLOWED_SSH_CIDRS to your IP/CIDR.

OIDC avoids long-lived cloud secrets.

Remote state keeps infra manageable across runs/branches.

To avoid the runner ever handling a private key, remove the remote-exec provisioner block in terraform/main.tf.


## Troubleshooting

Missing secret error
Add the required secret(s) for your chosen auth mode.

Storage auth errors
Ensure the SP has Storage Blob Data Contributor (and Owner if creating containers).

Concurrent/locked state
Workflows use per-branch concurrency; avoid multiple create runs at once on the same branch.

Cannot SSH

Check NSG CIDR (VM_ALLOWED_SSH_CIDRS)

Confirm public IP output and VM status

For SSH mode, ensure your local key matches VM_SSH_PUBLIC_KEY

```makefile
::contentReference[oaicite:0]{index=0}
```