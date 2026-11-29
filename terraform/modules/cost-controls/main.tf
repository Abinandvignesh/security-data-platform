variable "name" { type = string }
variable "region" { type = string }
variable "monthly_usd" { type = number }
variable "email" { type = string }

resource "aws_budgets_budget" "lab" {
  name         = "${var.name}-${var.region}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:LabScope$%s-%s", var.name, var.region)]
  }

  dynamic "notification" {
    for_each = {
      actual_half   = { type = "ACTUAL", threshold = 50 }
      actual_eighty = { type = "ACTUAL", threshold = 80 }
      actual_limit  = { type = "ACTUAL", threshold = 100 }
      forecast      = { type = "FORECASTED", threshold = 100 }
    }
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = [var.email]
    }
  }
}

output "name" {
  value = aws_budgets_budget.lab.name
}
