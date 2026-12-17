// One GitHub Actions identity: a user-assigned managed identity that trusts GitHub's OIDC tokens.
// No secret exists anywhere: azure/login exchanges the job's short-lived GitHub token for an Azure token.
targetScope = 'resourceGroup'

@description('Identity name (id-studiopass-github-<purpose>).')
param name string

@description('Region of the identity.')
param location string

@description('Tags inherited from the platform layer.')
param tags object

@description('Exact "sub" claim of the GitHub token this identity trusts.')
param subject string

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: name
  location: location
  tags: tags
}

resource github 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: identity
  name: 'github'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: subject // exact match, no wildcards
    audiences: ['api://AzureADTokenExchange']
  }
}

output principalId string = identity.properties.principalId // who gets roles
output clientId string = identity.properties.clientId // what azure/login signs in as
