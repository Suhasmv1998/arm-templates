targetScope = 'resourceGroup'

param location string
param keyVaultName string

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location

  properties: {
    tenantId: tenant().tenantId

    sku: {
      family: 'A'
      name: 'standard'
    }

    // Use Azure RBAC instead of access policies.
    enableRbacAuthorization: true

    // Use a short retention period for this learning project.
    softDeleteRetentionInDays: 7

    publicNetworkAccess: 'Enabled'
  }

  tags: {
    project: 'bicep-project-3'
    environment: 'lab'
  }
}

output keyVaultId string = keyVault.id

output keyVaultName string = keyVault.name

output keyVaultUri string = keyVault.properties.vaultUri
