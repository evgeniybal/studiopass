// Roles of the CI identities on one environment's resource group. Nothing above the group.
targetScope = 'resourceGroup'

@description('dev or prod.')
param environmentName string

@description('Principal ID of the identity that deploys this environment.')
param deployPrincipalId string

@description('Resource ID of that identity: known before deployment, so it seeds stable assignment names.')
param deployIdentityId string

@description('Principal ID of the identity that previews changes on pull requests.')
param planPrincipalId string

@description('Resource ID of the plan identity.')
param planIdentityId string

@description('Resource ID of the custom "what-if reader" role.')
param whatIfRoleDefinitionId string

@description('Role definition GUIDs the deploy identity may assign (to app identities and, in dev, to the developer).')
param assignableRoleIds array

@description('Principal types that may receive those roles: User only in dev.')
param assignablePrincipalTypes array

var builtInRoles = {
  contributor: 'b24988ac-6180-42a0-ab88-20f7382dd24c'
  rbacAdministrator: 'f58310d9-a9f6-439a-9e8d-f62e7b41a168'
  deploymentStackOwner: 'adb29209-aa1d-457b-a786-c913953d2891'
  appConfigDataOwner: '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b'
}

// ABAC condition on "RBAC Administrator". A role assignment may be created only if
//   - the role is in the allow-list (without this, CI could grant Owner to anyone),
//   - the principal type is allowed (prod: service principals only, no humans),
//   - the principal is not the CI identity itself (no self-escalation to data access);
// and deleted only if it is such an assignment (CI cannot remove other people's access).
var rbacCondition = '''
(
  (
    !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
  )
  OR
  (
    @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {ROLE_IDS}
    AND
    @Request[Microsoft.Authorization/roleAssignments:PrincipalType] ForAnyOfAnyValues:StringEqualsIgnoreCase {PRINCIPAL_TYPES}
    AND
    @Request[Microsoft.Authorization/roleAssignments:PrincipalId] ForAnyOfAllValues:GuidNotEquals {SELF_ID}
  )
)
AND
(
  (
    !(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})
  )
  OR
  (
    @Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {ROLE_IDS}
    AND
    @Resource[Microsoft.Authorization/roleAssignments:PrincipalType] ForAnyOfAnyValues:StringEqualsIgnoreCase {PRINCIPAL_TYPES}
  )
)
'''

var principalTypeList = join(map(assignablePrincipalTypes, t => '\'${t}\''), ', ')
var condition = replace(
  replace(replace(rbacCondition, 'ROLE_IDS', join(assignableRoleIds, ', ')), 'PRINCIPAL_TYPES', principalTypeList),
  'SELF_ID',
  deployPrincipalId
)

// Names come from identity resource IDs, not principal IDs: principal IDs exist only during the
// deployment, so what-if could not show these assignments ("Unsupported").
// principalType is set explicitly: a just-created identity may not have replicated in Entra ID yet,
// and without the hint ARM would fail with PrincipalNotFound.
resource contributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, deployIdentityId, builtInRoles.contributor)
  properties: {
    description: 'GitHub Actions deploys StudioPass ${environmentName}'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', builtInRoles.contributor)
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
  }
}

resource rbacAdministrator 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, deployIdentityId, builtInRoles.rbacAdministrator)
  properties: {
    description: 'GitHub Actions assigns data roles to StudioPass ${environmentName} identities (limited by condition)'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', builtInRoles.rbacAdministrator)
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
    condition: condition
    conditionVersion: '2.0'
  }
}

// Configuration as code: with access keys disabled, ARM writes App Configuration key-values in
// "Pass-through" mode, i.e. as the caller, so the pipeline needs a data-plane role. It cannot grant
// it to itself (the condition above forbids self-assignment), so the platform grants it here.
// On the resource group, not on the store: the store belongs to the workload stack and may be recreated.
resource appConfigDataOwner 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, deployIdentityId, builtInRoles.appConfigDataOwner)
  properties: {
    description: 'GitHub Actions deploys App Configuration key-values of StudioPass ${environmentName}'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', builtInRoles.appConfigDataOwner)
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
  }
}

// Contributor cannot set deny settings (notActions: deploymentStacks/manageDenySetting/action).
resource stackOwner 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (environmentName == 'prod') {
  name: guid(resourceGroup().id, deployIdentityId, builtInRoles.deploymentStackOwner)
  properties: {
    description: 'GitHub Actions manages deny settings of the StudioPass prod stack'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', builtInRoles.deploymentStackOwner)
    principalId: deployPrincipalId
    principalType: 'ServicePrincipal'
  }
}

// dev only: the plan identity runs code from unreviewed pull requests, which must not see prod.
// A prod deployment previews its own changes inside the approved job, with the prod identity.
resource planWhatIf 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (environmentName == 'dev') {
  name: guid(resourceGroup().id, planIdentityId, whatIfRoleDefinitionId)
  properties: {
    description: 'GitHub Actions previews StudioPass ${environmentName} changes on pull requests'
    roleDefinitionId: whatIfRoleDefinitionId
    principalId: planPrincipalId
    principalType: 'ServicePrincipal'
  }
}
