###############################################################################
# azurerm_stream_analytics_managed_private_endpoint
#
#   One managed private endpoint on a Stream Analytics CLUSTER, giving jobs on
#   that cluster a private route to another Azure service.
#
#   SIX FACTS THAT DECIDE HOW THIS MODULE IS WRITTEN. Each was confirmed
#   against the pinned 4.x provider schema and this resource's source.
#
#   1. THE PARENT IS A CLUSTER, NOT A JOB. Every other module in this family
#      binds to a Stream Analytics job. This one binds to a dedicated cluster,
#      which is a different resource with a different lifecycle -- and it is
#      the only way to get a managed private endpoint at all.
#
#   2. THE RESOURCE HAS NO UPDATE FUNCTION AT ALL, and all five arguments are
#      force-new. Every edit is a destroy-then-create. The schema corroborates
#      it: THE `timeouts` BLOCK HERE HAS NO `update` KEY, which is why this
#      module's timeouts object has three fields rather than the usual four.
#
#   3. THE CONNECTION IS CREATED IN A PENDING STATE AND MUST BE APPROVED by
#      whoever owns the TARGET resource. Terraform's apply succeeds either way.
#
#   4. THE CONNECTION STATE IS NOT AN ATTRIBUTE OF THIS RESOURCE. The read
#      returns the target ID and the group ID and nothing else, so no output,
#      no `check` block and no drift detection in any Terraform configuration
#      can see whether the endpoint was ever approved.
#
#   5. `resource_group_name` TAKES ITS FORCE-NEW FROM A SHARED SCHEMA HELPER,
#      so a search of this resource's file finds 4 of the 5 force-new fields.
#
#   6. THIS RESOURCE SUPPORTS NO AZURE RESOURCE TAGS and no `location`.
#      Confirmed field by field against the pinned schema. Tag the cluster
#      instead.
###############################################################################

variable "name" {
  description = <<-EOT
    Name of the managed private endpoint, unique within the cluster. REQUIRED and FORCE-NEW.

    The provider checks only that the value is not empty. It becomes the last segment of the Resource ID.

    Because this resource has no update path at all, a rename is a destroy followed by a create -- and the
    destroy removes the private route while it is in progress.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or whitespace -- this mirrors the provider's own check, which is the only one it applies to this field."
  }

  validation {
    condition     = var.name == trimspace(var.name)
    error_message = "name has leading or trailing whitespace. The provider does not trim it, and the value becomes the Resource ID's last segment."
  }

  validation {
    condition     = !can(regex("/", var.name))
    error_message = "name contains a forward slash, which cannot appear in a single Resource ID segment. The provider applies no check of its own here, so this module rejects only the shape that is certainly wrong."
  }
}

variable "resource_group_name" {
  description = <<-EOT
    Name of the resource group holding the Stream Analytics CLUSTER. REQUIRED and FORCE-NEW.

    This is the resource group of the cluster, not of the target resource. The two frequently differ -- the
    point of a managed private endpoint is usually to reach a service owned by another team -- and nothing
    here relates them.

    THE FORCE-NEW ON THIS FIELD IS INHERITED FROM A SHARED SCHEMA HELPER rather than declared on the
    resource, so a search of the resource file for force-new fields finds four of the five. The full set is
    emitted as an output, along with the inherited subset.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.resource_group_name)) > 0
    error_message = "resource_group_name must not be empty or whitespace."
  }

  validation {
    condition     = !startswith(var.resource_group_name, "/subscriptions/")
    error_message = "resource_group_name looks like an Azure Resource ID. This field takes the resource group's NAME -- pass the resource-group module's `name` output rather than its `id`."
  }
}

variable "stream_analytics_cluster_name" {
  description = <<-EOT
    Name of the existing Stream Analytics CLUSTER this endpoint belongs to. REQUIRED and FORCE-NEW.

    THE PARENT HERE IS A CLUSTER, NOT A JOB. Every other module in this family binds to a job; this one does
    not, and there is no way to attach a managed private endpoint to a job directly. A dedicated cluster is a
    substantial, separately-billed resource, so this module is only reachable by a topology that already has
    one.

    The provider applies only a not-empty check, so a wrong cluster name is accepted and produces a record
    whose Resource ID points at a cluster nobody is running. Nothing here verifies that the cluster exists.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.stream_analytics_cluster_name)) > 0
    error_message = "stream_analytics_cluster_name must not be empty or whitespace -- this mirrors the provider's own check."
  }

  validation {
    condition     = !startswith(var.stream_analytics_cluster_name, "/subscriptions/")
    error_message = "stream_analytics_cluster_name is a Resource ID. This resource takes the cluster's NAME and a separate resource_group_name -- pass the stream-analytics-cluster module's `name` output rather than its `id`."
  }
}

variable "target_resource_id" {
  description = <<-EOT
    Resource ID of the service this endpoint connects to. REQUIRED and FORCE-NEW.

    This is the resource on the other side of the private link -- a storage account, a SQL server, a Key
    Vault, an Event Hubs namespace and so on. The provider checks only that the string is not empty, so this
    module additionally rejects values that are certainly not Resource IDs.

    IT IS DELIBERATELY NOT ANCHORED TO A PARTICULAR RESOURCE TYPE. The set of services that support private
    link changes over time, and enumerating it here would reject a legal target the day Azure adds one. The
    provider namespace actually configured is emitted as an output instead, so a reviewer can see what is
    being connected without the module having to approve of it.

    THE CONNECTION IT CREATES IS MANUAL AND STARTS OUT PENDING. Whoever owns THIS resource must approve it
    before any traffic flows, and that approval happens outside Terraform entirely.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.target_resource_id)) > 0
    error_message = "target_resource_id must not be empty or whitespace -- this mirrors the provider's own check, which is the only one it applies to this field."
  }

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/[^/]+/[^/]+/[^/]+", var.target_resource_id))
    error_message = "target_resource_id must be an Azure Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/<namespace>/<type>/<name>. The provider accepts any non-empty string here, so a name or a hostname passed by mistake would apply cleanly and fail only when the connection was created."
  }

  validation {
    condition     = !endswith(var.target_resource_id, "/")
    error_message = "target_resource_id ends with a trailing slash. The provider sends the value exactly as written, so the trailing slash reaches Azure and the target will not be matched."
  }
}

variable "subresource_name" {
  description = <<-EOT
    Sub-resource (group ID) on the target to connect to. REQUIRED and FORCE-NEW.

    This is the private-link group ID -- `blob`, `table`, `sqlServer`, `vault`, `namespace` and so on. Which
    values are legal depends entirely on the target service, and the set grows as Azure adds services.

    IT IS DELIBERATELY NOT VALIDATED AGAINST A LIST. Enumerating the group IDs here would reject a legal
    value the day a new one appears, and a validation failure blocks `terraform destroy` as well as apply.
    The provider itself checks only that the string is not empty, and Azure rejects a wrong value when the
    connection is created.

    IT IS CASE-SENSITIVE. `sqlServer` is not `sqlserver`, and nothing in Terraform or the provider will tell
    you which one the target expects.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.subresource_name)) > 0
    error_message = "subresource_name must not be empty or whitespace -- this mirrors the provider's own check, which is the only one it applies to this field."
  }

  validation {
    condition     = var.subresource_name == trimspace(var.subresource_name)
    error_message = "subresource_name has leading or trailing whitespace. The provider does not trim it and the value is compared exactly by Azure, so a padded value simply will not match."
  }

  validation {
    condition     = !can(regex("/", var.subresource_name))
    error_message = "subresource_name contains a forward slash, so it is probably a Resource ID rather than a group ID. This field takes a short name such as \"blob\", \"table\", \"vault\" or \"sqlServer\" -- the target's Resource ID belongs in target_resource_id."
  }
}

###############################################################################
# Universal tail
#   azurerm_stream_analytics_managed_private_endpoint exposes NO `tags`
#   argument in the pinned 4.x schema -- confirmed field by field against it --
#   so the tail is `timeouts` only. Tag the CLUSTER instead. There is no
#   `location`: the endpoint is a child record of the cluster.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts as Go duration strings such as "30m" or "1h30m". Leave null for the
    provider defaults, which on this resource are create 30m, read 5m and delete 5m.

    THIS OBJECT HAS THREE FIELDS RATHER THAN THE USUAL FOUR, and that is not an omission. The resource has
    no update function at all, and the pinned schema's `timeouts` block for it exposes no `update` key --
    confirmed against the schema rather than inferred. Adding one here would be worse than useless: a key
    not declared in an object type is silently DISCARDED by Terraform's type conversion rather than
    reported, so a caller who copied a four-field block from a sibling module would see no error and no
    effect.

    That same silent discard applies to any misspelling, so check the spelling of the three that are here.

    THE DELETE IS A POLLED OPERATION -- the provider waits for Azure to finish removing the endpoint rather
    than firing and forgetting -- so the delete timeout is the one that can genuinely be reached.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null
}
