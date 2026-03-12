# ---------------------------------------------------------------------------
# ASG Segmentation Validation Script
# Connects to each VM via Bastion and tests reachability to every other VM
# ---------------------------------------------------------------------------

param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [string]$NamePrefix = 'asg-demo'
)

$ErrorActionPreference = 'Stop'

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  ASG Workload Segmentation Test" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Get all VM NICs and their private IPs
$vms = @('web', 'app', 'db', 'rogue')
$ips = @{}

foreach ($vm in $vms) {
    $nic = Get-AzNetworkInterface -ResourceGroupName $ResourceGroup -Name "$NamePrefix-nic-$vm"
    $ips[$vm] = $nic.IpConfigurations[0].PrivateIpAddress
    Write-Host "  $vm : $($ips[$vm])" -ForegroundColor Gray
}

Write-Host "`n--- Expected Connectivity Matrix ---" -ForegroundColor Yellow
Write-Host "  web  -> app  (443)  : ALLOW" -ForegroundColor Green
Write-Host "  app  -> db   (1433) : ALLOW" -ForegroundColor Green
Write-Host "  web  -> db   (1433) : DENY" -ForegroundColor Red
Write-Host "  rogue-> web  (443)  : DENY" -ForegroundColor Red
Write-Host "  rogue-> app  (443)  : DENY" -ForegroundColor Red
Write-Host "  rogue-> db   (1433) : DENY" -ForegroundColor Red
Write-Host "  db   -> web  (443)  : DENY" -ForegroundColor Red
Write-Host "  db   -> app  (443)  : DENY" -ForegroundColor Red

# Define test cases
$tests = @(
    @{ From = 'web';   To = 'app';   Port = 443;  Expected = 'Allow'; Desc = 'Web → App (HTTPS)' }
    @{ From = 'app';   To = 'db';    Port = 1433; Expected = 'Allow'; Desc = 'App → DB (SQL)' }
    @{ From = 'web';   To = 'db';    Port = 1433; Expected = 'Deny';  Desc = 'Web → DB (SQL) [BLOCKED]' }
    @{ From = 'rogue'; To = 'web';   Port = 443;  Expected = 'Deny';  Desc = 'Rogue → Web (HTTPS) [BLOCKED]' }
    @{ From = 'rogue'; To = 'app';   Port = 443;  Expected = 'Deny';  Desc = 'Rogue → App (HTTPS) [BLOCKED]' }
    @{ From = 'rogue'; To = 'db';    Port = 1433; Expected = 'Deny';  Desc = 'Rogue → DB (SQL) [BLOCKED]' }
    @{ From = 'db';    To = 'web';   Port = 443;  Expected = 'Deny';  Desc = 'DB → Web (HTTPS) [BLOCKED]' }
    @{ From = 'db';    To = 'app';   Port = 443;  Expected = 'Deny';  Desc = 'DB → App (HTTPS) [BLOCKED]' }
)

Write-Host "`n--- Running Network Watcher IP Flow Verify ---`n" -ForegroundColor Yellow

$passed = 0
$failed = 0

foreach ($test in $tests) {
    $fromVm = "$NamePrefix-vm-$($test.From)"
    $srcIp = $ips[$test.From]
    $dstIp = $ips[$test.To]

    try {
        $result = Test-AzNetworkWatcherIPFlow `
            -ResourceGroupName $ResourceGroup `
            -TargetVirtualMachineId (Get-AzVM -ResourceGroupName $ResourceGroup -Name $fromVm).Id `
            -Direction 'Outbound' `
            -Protocol 'TCP' `
            -LocalIPAddress $srcIp `
            -LocalPort '50000' `
            -RemoteIPAddress $dstIp `
            -RemotePort $test.Port

        $actual = $result.Access
        $match = $actual -eq $test.Expected

        if ($match) {
            Write-Host "  ✅ PASS: $($test.Desc) — $actual" -ForegroundColor Green
            $passed++
        } else {
            Write-Host "  ❌ FAIL: $($test.Desc) — Expected $($test.Expected), Got $actual" -ForegroundColor Red
            $failed++
        }
    }
    catch {
        Write-Host "  ⚠️  ERROR: $($test.Desc) — $($_.Exception.Message)" -ForegroundColor Yellow
        $failed++
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Results: $passed passed, $failed failed" -ForegroundColor $(if ($failed -eq 0) { 'Green' } else { 'Red' })
Write-Host "========================================`n" -ForegroundColor Cyan
