###############################################################################
# One managed private endpoint on an existing Stream Analytics cluster.
#
#   The keystone is named `this` per this module suite's standalone-module
#   convention. There are no child records.
#
#   Every argument is required by the provider and all five are force-new, so
#   there is nothing optional to guard -- the only conditional rendering here
#   is the timeouts block, which has three fields because the resource has no
#   update operation.
###############################################################################

resource "azurerm_stream_analytics_managed_private_endpoint" "this" {
  name                          = var.name
  resource_group_name           = var.resource_group_name
  stream_analytics_cluster_name = var.stream_analytics_cluster_name

  target_resource_id = var.target_resource_id
  subresource_name   = var.subresource_name

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
