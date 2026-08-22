###############################################################################
# Outputs
#
#   The Resource ID first, then the name, then the target, then the facts a
#   reader cannot see in the plan.
#
#   THE MOST IMPORTANT FACT HERE IS AN ABSENCE. The connection this resource
#   creates starts out PENDING and must be approved by the target's owner, and
#   the connection state is not an attribute of the resource -- so it cannot be
#   an output either. That absence is itself emitted, because a reader who
#   assumes a successful apply means a working private route will be wrong and
#   will get no signal.
###############################################################################

locals {
  # target_resource_id is validated against an anchored Resource ID pattern, so
  # these indices are safe:
  #   /subscriptions/<2>/resourceGroups/<4>/providers/<6>/<7>/<8>
  target_parts = split("/", var.target_resource_id)

  target_subscription_id     = local.target_parts[2]
  target_resource_group_name = local.target_parts[4]
  target_provider_namespace  = local.target_parts[6]
  target_resource_type       = local.target_parts[7]

  target_shares_the_cluster_resource_group = (
    local.target_resource_group_name == var.resource_group_name
  )
}

output "id" {
  description = "Resource ID of the managed private endpoint on the cluster. Note this identifies the ENDPOINT record on the Stream Analytics cluster, not the target resource, which has its own Resource ID."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.id
}

output "name" {
  description = "Name of the managed private endpoint."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.name
}

output "resource_group_name" {
  description = "Resource group holding the CLUSTER. This is not necessarily the resource group of the target, which may live anywhere."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.resource_group_name
}

output "stream_analytics_cluster_name" {
  description = "Name of the parent Stream Analytics cluster. Every other module in this family binds to a JOB; this one binds to a cluster, and there is no way to attach a managed private endpoint to a job directly."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.stream_analytics_cluster_name
}

output "target_resource_id" {
  description = "Resource ID of the service on the other side of the private link, as configured."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.target_resource_id
}

output "target_provider_namespace" {
  description = "Provider namespace of the target, parsed from its Resource ID -- for example Microsoft.Storage or Microsoft.KeyVault. Emitted because this module deliberately does not restrict which services may be targeted, so this is how a reviewer sees what is actually being connected."
  value       = local.target_provider_namespace
}

output "target_resource_type" {
  description = "Resource type of the target, parsed from its Resource ID -- for example storageAccounts or vaults."
  value       = local.target_resource_type
}

output "target_subscription_id" {
  description = "Subscription the target lives in, parsed from its Resource ID. A target in another subscription is legitimate and common, and is worth seeing explicitly because the approval will be somebody else's to give."
  value       = local.target_subscription_id
}

output "target_resource_group_name" {
  description = "Resource group the target lives in, parsed from its Resource ID."
  value       = local.target_resource_group_name
}

output "target_is_outside_the_clusters_resource_group" {
  description = "True when the target is not in the same resource group as the Stream Analytics cluster. This is not a problem -- it is the usual case, and the point of a managed private endpoint -- but it is a reliable signal that the approval step belongs to a different owner, which is the step most often forgotten."
  value       = !local.target_shares_the_cluster_resource_group
}

output "subresource_name" {
  description = "Private-link group ID on the target, as configured. Case-sensitive, and deliberately not validated against a list: which values are legal depends on the target service and the set grows over time."
  value       = azurerm_stream_analytics_managed_private_endpoint.this.subresource_name
}

###############################################################################
# Posture: facts that are consequential, invisible in state, and inferable
# from nothing else in the plan.
###############################################################################

output "the_connection_starts_pending_and_needs_manual_approval" {
  description = "Constant true. The provider creates a MANUAL private link service connection, so the endpoint is filed in a Pending state and whoever owns the TARGET resource must approve it before any traffic flows. Terraform's apply succeeds either way, so a green apply is not evidence of a working private route."
  value       = true
}

output "the_connection_state_is_not_an_attribute_of_this_resource" {
  description = "Constant true, and this absence is the single most important thing about the resource. The provider's read returns the target Resource ID and the group ID and nothing else -- the approval state is not part of the schema. So no output here, no `check` block, and no drift detection in ANY Terraform configuration can see whether the endpoint was ever approved, or whether an approval was later revoked. Confirm it in the portal, the CLI, or with a data-plane test."
  value       = true
}

output "approval_is_granted_by_the_targets_owner_not_by_azure_rbac_on_the_cluster" {
  description = "Constant true. The permission that completes this resource is held by whoever administers the TARGET, and it is exercised as an approval action on that resource. No role assignment on the Stream Analytics cluster grants it, and nothing this module or a sibling role-assignment module creates will substitute."
  value       = true
}

output "this_resource_has_no_update_function_at_all" {
  description = "Constant true. The provider implements create, read and delete and no update, so EVERY edit is a destroy-then-create. The pinned schema corroborates it: the timeouts block on this resource exposes no `update` key, which is why this module's timeouts object has three fields rather than four."
  value       = true
}

output "force_new_fields" {
  description = "Arguments whose change REPLACES this endpoint rather than updating it -- which is all of them, because the resource has no update path. A replacement removes the private route between the destroy and the create, and the new connection starts Pending again and needs re-approval."
  value       = ["name", "resource_group_name", "stream_analytics_cluster_name", "target_resource_id", "subresource_name"]
}

output "force_new_fields_inherited_from_shared_schema_helpers" {
  description = "The subset of the force-new set that a search of the resource file does NOT find, because it comes from a shared schema helper rather than being declared inline. Emitted alongside the full set so the two can be compared: a force-new audit that greps the resource file alone reports four of these five."
  value       = ["resource_group_name"]
}

output "a_replacement_requires_a_new_approval" {
  description = "Constant true, and the practical consequence of the two facts above. Because nothing can be updated in place, any change destroys the endpoint and files a fresh connection -- which arrives Pending, exactly like the first one. Plan edits to this resource around the availability of whoever approves them."
  value       = true
}

output "the_parent_is_a_cluster_which_is_separately_billed" {
  description = "Constant true. Managed private endpoints exist only on a dedicated Stream Analytics cluster, which is a substantial, separately-billed resource with its own lifecycle -- unlike every other module in this family, which binds to a job. There is no way to attach one to a job directly."
  value       = true
}

output "nothing_here_creates_or_reaches_the_target" {
  description = "Constant true. This module files a connection request. It does not create the target resource, check that it exists, verify that the group ID is one the target offers, or confirm that the target has private link enabled at all."
  value       = true
}

output "the_group_id_is_not_validated_against_a_list" {
  description = "Constant true, and a deliberate choice. Which group IDs are legal depends entirely on the target service and the set grows as Azure adds services, so enumerating them here would reject a legal value the day a new one appears -- and a validation failure blocks `terraform destroy` as well as apply. The provider checks only that the string is not empty; Azure rejects a wrong value when the connection is created. The value is case-sensitive."
  value       = true
}

output "a_second_connection_on_this_endpoint_would_be_read_lossily" {
  description = "Constant true, and a provider-behaviour fact rather than a warning about this module. This module creates exactly one connection, but the read loops over whatever connections the endpoint has and overwrites its state each time -- so only the LAST is recorded -- and it joins the group IDs with an EMPTY separator, so two group IDs would be concatenated into one unreadable string. If something outside Terraform adds a connection to this endpoint, the read reports a single value and gives no sign that it did so."
  value       = true
}

output "the_read_dereferences_before_it_checks_for_nil" {
  description = "Constant true. The provider's read tests one field of the response's properties BEFORE the nil guards that follow it, so a response whose model or properties are absent would crash the provider rather than produce an error. It is emitted because the failure would look like a Terraform bug rather than an Azure one, and because the guards further down show the author considered the case possible."
  value       = true
}

output "create_refuses_an_existing_endpoint" {
  description = "Constant true by default. The create reads the record first and returns a requires-import error if one already exists, rather than overwriting it."
  value       = true
}

output "the_import_guard_can_be_disabled_by_a_provider_feature" {
  description = "Constant true. That guard is wrapped in a provider feature flag the CALLER configures in its own features block, and a module cannot see or override it. With the flag set, a create silently overwrites an existing endpoint instead of refusing -- so the absence of an import error is not evidence that no endpoint was there."
  value       = true
}

output "the_importer_checks_the_id_shape_and_does_not_read_the_record" {
  description = "Constant true, and a difference from the output modules in this family. Import here validates that the string is a well-formed managed private endpoint Resource ID and stops; it does not fetch the record to confirm what it is, as the Cosmos DB and Synapse output modules do. The ID pattern is specific enough that this is a small gap rather than a trap, but it is not the same guarantee."
  value       = true
}

output "the_delete_is_polled_to_completion" {
  description = "Constant true. Unlike several outputs in this family, whose delete fires and returns, this one waits for Azure to finish removing the endpoint. That makes the delete timeout the one that can genuinely be reached -- and it means a destroy holds the apply until the private route is actually gone."
  value       = true
}

output "timeouts_has_three_fields_because_there_is_no_update" {
  description = "Constant true. The pinned schema's timeouts block on this resource exposes create, read and delete and no update. A caller who copies a four-field timeouts block from a sibling module gets no error and no effect, because Terraform's object-type conversion silently DISCARDS a key the type does not declare."
  value       = true
}

output "fields_azure_returns_on_read" {
  description = "Fields the provider reads back from the service, and therefore the only ones where drift is detectable at all. The approval state is absent because it is not part of the resource's schema, which is why it needed its own output above."
  value       = ["target_resource_id", "subresource_name"]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Constant true. The pinned schema exposes no tags argument on this resource, confirmed field by field. Apply tagging policy to the Stream Analytics cluster instead."
  value       = true
}
