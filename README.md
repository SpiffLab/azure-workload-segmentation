# Azure Workload Segmentation Demo

> Demonstrating application-centric microsegmentation using **Application Security Groups (ASGs)** in Azure.

## What This Demo Shows

Traditional network segmentation uses IP-based NSG rules that are brittle, hard to maintain, and don't scale. ASGs replace IP addresses with **workload identity** — VMs are grouped by role, and security rules reference those groups instead of CIDR blocks.

This demo deploys a **3-tier application** (web → app → database) where:

- ✅ Web servers can reach app servers on port 443
- ✅ App servers can reach database servers on port 1433
- ✅ Web servers accept inbound HTTPS from the internet
- ❌ Web servers **cannot** reach database servers directly
- ❌ Database servers **cannot** reach the internet
- ❌ No VM can talk to any VM outside its defined flow — **even on the same subnet**

## Architecture

```
Internet
    │
    ▼ (Port 443)
┌──────────────────────────────────────────────────────┐
│  Subnet: workload-subnet (10.0.1.0/24)               │
│                                                       │
│  ┌─────────┐      ┌─────────┐      ┌─────────┐      │
│  │ Web VM   │─443─▶│ App VM   │─1433▶│ DB VM    │      │
│  │ (ASG:Web)│      │(ASG:App) │      │(ASG:DB)  │      │
│  └─────────┘      └─────────┘      └─────────┘      │
│                                                       │
│  ┌─────────┐                                          │
│  │ Rogue VM │ ── ✖ ── Cannot reach ANY other VM       │
│  │ (no ASG) │                                          │
│  └─────────┘                                          │
│                                                       │
│  NSG: deny-all default + explicit ASG allow rules     │
└──────────────────────────────────────────────────────┘
```

### Key Point: Same Subnet, Zero Trust

All four VMs sit on the **same subnet**. The "Rogue VM" has no ASG membership and is completely isolated by the default deny-all rule. This proves that ASGs provide microsegmentation **without requiring separate subnets**.

## Deployment

### Prerequisites

- Azure CLI (`az`) installed and authenticated
- Contributor access to an Azure subscription
- Bicep CLI (bundled with Azure CLI)

### Deploy

```bash
# Set your subscription
az account set --subscription "<your-subscription-id>"

# Create resource group
az group create --name rg-asg-demo --location southcentralus

# Deploy the demo environment
az deployment group create \
  --resource-group rg-asg-demo \
  --template-file infra/main.bicep \
  --parameters infra/parameters.json
```

### Test Segmentation

After deployment, use the test script to validate connectivity:

```bash
# SSH into the web VM via Bastion and test reachability
./scripts/test-segmentation.ps1 -ResourceGroup rg-asg-demo
```

### Clean Up

```bash
az group delete --name rg-asg-demo --yes --no-wait
```

## Project Structure

```
├── infra/
│   ├── main.bicep              # Orchestrator — deploys all modules
│   ├── parameters.json         # Deployment parameters
│   └── modules/
│       ├── network.bicep       # VNet, subnet, NSG, ASGs, rules
│       ├── compute.bicep       # VMs with ASG assignments
│       └── bastion.bicep       # Azure Bastion for secure access
├── scripts/
│   └── test-segmentation.ps1   # Connectivity validation script
├── docs/
│   └── presentation-notes.md   # Talking points for the demo
└── README.md
```

## Why ASGs Over IP-Based NSGs

| Aspect | IP-Based NSG Rules | ASG-Based Rules |
|--------|-------------------|-----------------|
| **Readability** | `10.0.1.4 → 10.0.1.7:1433` | `App-Servers → DB-Servers:1433` |
| **Maintenance** | Update rules when IPs change | VMs join/leave ASGs — rules stay |
| **Scale** | Rule explosion with more VMs | Same rule count regardless of VM count |
| **Audit** | Which IP is which server? | Self-documenting workload names |
| **Cost** | Free | Free |
| **Performance** | Host-level VFP enforcement | Identical — same SDN fabric |

## License

MIT
