// Workload layer: everything StudioPass needs inside one environment's resource group.
// Deployed as a deployment stack with deleteAll: scripts/infra-deploy.sh <env>
targetScope = 'resourceGroup'

@allowed(['dev', 'prod'])
@description('Environment name; must match the resource group created by the platform layer.')
param environmentName string

@description('Region; defaults to the resource group region.')
param location string = resourceGroup().location

@description('Short region code used in CAF names.')
param regionCode string = 'gwc'

@description('Log Analytics daily ingestion cap in GB.')
param logDailyQuotaGb int = 1

@description('App Configuration tier. Free stores per subscription are limited; prod can switch to developer.')
@allowed(['free', 'developer', 'standard'])
param appConfigSku string = 'free'

@description('Object ID of the developer who gets data roles. Set only in dev (ADR-0001).')
param developerPrincipalId string = ''

// The platform layer owns the tags; resources inherit them from their group.
var tags = resourceGroup().tags
var suffix = '${environmentName}-${regionCode}-01'
// Globally unique names (Key Vault, Storage) get a stable suffix instead of "-01".
var unique = take(uniqueString(subscription().id, environmentName), 6)

module monitoring '../modules/monitoring.bicep' = {
  name: 'monitoring'
  params: {
    location: location
    tags: tags
    logName: 'log-studiopass-${suffix}'
    appiName: 'appi-studiopass-${suffix}'
    dailyQuotaGb: logDailyQuotaGb
  }
}

var webIdentityName = 'id-studiopass-web-${suffix}'
var keyVaultName = 'kv-sp-${environmentName}-${regionCode}-${unique}'
// Known before deployment (unlike keyVault.outputs.uri), so what-if shows the real value.
var keyVaultUri = 'https://${keyVaultName}${environment().suffixes.keyvaultDns}/'

module webIdentity '../modules/user-identity.bicep' = {
  name: 'web-identity'
  params: {
    name: webIdentityName
    location: location
    tags: tags
  }
}

module keyVault '../modules/keyvault.bicep' = {
  name: 'key-vault'
  params: {
    name: keyVaultName
    location: location
    tags: tags
    secretReaders: [
      {
        principalId: webIdentity.outputs.principalId
        nameSeed: resourceId('Microsoft.ManagedIdentity/userAssignedIdentities', webIdentityName)
      }
    ]
    developerPrincipalId: developerPrincipalId
  }
}

module appConfig '../modules/appconfig.bicep' = {
  name: 'app-config'
  params: {
    name: 'appcs-sp-${environmentName}-${regionCode}-${unique}'
    location: location
    tags: tags
    sku: appConfigSku
    keyValues: [
      { key: 'Web:Greeting', value: 'StudioPass скоро откроется (${environmentName})' }
      {
        // A Key Vault reference: the value is a pointer, the app reads the secret with its own identity.
        key: 'Web:DemoSecret'
        value: '{"uri":"${keyVaultUri}secrets/demo-secret"}'
        contentType: 'application/vnd.microsoft.appconfig.keyvaultref+json;charset=utf-8'
      }
    ]
    configReaders: [
      {
        principalId: webIdentity.outputs.principalId
        nameSeed: resourceId('Microsoft.ManagedIdentity/userAssignedIdentities', webIdentityName)
      }
    ]
    developerPrincipalId: developerPrincipalId
  }
}

output workspaceId string = monitoring.outputs.workspaceId
output appInsightsId string = monitoring.outputs.appInsightsId
output webIdentityClientId string = webIdentity.outputs.clientId
output keyVaultName string = keyVault.outputs.name
output keyVaultUri string = keyVault.outputs.uri
output appConfigEndpoint string = appConfig.outputs.endpoint
