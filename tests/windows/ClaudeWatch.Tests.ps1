#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$TestRoot = Split-Path -Parent $PSScriptRoot
$RepositoryRoot = Split-Path -Parent $TestRoot
. (Join-Path $RepositoryRoot 'claude-watch.ps1')
$Fixtures = Import-PowerShellDataFile (Join-Path $TestRoot 'fixtures/windows/fixtures.psd1')
$Failures = 0

function Assert-True {
    param([bool]$Condition, [string]$Label)
    if (-not $Condition) {
        Write-Host "FAIL: $Label" -ForegroundColor Red
        $script:Failures++
    }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Label)
    if ($Expected -ne $Actual) {
        Write-Host "FAIL: $Label (expected '$Expected', got '$Actual')" -ForegroundColor Red
        $script:Failures++
    }
}

Assert-True (Test-ClaudeProcessName -Name 'Claude.exe') 'Claude process name'
Assert-True (-not (Test-ClaudeProcessName -Name 'Claude Helper.exe')) 'unsupported helper process name'
Assert-True (-not (Test-ClaudeProcessName -Name 'node.exe')) 'unrelated process name'
Assert-True (-not (Test-ClaudeProcessName -Name 'node.exe C:\tools\claude-helper.js')) 'command-line text is not a process name'

$approvedInstallLocations = @(Get-ClaudeDesktopInstallLocations -PackageProvider { [pscustomobject]$Fixtures.ClaudePackage })
Assert-Equal 1 $approvedInstallLocations.Count 'approved AppX package fixture'
$selected = @(Select-ClaudeProcesses -Processes $Fixtures.CimProcesses -ApprovedInstallLocations $approvedInstallLocations -CurrentProcessId 101)
Assert-Equal 1 $selected.Count 'current process exclusion and verified fixture selection'
Assert-Equal 102 $selected[0].ProcessId 'verified desktop selected'
Assert-True (-not (Test-ClaudeProcess -Process ([pscustomobject]$Fixtures.CimProcesses[2]) -ApprovedInstallLocations $approvedInstallLocations)) 'helper process rejected'
Assert-True (-not (Test-ClaudeProcess -Process ([pscustomobject]$Fixtures.CimProcesses[4]) -ApprovedInstallLocations $approvedInstallLocations)) 'ambiguous executable path rejected'

$fallback = @(Get-ClaudeProcesses -CimProvider { throw 'CIM unavailable' } -ProcessProvider {
    @(
        [pscustomobject]@{ Id = 201; ProcessName = 'Claude'; Path = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude.exe'; StartTime = [datetime]'2026-12-03T16:00:00Z' },
        [pscustomobject]@{ Id = 202; ProcessName = 'notepad' }
    )
} -PackageProvider { [pscustomobject]$Fixtures.ClaudePackage } -CurrentProcessId 999)
Assert-Equal 1 $fallback.Count 'CIM failure falls back to process provider'
Assert-Equal 201 $fallback[0].ProcessId 'fallback process value'

$unavailable = @(Get-ClaudeProcesses -CimProvider { throw 'CIM unavailable' } -ProcessProvider { throw 'process provider unavailable' } -PackageProvider { throw 'package metadata unavailable' })
Assert-Equal 0 $unavailable.Count 'unavailable process providers are empty'

$vpnObservation = Get-LegacyVpnObservation -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $Name -eq 'Get-VpnConnection' } -VpnConnectionProvider {
    param($AllUser)
    $Fixtures.VpnConnections
} -NetAdapterProvider { throw 'not called' } -CimAdapterProvider { throw 'not called' }
Assert-Equal 'CANDIDATE' $vpnObservation.Status 'VPN connection fixture is a candidate'
Assert-Equal 'Get-VpnConnection' $vpnObservation.Source 'VPN candidate source'
Assert-Equal 'StopProcess' (Get-NetworkPolicyDecision -VpnObservation $vpnObservation -Now 120 -Generation 7).Action 'candidate policy is fail-closed'
Assert-Equal 'STALE' (Get-NetworkObservationStatus -Observation $vpnObservation -Now 151 -Generation 7) 'expired observation is stale'
Assert-Equal 'StopProcess' (Get-NetworkPolicyDecision -VpnObservation $vpnObservation -Now 120 -Generation 8).Action 'obsolete generation is fail-closed'

$adapterObservation = Get-LegacyVpnObservation -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $Name -eq 'Get-NetAdapter' } -VpnConnectionProvider { throw 'not called' } -NetAdapterProvider {
    [pscustomobject]$Fixtures.VpnAdapter
} -CimAdapterProvider { throw 'not called' }
Assert-Equal 'CANDIDATE' $adapterObservation.Status 'adapter fallback fixture is a candidate'
Assert-Equal 'Get-NetAdapter' $adapterObservation.Source 'adapter candidate source'

$noVpn = Get-LegacyVpnObservation -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $true } -VpnConnectionProvider { throw 'VPN command unavailable' } -NetAdapterProvider { throw 'adapter command unavailable' } -CimAdapterProvider { throw 'CIM unavailable' }
Assert-Equal 'ERROR' $noVpn.Status 'unavailable VPN commands are errors'
Assert-Equal 'StopProcess' (Get-NetworkPolicyDecision -VpnObservation $noVpn -Now 120 -Generation 7).Action 'legacy command failure is fail-closed'
$malformedVpn = Get-LegacyVpnObservation -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $Name -eq 'Get-VpnConnection' } -VpnConnectionProvider { [pscustomobject]@{ ConnectionStatus = 'Connected' } } -NetAdapterProvider { throw 'not called' } -CimAdapterProvider { throw 'not called' }
Assert-Equal 'ERROR' $malformedVpn.Status 'malformed VPN output is an error'

$routeEvidence = Get-RouteVerifiedVpnObservation -ObservedAt 100 -Generation 7 -VpnConnectionProvider { param($AllUser) $Fixtures.VpnConnections } -NetAdapterProvider { [pscustomobject]$Fixtures.VpnAdapter } -NetIPInterfaceProvider { $Fixtures.NetIPInterfaces | ForEach-Object { [pscustomobject]$_ } } -NetIPAddressProvider { $Fixtures.NetIPAddresses | ForEach-Object { [pscustomobject]$_ } } -NetRouteProvider { $Fixtures.NetRoutes | ForEach-Object { [pscustomobject]$_ } }
Assert-Equal 'VERIFIED' $routeEvidence.Vpn.Status 'route-correlated VPN evidence is verified'
Assert-Equal 'VERIFIED' $routeEvidence.Routing.Status 'route evidence is reported separately'
Assert-Equal 'AllowProcess' (Get-NetworkPolicyDecision -VpnObservation $routeEvidence.Vpn -Now 120 -Generation 7).Action 'verified policy allows existing process behavior'
$incompleteRouteEvidence = Get-RouteVerifiedVpnObservation -ObservedAt 100 -Generation 7 -VpnConnectionProvider { param($AllUser) $Fixtures.VpnConnections } -NetAdapterProvider { [pscustomobject]$Fixtures.VpnAdapter } -NetIPInterfaceProvider { $Fixtures.NetIPInterfaces | ForEach-Object { [pscustomobject]$_ } } -NetIPAddressProvider { $Fixtures.NetIPAddresses | ForEach-Object { [pscustomobject]$_ } } -NetRouteProvider { @($Fixtures.NetRoutes | Where-Object { $_.AddressFamily -ne 'IPv6' } | ForEach-Object { [pscustomobject]$_ }) }
Assert-Equal 'CANDIDATE' $incompleteRouteEvidence.Vpn.Status 'missing IPv6 coverage is not verified'
$networkState = Get-NetworkState -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $false } -CimAdapterProvider { @() } -NetAdapterProvider { [pscustomobject]$Fixtures.VpnAdapter } -NetIPInterfaceProvider { $Fixtures.NetIPInterfaces | ForEach-Object { [pscustomobject]$_ } } -NetIPAddressProvider { $Fixtures.NetIPAddresses | ForEach-Object { [pscustomobject]$_ } } -NetRouteProvider { $Fixtures.NetRoutes | ForEach-Object { [pscustomobject]$_ } }
Assert-Equal 'NOT_IMPLEMENTED' $networkState.Internet.Status 'internet probe is explicitly deferred'
Assert-Equal 'UNAVAILABLE' $networkState.Protection.Status 'network enforcement availability is explicit'

Assert-True (Test-PublicIpAddress -Family ipv4 -Address '8.8.8.8') 'public IPv4 accepted'
Assert-True (Test-PublicIpAddress -Family ipv6 -Address '2606:4700:4700::1111') 'public IPv6 accepted'
Assert-True (-not (Test-PublicIpAddress -Family ipv4 -Address '10.0.0.1')) 'private IPv4 rejected'
Assert-True (-not (Test-PublicIpEndpointList 'https://127.0.0.1')) 'unsafe endpoint rejected'
$publicIpv4 = New-PublicIpObservation ipv4 DISABLED '' '' 0 0 phase-08 0 monitoring-disabled
$publicIpv4 = Update-PublicIpObservationSuccess $publicIpv4 '8.8.8.8' ipify 100 50 7
Assert-Equal 'BASELINE' $publicIpv4.Status 'first public IPv4 is baseline'
$enforcedProtection = New-NetworkObservation -Kind protection -Status ENFORCED -Source fixture -ReasonCode adapter-verified -ObservedAt 100 -ValidFor 50 -Generation 7
Assert-True (-not (Test-PublicIpProbeAllowed $routeEvidence.Vpn $routeEvidence.Routing $networkState.Protection 120 7)) 'unavailable enforcement blocks public-IP probes'
Assert-True (Test-PublicIpProbeAllowed $routeEvidence.Vpn $routeEvidence.Routing $enforcedProtection 120 7) 'verified routing and enforcement permit public-IP probes'

$schedule = New-NetworkDiagnosticSchedule
Assert-True (Start-NetworkDiagnosticSchedule -Schedule $schedule -Now 100 -Generation 7 -Interval 50) 'diagnostic schedule starts'
Assert-True (-not (Start-NetworkDiagnosticSchedule -Schedule $schedule -Now 101 -Generation 7 -Interval 50)) 'single-flight rejects duplicate schedule'
Assert-True (-not (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 151 -Generation 7 -Timeout 50)) 'late diagnostic completion rejected'
Assert-True (-not (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 120 -Generation 8 -Timeout 50)) 'obsolete diagnostic completion rejected'
Assert-True (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 120 -Generation 7 -Timeout 50) 'current diagnostic completion accepted'
Stop-NetworkDiagnosticSchedule -Schedule $schedule
Assert-Equal 'Idle' $schedule.State 'diagnostic cancellation cleanup'
Assert-True (Test-VpnAdapter ([pscustomobject]$Fixtures.VpnAdapter)) 'VPN adapter matching'
Assert-True (-not (Test-VpnAdapter ([pscustomobject]$Fixtures.EthernetAdapter))) 'Ethernet adapter rejection'

Assert-Equal 'Eastern Standard Time' (Get-TargetTimeZone $true $false $false) 'connected time-zone target'
Assert-Equal 'Iran Standard Time' (Get-TargetTimeZone $false $false $true) 'disconnected time-zone target'
Assert-Equal 'Prompt' (Get-TimeZoneMismatchAction $false) 'unauthorized time-zone action'
Assert-Equal 'Change' (Get-TimeZoneMismatchAction $true) 'authorized time-zone action'

$stopped = New-Object System.Collections.ArrayList
$sleepCalls = 0
$terminationState = 'running'
$terminationProcess = [pscustomobject]@{
    ProcessId = 401
    Name = 'Claude.exe'
    ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude.exe'
    CreationDate = '20261203160000.000000+000'
}
$terminationResult = Stop-ClaudeProcesses -ProcessProvider {
    if ($script:terminationState -eq 'gone') { return @() }
    return @($terminationProcess)
} -GracefulStopProvider {
    param($Process)
    [void]$stopped.Add("graceful:$($Process.ProcessId)")
    return $true
} -ForcedStopProvider {
    param($Process)
    [void]$stopped.Add("force:$($Process.ProcessId)")
    $script:terminationState = 'gone'
    return $true
} -SleepProvider {
    $script:sleepCalls++
}
Assert-Equal 'graceful:401,force:401' ($stopped -join ',') 'mock graceful and forced termination dispatch'
Assert-Equal 2 $sleepCalls 'mock termination grace delays'
Assert-Equal 1 $terminationResult.Stopped 'mock termination verified stopped result'
Assert-Equal 0 $terminationResult.Remaining 'mock termination no remaining target'

if ($Failures -gt 0) {
    exit 1
}

Write-Host 'Claude Watch Windows fixture tests passed.' -ForegroundColor Green
