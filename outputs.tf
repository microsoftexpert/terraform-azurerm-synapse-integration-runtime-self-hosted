###############################################################################
# Outputs -- azurerm_synapse_integration_runtime_self_hosted
#   The Resource ID first, then identity, then the credential facts, then the
#   facts that are consequential, invisible in state, and inferable from
#   nothing else.
#
#   THE AUTHORIZATION KEYS ARE NEVER EMITTED. The provider does not mark them
#   sensitive, which makes re-emitting them worse than usual: the value would
#   be copied into every consuming configuration's state AND printed in the
#   clear in any plan that shows it. Fingerprints and presence flags give the
#   comparison power without the exposure.
###############################################################################

output "id" {
  description = "Resource ID of the integration runtime. Emitted first. Shape: /subscriptions/SUB/resourceGroups/RG/providers/Microsoft.Synapse/workspaces/WORKSPACE/integrationRuntimes/NAME. A pipeline references a runtime by NAME rather than by this ID, so the value is mostly for locks, role assignments and review."
  value       = azurerm_synapse_integration_runtime_self_hosted.this.id
}

output "name" {
  description = "Name of the integration runtime, as created. Immutable -- ForceNew. This is the string a pipeline activity names when it selects a runtime, and it is also the name an installed node reports against, which makes it the real interface of this module."
  value       = azurerm_synapse_integration_runtime_self_hosted.this.name
}

output "synapse_workspace_id" {
  description = "Resource ID of the parent Synapse workspace. Immutable -- ForceNew. Rebuilt by the provider from the runtime's own Resource ID on every read rather than echoed from the input, so this is Azure's view of the placement."
  value       = azurerm_synapse_integration_runtime_self_hosted.this.synapse_workspace_id
}

output "synapse_workspace_name" {
  description = "Name of the parent Synapse workspace, parsed from the workspace Resource ID the provider reads back. Derived locally by splitting that ID; it is not a field Azure returns for this record, and it is emitted so a composition can label the runtime without re-parsing the ID."
  value       = element(split("/", azurerm_synapse_integration_runtime_self_hosted.this.synapse_workspace_id), length(split("/", azurerm_synapse_integration_runtime_self_hosted.this.synapse_workspace_id)) - 1)
}

output "resource_group_name" {
  description = "Resource group holding the parent Synapse workspace, parsed from the workspace Resource ID. The runtime has no resource group of its own; it is a child record of the workspace."
  value       = element(split("/", azurerm_synapse_integration_runtime_self_hosted.this.synapse_workspace_id), 4)
}

output "description" {
  description = "The description as Azure holds it. Worth populating with the one thing this record cannot otherwise say: which machines are supposed to be registered against it, and who owns them. The nodes live outside Azure, so nothing in the portal or in state can tell you what is attached."
  value       = azurerm_synapse_integration_runtime_self_hosted.this.description
}

###############################################################################
# The authorization keys -- fingerprinted, never emitted
###############################################################################

output "authorization_key_primary_fingerprint" {
  description = "SHA-256 of the primary authorization key Azure generated. The key itself is deliberately NOT emitted: it is the credential a node uses to register against this runtime, and the provider does not mark it sensitive, so re-emitting would both copy it into every consuming configuration's state and print it in the clear in any plan that shows it. Compare the fingerprint across runs to detect a rotation without ever handling the key."
  value       = sha256(azurerm_synapse_integration_runtime_self_hosted.this.authorization_key_primary)
}

output "authorization_key_secondary_fingerprint" {
  description = "SHA-256 of the secondary authorization key. Emitted for the same reason as the primary's: a rotation is normally done one key at a time -- register nodes on the secondary, regenerate the primary, then swap -- and comparing the two fingerprints across runs is how you confirm that sequence happened without printing either key."
  value       = sha256(azurerm_synapse_integration_runtime_self_hosted.this.authorization_key_secondary)
}

output "authorization_keys_are_distinct" {
  description = "True when the two authorization keys differ, which is the normal state. A false is worth investigating rather than ignoring: two identical keys defeat the point of having two, which is that one can be rotated while nodes are still registering with the other."
  value       = azurerm_synapse_integration_runtime_self_hosted.this.authorization_key_primary != azurerm_synapse_integration_runtime_self_hosted.this.authorization_key_secondary
}

output "reading_this_resource_reads_its_credentials" {
  description = "Constant true, and the fact that belongs in the permissions conversation rather than after it. The provider's read path calls a second client and lists this runtime's authorization keys on EVERY refresh, so a `terraform plan` is a credential read and plan access is key access. Grant refresh rights on this resource only to identities you would hand the registration keys to."
  value       = true
}

output "the_provider_does_not_redact_these_keys" {
  description = "Constant true. Both authorization keys are plain Computed strings in the provider's schema -- neither is marked sensitive. Anything that prints them prints them in the clear: a plan that shows the attribute, a `terraform show`, a CI log. This module never emits them, but it cannot stop a caller from referencing the resource attribute directly, and doing so is not protected by any marking."
  value       = true
}

output "the_keys_are_in_state_in_plaintext" {
  description = "Constant true. The keys are read back into state on every refresh whether or not anything uses them, so the state file contains live registration credentials for this runtime. Marking something sensitive would redact plan output and would NOT encrypt state, so the control that actually matters here is an encrypted, access-controlled backend that is never a local file in a repository."
  value       = true
}

###############################################################################
# What nothing else will tell you
###############################################################################

output "this_registration_runs_nothing_until_a_node_is_installed" {
  description = "Constant true, and the first thing to understand about this resource. A self-hosted runtime is a registration, not compute. Until the runtime software is installed on a machine and registered with one of the authorization keys, this record exists, appears healthy in Synapse Studio, and executes nothing. Nothing in Terraform can see whether a node is attached, so an apply proves only that the registration was created."
  value       = true
}

output "a_missing_key_response_removes_this_from_state" {
  description = "Constant true, and a failure mode with no obvious cause. The provider's read fetches the runtime and then lists its authorization keys; if that SECOND call returns not-found, the provider clears the resource ID and drops the record from state even though the runtime itself was found. The next plan then proposes to create it, and that create fails against the existing runtime because this resource does have an existence check. Re-import rather than fight the plan."
  value       = true
}

output "name_is_shorter_than_three_characters" {
  description = "True when the name is one or two characters. Emitted rather than rejected, and the reason is a defect in the provider: its name error message states a three-character minimum, and its regular expression does NOT enforce one -- verified against the pattern itself. This module mirrors the pattern, because a rule the provider does not enforce may be one Azure does not enforce either, and a validation failure would block `terraform destroy` as well as apply. A true here means you are relying on that gap."
  value       = length(azurerm_synapse_integration_runtime_self_hosted.this.name) < 3
}

output "the_two_runtime_types_do_not_share_a_name_rule" {
  description = "Constant true. This resource and azurerm_synapse_integration_runtime_azure carry the SAME name error message and DIFFERENT regular expressions, and each message is wrong about the opposite half. This one forbids consecutive dashes and accepts a single-character name; the Azure one enforces a three-character minimum and permits consecutive dashes. A naming convention validated against one is not validated against the other."
  value       = true
}

output "there_is_no_location_on_this_resource" {
  description = "Constant true, and it is the real difference from the Azure runtime rather than a missing feature. A self-hosted runtime runs wherever its nodes are installed -- on premises, in another cloud, on a machine with a route to a database Azure cannot reach. There is no region to choose here, and no compute size either: the machine you install it on is the compute size."
  value       = true
}

output "force_new_fields" {
  description = "The fields whose change destroys and recreates this record, verified against the provider source at the pinned 4.x line. Both are declared ForceNew on the resource itself rather than inherited from a shared helper. Only the description updates in place -- and a replacement issues NEW authorization keys, so every registered node has to be re-registered."
  value       = ["name", "synapse_workspace_id"]
}

output "fields_azure_returns_on_read" {
  description = "The fields the provider repopulates from the Azure API on every read, and therefore the only fields in which drift can be detected. name and synapse_workspace_id are rebuilt from the runtime's own Resource ID rather than from the response body, so they confirm the ID parsed and nothing more. The two authorization keys come from a separate API call, which is why a refresh is a credential read."
  value       = ["name", "synapse_workspace_id", "description", "authorization_key_primary", "authorization_key_secondary"]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Constant true. azurerm_synapse_integration_runtime_self_hosted exposes no tags argument in the pinned 4.x schema -- confirmed field by field against it -- so this module carries no universal tags tail, and there is nothing here to attach an owner or a node inventory to. Use description for that, and tag the Synapse workspace. There is no location argument either; the runtime runs where you install it."
  value       = true
}
