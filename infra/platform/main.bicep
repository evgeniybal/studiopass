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

// GitHub puts immutable IDs into the OIDC "sub" claim of repositories created after mid-2026:
// gh api repos/<owner>/<repo>/actions/oidc/customization/sub  ->  sub_claim_prefix
@description('Prefix of the "sub" claim in this repository\'s GitHub OIDC tokens.')
param githubSubjectPrefix string = 'repo:evgeniybal@13434915/studiopass@1491695776'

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
// A variable, not platformGroup.tags: what-if cannot resolve properties of a resource from the same
// template and would show every identity's tags as changed.
var platformTags = union(baseTags, { environment: 'platform' })

resource platformGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-studiopass-platform-${regionCode}-01'
  location: location
  tags: platformTags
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

// ---- CI identities (GitHub Actions, OIDC) ----

// Roles the deploy identities may hand out. A new data role for an app = a PR here, reviewed like any code.
var appRoleIds = [
  '4633458b-17de-408a-b874-0445c86b69e6' // Key Vault Secrets User
  '516239f1-63e1-4d78-a4de-a74fb236a071' // App Configuration Data Reader
  '3913510d-42f4-4e42-8a64-420c390055eb' // Monitoring Metrics Publisher
]
// dev only: the developer works against real dev resources (ADR-0001), prod has no human data access.
var developerRoleIds = [
  'b86a8fe4-44ce-4948-aee5-eccb2c155cd7' // Key Vault Secrets Officer
  '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b' // App Configuration Data Owner
]

// Reader cannot run what-if: it is an action (deployments/whatIf/action), not a read.
resource whatIfRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(subscription().id, 'studiopass-whatif-reader')
  properties: {
    roleName: 'StudioPass What-If Reader'
    description: 'Read resources and preview deployments (validate, what-if). Used by CI on pull requests.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          '*/read'
          'Microsoft.Resources/deployments/validate/action'
          'Microsoft.Resources/deployments/whatIf/action'
        ]
        // '*/read' covers the control plane only. App Configuration key-values are deployed in
        // Pass-through mode, so what-if reads them as the caller: a data action. Settings and
        // Key Vault reference URIs only; secret values stay unreadable (no Key Vault data action).
        dataActions: [
          'Microsoft.AppConfiguration/configurationStores/keyValues/read'
        ]
      }
    ]
    assignableScopes: [subscription().id]
  }
}

module planIdentity 'ci-identity.bicep' = {
  name: 'ci-identity-plan'
  scope: platformGroup
  params: {
    name: 'id-studiopass-github-plan'
    location: location
    tags: platformTags
    subject: '${githubSubjectPrefix}:pull_request'
  }
}

module deployIdentities 'ci-identity.bicep' = [
  for env in environments: {
    name: 'ci-identity-${env}'
    scope: platformGroup
    params: {
      name: 'id-studiopass-github-${env}'
      location: location
      tags: platformTags
      subject: '${githubSubjectPrefix}:environment:${env}' // only jobs with `environment: <env>` get in
    }
  }
]

module ciRoles 'ci-roles.bicep' = [
  for (env, i) in environments: {
    name: 'ci-roles-${env}'
    scope: envGroups[i]
    params: {
      environmentName: env
      deployPrincipalId: deployIdentities[i].outputs.principalId
      deployIdentityId: resourceId(subscription().subscriptionId, platformGroup.name, 'Microsoft.ManagedIdentity/userAssignedIdentities', 'id-studiopass-github-${env}')
      planPrincipalId: planIdentity.outputs.principalId
      planIdentityId: resourceId(subscription().subscriptionId, platformGroup.name, 'Microsoft.ManagedIdentity/userAssignedIdentities', 'id-studiopass-github-plan')
      whatIfRoleDefinitionId: whatIfRole.id
      assignableRoleIds: env == 'dev' ? concat(appRoleIds, developerRoleIds) : appRoleIds
      assignablePrincipalTypes: env == 'dev' ? ['ServicePrincipal', 'User'] : ['ServicePrincipal']
    }
  }
]

// Client IDs are not secrets: they go to GitHub environment variables (AZURE_CLIENT_ID) in step A7.
output planClientId string = planIdentity.outputs.clientId
output deployClientIds array = [for (env, i) in environments: { environment: env, clientId: deployIdentities[i].outputs.clientId }]

output environmentGroupNames array = [for (env, i) in environments: envGroups[i].name]
output platformGroupName string = platformGroup.name
