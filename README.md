# Azure APIM Rate Limiting & JWT Gateway Offloading PoC

A cost-optimized Proof of Concept demonstrating how to offload **JWT authentication** (`<validate-jwt>`) and **rate limiting** (`<rate-limit>` / `<rate-limit-by-key>`) to **Azure API Management (APIM)** at the edge, while keeping the upstream **Node.js / Express** backend on an Azure Linux VM focused purely on business logic and fine-grained authorization.

---

## 1. Overview & Architecture

In a typical API gateway pattern, cryptographic token validation and burst protection should happen **before** traffic reaches application compute:

- **Edge Authentication (Azure APIM `<validate-jwt>`):** Verifies the `Authorization: Bearer <token>` HS256 signature (`<issuer-signing-keys>`), audience (`<audiences>`), issuer (`<issuers>`), and expiration (`require-expiration-time="true"`). Missing, expired, or tampered tokens are rejected at the gateway with `401 Unauthorized` and never touch the VM.
- **Edge Rate Limiting (Azure APIM `<rate-limit>` / `<rate-limit-by-key>`):** Throttles burst traffic above the configured limit (default: `5` requests per `10` seconds) with `429 Too Many Requests`, returning `X-RateLimit-Remaining` and `Retry-After` headers.
- **Upstream Business Logic & Authorization (Node.js `backend/server.js`):** Contains **zero** JWT signature-verification middleware. Instead, it serves REST endpoints and demonstrates how fine-grained RBAC / resource-ownership authorization works using gateway-forwarded identity headers (`x-user-id`, `x-user-role`).

```text
+--------------------+         HTTPS (Bearer JWT)          +------------------------------------------+
|                    | ----------------------------------> |          Azure API Management            |
|  Local k6 / curl   |                                     |  (SKU: Consumption_0 | Central India)    |
|  (PC / CI Runner)  | <---------------------------------- |                                          |
+--------------------+   401 Unauthorized (Bad/No JWT)     |  Inbound XML Policy:                     |
                         429 Too Many Requests (Rate Cap)  |   1. <validate-jwt> (HS256, aud, iss, exp) |
                         200 / 201 / 400 / 404 (Proxied)   |   2. <rate-limit> / <rate-limit-by-key>  |
                                                           +--------------------+---------------------+
                                                                                |
                                                                                | HTTP :3000
                                                                                v
                                                           +------------------------------------------+
                                                           |      Azure Linux VM (Standard_B2ts_v2)   |
                                                           |      Ubuntu 24.04 LTS | VNet + NSG       |
                                                           |                                          |
                                                           |  Node.js Express API (Docker or Source)  |
                                                           |   - /health                              |
                                                           |   - /api/orders, /api/orders/:id         |
                                                           |   - /api/analytics/summary               |
                                                           |   - /api/auth/check (RBAC/ownership)     |
                                                           +------------------------------------------+
```

---

## 2. Repository Structure

```text
apim_rate_limiting/
├── .gitignore
├── README.md
├── k6_load_test.js                                   # Concurrent k6 burst (200->429) & JWT security (401) test
├── backend/
│   ├── .dockerignore
│   ├── .gitignore
│   ├── Dockerfile                                    # node:20-alpine, npm ci --omit=dev, non-root USER node
│   ├── package.json                                  # Express backend manifest
│   ├── package-lock.json
│   └── server.js                                     # Orders & Analytics REST API (port 3000)
├── scripts/
│   ├── package.json                                  # jsonwebtoken dependency for minting test JWTs
│   ├── package-lock.json
│   └── generate-jwt.js                               # Mints HS256 JWTs matching terraform.tfvars / env vars
└── terraform/
    ├── .terraform.lock.hcl                           # Pinned hashicorp/azurerm provider lockfile
    ├── main.tf                                       # Wires resource group -> networking -> vm -> apim
    ├── outputs.tf                                    # APIM URLs, VM public IP, and SSH command
    ├── providers.tf                                  # Terraform >= 1.15.0 & azurerm ~> 5.16
    ├── terraform.tfvars.example                      # Example configuration (copy to terraform.tfvars)
    ├── variables.tf                                  # Parameterized inputs with validations
    └── modules/
        ├── apim/
        │   ├── README.md
        │   ├── main.tf                               # APIM service, HTTP API, operations, and policy binding
        │   ├── outputs.tf
        │   ├── policies/
        │   │   └── inbound_policy.xml.tftpl          # <validate-jwt> + <rate-limit>/<rate-limit-by-key>
        │   ├── variables.tf
        │   └── versions.tf
        ├── networking/
        │   ├── README.md
        │   ├── main.tf                               # VNet, VM subnet, NSG (TCP 22 & 3000), subnet NSG assoc
        │   ├── outputs.tf
        │   ├── variables.tf
        │   └── versions.tf
        └── vm/
            ├── README.md
            ├── cloud-init.yaml.tftpl                 # Installs Docker, Compose plugin, Node 22 LTS, git, curl
            ├── main.tf                               # Static Standard Public IP, NIC, Ubuntu 24.04 LTS VM
            ├── outputs.tf
            ├── variables.tf
            └── versions.tf
```

---

## 3. Cost Optimization Notes

This PoC is configured to minimize Azure spend while remaining realistic:

| Component | Default Setting | Why It Saves Cost |
| :--- | :--- | :--- |
| **Azure APIM** | `apim_sku_name = "Consumption_0"` | Serverless tier with **$0 hourly base fee** and **1 million free API calls/month**. |
| **Linux VM** | `vm_size = "Standard_B2ts_v2"` | Burstable B-series VM (2 vCPU, 1 GiB RAM) with `Standard_LRS` OS disk and a 1 GiB swapfile configured by cloud-init. *(Note: `Standard_B2ts_v2` replaces `Standard_B2ats_v2` where Central India lacks capacity for the AMD SKU.)* |
| **Region** | `location = "Central India"` | Parameterized in `terraform/variables.tf` so you can deploy to your lowest-cost or lowest-latency region. |

### Important `Consumption_0` vs. Dedicated SKU Policy Difference

Azure APIM **does not support `<rate-limit-by-key>` in the `Consumption` tier**. [`terraform/modules/apim/main.tf`](terraform/modules/apim/main.tf) and [`inbound_policy.xml.tftpl`](terraform/modules/apim/policies/inbound_policy.xml.tftpl) handle this automatically via `apim_sku_name`:

- **`Consumption_0` (default):** Uses `<rate-limit calls="5" renewal-period="10" ... />`. Because `subscription_required = false` is set for header-based JWT testing, anonymous requests share a single rate-limit bucket, triggering `429 Too Many Requests` cleanly after 5 requests in 10 seconds at $0 base cost.
- **Non-Consumption SKUs (e.g., `BasicV2_1`, `Developer_1`):** Automatically switches to `<rate-limit-by-key counter-key="@(context.Request.IpAddress)" ... />` for true per-client-IP rate limiting. *(Note: `BasicV2_1` provisions in a few minutes with an hourly/monthly base charge; `Developer_1` takes 30–60+ minutes to provision.)*

---

## 4. Step 1: Provision Infrastructure with Terraform

### Prerequisites
- [Terraform](https://developer.hashicorp.com/terraform/downloads) `>= 1.15.0`
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) authenticated (`az login` and active subscription selected, or `subscription_id` / `ARM_SUBSCRIPTION_ID` set)
- An SSH public key (e.g. `~/.ssh/id_ed25519.pub`)

### Provisioning Commands

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform/terraform.tfvars` and set:
- `apim_name` — must be **globally unique** across Azure (e.g. `apim-poc-dev-<your-initials>-001`).
- `admin_ssh_public_key` — contents of your SSH public key (`cat ~/.ssh/id_ed25519.pub`).
- `jwt_signing_key_base64` — generate a 256-bit Base64 secret with `openssl rand -base64 32`.
- `allowed_ssh_cidr` — optionally restrict SSH port `22` to `<your-public-ip>/32`.

Then initialize, review, and apply:

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Return to the repository root when done:

```bash
cd ..
```

### Terraform Outputs

| Output | Description |
| :--- | :--- |
| `apim_api_base_url` | Full HTTPS base URL for invoking the API through APIM (`APIM_BASE_URL` for k6/curl). |
| `apim_gateway_url` | Root Azure APIM Gateway URL. |
| `vm_public_ip` | Static Public IP of the Ubuntu 24.04 LTS VM. |
| `vm_backend_url` | Upstream HTTP endpoint (`http://<vm_public_ip>:3000`) configured as APIM's backend `service_url`. |
| `ssh_command` | Ready-to-run SSH command (e.g., `ssh azureuser@<vm_public_ip>`). |
| `resource_group_name` | Name of the created Resource Group (`<project>-<environment>-rg`). |

---

## 5. Step 2: Deploy the Node.js Backend on the VM

On first boot, `cloud-init` automatically installs **Docker Engine**, **Docker Compose plugin**, **Node.js 22 LTS**, **npm**, **git**, and **curl** (and adds a 1 GiB swapfile). Wait ~2–3 minutes after `terraform apply` for cloud-init to finish (`cloud-init status --wait` over SSH).

### Copy `backend/` to the VM via `scp`

From the repository root on your local machine:

```bash
VM_IP="$(terraform -chdir=terraform output -raw vm_public_ip)"
scp -r backend "azureuser@${VM_IP}:~/backend"
```

SSH into the VM:

```bash
$(terraform -chdir=terraform output -raw ssh_command)
```

*(If `cloud-init` is still finishing Docker/Node installation, run `cloud-init status --wait` first.)*

---

### Option A — Run as a Docker Container (Recommended)

[`backend/Dockerfile`](backend/Dockerfile) uses `node:20-alpine`, runs `npm ci --omit=dev`, and executes as the non-root `node` user on port `3000`.

```bash
cd ~/backend
docker build -t apim-poc-backend .
docker run -d \
  --name apim-poc-backend \
  --restart unless-stopped \
  -p 3000:3000 \
  apim-poc-backend
```

Verify the container and health endpoint:

```bash
docker ps
curl -s http://localhost:3000/health
```

---

### Option B — Run Directly from Node.js Source Code

```bash
cd ~/backend
npm install --omit=dev
node server.js
```

*(To keep it running in the background after disconnecting SSH, use `nohup node server.js > ~/backend.log 2>&1 &` or `npm start` inside `tmux`/`screen`.)*

Verify on the VM:

```bash
curl -s http://localhost:3000/health
```

---

### Backend Endpoints & Auth/Authz Separation

[`backend/server.js`](backend/server.js) exposes the following endpoints on port `3000`:

| Method & Path | Exposed via APIM | Purpose |
| :--- | :--- | :--- |
| `GET /health` | Yes | Returns `{ status: "ok", service, hostname, uptimeSeconds, timestamp }`. |
| `GET /api/orders` | Yes | Lists in-memory orders (`ORD_1001`–`ORD_1005`), with optional `?status=` filter. |
| `GET /api/orders/:id` | Yes | Fetches a single order by ID (`200` or `404`). |
| `POST /api/orders` | Yes | Validates JSON (`item`, `quantity`, `totalAmount`) and creates an order (`201 Created` or `400`). |
| `GET /api/analytics/summary` | Yes | Computes `totalOrders`, `totalRevenue`, `averageOrderValue`, and `ordersByStatus` (target for k6 burst tests). |
| `GET /api/auth/check` | Direct VM (`:3000`) | Dedicated RBAC & ownership check endpoint using `x-user-id`, `x-user-role`, and optional `?orderId=`. *(To expose it via APIM as well, add it to `local.operations` in `terraform/modules/apim/main.tf`.)* |

**How Authentication vs. Authorization is Split:**
1. **Authentication (APIM):** `<validate-jwt>` validates token signature, issuer, audience, and expiry at the APIM gateway before forwarding traffic to port `3000`.
2. **Authorization (`server.js`):** Rather than duplicating JWT cryptography in Express, `GET /api/auth/check` demonstrates how upstream microservices consume trusted identity headers (`x-user-id`, `x-user-role`) to enforce RBAC (`admin`, `reader`, `user`) and resource ownership (`order.ownerId === callerId`), returning `400` if headers are missing, `403` on unauthorized role/ownership, `404` if missing order, or `200` with `accessReason`.

---

## 6. Step 3: Test Auth & Rate Limiting (`curl` & Local `k6`)

### 1. Install Helper Dependencies & Mint a Valid HS256 JWT

From the repository root on your local PC:

```bash
npm --prefix scripts install
```

[`scripts/generate-jwt.js`](scripts/generate-jwt.js) reads `jwt_signing_key_base64`, `jwt_issuer`, and `jwt_audience` automatically from `terraform/terraform.tfvars` (or `JWT_SIGNING_KEY_BASE64` / `JWT_ISSUER` / `JWT_AUDIENCE` environment variables) and signs the token using the raw Base64-decoded secret bytes expected by APIM `<issuer-signing-keys><key>...</key>`:

```bash
export APIM_BASE_URL="$(terraform -chdir=terraform output -raw apim_api_base_url)"
export JWT_TOKEN="$(node scripts/generate-jwt.js)"
```

*(Pass `--info` to `node scripts/generate-jwt.js --info` to inspect the decoded JWT header and claims on `stderr`.)*

---

### 2. Quick `curl` Verification

- **(a) Missing `Authorization` header → Expected `401 Unauthorized` (blocked by APIM `<validate-jwt>`):**
  ```bash
  curl -i "${APIM_BASE_URL}/api/orders"
  ```

- **(b) Valid Bearer JWT → Expected `200 OK` (proxied to VM):**
  ```bash
  curl -i -H "Authorization: Bearer ${JWT_TOKEN}" "${APIM_BASE_URL}/api/orders"
  ```

- **(c) Tampered JWT payload (valid header + original signature, modified payload) → Expected `401 Unauthorized` (signature check fails at APIM):**
  ```bash
  IFS='.' read -r JWT_HDR _ JWT_SIG <<< "${JWT_TOKEN}"
  TAMPERED_PAYLOAD="$(printf '{"sub":"attacker","role":"superadmin","iss":"https://apim-poc.local","aud":"apim-poc-api","exp":4102444800}' | openssl base64 -A | tr '+/' '-_' | tr -d '=')"
  curl -i -H "Authorization: Bearer ${JWT_HDR}.${TAMPERED_PAYLOAD}.${JWT_SIG}" "${APIM_BASE_URL}/api/orders"
  ```

---

### 3. Run Local `k6` Load & Security Test

Install [k6](https://grafana.com/docs/k6/latest/set-up/install-k6/) locally (or run with Docker `grafana/k6`), then execute [`k6_load_test.js`](k6_load_test.js):

```bash
k6 run k6_load_test.js
```

Or via Docker without installing k6 locally:

```bash
docker run --rm -i \
  -e APIM_BASE_URL="${APIM_BASE_URL}" \
  -e JWT_TOKEN="${JWT_TOKEN}" \
  -v "$(pwd)/k6_load_test.js:/k6_load_test.js:ro" \
  grafana/k6 run /k6_load_test.js
```

#### What `k6_load_test.js` Verifies (2 Concurrent Scenarios)
1. **`valid_jwt_burst`** (`2` VUs, `15` iterations against `GET /api/analytics/summary` with valid `JWT_TOKEN`):
   - Rapidly exceeds the `5 calls / 10s` APIM rate limit.
   - Tracks `valid_burst_200_count` (`>= 1` expected) and `valid_burst_429_count` (`>= 1` expected), while asserting `valid_burst_unexpected_rate == 0` (no `401` or `5xx`).
2. **`invalid_jwt_security`** (`2` VUs, `10` iterations sending both a payload-tampered JWT to `/api/orders` and a request with no `Authorization` header to `/api/analytics/summary`):
   - Asserts `unauthorized_401_rate == 1.00` (**100% blocked with `401 Unauthorized`** at the APIM edge before reaching the VM) and `checks == 1.00`.

---

## 7. Step 4: Cleanup

Destroy all Azure resources (VM, Public IP, NIC, VNet/NSG, APIM service, and Resource Group) when finished to avoid ongoing compute/IP charges:

```bash
terraform -chdir=terraform destroy
```

Confirm with `yes` when prompted.
