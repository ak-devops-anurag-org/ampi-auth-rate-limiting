locals {
  name_prefix           = "${var.project}-${var.environment}"
  is_consumption_sku    = startswith(var.apim_sku_name, "Consumption")
  use_rate_limit_by_key = !local.is_consumption_sku

  operations = {
    get_health = {
      operation_id        = "get-health"
      display_name        = "Health Check"
      method              = "GET"
      url_template        = "/health"
      description         = "Returns backend service health status."
      template_parameters = []
    }
    list_orders = {
      operation_id        = "list-orders"
      display_name        = "List Orders"
      method              = "GET"
      url_template        = "/api/orders"
      description         = "Lists orders from the backend service."
      template_parameters = []
    }
    create_order = {
      operation_id        = "create-order"
      display_name        = "Create Order"
      method              = "POST"
      url_template        = "/api/orders"
      description         = "Creates a new order in the backend service."
      template_parameters = []
    }
    get_order_by_id = {
      operation_id = "get-order-by-id"
      display_name = "Get Order by ID"
      method       = "GET"
      url_template = "/api/orders/{id}"
      description  = "Retrieves a single order by ID."
      template_parameters = [
        {
          name     = "id"
          type     = "string"
          required = true
        }
      ]
    }
    get_analytics_summary = {
      operation_id        = "get-analytics-summary"
      display_name        = "Get Analytics Summary"
      method              = "GET"
      url_template        = "/api/analytics/summary"
      description         = "Returns aggregated order analytics summary."
      template_parameters = []
    }
  }
}

resource "azurerm_api_management" "this" {
  name                = var.apim_name
  location            = var.location
  resource_group_name = var.resource_group_name
  publisher_name      = var.publisher_name
  publisher_email     = var.publisher_email
  sku_name            = var.apim_sku_name
  tags                = var.tags
}

resource "azurerm_api_management_api" "this" {
  name                  = "${local.name_prefix}-orders-api"
  resource_group_name   = var.resource_group_name
  api_management_name   = azurerm_api_management.this.name
  revision              = "1"
  api_type              = "http"
  display_name          = "Orders & Analytics PoC API"
  path                  = var.api_path
  protocols             = ["https"]
  service_url           = var.backend_service_url
  subscription_required = false
}

resource "azurerm_api_management_api_operation" "this" {
  for_each = local.operations

  operation_id        = each.value.operation_id
  api_name            = azurerm_api_management_api.this.name
  api_management_name = azurerm_api_management.this.name
  resource_group_name = var.resource_group_name
  display_name        = each.value.display_name
  method              = each.value.method
  url_template        = each.value.url_template
  description         = each.value.description

  dynamic "template_parameter" {
    for_each = each.value.template_parameters
    content {
      name     = template_parameter.value.name
      type     = template_parameter.value.type
      required = template_parameter.value.required
    }
  }

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_policy" "this" {
  api_name            = azurerm_api_management_api.this.name
  api_management_name = azurerm_api_management.this.name
  resource_group_name = var.resource_group_name

  xml_content = templatefile("${path.module}/policies/inbound_policy.xml.tftpl", {
    jwt_signing_key_base64    = var.jwt_signing_key_base64
    jwt_issuer                = var.jwt_issuer
    jwt_audience              = var.jwt_audience
    use_rate_limit_by_key     = local.use_rate_limit_by_key
    rate_limit_calls          = var.rate_limit_calls
    rate_limit_renewal_period = var.rate_limit_renewal_period
  })

  depends_on = [azurerm_api_management_api_operation.this]
}
