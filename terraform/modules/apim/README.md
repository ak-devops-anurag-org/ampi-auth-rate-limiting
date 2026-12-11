# apim

Provisions an Azure API Management service (default `Consumption_0` SKU) with an HTTP API (`subscription_required = false`), operations for `/health`, `/api/orders`, `/api/orders/{id}`, and `/api/analytics/summary`, and an inbound XML policy enforcing `<validate-jwt>` and rate limiting (`<rate-limit>` on `Consumption_0`, or per-IP `<rate-limit-by-key>` on dedicated/v2 SKUs).

## Usage

```hcl
module "apim" {
  source = "./modules/apim"

  project                   = var.project
  environment               = var.environment
  location                  = azurerm_resource_group.this.location
  resource_group_name       = azurerm_resource_group.this.name
  apim_name                 = local.apim_name
  apim_sku_name             = var.apim_sku_name
  publisher_name            = var.apim_publisher_name
  publisher_email           = var.apim_publisher_email
  backend_service_url       = "http://${module.vm.public_ip_address}:${var.api_port}"
  jwt_signing_key_base64    = var.jwt_signing_key_base64
  jwt_issuer                = var.jwt_issuer
  jwt_audience              = var.jwt_audience
  rate_limit_calls          = var.rate_limit_calls
  rate_limit_renewal_period = var.rate_limit_renewal_period
  tags                      = local.common_tags
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| project | Project/system name | string | n/a | yes |
| environment | Deployment environment (`dev`, `staging`, `prod`) | string | n/a | yes |
| location | Azure region | string | n/a | yes |
| resource_group_name | Existing Resource Group name | string | n/a | yes |
| apim_name | Globally unique APIM service name | string | n/a | yes |
| apim_sku_name | Azure APIM SKU (`Consumption_0`, `BasicV2_1`, `Developer_1`, etc.) | string | `"Consumption_0"` | no |
| publisher_name | APIM publisher organization name | string | n/a | yes |
| publisher_email | APIM publisher contact email | string | n/a | yes |
| backend_service_url | Backend HTTP URL | string | n/a | yes |
| api_path | Optional API relative path prefix | string | `""` | no |
| jwt_signing_key_base64 | Base64-encoded HS256 JWT signing key | string | n/a | yes |
| jwt_issuer | Expected JWT issuer (`iss`) | string | n/a | yes |
| jwt_audience | Expected JWT audience (`aud`) | string | `""` | no |
| rate_limit_calls | Max calls per renewal period | number | `5` | no |
| rate_limit_renewal_period | Renewal period in seconds | number | `10` | no |
| tags | Resource tags | map(string) | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| apim_id | Resource ID of the Azure API Management service |
| apim_name | Name of the Azure API Management service |
| gateway_url | Public Gateway URL of the Azure API Management service |
| api_base_url | Full base URL for invoking the configured API through APIM |
