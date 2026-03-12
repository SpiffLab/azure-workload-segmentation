# Presentation Notes — Azure Workload Segmentation with ASGs

## Opening (2 min)

**Hook**: "Every VM on this subnet can see every other VM. Same subnet, same IP range. But watch what happens when I try to connect from this 'rogue' VM to the database..."

**Key Message**: You don't need separate subnets, VLANs, or firewalls to isolate workloads. Azure's SDN fabric does it at the hypervisor level — zero cost, zero latency.

---

## The Problem (3 min)

- Traditional segmentation = **network-centric** (VLANs, subnets, firewall zones)
- Cloud migration breaks this model:
  - IP addresses are dynamic
  - Workloads scale up/down
  - Subnets become sprawling shared spaces
  - NSG rules based on IPs create **rule explosion** and **audit nightmares**

**Real-world example**: A healthcare org migrated 50 workloads. Each got NSG rules referencing specific IPs. When IPs changed during a maintenance window, 12 workloads lost connectivity. Root cause took 6 hours to diagnose because nobody could map IPs to workloads.

---

## The Solution: Application Security Groups (5 min)

### What Are ASGs?
- **Logical tags** applied to VM network interfaces
- NSG rules reference ASG names instead of IP addresses
- Enforced at the **hypervisor VFP layer** — same SDN fabric as NSGs
- **Free**. No additional cost. Same performance.

### How They Work
1. Create ASGs: `Web-Servers`, `App-Servers`, `DB-Servers`
2. Assign VM NICs to ASGs (a NIC can belong to multiple ASGs)
3. Write NSG rules: `Web-Servers → App-Servers: 443 ALLOW`
4. Default deny-all catches everything else

### Why This Matters
- **Self-documenting**: Rules read like English, not IP math
- **Dynamic**: Scale from 2 to 200 VMs — same rules apply
- **Auditable**: Compliance reviewers can verify intent immediately
- **Zero trust**: Default deny means new VMs are isolated until explicitly added

---

## Live Demo (10 min)

### What We Deployed
- 1 VNet, 1 subnet (10.0.1.0/24)
- 4 VMs: Web, App, DB, Rogue — all on the **same subnet**
- 3 ASGs: Web, App, DB (Rogue has no ASG)
- NSG with deny-all default + explicit ASG allow rules

### Demo Flow

1. **Show the NSG rules** in the portal — point out ASG names vs IPs
2. **Bastion into Web VM** → `Test-NetConnection app-ip -Port 443` → ✅ WORKS
3. **Bastion into Web VM** → `Test-NetConnection db-ip -Port 1433` → ❌ BLOCKED
4. **Bastion into Rogue VM** → `Test-NetConnection web-ip -Port 443` → ❌ BLOCKED
5. **Bastion into Rogue VM** → `Test-NetConnection db-ip -Port 1433` → ❌ BLOCKED
6. **Run test-segmentation.ps1** → Full matrix validation with Network Watcher

### Key Demo Moments
- "All 4 VMs are on the same subnet. Same IP range. But the rogue VM is a ghost — it can't see or be seen by anyone."
- "Now watch: I'll add the rogue VM's NIC to the Web ASG..." → instantly gains web-tier access. No NSG rule change needed.
- "That's the power of SDN microsegmentation. Membership = access."

---

## Mapping to Real-World Scenarios (5 min)

### Healthcare (CommonSpirit / HCSC)
- **Tier 0 (Clinical)**: Epic web → app → db, fully microsegmented
- **Cross-tier isolation**: Clinical workloads can't reach business workloads even on shared infrastructure
- **Compliance**: HIPAA requires access controls and audit trails — ASGs provide both

### Enterprise Patterns
| Pattern | How ASGs Help |
|---------|--------------|
| Multi-tier apps | Web → App → DB flow enforcement |
| Dev/Test isolation | Dev ASG can't reach Prod ASG, same VNet |
| PCI cardholder data | CDE ASG with deny-all to non-CDE |
| Lateral movement prevention | Compromised VM can't scan subnet |

---

## Layered Defense (3 min)

ASGs are Layer 1. The full stack:

| Layer | Tool | Purpose |
|-------|------|---------|
| **1. Microsegmentation** | ASGs + NSG | Workload-level isolation |
| **2. Subnet boundaries** | Dedicated subnets | Network-level separation |
| **3. Subscription isolation** | Subscription-per-workload | Blast radius containment |
| **4. Traffic inspection** | Azure Firewall | IDPS, FQDN filtering, logging |
| **5. Governance** | Azure Policy | Enforce NSG on all subnets, deny public IPs |

**Message**: ASGs eliminate 80% of segmentation complexity. The other layers add defense-in-depth for regulated environments.

---

## Close (2 min)

- ASGs are **free, native, and zero-latency**
- They turn NSG rules from **IP spreadsheets into readable policy**
- Combined with deny-all defaults, they deliver **zero trust on every subnet**
- The demo environment deploys in ~10 minutes via Bicep — fully repeatable

**Call to Action**: "Let's take your workload tier taxonomy and map it to ASGs. We can have a reference architecture in a week."

---

## Resources

- [ASG Documentation](https://learn.microsoft.com/azure/virtual-network/application-security-groups)
- [Network Segmentation Best Practices](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/plan-for-landing-zone-network-segmentation)
- [Azure Landing Zone Reference Architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/)
- This repo: `github.com/SpiffLab/azure-workload-segmentation`
