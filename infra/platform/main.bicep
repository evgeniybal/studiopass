// Platform layer: everything that outlives a workload environment.
// Deployed rarely, by a human with Owner rights: scripts/platform-deploy.sh
targetScope = 'subscription'

@description('Region for resource groups and their metadata.')
param location string = 'germanywestcentral'

@description('Short region code used in CAF names.')
param regionCode string = 'gwc'

@description('Regions allowed by Azure Policy. Add one here before using it.')
param allowedLocations array = [location]

@description('Workload environments that get their own resource group.')
param environments array = ['dev', 'prod']

@description('GitHub repository in owner/name form.')
param githubRepo string = 'evgeniybal/studiopass'

@description('Monthly budget in the billing currency (EUR).')
param budgetAmount int = 30

@description('First day of the budget period. Must stay unchanged once the budget exists.')
param budgetStartDate string = '2026-12-01'

// Not dateTimeAdd(start, 'P10Y'): ARM counts a year as 365 days and lands on 2036-11-28.
@description('Last day of the budget period.')
param budgetEndDate string = '2036-12-01'

// LEARNING: an e-mail is not a secret, but the repo is public and deployment
// history is readable by anyone with Reader. @secure() keeps it out of both.
// A company would send alerts to an action group or `contactRoles: ['Owner']`.
@secure()
@description('Who receives budget alerts. Set BUDGET_CONTACT_EMAIL before deploying.')
param budgetContactEmail string

var baseTags = {
  workload: 'studiopass'
  owner: 'evgeniybal'
  costCenter: 'learning'
  managedBy: 'bicep'
  repo: 'github.com/${githubRepo}'
}

resource envGroups 'Microsoft.Resources/resourceGroups@2025-04-01' = [
  for env in environments: {
    name: 'rg-studiopass-${env}-${regionCode}-01'
    location: location
    tags: union(baseTags, { environment: env })
  }
]

// CI identities (lesson 1, step A6) live here, not in the environment groups:
// deleting an environment must not delete the identity that recreates it.
resource platformGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-studiopass-platform-${regionCode}-01'
  location: location
  tags: union(baseTags, { environment: 'platform' })
}

var budgetAlerts = [
  { key: 'actual_50', threshold: 50, type: 'Actual' }
  { key: 'actual_80', threshold: 80, type: 'Actual' }
  { key: 'actual_100', threshold: 100, type: 'Actual' }
  { key: 'forecasted_100', threshold: 100, type: 'Forecasted' }
]

// Created by hand in lesson 0 with the same name: the stack adopts it.
resource budget 'Microsoft.Consumption/budgets@2026-06-01' = {
  name: 'budget-studiopass'
  properties: {
    category: 'Cost'
    amount: budgetAmount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: budgetStartDate
      endDate: budgetEndDate
    }
    notifications: toObject(budgetAlerts, a => a.key, a => {
      enabled: true
      operator: 'GreaterThan'
      threshold: a.threshold
      thresholdType: a.type
      contactEmails: [budgetContactEmail]
    })
  }
}

module policy 'policy.bicep' = {
  name: 'platform-policy'
  params: {
    allowedLocations: allowedLocations
    requiredTags: ['workload', 'environment', 'owner', 'costCenter', 'managedBy']
  }
}

output environmentGroupNames array = [for (env, i) in environments: envGroups[i].name]
output platformGroupName string = platformGroup.name
