// ---------------------------------------------------------------------------
// Azure Workload Segmentation Demo — Bastion Module
// Deploys: Azure Bastion for secure, agentless VM access (no public IPs on VMs)
// ---------------------------------------------------------------------------

@description('Azure region for all resources')
param location string

@description('Base name prefix for resources')
param namePrefix string = 'asg-demo'

@description('Bastion subnet resource ID')
param bastionSubnetId string

// ---------------------------------------------------------------------------
// Public IP for Bastion
// ---------------------------------------------------------------------------

resource bastionPip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: '${namePrefix}-bastion-pip'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
  tags: {
    demo: 'workload-segmentation'
  }
}

// ---------------------------------------------------------------------------
// Azure Bastion
// ---------------------------------------------------------------------------

resource bastion 'Microsoft.Network/bastionHosts@2024-05-01' = {
  name: '${namePrefix}-bastion'
  location: location
  sku: {
    name: 'Standard'
  }
  tags: {
    demo: 'workload-segmentation'
  }
  properties: {
    enableTunneling: true
    ipConfigurations: [
      {
        name: 'bastion-ipconfig'
        properties: {
          subnet: {
            id: bastionSubnetId
          }
          publicIPAddress: {
            id: bastionPip.id
          }
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output bastionName string = bastion.name
output bastionId string = bastion.id
