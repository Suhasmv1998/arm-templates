targetScope = 'resourceGroup'

//parameters
param location string = resourceGroup().location
param vnetName string = 'vnet-bicep-lab-02'
param addressSpace string = '10.20.0.0/16'

//Resource declaration
resource virtualNetwork 'Microsoft.Network/virtualNetworks@2025-07-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressSpace
      ]
    }
  }

  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

resource webSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'web-subnet'
  properties: {
    addressPrefix: '10.20.1.0/24'
  }
}

resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2025-03-01' = {
  parent: virtualNetwork
  name: 'app-subnet'
  properties: {
    addressPrefix: '10.20.2.0/24'
  }
}

output vnetId string = virtualNetwork.id
output vnetName string = virtualNetwork.name
output vnetAddressSpace array = virtualNetwork.properties.addressSpace.addressPrefixes
output webSubnetId string = webSubnet.id
output appSubnetId string = appSubnet.id
