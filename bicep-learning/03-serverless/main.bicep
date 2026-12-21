targetScope = 'resourceGroup'

param location string = resourceGroup().location

// Generate deterministic suffix
var suffix = uniqueString(subscription().subscriptionId, resourceGroup().id)

// Resource Names
var storageAccountName = 'st${suffix}'
var functionAppName = 'func-${suffix}'
var planName = 'plan-${suffix}'
var keyVaultName = 'kv-${suffix}'
var workspaceName = 'law-${suffix}'
var applicationInsightsName = 'appi-${suffix}'

// 1. Storage Module
module storageModule './modules/storage.bicep' = {
  name: 'storage-deployment'

  params: {
    location: location
    storageAccountName: storageAccountName
  }
}

// 2. Key Vault Module
module keyVaultModule './modules/key-vault.bicep' = {
  name: 'keyvault-deployment'

  params: {
    location: location
    keyVaultName: keyVaultName
  }
}

// 3. Monitoring Module
module observabilityModule './modules/observability.bicep' = {
  name: 'observability-deployment'

  params: {
    location: location
    workspaceName: workspaceName
    applicationInsightsName: applicationInsightsName
  }
}

// 4. Function App Module
module functionAppModule './modules/function-app.bicep' = {
  name: 'functionapp-deployment'

  params: {
    location: location

    functionAppName: functionAppName
    planName: planName

    storageAccountName: storageModule.outputs.storageAccountName
    storageBlobEndpoint: storageModule.outputs.blobEndpoint
    storageQueueEndpoint: storageModule.outputs.queueEndpoint
    deploymentContainerName: 'deployments'

    keyVaultUri: keyVaultModule.outputs.keyVaultUri

    applicationInsightsConnectionString: observabilityModule.outputs.connectionString
  }
}

// 5. RBAC Module
module roleAssignmentsModule './modules/role-assignments.bicep' = {
  name: 'role-assignments-deployment'

  params: {
    storageAccountName: storageModule.outputs.storageAccountName
    keyVaultName: keyVaultModule.outputs.keyVaultName
    functionPrincipalId: functionAppModule.outputs.principalId
  }
}

// Outputs
output functionAppName string = functionAppModule.outputs.functionAppName

output functionAppUrl string = 'https://${functionAppModule.outputs.defaultHostName}'

output storageAccountName string = storageModule.outputs.storageAccountName

output keyVaultName string = keyVaultModule.outputs.keyVaultName

output keyVaultUri string = keyVaultModule.outputs.keyVaultUri

output applicationInsightsName string = observabilityModule.outputs.applicationInsightsName

output functionPrincipalId string = functionAppModule.outputs.principalId
