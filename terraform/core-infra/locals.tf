locals {
  name_prefix = "coder-demo"

  common_tags = merge(var.tags, {
    location = var.location
  })
}
