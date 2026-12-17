using 'main.bicep'

// Defaults in main.bicep are the real values; only what must not be in git is set here.
param budgetContactEmail = readEnvironmentVariable('BUDGET_CONTACT_EMAIL')
