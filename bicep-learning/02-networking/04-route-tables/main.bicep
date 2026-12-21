targetScope = 'resourceGroup'

param location string = resourceGroup().location

@description('Address range of the database subnet')
param databaseSubnetPrefix string = '10.20.3.0/24'

// 1. Web Subnet Route Table
resource webRouteTable 'Microsoft.Network/routeTables@2025-05-01' = {
  name: 'web-rt'
  location: location

  properties: {
    disableBgpRoutePropagation: false
  }

  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

// Route to block traffic from Web subnet to Database subnet
resource webBlockDatabaseRoute 'Microsoft.Network/routeTables/routes@2025-05-01' = {
  parent: webRouteTable
  name: 'block-database-subnet'

  properties: {
    addressPrefix: databaseSubnetPrefix
    nextHopType: 'None'
  }
}

// 2. Application Subnet Route Table
resource appRouteTable 'Microsoft.Network/routeTables@2025-05-01' = {
  name: 'app-rt'
  location: location

  properties: {
    disableBgpRoutePropagation: false
  }

  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

// Route to block traffic from Application subnet to Database subnet
resource appBlockDatabaseRoute 'Microsoft.Network/routeTables/routes@2025-05-01' = {
  parent: appRouteTable
  name: 'block-database-subnet'

  properties: {
    addressPrefix: databaseSubnetPrefix
    nextHopType: 'None'
  }
}

// Outputs
output webRouteTableId string = webRouteTable.id
output appRouteTableId string = appRouteTable.id

output webRouteId string = webBlockDatabaseRoute.id
output appRouteId string = appBlockDatabaseRoute.id
