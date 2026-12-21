targetScope = 'resourceGroup'

param location string
param storageAccountName string

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  kind: 'StorageV2'

  sku: {
    name: 'Standard_LRS'
  }

  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false

    // Use Microsoft Entra ID instead of storage account keys.
    allowSharedKeyAccess: false
  }

  tags: {
    project: 'bicep-project-3'
    environment: 'lab'
  }
}

// Blob Service
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storageAccount
  name: 'default'
}

// Uploads container
resource uploadsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'uploads'

  properties: {
    publicAccess: 'None'
  }
}

// Processed container
resource processedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'processed'

  properties: {
    publicAccess: 'None'
  }
}

// Function deployment package container
resource deploymentContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'deployments'

  properties: {
    publicAccess: 'None'
  }
}

// Queue Service
resource queueService 'Microsoft.Storage/storageAccounts/queueServices@2023-05-01' = {
  parent: storageAccount
  name: 'default'
}

// Processing queue
resource processingQueue 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01' = {
  parent: queueService
  name: 'processing-events'
}

// Outputs
output storageAccountId string = storageAccount.id

output storageAccountName string = storageAccount.name

output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob

output queueEndpoint string = storageAccount.properties.primaryEndpoints.queue
