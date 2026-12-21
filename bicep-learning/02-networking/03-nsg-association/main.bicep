targetScope = 'resourceGroup'

param vnetName string = 'vnet-bicep-lab-02'

//Reference existing virtual network
resource virtualNetwork 'Microsoft.Network/virtualNetworks@2025-07-01' existing = {
  name: vnetName
}

//Reference existing web NSG
resource webNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' existing = {
  name: 'web-nsg'
}

//Reference existing app NSG
resource appNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' existing = {
  name: 'app-nsg'
}

// Update existing Web Subnet and associate Web NSG
resource webSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'web-subnet'

  properties: {
    addressPrefix: '10.20.1.0/24'

    networkSecurityGroup: {
      id: webNsg.id
    }
  }
}

// Update existing Application Subnet and associate Application NSG
resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'app-subnet'

  properties: {
    addressPrefix: '10.20.2.0/24'

    networkSecurityGroup: {
      id: appNsg.id
    }
  }
}

// Outputs
output webSubnetId string = webSubnet.id
output appSubnetId string = appSubnet.id

output webNsgId string = webNsg.id
output appNsgId string = appNsg.id
