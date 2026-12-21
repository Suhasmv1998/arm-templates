targetScope = 'resourceGroup'

@description('Azure region for the resources')
param location string = resourceGroup().location

@description('Globally unique storage account name')
param storageAccountName string = 'st${uniqueString(resourceGroup().id)}'

//variables
var storageSku = 'Standard_LRS'

resource storageAccount 'Microsoft.Storage/storageAccounts@2021-02-01' = {
  name: storageAccountName
  location: location
  kind: 'StorageV2'
  sku: {
    name: storageSku
  }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2021-02-01' = {
  parent: storageAccount
  name: 'default'
}

resource blobContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2021-02-01' = {
  parent: blobService
  name: 'mycontainer'
  properties: {
    publicAccess: 'None'
  }
}

resource blobDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'blob-to-log-analytics'
  scope: blobService

  properties: {
    workspaceId: logAnalyticsWorkspace.id

    // Enable resource-specific tables
    logAnalyticsDestinationType: 'Dedicated'

    logs: [
      {
        category: 'StorageRead'
        enabled: true
      }
      {
        category: 'StorageWrite'
        enabled: true
      }
      {
        category: 'StorageDelete'
        enabled: true
      }
    ]
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2021-06-01-preview' = {
  name: 'kv${uniqueString(resourceGroup().id)}'
  location: location
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableSoftDelete: true
    enableRbacAuthorization: true
  }
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'logWork${uniqueString(resourceGroup().id)}'
  location: location
  properties: {
    retentionInDays: 30
    sku: {
      name: 'PerGB2018'
    }
  }
}

resource keyVaultDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'keyvault-to-log-analytics'

  // Attach diagnostics to our Key Vault
  scope: keyVault

  properties: {
    // Send logs to this workspace
    workspaceId: logAnalyticsWorkspace.id

    // Enable resource-specific tables
    logAnalyticsDestinationType: 'Dedicated'

    logs: [
      {
        category: 'AuditEvent'
        enabled: true
      }
    ]
  }
}



output accountName string = storageAccount.name

output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob
