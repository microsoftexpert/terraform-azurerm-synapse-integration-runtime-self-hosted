###############################################################################
# terraform-azurerm-synapse-integration-runtime-self-hosted
#   One self-hosted integration runtime registration on a Synapse workspace.
#
#   A thin, total renderer: the resource takes three arguments and only the
#   description is optional.
#
#   Note what is NOT here. The two authorization keys are Computed -- Azure
#   generates them and the provider reads them back through a second client on
#   every refresh. They are never inputs, and this module never emits them.
###############################################################################

resource "azurerm_synapse_integration_runtime_self_hosted" "this" {
  name                 = var.name
  synapse_workspace_id = var.synapse_workspace_id

  description = var.description

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = timeouts.value.create
      read   = timeouts.value.read
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }
}
