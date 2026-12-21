targetScope = 'resourceGroup'

param location string
param workspaceName string
param applicationInsightsName string

// Log Analytics Workspace
resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location

  properties: {
    sku: {
      name: 'PerGB2018'
    }

    retentionInDays: 30
  }

  tags: {
    project: 'bicep-project-3'
    environment: 'lab'
  }
}

// Application Insights
resource applicationInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: applicationInsightsName
  location: location
  kind: 'web'

  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
  }

  tags: {
    project: 'bicep-project-3'
    environment: 'lab'
  }
}

// Outputs
output workspaceId string = logAnalyticsWorkspace.id

output applicationInsightsId string = applicationInsights.id

output applicationInsightsName string = applicationInsights.name

output connectionString string = applicationInsights.properties.ConnectionString
