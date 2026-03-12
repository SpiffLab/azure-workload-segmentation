// ---------------------------------------------------------------------------
// Azure Workload Segmentation Demo — Network Module
// Deploys: VNet, Subnet, ASGs, NSG with ASG-based rules
// ---------------------------------------------------------------------------

@description('Azure region for all resources')
param location string

@description('Base name prefix for resources')
param namePrefix string = 'asg-demo'

// ---------------------------------------------------------------------------
// Application Security Groups — one per workload role
// ---------------------------------------------------------------------------

resource asgWeb 'Microsoft.Network/applicationSecurityGroups@2024-05-01' = {
  name: '${namePrefix}-asg-web'
  location: location
  tags: {
    role: 'web-tier'
    demo: 'workload-segmentation'
  }
}

resource asgApp 'Microsoft.Network/applicationSecurityGroups@2024-05-01' = {
  name: '${namePrefix}-asg-app'
  location: location
  tags: {
    role: 'app-tier'
    demo: 'workload-segmentation'
  }
}

resource asgDb 'Microsoft.Network/applicationSecurityGroups@2024-05-01' = {
  name: '${namePrefix}-asg-db'
  location: location
  tags: {
    role: 'database-tier'
    demo: 'workload-segmentation'
  }
}

// ---------------------------------------------------------------------------
// Network Security Group — ASG-based rules + default deny-all
// ---------------------------------------------------------------------------

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: '${namePrefix}-nsg'
  location: location
  tags: {
    demo: 'workload-segmentation'
  }
  properties: {
    securityRules: [
      // --- INBOUND RULES ---

      // Allow HTTPS from internet to web tier only
      {
        name: 'Allow-Internet-To-Web-HTTPS'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          destinationApplicationSecurityGroups: [
            { id: asgWeb.id }
          ]
          description: 'Allow HTTPS from internet to web servers'
        }
      }

      // Allow HTTP from internet to web tier (for demo/testing)
      {
        name: 'Allow-Internet-To-Web-HTTP'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          destinationApplicationSecurityGroups: [
            { id: asgWeb.id }
          ]
          description: 'Allow HTTP from internet to web servers (demo)'
        }
      }

      // Allow web tier → app tier on port 443
      {
        name: 'Allow-Web-To-App-HTTPS'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceApplicationSecurityGroups: [
            { id: asgWeb.id }
          ]
          destinationApplicationSecurityGroups: [
            { id: asgApp.id }
          ]
          sourceAddressPrefix: null
          destinationAddressPrefix: null
          description: 'Allow web servers to reach app servers on HTTPS'
        }
      }

      // Allow app tier → db tier on port 1433 (SQL)
      {
        name: 'Allow-App-To-DB-SQL'
        properties: {
          priority: 300
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceApplicationSecurityGroups: [
            { id: asgApp.id }
          ]
          destinationApplicationSecurityGroups: [
            { id: asgDb.id }
          ]
          sourceAddressPrefix: null
          destinationAddressPrefix: null
          description: 'Allow app servers to reach database on SQL port'
        }
      }

      // Allow Azure Load Balancer health probes
      {
        name: 'Allow-AzureLoadBalancer'
        properties: {
          priority: 3900
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
          description: 'Allow Azure Load Balancer health probes'
        }
      }

      // DENY ALL INBOUND — the foundation of zero trust
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          description: 'Default deny-all inbound — only explicitly allowed flows pass'
        }
      }

      // --- OUTBOUND RULES ---

      // Allow web tier → app tier outbound
      {
        name: 'Allow-Web-To-App-Outbound'
        properties: {
          priority: 200
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceApplicationSecurityGroups: [
            { id: asgWeb.id }
          ]
          destinationApplicationSecurityGroups: [
            { id: asgApp.id }
          ]
          sourceAddressPrefix: null
          destinationAddressPrefix: null
          description: 'Allow web to app outbound'
        }
      }

      // Allow app tier → db tier outbound
      {
        name: 'Allow-App-To-DB-Outbound'
        properties: {
          priority: 300
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceApplicationSecurityGroups: [
            { id: asgApp.id }
          ]
          destinationApplicationSecurityGroups: [
            { id: asgDb.id }
          ]
          sourceAddressPrefix: null
          destinationAddressPrefix: null
          description: 'Allow app to db outbound'
        }
      }

      // Allow all tiers → Azure Monitor (for diagnostics)
      {
        name: 'Allow-To-AzureMonitor'
        properties: {
          priority: 3800
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'AzureMonitor'
          description: 'Allow outbound to Azure Monitor for diagnostics'
        }
      }

      // DENY ALL OUTBOUND — prevents lateral movement and data exfiltration
      {
        name: 'Deny-All-Outbound'
        properties: {
          priority: 4096
          direction: 'Outbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          description: 'Default deny-all outbound — prevents lateral movement'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Virtual Network + Subnets
// ---------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: '${namePrefix}-vnet'
  location: location
  tags: {
    demo: 'workload-segmentation'
  }
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'workload-subnet'
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: '10.0.255.0/26'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output vnetId string = vnet.id
output vnetName string = vnet.name
output workloadSubnetId string = vnet.properties.subnets[0].id
output bastionSubnetId string = vnet.properties.subnets[1].id
output nsgId string = nsg.id
output asgWebId string = asgWeb.id
output asgAppId string = asgApp.id
output asgDbId string = asgDb.id
