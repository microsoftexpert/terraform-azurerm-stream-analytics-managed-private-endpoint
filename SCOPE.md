# SCOPE — terraform-azurerm-stream-analytics-managed-private-endpoint

## Design intent

Creates one **managed private endpoint on a Stream Analytics CLUSTER** as the keystone
`azurerm_stream_analytics_managed_private_endpoint` named `this` — the private route by which jobs on that
cluster reach another Azure service. The module exists to state three things a plan cannot show. **Its
parent is a cluster, not a job** — it is the only resource in this family that is not a child of a job.
**It has no update path at all**, so every edit is a destroy-then-create, and the schema corroborates that
by exposing no `update` timeout key. And **the connection it files starts Pending and its state is not an
attribute of the resource**, so a successful apply is not evidence of a working private route and nothing
in Terraform can ever tell you otherwise.

## In scope

- `azurerm_stream_analytics_managed_private_endpoint` — keystone `this` (single).

## Out of scope / consumed by id

- The **Stream Analytics cluster**, consumed by name and resource group, owned by
  `terraform-azurerm-stream-analytics-cluster`. A dedicated cluster is a substantial, separately-billed
  resource, and it is the only place a managed private endpoint can exist — there is no way to attach one
  to a job.
- 🔴 The **approval of the connection**, which belongs to whoever owns the TARGET resource and happens
  outside Terraform entirely. No role assignment on the cluster grants it, and
  `terraform-azurerm-role-assignments` cannot help.
- 🔴 The **target resource** itself — a storage account, Key Vault, SQL server, Event Hubs namespace and so
  on. Nothing here creates it, checks that it exists, confirms that it has private link enabled, or
  verifies that the group ID is one it offers.
- The **virtual network**. This is a *managed* private endpoint: the service owns the network object, and
  there is no subnet argument on the resource. A caller's own VNet is not involved, which is precisely the
  difference between this and `terraform-azurerm-private-endpoint`.
- The **jobs** that use the route, owned by `terraform-azurerm-stream-analytics-job`. They reach the target
  through the cluster and reference nothing here.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `stream_analytics_cluster_name` | `string` | `terraform-azurerm-stream-analytics-cluster` output `name` |
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` output `name` |
| `target_resource_id` | `string` | the target service's own module, output `id` |

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/clusters/privateEndpoints/write`**, **`.../read`** and **`.../delete`** on the
  target cluster. A custom role scoped to the cluster is enough; **Contributor** is broader than necessary.
- **Nothing on the target resource is required to CREATE the endpoint.** Filing a connection request needs
  no permission on the thing being connected to — which is what makes the approval step meaningful.
- 🔴 **The approval is a separate action held by the TARGET's owner**, exercised on the target resource
  (`Microsoft.<Namespace>/<type>/privateEndpointConnections/write` on that resource, or the equivalent
  portal action). It is frequently a different team, and no permission granted on the Stream Analytics
  cluster substitutes for it.

> 🔒 This module handles **no credential of any kind** — there is no key, no password and no token on this
> resource. Plan access is not credential access here, which is unusual in this family and worth stating.

## Azure Prerequisites

- An existing **Stream Analytics cluster** in the resource group named here.
- An existing **target resource** with private link support and the intended sub-resource available.
- 🔴 A **human or process able to approve the connection** on the target, with the target's own permissions.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID of the endpoint record | review |
| `name` | Name of the endpoint | review |
| `resource_group_name` | Resource group holding the CLUSTER | sibling modules |
| `stream_analytics_cluster_name` | The cluster it belongs to | sibling modules |
| `target_resource_id` | The service on the other side | **security review** |
| `target_provider_namespace` / `target_resource_type` | What is being connected, parsed | **security review** |
| `target_subscription_id` / `target_resource_group_name` | Where the target lives, parsed | **approval routing** |
| `target_is_outside_the_clusters_resource_group` | **Computed** | **approval routing** |
| `subresource_name` | The private-link group ID | design review |
| `the_connection_starts_pending_and_needs_manual_approval` | Constant true | **operational review** |
| `the_connection_state_is_not_an_attribute_of_this_resource` | Constant true | **operational review** |
| `approval_is_granted_by_the_targets_owner_not_by_azure_rbac_on_the_cluster` | Constant true | **access review** |
| `this_resource_has_no_update_function_at_all` | Constant true | **change planning** |
| `force_new_fields` | All five | **change planning** |
| `force_new_fields_inherited_from_shared_schema_helpers` | The one a grep misses | change planning |
| `a_replacement_requires_a_new_approval` | Constant true | **change planning** |
| `the_parent_is_a_cluster_which_is_separately_billed` | Constant true | cost review |
| `nothing_here_creates_or_reaches_the_target` | Constant true | operational review |
| `the_group_id_is_not_validated_against_a_list` | Constant true | design rationale |
| `a_second_connection_on_this_endpoint_would_be_read_lossily` | Constant true | drift review |
| `the_read_dereferences_before_it_checks_for_nil` | Constant true | design rationale |
| `create_refuses_an_existing_endpoint` | Constant true | import review |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant true | design rationale |
| `the_importer_checks_the_id_shape_and_does_not_read_the_record` | Constant true | import review |
| `the_delete_is_polled_to_completion` | Constant true | operational review |
| `timeouts_has_three_fields_because_there_is_no_update` | Constant true | design rationale |
| `fields_azure_returns_on_read` | Where drift is detectable at all | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant true | tagging policy |

> There is no secret on this resource, so nothing is redacted and no fingerprint is emitted.

## Provider gotchas

- 🔴 **The parent is a CLUSTER, not a job.** Every other module in this family binds to a job. There is no
  way to attach a managed private endpoint to a job directly.
- 🔴 **The resource has no update function at all** and all five arguments are force-new. The pinned schema
  corroborates it: **the `timeouts` block here exposes only `create`, `read` and `delete`** — no `update`
  key — which is why this module's timeouts object has three fields.
- 🔴 **The connection is created as a MANUAL private link service connection**, so it is filed Pending and
  the target's owner must approve it. Terraform's apply succeeds either way.
- 🔴 **The connection state is not part of the resource's schema**, so it cannot be an output, cannot be
  read by a `check` block, and cannot be detected as drift. A revoked approval looks identical to a working
  one from Terraform's point of view.
- 🔴 **The read dereferences the response's properties BEFORE the nil guards that follow it**, so a response
  without properties would crash the provider rather than produce an error.
- 🔴 **The read is lossy if the endpoint carries more than one connection.** It loops and overwrites its
  state each iteration, so only the last survives, and it joins the group IDs with an **empty** separator,
  so two would be concatenated into one unreadable string. This module creates exactly one.
- ⚠️ **`resource_group_name` takes its force-new from a shared schema helper**, so a `ForceNew` search of
  the resource file finds four of the five.
- ⚠️ **Both `target_resource_id` and `subresource_name` are validated only as non-empty strings** by the
  provider. Azure rejects a wrong group ID when the connection is created, not at apply.
- ✅ **The delete is polled to completion**, unlike several outputs in this family whose delete fires and
  returns — so a destroy holds the apply until the route is genuinely gone.
- ⚠️ **Import validates the ID shape only.** Unlike the Cosmos DB, Synapse and Function output resources,
  there is no custom importer that fetches the record to confirm what it is.
- The provider will not initialize without a caller-side `features {}` block.

## Design decisions

- Per this module suite's standalone-module convention, the single keystone resource is named `this` and the
  Resource ID is emitted first.
- 🔴 **The `timeouts` object has THREE fields, and that is deliberate and schema-confirmed.** The resource
  has no update operation and the pinned schema exposes no `update` key for it. Carrying the usual four
  would have been worse than useless: Terraform's object-type conversion **silently discards** a key the
  type does not declare, so a caller copying a four-field block from a sibling would see no error and no
  effect. The fact is emitted as its own output.
- 🔴 **The absence of an approval-state attribute is emitted as an output.** A constant that describes what
  the resource *cannot* tell you is unusual, and it earns its place here precisely because the failure is
  silent: a green apply, a clean plan, and no traffic. It is the one thing a reader most needs and the one
  thing no configuration can surface.
- 🔴 **`subresource_name` is NOT validated against a list of group IDs.** Which values are legal depends on
  the target service and the set grows as Azure adds services, so enumerating them would reject a legal
  value the day a new one appears — and a `validation {}` failure blocks `terraform destroy` as well as
  apply. The provider checks only that the string is not empty; Azure rejects a wrong value at connection
  time. Only the certainly-wrong shape, a value containing a slash, is refused.
- 🔴 **`target_resource_id` is NOT anchored to a particular resource type**, for the same reason: the set of
  services supporting private link changes. The parsed provider namespace and resource type are **emitted**
  instead, so a reviewer can see what is being connected without the module having to approve of it.
- **`target_is_outside_the_clusters_resource_group` is COMPUTED rather than constant**, because it depends
  entirely on the caller's topology and the module can work it out from the two values it was given. It is
  not a problem — it is the usual case — but it is a reliable signal that the approval belongs to someone
  else, which is the step most often forgotten.
- **The provider's nil-dereference and lossy-read behaviours are emitted as facts** rather than left
  unsaid, because both would present as a Terraform fault rather than an Azure one.
- All argument, default, force-new, timeout and validation facts are confirmed against the live provider
  schema and the provider source at the pinned 4.x line — including reading the create, read *and* delete
  functions, and dumping the `timeouts` block's keys from the schema rather than assuming they match the
  family.
