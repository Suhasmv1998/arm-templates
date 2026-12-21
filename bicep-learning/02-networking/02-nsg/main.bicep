targetScope = 'resourceGroup'

param location string = resourceGroup().location

resource webNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' = {
  name: 'web-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTPS'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationPortRange: '443'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }

  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

resource appNsg 'Microsoft.Network/networkSecurityGroups@2025-07-01' = {
  name: 'app-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowWebSubnetToApp'
        properties: {
          description: 'Allow application traffic from web subnet'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '8080'
          sourceAddressPrefix: '10.20.1.0/24'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyOtherVnetInbound'
        properties: {
          description: 'Deny inbound traffic from other VNets'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 200
          direction: 'Inbound'
        }
      }
    ]
  }

  tags: {
    project: 'bicep-learning'
    environment: 'lab'
  }
}

output webNsgId string = webNsg.id
output appNsgId string = appNsg.id

