// Log Analytics workspace + workspace-based Application Insights.
// Every service sends OpenTelemetry here (ServiceDefaults -> Azure Monitor Distro).

@description('Region of both resources.')
param location string

@description('Tags inherited from the resource group.')
param tags object

@description('Log Analytics workspace name (log-...).')
param logName string

@description('Application Insights name (appi-...).')
param appiName string

@description('Days to keep logs. Up to 31 days is included in the ingestion price.')
@minValue(30)
@maxValue(730)
param retentionInDays int = 30

@description('Daily ingestion cap in GB; ingestion stops until the next UTC day when reached. -1 = no cap.')
param dailyQuotaGb int = 1

resource workspace 'Microsoft.OperationalInsights/workspaces@2026-03-01' = {
  name: logName
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' } // pay per GB; the first 5 GB/month per billing account are free
    retentionInDays: retentionInDays
    workspaceCapping: { dailyQuotaGb: dailyQuotaGb }
    // LEARNING: a cap protects the budget but silently drops telemetry. In production, alert on
    // the cap (Usage table) instead of relying on it, and size retention per table.
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appiName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: workspace.id // workspace-based: telemetry lands in the workspace tables (AppRequests, ...)
    IngestionMode: 'LogAnalytics'
    // Ingestion requires an Entra ID token: the connection string alone is not enough.
    // App identities get "Monitoring Metrics Publisher" on this component (infra/modules/web.bicep).
    DisableLocalAuth: true
  }
}

// Ids only: the connection string is fetched where it is needed via an `existing` reference.
output workspaceId string = workspace.id
output appInsightsId string = appInsights.id
output appInsightsName string = appInsights.name
