# ☁️ Azure **Stream Analytics Managed Private Endpoint** Terraform Module

> One managed private endpoint on a Stream Analytics **cluster** — the private route by which jobs on that
> cluster reach another Azure service — targeting `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32)](#)
[![Caveat](https://img.shields.io/badge/caveat-approval%20is%20invisible%20to%20Terraform-B45309)](#)

---

## 🧩 Overview

- 🔌 Declares a private route from a Stream Analytics **cluster** to another Azure service — the target's
  Resource ID and the private-link group ID, and nothing else.
- 🧭 **Its parent is a CLUSTER, not a job.** Every other module in this family binds to a job; there is no
  way to attach a managed private endpoint to a job directly.
- 🔴 **The connection is filed Pending and the TARGET's owner must approve it.** Terraform's apply succeeds
  either way, so a green apply is not evidence of a working route.
- 🔴 **The approval state is not an attribute of this resource**, so no output here, no `check` block, and no
  drift detection in *any* Terraform configuration can see whether it was ever approved — or later revoked.
- 🧊 **There is no update operation at all** and all five arguments are force-new. The schema corroborates
  it: the `timeouts` block exposes no `update` key, which is why this module's timeouts object has **three**
  fields rather than four.
- 🧮 **Computes** whether the target sits outside the cluster's own resource group — the reliable signal
  that the approval belongs to a different team.
- 🔓 Handles **no credential of any kind**, which is unusual in this family and worth stating plainly.
- 🏷️ Carries no `tags` and no `location`; the universal tail is `timeouts` only.

> 💡 **Why it matters:** the failure mode here is silence. A correct configuration applies cleanly, plans
> cleanly forever, and carries no traffic until a human somewhere else clicks approve. Terraform cannot see
> that gap, so this module's job is to say so in as many places as a reader might look.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it helps other people find it.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  RG["terraform-azurerm-resource-group"]
  CLUSTER["terraform-azurerm-stream-analytics-cluster"]
  JOB["terraform-azurerm-stream-analytics-job"]
  SA["terraform-azurerm-storage-account"]
  KV["terraform-azurerm-key-vault"]
  RA["terraform-azurerm-role-assignments"]
  PE["terraform-azurerm-private-endpoint"]
  THIS["terraform-azurerm-stream-analytics-managed-private-endpoint"]
  APPROVAL["an approval on the TARGET, given by its owner outside Terraform"]

  RG -->|"name and location"| CLUSTER
  CLUSTER -->|"name plus resource_group_name"| THIS
  CLUSTER -->|"stream_analytics_cluster_id"| JOB
  SA -->|"id, as one possible target"| THIS
  KV -->|"id, as another possible target"| THIS
  THIS -.->|"files a PENDING connection that must be approved"| APPROVAL
  RA -.->|"grants NOTHING that approves it"| APPROVAL
  JOB -.->|"jobs reach the target through this route, and reference it nowhere"| THIS
  PE -.->|"the CALLER-owned alternative, which does take a subnet"| THIS

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class CLUSTER target
  class RG,JOB,SA,KV,RA,PE,APPROVAL sib
```

The dotted edges carry the design advice. The **approval** is the step no Terraform resource performs and no
role assignment on the cluster grants; the **jobs** use the route without referencing it; and
`terraform-azurerm-private-endpoint` is the caller-owned alternative — that one does take a subnet, and this
one has no subnet argument at all, because the service owns the network object.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  IDENT["name, resource_group_name, stream_analytics_cluster_name"]
  TARGET["target_resource_id and subresource_name"]
  NOTE["all five are force-new, and there is NO update operation"]
  THIS["azurerm_stream_analytics_managed_private_endpoint.this"]
  OID["id"]
  OPEND["the_connection_starts_pending_and_needs_manual_approval"]
  OSTATE["the_connection_state_is_not_an_attribute_of_this_resource"]
  OTHREE["timeouts_has_three_fields_because_there_is_no_update"]

  IDENT --> THIS
  TARGET --> THIS
  NOTE --> THIS
  THIS --> OID
  THIS --> OPEND
  THIS --> OSTATE
  THIS --> OTHREE

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class OID target
  class IDENT,TARGET,NOTE,OPEND,OSTATE,OTHREE sib
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_stream_analytics_managed_private_endpoint` | 1 (`this`) | one endpoint on one cluster |

```
/subscriptions/SUB/resourceGroups/RG/providers/Microsoft.StreamAnalytics/clusters/CLUSTER/privateEndpoints/NAME
```

> ℹ️ That ID identifies the **endpoint record on the cluster**, not the target service, which has its own
> Resource ID under its own provider namespace.

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures the provider, its authentication, and the mandatory `features {}` block |
| Resources created | 1 |

**Schema notes that bite**

- 🔴 **The parent is a cluster.** `stream_analytics_cluster_name`, not a job name. A dedicated cluster is a
  substantial, separately-billed resource, so this module is only reachable by a topology that already has
  one.
- 🔴 **The connection is created as a MANUAL private link service connection**, so it arrives Pending and
  the target's owner must approve it before traffic flows.
- 🔴 **The approval state is not in the resource's schema.** The read returns the target Resource ID and the
  group ID and nothing else. A revoked approval and a working one look identical from Terraform.
- 🔴 **There is no update function.** All five arguments are force-new and every edit is a
  destroy-then-create — which removes the route in between and files a fresh connection that is Pending
  again.
- 🔴 **The `timeouts` block has only `create`, `read` and `delete`.** Confirmed against the pinned schema
  rather than inferred from the family. A four-field block copied from a sibling module would be **silently
  discarded** by Terraform's object-type conversion: no error, no effect.
- 🔴 **The read dereferences the response's properties before the nil guards that follow it**, so a response
  without properties would crash the provider rather than produce an error.
- 🔴 **The read is lossy if the endpoint carries more than one connection.** It loops and overwrites its
  state each iteration — last wins — and joins the group IDs with an **empty** separator, so two would be
  concatenated into one unreadable string. This module creates exactly one.
- ⚠️ **`resource_group_name` takes its force-new from a shared schema helper**, so a `ForceNew` search of
  the resource file finds four of the five.
- ⚠️ **Both `target_resource_id` and `subresource_name` are validated only as non-empty strings.** Azure
  rejects a wrong group ID when the connection is created, not at apply.
- ⚠️ **Import validates the ID shape only** — there is no custom importer that fetches the record, unlike
  the Cosmos DB, Synapse and Function output resources in this family.
- ✅ **The delete is polled to completion**, so a destroy holds the apply until the route is genuinely gone.

---

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/clusters/privateEndpoints/write`**, **`.../read`** and **`.../delete`** on the
  target cluster. A custom role scoped to the cluster is enough; **Contributor** is broader than necessary.
- **Nothing on the target resource is required to CREATE the endpoint.** Filing a connection request needs
  no permission on the thing being connected to — which is exactly what makes the approval meaningful.
- 🔴 **The approval is a separate action held by the TARGET's owner**, exercised on the target resource
  itself. It is frequently a different team, and no permission granted on the cluster substitutes for it.

> 🔓 **This module handles no credential of any kind.** There is no key, password or token on this resource,
> so plan access is not credential access here — unusual in this family, and worth saying rather than
> leaving a reader to assume the usual caveat applies.

---

## Azure Prerequisites

- An existing **Stream Analytics cluster** in the resource group named here.
- An existing **target resource** with private link support and the intended sub-resource available.
- 🔴 A **human or process able to approve the connection** on the target, holding the target's permissions.
- The caller configures `provider "azurerm" { features {} }`, authentication, and the subscription.

---

## 📁 Module Structure

```
terraform-azurerm-stream-analytics-managed-private-endpoint/
├── providers.tf     # required_version, pinned azurerm ~> 4.0, no provider block
├── variables.tf     # 6 typed inputs, 13 validations, a THREE-field timeouts tail
├── main.tf          # the keystone `this`, dynamic timeouts
├── outputs.tf       # 30 outputs: id first, then the target, then posture flags
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name

  target_resource_id = module.storage.id
  subresource_name   = "blob"
}
```

> 🔴 **This apply succeeding does not mean the route works.** The connection is filed Pending and someone
> with permissions on the storage account must approve it. `the_connection_starts_pending_and_needs_manual_approval`
> is `true`, and `the_connection_state_is_not_an_attribute_of_this_resource` is `true` — so Terraform will
> never tell you which state it is in.

> ⚠️ Every argument above is force-new and there is no update path, so treat any later edit as a
> replacement that needs a fresh approval.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `stream_analytics_cluster_name` | `string` | `terraform-azurerm-stream-analytics-cluster` → `name` |
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` → `name` |
| `target_resource_id` | `string` | the target service's own module → `id` |

**Emits**

| Output | Description |
|---|---|
| `id` | Resource ID of the endpoint record (first) |
| `target_provider_namespace` / `target_resource_type` | What is being connected, parsed from the target ID |
| `target_is_outside_the_clusters_resource_group` | **Computed** — the approval-routing signal |
| `the_connection_state_is_not_an_attribute_of_this_resource` | Constant `true` |
| `this_resource_has_no_update_function_at_all` | Constant `true` |
| `timeouts_has_three_fields_because_there_is_no_update` | Constant `true` |

---

## 📚 Example Library

<details><summary><strong>1 · A private route to a storage account</strong></summary>

```hcl
module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name

  target_resource_id = module.storage.id
  subresource_name   = "blob"
}
```

> 💡 `subresource_name` is the private-link **group ID**, not a name you choose. For a storage account it is
> `blob`, `table`, `queue`, `file` or `dfs` depending on which data-plane service the jobs need.

> ⚠️ It is **case-sensitive**, and nothing in Terraform or the provider will tell you which spelling the
> target expects — Azure rejects a wrong value when the connection is created.

</details>

<details><summary><strong>2 · 🔴 The approval Terraform cannot see</strong></summary>

```hcl
module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name
  target_resource_id            = module.storage.id
  subresource_name              = "blob"
}

output "what_terraform_cannot_tell_you" {
  value = {
    starts_pending  = module.storage_route.the_connection_starts_pending_and_needs_manual_approval # true
    state_invisible = module.storage_route.the_connection_state_is_not_an_attribute_of_this_resource # true
  }
}
```

> 🔴 **A successful apply, a clean plan, and no traffic is a valid combination here.** The connection is
> filed Pending; someone with permissions on the storage account must approve it; and the approval state is
> not part of this resource's schema, so nothing in Terraform reflects it.

> ⚠️ **A `check` block will not help**, and neither will drift detection. There is no attribute to read. Use
> the portal, `az network private-endpoint-connection list` against the **target**, or a data-plane test
> from a job.

> 💡 The same is true in reverse: an approval that is later **revoked** produces no drift either. Terraform
> will keep reporting no changes.

</details>

<details><summary><strong>3 · Routing the approval to the right team</strong></summary>

```hcl
module "shared_vault_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-shared-vault"
  resource_group_name           = module.rg.name # rg-streaming
  stream_analytics_cluster_name = module.cluster.name

  # A vault owned by another team, in another resource group.
  target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-platform/providers/Microsoft.KeyVault/vaults/kv-shared"
  subresource_name   = "vault"
}

output "who_approves" {
  value = {
    someone_else = module.shared_vault_route.target_is_outside_the_clusters_resource_group # true
    namespace    = module.shared_vault_route.target_provider_namespace                     # "Microsoft.KeyVault"
    where        = module.shared_vault_route.target_resource_group_name                    # "rg-platform"
    subscription = module.shared_vault_route.target_subscription_id
  }
}
```

> 💡 `target_is_outside_the_clusters_resource_group` is **computed** from the two IDs you passed, not a
> constant. It is not a problem — it is the usual case, and the point of a managed private endpoint — but it
> is a reliable signal that the approval belongs to a different owner, which is the step most often
> forgotten.

> 🔒 Note what is **not** required: no permission on `rg-platform` is needed to create this endpoint. Filing
> the request needs nothing on the target, which is exactly what makes the approval meaningful.

</details>

<details><summary><strong>4 · 🔴 Everything is force-new, and there is no update at all</strong></summary>

```hcl
# EVERY one of these edits destroys and recreates the endpoint.
name                          = "mpe-storage-v2"
resource_group_name           = "rg-streaming-v2"
stream_analytics_cluster_name = "sac-telemetry-v2"
target_resource_id            = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-data/providers/Microsoft.Storage/storageAccounts/stgtelemetry02"
subresource_name              = "table"
```

```hcl
output "what_is_frozen" {
  value = module.storage_route.force_new_fields
  # ["name", "resource_group_name", "stream_analytics_cluster_name",
  #  "target_resource_id", "subresource_name"]
}
```

> 🔴 `this_resource_has_no_update_function_at_all` is `true`. The provider implements create, read and
> delete and nothing else, so there is no such thing as an in-place change here.

> 🔴 `a_replacement_requires_a_new_approval` is `true`. The destroy removes the route, and the create files a
> connection that arrives **Pending** exactly like the first one. Plan edits around the availability of
> whoever approves them.

> ⚠️ A caller cannot add `lifecycle { prevent_destroy }` to a `module` block; `lifecycle` is not valid there.
> Where protection matters, use a `CanNotDelete` management lock — noting that a lock prevents deletion, not
> replacement.

</details>

<details><summary><strong>5 · 🔴 The timeouts object has three fields, not four</strong></summary>

```hcl
module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name
  target_resource_id            = module.storage.id
  subresource_name              = "blob"

  timeouts = {
    create = "30m"
    read   = "5m"
    delete = "10m"
    # there is no `update` -- see below
  }
}
```

> 🔴 `timeouts_has_three_fields_because_there_is_no_update` is `true`. The pinned schema's `timeouts` block
> on this resource exposes `create`, `read` and `delete` and **no `update` key**, because the resource has no
> update operation.

> ⚠️ **This is why it matters more than it sounds.** Terraform's object-type conversion **silently discards**
> a key the type does not declare. A four-field block copied from a sibling module produces **no error and
> no effect** — the one place in Terraform where a wrong input gives no signal at all.

> ✅ `the_delete_is_polled_to_completion` is `true`, so the delete timeout is the one that can genuinely be
> reached: a destroy waits for Azure to finish removing the route.

</details>

<details><summary><strong>6 · The group IDs this module deliberately does not check</strong></summary>

```hcl
# All of these are ACCEPTED. Which are legal depends entirely on the target.
subresource_name = "blob"
subresource_name = "sqlServer"        # camelCase, and correct for a SQL server
subresource_name = "someFutureGroupId" # unknown to this module, possibly valid tomorrow

# REJECTED -- the only shape that is certainly wrong.
subresource_name = "/subscriptions/.../providers/Microsoft.Storage/storageAccounts/stg01"
```

> 💡 `the_group_id_is_not_validated_against_a_list` is `true`, and that is deliberate. The set of legal group
> IDs depends on the target service and grows as Azure adds services, so enumerating them here would reject
> a legal value the day a new one appears — **and a `validation {}` failure blocks `terraform destroy` as
> well as apply.**

> ⚠️ The provider checks only that the string is not empty. Azure rejects a wrong value when the connection
> is created, which is an apply-time failure rather than a validate-time one.

</details>

<details><summary><strong>7 · The targets this module accepts, and the one shape it refuses</strong></summary>

```hcl
# ACCEPTED: any well-formed Resource ID, in any subscription.
target_resource_id = module.storage.id
target_resource_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-other/providers/Microsoft.KeyVault/vaults/kv-shared"
target_resource_id = "/subscriptions/.../resourceGroups/rg-data/providers/Microsoft.EventHub/namespaces/ehns-tel"

# REJECTED: not a Resource ID at all.
target_resource_id = "stgtelemetry01"

# REJECTED: a resource group, with no provider segment.
target_resource_id = "/subscriptions/.../resourceGroups/rg-data"

# REJECTED: a trailing slash, which the provider would send verbatim.
target_resource_id = "/subscriptions/.../storageAccounts/stg01/"
```

> 💡 The pattern is deliberately **not anchored to a resource type**. The set of services supporting private
> link changes over time, and pinning it would reject a legal target the day Azure adds one.

> 🔒 What the module does instead is **emit** what you configured: `target_provider_namespace` and
> `target_resource_type` are parsed out, so a reviewer can see exactly what is being connected without the
> module having to approve of it.

</details>

<details><summary><strong>8 · Several routes from one cluster</strong></summary>

```hcl
locals {
  routes = {
    blob  = { target = module.storage.id, group = "blob" }
    vault = { target = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-platform/providers/Microsoft.KeyVault/vaults/kv-shared", group = "vault" }
  }
}

module "routes" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"
  for_each = local.routes

  name                          = "mpe-${each.key}"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name

  target_resource_id = each.value.target
  subresource_name   = each.value.group
}
```

> 💡 `for_each` over a keyed map rather than `count`, so removing `vault` never re-indexes `blob` — which
> matters more than usual here, because a re-index would replace a resource whose every field is force-new
> and whose replacement needs a fresh approval.

> ⚠️ **Each route needs its own approval**, and they may belong to different owners. Emit
> `target_is_outside_the_clusters_resource_group` per instance to see which.

</details>

<details><summary><strong>9 · How this differs from an ordinary private endpoint</strong></summary>

```hcl
# THIS module: the SERVICE owns the network object. No subnet, no NIC, no IP.
module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name
  target_resource_id            = module.storage.id
  subresource_name              = "blob"
}
```

> 💡 `terraform-azurerm-private-endpoint` is the caller-owned alternative: it takes a `subnet_id`, creates a
> NIC in your VNet, and gives you a private IP you can see. **This resource has no subnet argument at all**,
> because a managed service has no subnet you control — which is the whole reason managed private endpoints
> exist.

> ⚠️ Do not go looking for a private IP or a NIC in this module's outputs. There are none, and their absence
> is not an omission.

</details>

<details><summary><strong>10 · Importing an existing endpoint</strong></summary>

```hcl
import {
  to = module.storage_route.azurerm_stream_analytics_managed_private_endpoint.this
  id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-streaming/providers/Microsoft.StreamAnalytics/clusters/sac-telemetry/privateEndpoints/mpe-storage"
}
```

> ⚠️ `the_importer_checks_the_id_shape_and_does_not_read_the_record` is `true`. Import validates that the
> string is a well-formed managed private endpoint Resource ID and stops — it does not fetch the record to
> confirm what it is, as the Cosmos DB, Synapse and Function output modules in this family do. The ID
> pattern is specific enough that this is a small gap rather than a trap, but it is not the same guarantee.

> 💡 Importing tells you nothing about the approval state either, for the same reason as everywhere else on
> this page.

</details>

<details><summary><strong>11 · Two provider behaviours worth knowing about</strong></summary>

```hcl
output "provider_quirks" {
  value = {
    lossy_if_multiple = module.storage_route.a_second_connection_on_this_endpoint_would_be_read_lossily # true
    nil_deref         = module.storage_route.the_read_dereferences_before_it_checks_for_nil             # true
  }
}
```

> ⚠️ **The read is lossy if the endpoint carries more than one connection.** It loops over them and
> overwrites its state each iteration, so only the **last** survives, and it joins the group IDs with an
> **empty separator** — so `["blob", "file"]` becomes `blobfile`. This module creates exactly one
> connection, so this bites only when something outside Terraform adds another.

> ⚠️ **The read dereferences the response's properties before its own nil guards.** A response without
> properties would crash the provider rather than produce an error — and the guards a few lines further
> down show the author considered the case possible. It is recorded here because the failure would look
> like a Terraform bug rather than an Azure one.

</details>

<details><summary><strong>12 · 🏗️ End-to-end composition</strong></summary>

```hcl
module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-streaming"
  location = "eastus"
}

module "storage" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-storage-account.git?ref=v1.0.0"

  name                = "stgtelemetry01"
  resource_group_name = module.rg.name
  location            = module.rg.location
}

module "cluster" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-cluster.git?ref=v1.0.0"

  name                = "sac-telemetry"
  resource_group_name = module.rg.name
  location            = module.rg.location
  streaming_capacity  = 36
}

module "storage_route" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-managed-private-endpoint.git?ref=v1.0.0"

  name                          = "mpe-storage"
  resource_group_name           = module.rg.name
  stream_analytics_cluster_name = module.cluster.name

  target_resource_id = module.storage.id
  subresource_name   = "blob"
}

module "job" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job.git?ref=v1.0.0"

  name                 = "job-telemetry"
  resource_group_name  = module.rg.name
  location             = module.rg.location
  transformation_query = "SELECT * INTO [out-blob] FROM [in-events]"
}

output "route_posture" {
  value = {
    endpoint_id     = module.storage_route.id
    connecting_to   = module.storage_route.target_provider_namespace
    group_id        = module.storage_route.subresource_name
    someone_else    = module.storage_route.target_is_outside_the_clusters_resource_group
    approval_hidden = module.storage_route.the_connection_state_is_not_an_attribute_of_this_resource
  }
}
```

> 🔴 **This composition applies cleanly and the route does not work yet.** The connection is Pending until
> approved on the storage account, and nothing above will tell you when that happens.

> 💡 The **job does not reference the endpoint at all**. It reaches the storage account through the cluster,
> and Terraform records no dependency between them — so ordering here is a matter of the cluster existing,
> not of the route being usable.

> ⚠️ The cluster is the expensive part of this composition, not the endpoint. `streaming_capacity = 36` is
> the smallest a cluster comes.

</details>

---

## 📥 Inputs

**Identity** — `name`, `resource_group_name`, `stream_analytics_cluster_name` (all required, all force-new).
**Target** — `target_resource_id`, `subresource_name` (both required, both force-new).
**Tail** — `timeouts`, with **three** fields.

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "target_resource_id" {
  type = string # any well-formed Resource ID; deliberately NOT anchored to a
                # resource type, because the set of private-link-capable
                # services grows over time
}

variable "subresource_name" {
  type = string # the private-link group id: blob, table, vault, sqlServer, ...
                # CASE-SENSITIVE, and deliberately not validated against a list
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
    # NO `update` -- the resource has no update operation, and the schema
    # exposes no such key. A fourth field would be silently discarded.
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Resource ID of the endpoint record | first |
| `name` | Name of the endpoint | |
| `resource_group_name` | Resource group holding the CLUSTER | |
| `stream_analytics_cluster_name` | The parent cluster | |
| `target_resource_id` | The service on the other side | |
| `target_provider_namespace` | Parsed from the target ID | |
| `target_resource_type` | Parsed from the target ID | |
| `target_subscription_id` | Parsed from the target ID | |
| `target_resource_group_name` | Parsed from the target ID | |
| `target_is_outside_the_clusters_resource_group` | **Computed** | approval routing |
| `subresource_name` | The private-link group ID | case-sensitive |
| `the_connection_starts_pending_and_needs_manual_approval` | Constant `true` | |
| `the_connection_state_is_not_an_attribute_of_this_resource` | Constant `true` | |
| `approval_is_granted_by_the_targets_owner_not_by_azure_rbac_on_the_cluster` | Constant `true` | |
| `this_resource_has_no_update_function_at_all` | Constant `true` | |
| `force_new_fields` | All five | |
| `force_new_fields_inherited_from_shared_schema_helpers` | The one a grep misses | |
| `a_replacement_requires_a_new_approval` | Constant `true` | |
| `the_parent_is_a_cluster_which_is_separately_billed` | Constant `true` | |
| `nothing_here_creates_or_reaches_the_target` | Constant `true` | |
| `the_group_id_is_not_validated_against_a_list` | Constant `true` | |
| `a_second_connection_on_this_endpoint_would_be_read_lossily` | Constant `true` | |
| `the_read_dereferences_before_it_checks_for_nil` | Constant `true` | |
| `create_refuses_an_existing_endpoint` | Constant `true` | |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant `true` | |
| `the_importer_checks_the_id_shape_and_does_not_read_the_record` | Constant `true` | |
| `the_delete_is_polled_to_completion` | Constant `true` | |
| `timeouts_has_three_fields_because_there_is_no_update` | Constant `true` | |
| `fields_azure_returns_on_read` | Where drift is visible | |
| `this_resource_supports_no_azure_resource_tags` | Constant `true` | |

There is no secret on this resource, so nothing is redacted and no fingerprint is emitted.

---

## 🧠 Architecture Notes

**The most important thing about this resource is something it cannot tell you.** The connection it creates
is a *manual* private link service connection, which means it is filed in a Pending state and somebody with
permissions on the target must approve it. The approval state is not part of the resource's schema, so it
cannot be an output, cannot be read by a `check` block, and cannot be detected as drift. A green apply, a
clean plan and zero traffic is a valid combination — and so is an approval that was granted last month and
revoked yesterday. The module emits that absence as a constant because a reader who assumes the usual
Terraform guarantees will be wrong in a way nothing signals.

**It is the only module in this family whose parent is a cluster.** Everything else here binds to a Stream
Analytics job. A managed private endpoint cannot be attached to a job at all — it belongs to a dedicated
cluster, which is a substantial and separately-billed resource. That means this module is only reachable by
a topology that already has one, and it is worth confirming the cluster is intended before reaching for the
endpoint.

**Nothing about this resource can be changed.** There is no update function in the provider at all, and all
five arguments are force-new, so every edit is a destroy followed by a create. The route disappears in
between, and the new connection arrives Pending exactly as the first one did — which makes editing this
resource an operational event rather than a configuration change.

**The `timeouts` object has three fields, and that was checked rather than assumed.** The schema's timeouts
block for this resource exposes `create`, `read` and `delete` and no `update`, which follows from there
being no update operation. Carrying the family's usual four fields would have been worse than useless:
Terraform's object-type conversion **silently discards** a key the declared type does not include, so a
caller copying a four-field block from a sibling module would get no error and no effect. That is the one
place in Terraform where a wrong input produces no signal at all, which is why the fact is emitted as its
own output rather than buried in a description.

**Two things are deliberately not validated, for the same reason.** The group ID is not checked against a
list because which values are legal depends on the target service and the set grows as Azure adds services;
the target Resource ID is not anchored to a resource type because the set of private-link-capable services
grows too. Enforcing either would reject a legal value the day Azure adds one — and a `validation {}`
failure blocks `terraform destroy` as well as apply, so the cost of being wrong is high. What the module
does instead is **parse and emit**: the target's provider namespace, resource type, subscription and
resource group are all available as outputs, so a reviewer sees exactly what is being connected without the
module having to hold an opinion about it.

**The approval-routing signal is computed rather than stated.** Whether the target sits outside the
cluster's resource group depends entirely on the caller's topology, and the module can work it out from the
two values it was given. It is not a problem — a target in another resource group is the usual case and the
whole point — but it is a reliable indicator that the approval belongs to a different team, which is the
step most often forgotten.

---

## 🧱 Design Principles

| Concern | This module's position | Why |
|---|---|---|
| Credentials | none exist on this resource, and the module says so | leaving it unsaid invites the usual caveat to be assumed |
| Approval | emitted as an absence, in several places | a green apply is not evidence of a working route |
| Group ID | **not** validated against a list | the set grows; refusing would reject legal input and block destroy |
| Target ID | shape enforced, resource type **not** | same reason; parsed and emitted instead |
| Mutability | the no-update fact is emitted, not implied | every edit is an operational event needing re-approval |
| Timeouts | three fields, schema-confirmed | a fourth would be silently discarded, with no error and no effect |
| Derivation | compute the approval-routing signal from the two IDs | it depends on the caller's topology, and the module can see it |

> 🔒 Where this suite's secure-by-default rule usually shapes a module, there is nothing here for it to act
> on: no key, no password, no token, no public-access toggle. The security-relevant decision on this
> resource is entirely about **who approves the connection**, and that belongs to the target's owner.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — never a branch. This module is plan-only from a workstation; a human
applies from CI.

---

## 🧪 Testing

`terraform validate` and `terraform fmt -check` are the offline proof gate. All 13 `validation {}` blocks
fire at plan. Each was exercised with a negative fixture that fires it and a fully-populated positive
fixture that does not, driven from `.tfvars` files through `terraform console` — which, unlike
`terraform validate` on a *calling* configuration, does evaluate root-module variable validations. A parse
guard runs first, because a fixture that fails to parse reports exactly like a check that did not fire.

Three negatives target the target-ID shape specifically — a bare name, a resource group with no provider
segment, and a trailing slash — none of which the provider itself would reject.

The positives are where the deliberate restraint is proven: an **unknown group ID**, a **camelCase** group
ID, a target in a **different subscription**, and a **child resource ID** are all accepted. Each would have
been rejected by an over-eager validation, and each is legal.

The derived output expressions were lifted verbatim into a standalone harness and driven through
`terraform console` across four target shapes, asserting the parsed namespace, type, subscription and
resource group, and the computed resource-group comparison. All assertions held.

What only a real `plan`/`apply` exercises: whether the cluster and target exist, and whether the group ID is
one the target actually offers.

What **nothing** exercises, at any stage: whether the connection was ever approved. There is no attribute to
read, which is why that fact is emitted as an output rather than tested.

---

## 💬 Example Output

```
id                                            = "/subscriptions/.../clusters/sac-telemetry/privateEndpoints/mpe-storage"
name                                          = "mpe-storage"
stream_analytics_cluster_name                 = "sac-telemetry"
target_resource_id                            = "/subscriptions/.../resourceGroups/rg-data/providers/Microsoft.Storage/storageAccounts/stgtelemetry01"
target_provider_namespace                     = "Microsoft.Storage"
target_resource_type                          = "storageAccounts"
target_resource_group_name                    = "rg-data"
target_is_outside_the_clusters_resource_group = true
subresource_name                              = "blob"
the_connection_state_is_not_an_attribute_of_this_resource = true
this_resource_has_no_update_function_at_all   = true
force_new_fields                              = ["name", "resource_group_name", "stream_analytics_cluster_name", "target_resource_id", "subresource_name"]
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| The apply succeeded and jobs still cannot reach the target | The connection is Pending and has not been approved | Approve it on the TARGET; `the_connection_state_is_not_an_attribute_of_this_resource` is `true`, so Terraform cannot tell you |
| It worked and then stopped, with no drift | The approval was revoked on the target | Same answer: there is no attribute to read, so check the target directly |
| Azure rejects the connection at apply | The group ID is not one the target offers, or its casing is wrong | The value is case-sensitive and deliberately unvalidated here |
| A trivial edit proposes a destroy and create | All five arguments are force-new and there is no update path | Expected; plan around a fresh approval |
| `timeouts.update` appears to do nothing | It was silently discarded — the type has no such field | Correct behaviour; the resource has no update operation |
| `target_resource_id must be an Azure Resource ID` | A name or hostname was passed | The provider accepts any non-empty string here, so this check is the module's |
| `subresource_name contains a forward slash` | The target's Resource ID was passed into the group-ID field | The ID belongs in `target_resource_id` |
| Looking for a private IP or NIC in the outputs | This is a *managed* endpoint; the service owns the network object | Use `terraform-azurerm-private-endpoint` if you need a caller-owned one |
| Only one connection appears in state after someone added a second | The read overwrites its state per connection and keeps the last | `a_second_connection_on_this_endpoint_would_be_read_lossily` is `true` |
| The provider crashes on refresh | The read dereferences before its nil guards on a partial response | `the_read_dereferences_before_it_checks_for_nil` is `true`; it is a provider fault, not a configuration one |

---

## 🔗 Related Docs

- [`azurerm_stream_analytics_managed_private_endpoint`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_managed_private_endpoint)
- [`azurerm_stream_analytics_cluster`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_cluster)
- [Managed private endpoints in Azure Stream Analytics](https://learn.microsoft.com/azure/stream-analytics/private-endpoints)
- [What is a private endpoint?](https://learn.microsoft.com/azure/private-link/private-endpoint-overview)
- Sibling modules: `terraform-azurerm-stream-analytics-cluster`, `terraform-azurerm-stream-analytics-job`,
  `terraform-azurerm-private-endpoint`, `terraform-azurerm-storage-account`, `terraform-azurerm-key-vault`,
  `terraform-azurerm-resource-group`
- This module's `SCOPE.md`

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
