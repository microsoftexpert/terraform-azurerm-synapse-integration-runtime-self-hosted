###############################################################################
# Keystone -- azurerm_synapse_integration_runtime_self_hosted
#   A SELF-HOSTED integration runtime on a Synapse workspace: the registration
#   for compute you run yourself, on your own machines, to reach data that
#   Azure cannot.
#
#   READ THIS FIRST.
#
#   1. READING THIS RESOURCE READS ITS CREDENTIALS. The provider's Read
#      function calls a SECOND client and lists the runtime's two authorization
#      keys on every refresh -- so a `terraform plan` is a credential read, and
#      plan access is key access. That belongs in the permissions conversation
#      rather than being discovered afterwards.
#
#   2. THE PROVIDER DOES NOT MARK THOSE KEYS SENSITIVE. Both are plain
#      Computed strings in the schema, so anything that prints them prints them
#      in the clear. This module therefore emits PRESENCE and FINGERPRINTS, and
#      never the keys themselves.
#
#   3. THIS RECORD CREATES NO COMPUTE. It is a registration. Until a node is
#      installed on a machine and registered with one of those keys, the
#      runtime exists, is visible in Studio, and runs nothing.
#
#   4. THE PROVIDER'S NAME ERROR MESSAGE IS HALF WRONG, AND THIS MODULE MIRRORS
#      THE REGEX RATHER THAN THE MESSAGE. The message claims a three-character
#      minimum. Its regex accepts a ONE-character name -- verified against the
#      pattern itself. The same message on the Azure sibling is wrong about the
#      opposite half.
#
#   5. THERE IS NO `location`. A self-hosted runtime runs where you install it.
#
#   6. THIS RESOURCE SUPPORTS NO AZURE RESOURCE TAGS. Confirmed field by field
#      against the pinned 4.x schema. The universal tail is `timeouts` only.
###############################################################################

###############################################################################
# Primary identity
###############################################################################

variable "name" {
  description = <<-EOT
    Name of the integration runtime. IMMUTABLE -- ForceNew.

    THE PROVIDER'S PATTERN, MIRRORED EXACTLY: letters, numbers and single dashes, beginning and ending with
    a letter or a number, with no two dashes in a row.

    ITS ERROR MESSAGE ALSO CLAIMS A THREE-CHARACTER MINIMUM, AND THE PATTERN DOES NOT ENFORCE THAT.
    "a" is accepted by the provider. This module does not add the missing check, because a rule the provider
    does not enforce may be one Azure does not enforce either -- and a validation failure here would block
    `terraform destroy` as well as apply. The condition is reported instead, through
    name_is_shorter_than_three_characters.

    THE AZURE SIBLING CARRIES THE SAME MESSAGE AND A DIFFERENT PATTERN, wrong about the opposite half: it
    enforces the three-character minimum and permits consecutive dashes. Do not assume a name legal on one is
    legal on the other.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9]+(-[A-Za-z0-9]+)*$", var.name))
    error_message = "name must begin and end with a letter or a number and contain only letters, numbers and single dashes -- no two dashes in a row. This mirrors the provider's own pattern character for character; note that the pattern does NOT enforce the three-character minimum its message claims, so a short name is not rejected here."
  }

  validation {
    condition     = !startswith(var.name, "/subscriptions/")
    error_message = "name looks like a Resource ID. Pass the bare runtime name here, for example \"ir-onprem-sql\". The runtime's own Resource ID is built from the workspace ID plus this name."
  }
}

variable "synapse_workspace_id" {
  description = <<-EOT
    Resource ID of the Synapse workspace this runtime belongs to -- the synapse-workspace module's `id`
    output. REQUIRED and IMMUTABLE -- ForceNew.

    The provider validates it as a Synapse WORKSPACE ID and nothing more: not that the workspace exists, and
    not that it is reachable.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Synapse/workspaces/[^/]+$", var.synapse_workspace_id))
    error_message = "synapse_workspace_id must be a full Synapse WORKSPACE Resource ID, ending at the workspace: /subscriptions/SUB/resourceGroups/RG/providers/Microsoft.Synapse/workspaces/NAME. The pattern is anchored at both ends, so this runtime's own ID -- which extends the same path with /integrationRuntimes/NAME -- is rejected too."
  }
}

variable "description" {
  description = <<-EOT
    Free-text description of the runtime. Optional, mutable in place, and checked by the provider only for
    being non-empty when supplied.

    Worth using for the thing this record cannot otherwise say: WHICH MACHINES are supposed to be registered
    against it, and who owns them. A self-hosted runtime's nodes live outside Azure entirely, so nothing in
    the portal, the state file or this module can tell you what is attached. There is no `tags` on this
    resource to carry that either.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.description == null ? true : length(trimspace(var.description)) > 0
    error_message = "description must not be empty or whitespace when supplied -- the provider enforces a non-empty check on this field. Omit it entirely rather than passing a blank string."
  }
}

###############################################################################
# Universal tail
#   azurerm_synapse_integration_runtime_self_hosted exposes NO `tags` argument
#   in the pinned 4.x schema -- confirmed field by field against it -- so the
#   tail is `timeouts` only. Tag the Synapse workspace instead. There is no
#   `location`: a self-hosted runtime runs where you install its nodes.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts as Go duration strings such as "30m" or "1h30m". Leave null for the
    provider defaults, which on this resource are create 30m, read 5m, update 30m and delete 30m.

    A key not declared in this object type is silently DISCARDED by Terraform's type conversion rather than
    reported, so a misspelled key produces no error and no timeout. Check the spelling.

    `read` COVERS TWO API CALLS, NOT ONE. The read fetches the runtime and then lists its authorization
    keys through a separate client. Both happen inside this single timeout -- and the second of them is why
    a refresh of this resource is a credential read.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = alltrue([
      for v in [
        try(var.timeouts.create, null),
        try(var.timeouts.read, null),
        try(var.timeouts.update, null),
        try(var.timeouts.delete, null),
      ] : v == null ? true : (can(regex("[a-z]$", v)) && !can(regex("[[:space:]]", v)))
    ])
    error_message = "Each timeouts value must be a Go duration string ending in its unit and containing no spaces, such as \"30m\", \"90s\" or \"1h30m\". A bare number like \"30\" or a phrase like \"30 minutes\" is not a duration. This check rejects only those two shapes; the provider parses the string itself."
  }
}
