// ---------------------------------------------------------------------------
// Azure Workload Segmentation Demo — Main Orchestrator
//
// Deploys a 3-tier application (web → app → db) + a rogue VM on a SINGLE
// subnet. ASG-based NSG rules enforce microsegmentation without requiring
// separate subnets. The rogue VM has no ASG and is completely isolated.
// ---------------------------------------------------------------------------

targetScope = 'resourceGroup'

@description('Azure region for deployment')
param location string = resourceGroup().location

@description('Resource name prefix')
param namePrefix string = 'asg-demo'

@description('Admin username for all VMs')
param adminUsername string = 'azureadmin'

@description('Admin password for all VMs')
@secure()
param adminPassword string

@description('VM SKU size')
param vmSize string = 'Standard_B2s'

// ---------------------------------------------------------------------------
// Module: Network (VNet, Subnet, NSG, ASGs)
// ---------------------------------------------------------------------------

module network 'modules/network.bicep' = {
  name: 'deploy-network'
  params: {
    location: location
    namePrefix: namePrefix
  }
}

// ---------------------------------------------------------------------------
// Module: Compute (4 VMs with ASG assignments)
// ---------------------------------------------------------------------------

module compute 'modules/compute.bicep' = {
  name: 'deploy-compute'
  params: {
    location: location
    namePrefix: namePrefix
    subnetId: network.outputs.workloadSubnetId
    asgWebId: network.outputs.asgWebId
    asgAppId: network.outputs.asgAppId
    asgDbId: network.outputs.asgDbId
    adminUsername: adminUsername
    adminPassword: adminPassword
    vmSize: vmSize
  }
}

// ---------------------------------------------------------------------------
// Module: Bastion (secure VM access without public IPs)
// ---------------------------------------------------------------------------

module bastion 'modules/bastion.bicep' = {
  name: 'deploy-bastion'
  params: {
    location: location
    namePrefix: namePrefix
    bastionSubnetId: network.outputs.bastionSubnetId
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output vnetName string = network.outputs.vnetName
output nsgId string = network.outputs.nsgId
output vmNames array = compute.outputs.vmNames
output bastionName string = bastion.outputs.bastionName
