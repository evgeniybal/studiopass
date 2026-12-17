using '../main.bicep'

param environmentName = 'dev'

// The developer works against real dev resources (ADR-0001). Locally scripts/_env.sh sets it
// from `az ad signed-in-user`; in CI it comes from the DEVELOPER_PRINCIPAL_ID secret.
param developerPrincipalId = readEnvironmentVariable('DEVELOPER_PRINCIPAL_ID', '')
