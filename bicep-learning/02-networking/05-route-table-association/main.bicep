targetScope = 'resourceGroup'

// Reference existing VNet
resource virtualNetwork 'Microsoft.Network/virtualNetworks@2025-07-01' existing = {
  name: 'vnet-bicep-lab-02'
}

// Reference existing NSGs
resource webNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' existing = {
  name: 'web-nsg'
}

resource appNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' existing = {
  name: 'app-nsg'
}

// Reference existing Route Tables
resource webRouteTable 'Microsoft.Network/routeTables@2025-05-01' existing = {
  name: 'web-rt'
}

resource appRouteTable 'Microsoft.Network/routeTables@2025-05-01' existing = {
  name: 'app-rt'
}

// Update Web Subnet
resource webSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'web-subnet'

  properties: {
    addressPrefix: '10.20.1.0/24'

    // Preserve existing NSG association
    networkSecurityGroup: {
      id: webNsg.id
    }

    // Add Route Table association
    routeTable: {
      id: webRouteTable.id
    }
  }
}

// Update Application Subnet
resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'app-subnet'

  properties: {
    addressPrefix: '10.20.2.0/24'

    // Preserve existing NSG association
    networkSecurityGroup: {
      id: appNsg.id
    }

    // Add Route Table association
    routeTable: {
      id: appRouteTable.id
    }
  }
}

// Outputs
output webSubnetId string = webSubnet.id
output appSubnetId string = appSubnet.id

output webRouteTableId string = webRouteTable.id
output appRouteTableId string = appRouteTable.id
