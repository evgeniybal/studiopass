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

@description('App Service plan SKU.')
param webPlanSku string = 'B1'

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
  dependsOn: [webIdentity] // looks the identity up by name: no symbolic reference, so explicit
  params: {
    name: keyVaultName
    location: location
    tags: tags
    readerIdentityNames: [webIdentityName]
    developerPrincipalId: developerPrincipalId
  }
}

var appConfigName = 'appcs-sp-${environmentName}-${regionCode}-${unique}'

module appConfig '../modules/appconfig.bicep' = {
  name: 'app-config'
  dependsOn: [webIdentity]
  params: {
    name: appConfigName
    location: location
    tags: tags
    sku: appConfigSku
    readerIdentityNames: [webIdentityName]
    developerPrincipalId: developerPrincipalId
  }
}

module web '../modules/web.bicep' = {
  name: 'web'
  dependsOn: [webIdentity, keyVault, appConfig, monitoring] // looked up by name inside the module
  params: {
    location: location
    tags: tags
    planName: 'asp-studiopass-${suffix}'
    webName: 'app-studiopass-web-${suffix}'
    planSku: webPlanSku
    identityName: webIdentityName
    appConfigName: appConfigName
    keyVaultName: keyVaultName
    appInsightsName: 'appi-studiopass-${suffix}'
    workspaceName: 'log-studiopass-${suffix}'
  }
}

output workspaceId string = monitoring.outputs.workspaceId
output appInsightsId string = monitoring.outputs.appInsightsId
output webIdentityClientId string = webIdentity.outputs.clientId
output keyVaultName string = keyVault.outputs.name
output keyVaultUri string = keyVault.outputs.uri
output appConfigName string = appConfig.outputs.name
output appConfigEndpoint string = appConfig.outputs.endpoint
output webName string = web.outputs.name
output webHostName string = web.outputs.hostName
