// Guardrails for the whole subscription: built-in policy definitions, assigned at subscription scope.
// LEARNING: a company assigns these on a management group (Azure Landing Zones), not per subscription.
targetScope = 'subscription'

@description('Regions where resources and resource groups may be created.')
param allowedLocations array

@description('Tags every resource group must carry.')
param requiredTags array

// Built-in definition IDs are the same in every tenant: az policy definition show -n <id>
var definitions = {
  requireRgTag: '96670d01-0a4d-4649-9c89-2d3abc0a5025' // Require a tag on resource groups (always Deny)
  allowedLocations: 'e56962a6-4747-49cd-b67b-bf8b01975c4c' // Allowed locations (skips 'global' and resource groups)
  allowedRgLocations: 'e765b5de-1225-4ba3-bd56-1ac6695af988' // Allowed locations for resource groups
  keyVaultRbac: '12d4fa5e-1f9f-4c21-97a9-b99b3c6611b5' // Azure Key Vault should use RBAC permission model
  storageNoSharedKey: '8c6a50c6-9ffd-4ae7-986f-5fa6111f9a54' // Storage accounts should prevent shared key access
}

var builtIn = 'Microsoft.Authorization/policyDefinitions'

// definitionVersion pins the major version: a breaking change of a built-in arrives only through a PR.

resource requireRgTag 'Microsoft.Authorization/policyAssignments@2026-07-01' = [
  for tag in requiredTags: {
    name: 'require-rg-tag-${tag}'
    properties: {
      displayName: 'StudioPass: require tag "${tag}" on resource groups'
      policyDefinitionId: tenantResourceId(builtIn, definitions.requireRgTag)
      definitionVersion: '1.*.*'
      parameters: { tagName: { value: tag } }
      nonComplianceMessages: [
        { message: 'Resource groups must have the "${tag}" tag. See docs/adr/0001-infrastructure-delivery.md.' }
      ]
    }
  }
]

resource allowedLocationsAssignment 'Microsoft.Authorization/policyAssignments@2026-07-01' = {
  name: 'allowed-locations'
  properties: {
    displayName: 'StudioPass: allowed locations for resources'
    policyDefinitionId: tenantResourceId(builtIn, definitions.allowedLocations)
    definitionVersion: '1.*.*'
    parameters: {
      listOfAllowedLocations: { value: allowedLocations }
      effect: { value: 'Deny' }
    }
    nonComplianceMessages: [
      { message: 'Resources may only be created in: ${join(allowedLocations, ', ')}.' }
    ]
  }
}

resource allowedRgLocations 'Microsoft.Authorization/policyAssignments@2026-07-01' = {
  name: 'allowed-rg-locations'
  properties: {
    displayName: 'StudioPass: allowed locations for resource groups'
    policyDefinitionId: tenantResourceId(builtIn, definitions.allowedRgLocations)
    definitionVersion: '1.*.*'
    parameters: {
      listOfAllowedLocations: { value: allowedLocations }
      effect: { value: 'Deny' }
    }
    nonComplianceMessages: [
      { message: 'Resource groups may only be created in: ${join(allowedLocations, ', ')}.' }
    ]
  }
}

// Audit, not Deny: we want to see violations in Compliance and learn why they matter,
// without blocking a lesson that creates such a resource by hand in the portal first.
resource keyVaultRbac 'Microsoft.Authorization/policyAssignments@2026-07-01' = {
  name: 'audit-kv-rbac'
  properties: {
    displayName: 'StudioPass: Key Vault should use RBAC (audit)'
    policyDefinitionId: tenantResourceId(builtIn, definitions.keyVaultRbac)
    definitionVersion: '1.*.*'
    parameters: { effect: { value: 'Audit' } }
  }
}

resource storageNoSharedKey 'Microsoft.Authorization/policyAssignments@2026-07-01' = {
  name: 'audit-storage-shared-key'
  properties: {
    displayName: 'StudioPass: storage accounts should prevent shared key access (audit)'
    policyDefinitionId: tenantResourceId(builtIn, definitions.storageNoSharedKey)
    definitionVersion: '2.*.*'
    parameters: { effect: { value: 'Audit' } }
  }
}
