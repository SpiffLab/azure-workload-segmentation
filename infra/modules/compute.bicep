// ---------------------------------------------------------------------------
// Azure Workload Segmentation Demo — Compute Module
// Deploys: 4 VMs (web, app, db, rogue) with ASG assignments
// ---------------------------------------------------------------------------

@description('Azure region for all resources')
param location string

@description('Base name prefix for resources')
param namePrefix string = 'asg-demo'

@description('Subnet resource ID for VM NICs')
param subnetId string

@description('ASG resource IDs')
param asgWebId string
param asgAppId string
param asgDbId string

@description('Admin username for VMs')
param adminUsername string = 'azureadmin'

@description('Admin password for VMs')
@secure()
param adminPassword string

@description('VM size')
param vmSize string = 'Standard_B2s'

// ---------------------------------------------------------------------------
// VM Definitions — role, ASG assignment, and purpose
// ---------------------------------------------------------------------------

var vmDefinitions = [
  {
    name: 'web'
    asgIds: [asgWebId]
    description: 'Web tier — accepts internet traffic, forwards to app tier'
  }
  {
    name: 'app'
    asgIds: [asgAppId]
    description: 'App tier — receives from web, queries database'
  }
  {
    name: 'db'
    asgIds: [asgDbId]
    description: 'Database tier — only reachable from app tier on port 1433'
  }
  {
    name: 'rogue'
    asgIds: []
    description: 'Rogue VM — no ASG, completely isolated by deny-all'
  }
]

// ---------------------------------------------------------------------------
// Network Interfaces — ASG membership assigned at the NIC level
// ---------------------------------------------------------------------------

resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [
  for vm in vmDefinitions: {
    name: '${namePrefix}-nic-${vm.name}'
    location: location
    tags: {
      role: vm.name
      demo: 'workload-segmentation'
    }
    properties: {
      ipConfigurations: [
        {
          name: 'ipconfig1'
          properties: {
            privateIPAllocationMethod: 'Dynamic'
            subnet: {
              id: subnetId
            }
            applicationSecurityGroups: [
              for asgId in vm.asgIds: {
                id: asgId
              }
            ]
          }
        }
      ]
    }
  }
]

// ---------------------------------------------------------------------------
// Virtual Machines
// ---------------------------------------------------------------------------

resource vms 'Microsoft.Compute/virtualMachines@2024-07-01' = [
  for (vm, i) in vmDefinitions: {
    name: '${namePrefix}-vm-${vm.name}'
    location: location
    tags: {
      role: vm.name
      demo: 'workload-segmentation'
      description: vm.description
    }
    properties: {
      hardwareProfile: {
        vmSize: vmSize
      }
      osProfile: {
        computerName: vm.name
        adminUsername: adminUsername
        adminPassword: adminPassword
      }
      storageProfile: {
        imageReference: {
          publisher: 'MicrosoftWindowsServer'
          offer: 'WindowsServer'
          sku: '2022-datacenter-azure-edition-smalldisk'
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
          managedDisk: {
            storageAccountType: 'Standard_LRS'
          }
        }
      }
      networkProfile: {
        networkInterfaces: [
          {
            id: nics[i].id
          }
        ]
      }
      diagnosticsProfile: {
        bootDiagnostics: {
          enabled: true
        }
      }
    }
  }
]

// ---------------------------------------------------------------------------
// Install IIS on web VM to simulate a web server (CustomScriptExtension)
// ---------------------------------------------------------------------------

resource webIIS 'Microsoft.Compute/virtualMachines/extensions@2024-07-01' = {
  parent: vms[0]
  name: 'install-iis'
  location: location
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'powershell -ExecutionPolicy Unrestricted -Command "Install-WindowsFeature -Name Web-Server -IncludeManagementTools; Set-Content -Path C:\\inetpub\\wwwroot\\index.html -Value \'<h1>ASG Demo: Web Tier</h1><p>This VM is a member of the Web ASG. It can reach the App tier on port 443, but cannot reach the DB tier directly.</p>\'"'
    }
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output vmNames array = [for (vm, i) in vmDefinitions: vms[i].name]
output vmPrivateIPs array = [for (vm, i) in vmDefinitions: nics[i].properties.ipConfigurations[0].properties.privateIPAddress]
