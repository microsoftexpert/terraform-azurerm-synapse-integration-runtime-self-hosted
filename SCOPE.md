# SCOPE — terraform-azurerm-synapse-integration-runtime-self-hosted

## Design intent

Registers one **self-hosted integration runtime** on a Synapse workspace as the keystone
`azurerm_synapse_integration_runtime_self_hosted` named `this` — the registration for compute you run
yourself, on your own machines, to reach data Azure cannot. The module exists mainly for the credential
handling: **the provider reads two authorization keys on every refresh and marks neither of them
sensitive**, so plan access is key access and anything that prints them prints them in the clear. It also
publishes the fact that this record **runs nothing until a node is installed**, and a name-validation defect
the provider shares with its Azure sibling in mirror image.

## In scope

- `azurerm_synapse_integration_runtime_self_hosted` — keystone `this` (single).

## Out of scope / consumed by id

- The **Synapse workspace**, consumed by `id` and owned by the `synapse-workspace` module.
- `azurerm_synapse_integration_runtime_azure`, the **Azure (managed)** runtime — Microsoft-hosted compute
  with a region and a core count — owned by `terraform-azurerm-synapse-integration-runtime-azure`. The two
  do not even share a name rule.
- **The nodes themselves.** The runtime software is installed on machines outside Azure and registered with
  one of this record's authorization keys. Nothing here installs, registers, counts or monitors a node, and
  nothing in Terraform can see whether any node is attached.
- The **key distribution**. Getting an authorization key to the machine that needs it is an out-of-band
  operation; this module deliberately does not emit the keys to make it easier.
- The **pipelines and linked services** that select this runtime by name.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `synapse_workspace_id` | `string` | `terraform-azurerm-synapse-workspace` output `id` |

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.Synapse/workspaces/integrationRuntimes/write`** and **`.../integrationRuntimes/delete`** on
  the target workspace. A custom role scoped to the workspace is enough; **Contributor** on the workspace,
  or on its resource group, covers this more broadly than necessary.
- **`Microsoft.Synapse/workspaces/integrationRuntimes/read`** on the workspace, for the existence check
  before creating and for every refresh.
- 🔴 **`Microsoft.Synapse/workspaces/integrationRuntimes/listAuthKeys/action`** on the workspace — required
  by **every refresh**, not only by an explicit key read. The provider's read path lists the authorization
  keys through a second client on every plan.

> 🔴 **Plan access is credential access on this resource.** A `terraform plan` reads this runtime's two
> registration keys. Grant refresh rights only to identities you would hand those keys to — and note that
> the provider marks neither key sensitive, so they are not redacted anywhere by default.

> ⚠️ **The key's own blast radius is not bounded by any Azure role.** An authorization key registers a new
> node against this runtime, and a registered node executes pipeline activities with whatever access those
> activities have — including to the on-premises systems the runtime exists to reach.

## Azure Prerequisites

- An existing **Synapse workspace** (the `synapse-workspace` module).
- One or more **machines you control** to install the runtime software on, with outbound connectivity to
  Azure and a route to whatever data the runtime is meant to reach.
- A way to get an **authorization key to those machines** out of band. This module fingerprints the keys and
  never emits them.
- A **pipeline or linked service that selects this runtime by name**, if it is to do anything.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID of the runtime | management locks, role assignments, review |
| `name` | The string a pipeline names, and the name a node reports against | pipeline definitions |
| `synapse_workspace_id` | The parent workspace, as Azure holds it | sibling modules |
| `synapse_workspace_name` | Workspace name, parsed from that ID | labelling |
| `resource_group_name` | Resource group, parsed from that ID | sibling modules |
| `description` | The description as Azure holds it | documentation |
| `authorization_key_primary_fingerprint` | SHA-256 of the primary key | **rotation review** |
| `authorization_key_secondary_fingerprint` | SHA-256 of the secondary key | **rotation review** |
| `authorization_keys_are_distinct` | True when the two keys differ | control review |
| `reading_this_resource_reads_its_credentials` | Constant true | **permissions review** |
| `the_provider_does_not_redact_these_keys` | Constant true | **control review** |
| `the_keys_are_in_state_in_plaintext` | Constant true | **secret handling** |
| `this_registration_runs_nothing_until_a_node_is_installed` | Constant true | **design review** |
| `a_missing_key_response_removes_this_from_state` | Constant true | **troubleshooting** |
| `name_is_shorter_than_three_characters` | True when the name relies on a provider gap | naming review |
| `the_two_runtime_types_do_not_share_a_name_rule` | Constant true | naming review |
| `there_is_no_location_on_this_resource` | Constant true | design review |
| `force_new_fields` | `name`, `synapse_workspace_id` | change planning |
| `fields_azure_returns_on_read` | The fields in which drift is detectable at all | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant true | tagging policy |

> **Neither authorization key is emitted, in any form but a hash.** The provider does not mark them
> sensitive, which makes re-emitting worse than usual: the value would be copied into every consuming
> configuration's state *and* printed in the clear in any plan that shows it. Fingerprints give the
> rotation-comparison power with none of the exposure.

## Provider gotchas

- **Force-new (verified against the provider source at the pinned 4.x line):** `name` and
  `synapse_workspace_id`, both declared on the resource itself. Only `description` updates in place — and a
  replacement issues **new authorization keys**, so every registered node has to be re-registered.
- 🔴 **The read path calls a second client and lists the authorization keys on every refresh.** That is what
  makes plan access credential access, and it is why `read` covers two API calls inside one timeout.
- 🔴 **Neither key is marked `Sensitive`** in the provider's schema. Both are plain Computed strings.
- 🔴 **If the key-listing call returns not-found, the provider clears the resource ID** and drops the record
  from state even though the runtime itself was found. The next plan then proposes a create, which fails
  against the existing runtime because this resource does have an existence check.
- 🔴 **The provider's name error message states a rule its regular expression does not enforce.** The
  message claims a three-character minimum; the pattern accepts a one-character name — verified against the
  pattern. The consecutive-dash rule the same message claims *is* enforced here.
- 🔴 **The Azure sibling carries the same message and a different pattern**, wrong about the opposite half.
- **There is no `location`** — a self-hosted runtime runs where its nodes are installed — and no compute
  size either.
- **The resource has a real existence check** on create (`ImportAsExistsError`).
- **Schema version 1 with a state upgrader from v0.**
- **No `tags`** — the universal tail is `timeouts` only.
- The provider will not initialize without a caller-side `features {}` block.

## Design decisions

- Per this module suite's standalone-module convention, the single keystone resource is named `this` and the
  Resource ID is emitted first.
- Per this suite's convention on secrets, the authorization keys are **never emitted** — and the module
  states plainly that they are in state in plaintext, that `sensitive = true` would redact plan output
  without encrypting state, and that the provider does not apply even that marking. Presence and SHA-256
  fingerprints are emitted instead, which is enough to detect a rotation.
- Per this suite's rule that **reading a resource which means reading its keys belongs in the permissions
  table**, `listAuthKeys/action` is listed as a refresh-time requirement rather than left to be discovered
  after someone is granted plan rights.
- Per this suite's rule to **mirror what the provider enforces and document what it does not**, the name
  validation reproduces the provider's regular expression character for character and does **not** add the
  three-character minimum the provider's message claims. The condition is reported through
  `name_is_shorter_than_three_characters` instead.
- The "registration runs nothing" fact, the state-drop behaviour on a missing key response, and the
  asymmetry with the Azure sibling's name rule are all **reported through constant outputs**, per this
  suite's rule that a constant earns its place when the failure it describes produces no error at all.
- All argument, default and force-new facts are confirmed against the live provider schema and the provider
  source at the pinned 4.x line, including the second client in the read path; the two name patterns were
  compared empirically before the discrepancy was written down.
