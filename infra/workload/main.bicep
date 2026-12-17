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

// The platform layer owns the tags; resources inherit them from their group.
var tags = resourceGroup().tags
var suffix = '${environmentName}-${regionCode}-01'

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

output workspaceId string = monitoring.outputs.workspaceId
output appInsightsId string = monitoring.outputs.appInsightsId
