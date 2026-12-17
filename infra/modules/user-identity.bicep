// A user-assigned managed identity for one application.
// User-assigned, not system-assigned: it exists before the app (roles can be granted first),
// and it survives when the app is recreated.

@description('Identity name (id-studiopass-<app>-<env>-<region>-01).')
param name string

@description('Region of the identity.')
param location string

@description('Tags inherited from the resource group.')
param tags object

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: name
  location: location
  tags: tags
}

output id string = identity.id
output principalId string = identity.properties.principalId // gets roles
output clientId string = identity.properties.clientId // the app signs in with it (AZURE_CLIENT_ID)
