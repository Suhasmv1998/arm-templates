targetScope = 'resourceGroup'

param location string

param functionAppName string
param planName string

param storageAccountName string
param storageBlobEndpoint string
param deploymentContainerName string
param storageQueueEndpoint string

param keyVaultUri string
param applicationInsightsConnectionString string

// Flex Consumption Hosting Plan
resource hostingPlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: planName
  location: location
  kind: 'functionapp'

  sku: {
    name: 'FC1'
    tier: 'FlexConsumption'
  }

  properties: {
    reserved: true
  }
}

// Function App
resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionAppName
  location: location
  kind: 'functionapp,linux'

  // System-assigned Managed Identity
  identity: {
    type: 'SystemAssigned'
  }

  properties: {
    serverFarmId: hostingPlan.id
    httpsOnly: true

    functionAppConfig: {
      // Deployment configuration
      deployment: {
        storage: {
          type: 'blobContainer'

          value: '${storageBlobEndpoint}${deploymentContainerName}'

          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }

      // Runtime configuration
      runtime: {
        name: 'dotnet-isolated'
        version: '10.0'
      }

      // Scaling configuration
      scaleAndConcurrency: {
        maximumInstanceCount: 2
        instanceMemoryMB: 2048
      }
    }

    // Application Settings
    siteConfig: {
      appSettings: [
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: applicationInsightsConnectionString
        }
        {
          name: 'KEY_VAULT_URI'
          value: keyVaultUri
        }
        {
          name: 'STORAGE_ACCOUNT_NAME'
          value: storageAccountName
        }

        // Host storage connection remains separate.
        {
          name: 'AzureWebJobsStorage__accountName'
          value: storageAccountName
        }
        {
          name: 'AzureWebJobsStorage__credential'
          value: 'managedidentity'
        }

        // Blob Trigger connection.
        {
          name: 'BlobStorageConnection__blobServiceUri'
          value: storageBlobEndpoint
        }
        {
          name: 'BlobStorageConnection__queueServiceUri'
          value: storageQueueEndpoint
        }
        {
          name: 'BlobStorageConnection__credential'
          value: 'managedidentity'
        }

        // Queue Trigger and Queue Output connection.
        {
          name: 'QueueStorageConnection__queueServiceUri'
          value: storageQueueEndpoint
        }
        {
          name: 'QueueStorageConnection__credential'
          value: 'managedidentity'
        }
      ]
    }
  }

  tags: {
    project: 'bicep-project-3'
    environment: 'lab'
  }
}

// Outputs
output functionAppId string = functionApp.id

output functionAppName string = functionApp.name

output defaultHostName string = functionApp.properties.defaultHostName

output principalId string = functionApp.identity.principalId
