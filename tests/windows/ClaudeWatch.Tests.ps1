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
$networkState = Get-NetworkState -ObservedAt 100 -Generation 7 -CommandAvailable { param($Name) $false } -CimAdapterProvider { @() } -NetAdapterProvider { [pscustomobject]$Fixtures.VpnAdapter } -NetIPInterfaceProvider { $Fixtures.NetIPInterfaces | ForEach-Object { [pscustomobject]$_ } } -NetIPAddressProvider { $Fixtures.NetIPAddresses | ForEach-Object { [pscustomobject]$_ } } -NetRouteProvider { $Fixtures.NetRoutes | ForEach-Object { [pscustomobject]$_ } } -DnsServerAddressProvider { $Fixtures.DnsServerAddresses | ForEach-Object { [pscustomobject]$_ } }
Assert-Equal 'NOT_IMPLEMENTED' $networkState.Internet.Status 'internet probe is explicitly deferred'
Assert-Equal 'UNAVAILABLE' $networkState.Protection.Status 'network enforcement availability is explicit'
Assert-Equal 'CANDIDATE' $networkState.DnsConfiguration.Status 'DNS configuration is distinct from flow evidence'
Assert-Equal 3 $networkState.DnsConfigurationSummary.ResolverCount 'DNS configuration retains resolver count only'
Assert-Equal 'UNAVAILABLE' $networkState.DnsLeak.Status 'DNS leak verification is unavailable without flow observer'
Assert-Equal 'UNAVAILABLE' $networkState.Traffic.Status 'application path verification is unavailable without flow observer'

# Phase 08 stays pure in Windows fixtures: no HTTP, DNS, firewall, or process
# side effect is needed to validate public-IP state and its enforcement gate.
Assert-True (Test-PublicIpAddress -Family ipv4 -Address '8.8.8.8') 'public IPv4 accepted'
Assert-True (Test-PublicIpAddress -Family ipv6 -Address '2606:4700:4700::1111') 'public IPv6 accepted'
Assert-True (-not (Test-PublicIpAddress -Family ipv4 -Address '10.0.0.1')) 'private IPv4 rejected'
Assert-True (-not (Test-PublicIpAddress -Family ipv6 -Address '::1')) 'IPv6 loopback rejected'
Assert-Equal '8.8.8.8' (ConvertTo-PublicIpResponse -Family ipv4 -Response "8.8.8.8`r") 'CRLF text response normalized'
Assert-True ($null -eq (ConvertTo-PublicIpResponse -Family ipv4 -Response ('x' * 129))) 'oversized public-IP response rejected'
Assert-True (Test-PublicIpEndpointList 'https://api.ipify.org,https://example.com/ip') 'safe HTTPS endpoints accepted'
Assert-True (-not (Test-PublicIpEndpointList 'http://127.0.0.1')) 'unsafe endpoint rejected'
Assert-True (-not (Test-PublicIpEndpointList 'https://127.0.0.1')) 'IP-literal endpoint rejected'
$publicIpv4 = New-PublicIpObservation -Family ipv4 -Status DISABLED -Current '' -Previous '' -ObservedAt 0 -ValidFor 0 -Source phase-08 -Generation 0 -ReasonCode monitoring-disabled
$publicIpv4 = Update-PublicIpObservationSuccess $publicIpv4 '8.8.8.8' ipify 100 50 7
Assert-Equal 'BASELINE' $publicIpv4.Status 'first public IPv4 is baseline'
$publicIpv4 = Update-PublicIpObservationSuccess $publicIpv4 '8.8.8.8' ipify 120 50 7
Assert-Equal 'CURRENT' $publicIpv4.Status 'unchanged public IPv4 deduplicated'
$publicIpv4 = Update-PublicIpObservationSuccess $publicIpv4 '1.1.1.1' ipify 140 50 7
Assert-Equal 'CHANGED' $publicIpv4.Status 'public IPv4 change detected'
Assert-Equal '8.8.8.8' $publicIpv4.Previous 'previous public IPv4 retained'
$publicIpv4 = Update-PublicIpObservationCandidates $publicIpv4 @([pscustomobject]@{ Source = 'ipify'; Address = '1.1.1.1' }, [pscustomobject]@{ Source = 'other'; Address = '8.8.8.8' }) phase-08 160 50 7
Assert-Equal 'INCONSISTENT' $publicIpv4.Status 'endpoint disagreement is not a change'
Assert-Equal 'STALE' (Get-PublicIpObservationStatus $publicIpv4 211 7) 'stale public IP cache is labelled'
$enforcedProtection = New-NetworkObservation -Kind protection -Status ENFORCED -Source fixture -ReasonCode adapter-verified -ObservedAt 100 -ValidFor 50 -Generation 7
Assert-True (-not (Test-PublicIpProbeAllowed $routeEvidence.Vpn $routeEvidence.Routing $networkState.Protection 120 7)) 'unavailable enforcement blocks public-IP probes'
Assert-True (Test-PublicIpProbeAllowed $routeEvidence.Vpn $routeEvidence.Routing $enforcedProtection 120 7) 'verified routing and enforcement permit public-IP probe dispatch'

# Phase 11 remains pure in fixtures. No Test-Connection, DNS, or network
# worker is invoked while enforcement is unavailable.
$qualityMetrics = Get-QualitySampleMetrics 'reply:10,reply:30,timeout,reply:20,error,cancelled'
Assert-Equal 4 $qualityMetrics.Sent 'quality counts transmitted probes only'
Assert-Equal 3 $qualityMetrics.Replies 'quality counts ICMP replies separately'
Assert-Equal 1 $qualityMetrics.Timeouts 'quality counts ICMP timeouts separately'
Assert-Equal 1 $qualityMetrics.Errors 'quality retains local execution errors separately'
Assert-Equal 1 $qualityMetrics.Cancelled 'quality retains cancelled samples separately'
Assert-Equal 20 ([int]$qualityMetrics.MedianRttMilliseconds) 'quality median uses successful RTT values'
Assert-Equal 20 ([int]$qualityMetrics.JitterMilliseconds) 'quality jitter excludes a reply after a timeout gap'
Assert-Equal 25 ([int]$qualityMetrics.LossPercent) 'quality loss excludes errors and cancellation'
$fractionalQualityMetrics = Get-QualitySampleMetrics 'reply:0.5,reply:1.5'
Assert-Equal 1 ([int]$fractionalQualityMetrics.MedianRttMilliseconds) 'fractional RTT median is retained'
Assert-Equal 1 $fractionalQualityMetrics.JitterMilliseconds 'fractional RTT jitter is retained'
$totalLossMetrics = Get-QualitySampleMetrics 'timeout,timeout,timeout'
Assert-Equal 100 ([int]$totalLossMetrics.LossPercent) 'total ICMP loss remains explicit'
Assert-Equal 'UNKNOWN' (Get-QualityClassification $totalLossMetrics 3) 'total loss lacks successful RTT evidence'
Assert-Equal 'GOOD' (Get-QualityClassification (Get-QualitySampleMetrics 'reply:80,reply:100,reply:90,reply:110') 3) 'quality threshold classification is deterministic'
$qualityHold = Get-QualityHysteresisNext GOOD GOOD 0 POOR
Assert-Equal 'GOOD' $qualityHold.Displayed 'first adverse quality window is held by hysteresis'
Assert-Equal 'POOR' $qualityHold.Pending 'hysteresis records pending class'
Assert-Equal 'POOR' (Get-QualityHysteresisNext GOOD POOR 1 POOR).Displayed 'second adverse quality window changes class'
Assert-Equal 'UNKNOWN' (Get-QualityHysteresisNext GOOD GOOD 0 UNKNOWN).Displayed 'insufficient evidence is never reported as healthy'
Assert-True (-not (Test-QualityDestination ipv4 '10.0.0.1')) 'private quality destination rejected'
$qualityObservation = New-QualityObservation -Family ipv4 -Destination 1.1.1.1 -Status UNAVAILABLE -Classification UNKNOWN -Stability UNKNOWN -Sent 0 -Replies 0 -Timeouts 0 -Errors 0 -Cancelled 0 -MedianRttMilliseconds $null -JitterMilliseconds $null -LossPercent $null -LastSuccessAt 0 -ObservedAt 120 -ValidFor 50 -Generation 7 -ReasonCode enforcement-or-route-unverified
Assert-Equal 'UNAVAILABLE' $qualityObservation.Status 'quality reports unavailable rather than dispatching through route-only evidence'
Assert-Equal 'STALE' (Get-QualityObservationStatus $qualityObservation 171 7) 'expired quality observation is stale'

# Phase 09 fixtures prove classification only. They do not resolve names,
# inspect traffic, change networking, or invoke a local capture.
$dnsSummary = Get-DnsConfigurationSummary -DnsServerAddressProvider { $Fixtures.DnsServerAddresses | ForEach-Object { [pscustomobject]$_ } }
Assert-Equal 3 $dnsSummary.ResolverCount 'DNS summary counts configured resolvers without exposing addresses'
Assert-Equal 2 $dnsSummary.Ipv4Count 'DNS summary retains IPv4 family count'
Assert-Equal 1 $dnsSummary.Ipv6Count 'DNS summary retains IPv6 family count'
Assert-Equal 'ERROR' (Get-DnsLeakObservationFromEvidence -Evidence unauthorized -ObservedAt 100 -Generation 7).Status 'unauthorized DNS flow is a confirmed violation'
Assert-Equal 'VERIFIED' (Get-DnsLeakObservationFromEvidence -Evidence approved-split -ObservedAt 100 -Generation 7).Status 'approved split-DNS exception is not a leak'
Assert-Equal 'UNAVAILABLE' (Get-DnsLeakObservationFromEvidence -Evidence unavailable -ObservedAt 100 -Generation 7).Status 'missing DNS-flow visibility is never clean'
Assert-Equal 'ERROR' (Get-TrafficPathObservationFromEvidence -Evidence unauthorized -ObservedAt 100 -Generation 7).Status 'unauthorized app egress is a confirmed violation'
Assert-Equal 'UNKNOWN' (Get-TrafficPathObservationFromEvidence -Evidence delegated -ObservedAt 100 -Generation 7).Status 'delegated app traffic remains unknown'
Assert-Equal 'UNAVAILABLE' (Get-TrafficPathObservationFromEvidence -Evidence unavailable -ObservedAt 100 -Generation 7).Status 'missing app-flow visibility is never clean'

$schedule = New-NetworkDiagnosticSchedule
Assert-True (Start-NetworkDiagnosticSchedule -Schedule $schedule -Now 100 -Generation 7 -Interval 50) 'diagnostic schedule starts'
Assert-True (-not (Start-NetworkDiagnosticSchedule -Schedule $schedule -Now 101 -Generation 7 -Interval 50)) 'single-flight rejects duplicate schedule'
Assert-True (-not (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 151 -Generation 7 -Timeout 50)) 'late diagnostic completion rejected'
Assert-True (-not (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 120 -Generation 8 -Timeout 50)) 'obsolete diagnostic completion rejected'
Assert-True (Complete-NetworkDiagnosticSchedule -Schedule $schedule -Now 120 -Generation 7 -Timeout 50) 'current diagnostic completion accepted'
Stop-NetworkDiagnosticSchedule -Schedule $schedule
Assert-Equal 'Idle' $schedule.State 'diagnostic cancellation cleanup'

# Phase 10 fixtures are pure lifecycle transitions. They do not register a
# real event handler, suspend Windows, alter a route, or start a worker.
$lifecycle = New-NetworkLifecycleState
Assert-Equal 0 $lifecycle.Generation 'lifecycle starts at generation zero'
$lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason network-event -Now 100 -DebounceMilliseconds 250
Assert-Equal 1 $lifecycle.Generation 'network event advances generation'
Assert-True $lifecycle.PendingRevalidation 'network event requires revalidation'
$lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason network-event -Now 200 -DebounceMilliseconds 250
Assert-Equal 1 $lifecycle.Generation 'duplicate event storm is coalesced'
$lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason resume-detected -Now 200 -DebounceMilliseconds 250
Assert-Equal 2 $lifecycle.Generation 'resume advances generation despite debounce'
$lifecycle = Complete-NetworkLifecycleRevalidation -State $lifecycle
Assert-True (-not $lifecycle.PendingRevalidation) 'lifecycle revalidation completion is explicit'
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
