// App Configuration: settings and feature flags in one place, read with Entra ID only.
// Secrets stay in Key Vault; App Configuration holds references to them.

@description('Store name: globally unique, 5-50 characters.')
@minLength(5)
@maxLength(50)
param name string

@description('Region of the store.')
param location string

@description('Tags inherited from the resource group.')
param tags object

@description('free: 1000 requests/day, no SLA, limited number per subscription; developer/standard: paid.')
@allowed(['free', 'developer', 'standard'])
param sku string = 'free'

@description('Key-values: [{ key, value, contentType? }].')
param keyValues array

@description('Names of user-assigned identities in this resource group that get the reader role.')
// Names, not principal IDs: a module parameter computed from another module's output is unknown to
// what-if, which then skips the whole module (NestedDeploymentShortCircuited). The module looks the
// identity up itself.
param readerIdentityNames array

@description('Object ID of the developer who edits configuration (dev only); empty = nobody.')
param developerPrincipalId string = ''

var roles = {
  dataReader: '516239f1-63e1-4d78-a4de-a74fb236a071' // App Configuration Data Reader
  dataOwner: '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b' // App Configuration Data Owner
}

resource store 'Microsoft.AppConfiguration/configurationStores@2024-06-01' = {
  name: name
  location: location
  tags: tags
  sku: { name: sku }
  properties: {
    disableLocalAuth: true // no access keys: Entra ID + RBAC only, like everything else
    // With access keys disabled, ARM can write key-values only in Pass-through mode: as the caller,
    // who needs a data-plane role. The pipeline identities get App Configuration Data Owner from the platform.
    dataPlaneProxy: {
      authenticationMode: 'Pass-through'
      privateLinkDelegation: 'Disabled'
    }
    // Soft delete and purge protection exist only from the standard tier.
  }
}

// Key names contain ':' (hierarchy, like appsettings.json sections); ARM accepts it in the resource name.
resource values 'Microsoft.AppConfiguration/configurationStores/keyValues@2024-06-01' = [
  for kv in keyValues: {
    parent: store
    name: kv.key
    properties: {
      value: kv.value
      contentType: kv.?contentType ?? ''
    }
  }
]

resource readerIdentities 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = [
  for identityName in readerIdentityNames: {
    name: identityName
  }
]

resource readers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (identityName, i) in readerIdentityNames: {
    name: guid(store.id, readerIdentities[i].id, roles.dataReader)
    scope: store
    properties: {
      description: 'Reads configuration of ${name}'
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.dataReader)
      principalId: readerIdentities[i].properties.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

resource developer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(developerPrincipalId)) {
  name: guid(store.id, developerPrincipalId, roles.dataOwner)
  scope: store
  properties: {
    description: 'Developer edits configuration of ${name} (dev only)'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.dataOwner)
    principalId: developerPrincipalId
    principalType: 'User'
  }
}

output name string = store.name
output endpoint string = store.properties.endpoint
