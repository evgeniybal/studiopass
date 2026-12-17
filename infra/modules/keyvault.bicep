// Key Vault with Azure RBAC: who may read or manage secrets is a role assignment like anywhere else.
// The vault and its access are code; secret VALUES are not: people or rotation put them in.

@description('Vault name: globally unique, 3-24 characters.')
@minLength(3)
@maxLength(24)
param name string

@description('Region of the vault.')
param location string

@description('Tags inherited from the resource group.')
param tags object

@description('Names of user-assigned identities in this resource group that get the reader role.')
// Names, not principal IDs: a module parameter computed from another module's output is unknown to
// what-if, which then skips the whole module (NestedDeploymentShortCircuited). The module looks the
// identity up itself.
param readerIdentityNames array

@description('Object ID of the developer who manages secrets (dev only); empty = nobody.')
param developerPrincipalId string = ''

var roles = {
  secretsUser: '4633458b-17de-408a-b874-0445c86b69e6' // Key Vault Secrets User: read secret values
  secretsOfficer: 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7' // Key Vault Secrets Officer: create, update, delete secrets
}

resource vault 'Microsoft.KeyVault/vaults@2026-05-15' = {
  name: name
  location: location
  tags: tags
  properties: {
    tenantId: tenant().tenantId
    sku: { family: 'A', name: 'standard' } // premium = keys in HSM; secrets are the same in both
    enableRbacAuthorization: true // the default since API 2026-02-01; explicit, and audited by policy
    softDeleteRetentionInDays: 7 // the minimum; cannot be changed after creation
    publicNetworkAccess: 'Enabled' // private endpoint: lesson 9
    // enablePurgeProtection is deliberately not set: it is irreversible and would keep the vault
    // name taken for the retention period after scripts/infra-destroy.sh (CLAUDE.md, rule 6).
    // LEARNING: in production it is on, so that nobody can destroy keys and secrets for good.
  }
}

resource readerIdentities 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = [
  for identityName in readerIdentityNames: {
    name: identityName
  }
]

resource readers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (identityName, i) in readerIdentityNames: {
    name: guid(vault.id, readerIdentities[i].id, roles.secretsUser)
    scope: vault // the vault only, not the whole resource group
    properties: {
      description: 'Reads secrets of ${name}'
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.secretsUser)
      principalId: readerIdentities[i].properties.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

resource developer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(developerPrincipalId)) {
  name: guid(vault.id, developerPrincipalId, roles.secretsOfficer)
  scope: vault
  properties: {
    description: 'Developer manages secrets of ${name} (dev only)'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.secretsOfficer)
    principalId: developerPrincipalId
    principalType: 'User'
  }
}

output name string = vault.name
output uri string = vault.properties.vaultUri
