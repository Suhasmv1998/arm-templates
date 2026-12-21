targetScope = 'resourceGroup'

//Copy from Azure portal or know the names and keep handy from previous steps
param storageAccountName string
param functionAppName string

// Reference existing Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageAccountName
}

// Reference existing Function App
resource functionApp 'Microsoft.Web/sites@2024-04-01' existing = {
  name: functionAppName
}

// Retrieve Function App host keys from Azure
var hostKeys = listKeys(
  '${functionApp.id}/host/default',
  '2025-05-01'
)

// Retrieve the Blob Storage extension system key
var blobExtensionKey = hostKeys.systemKeys.blobs_extension

// Construct Blob Trigger webhook URL
var blobTriggerEndpoint = 'https://${functionApp.properties.defaultHostName}/runtime/webhooks/blobs?functionName=Host.Functions.BlobToQueueFunction&code=${blobExtensionKey}'

// Create Event Grid Event Subscription
resource blobEventSubscription 'Microsoft.EventGrid/eventSubscriptions@2025-02-15' = {
  name: 'uploads-blob-created'

  // Attach Event Subscription to Storage Account
  scope: storageAccount

  properties: {
    destination: {
      endpointType: 'WebHook'

      properties: {
        endpointUrl: blobTriggerEndpoint
      }
    }

    eventDeliverySchema: 'EventGridSchema'

    // Subscribe only to Blob Created events
    filter: {
      includedEventTypes: [
        'Microsoft.Storage.BlobCreated'
      ]

      // Only monitor the uploads container
      subjectBeginsWith: '/blobServices/default/containers/uploads/blobs/'

      isSubjectCaseSensitive: false
    }
  }
}

output eventSubscriptionId string = blobEventSubscription.id

output eventSubscriptionName string = blobEventSubscription.name
