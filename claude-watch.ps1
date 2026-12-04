#Requires -Version 5.1

[CmdletBinding()]
param(
    [switch]$SelfTest,
    [switch]$NoTimeZone
)

function Get-ClaudeWatchPositiveIntegerSetting {
    param([string]$Name, [int]$DefaultValue)

    $value = [Environment]::GetEnvironmentVariable($Name)
    if ([string]::IsNullOrWhiteSpace($value)) { return $DefaultValue }
    $parsed = 0
    if (-not [int]::TryParse($value, [ref]$parsed) -or $parsed -le 0) {
        throw "$Name must be a positive integer."
    }
    return $parsed
}

function Get-ClaudeWatchNonNegativeIntegerSetting {
    param([string]$Name, [int]$DefaultValue)

    $value = [Environment]::GetEnvironmentVariable($Name)
    if ([string]::IsNullOrWhiteSpace($value)) { return $DefaultValue }
    $parsed = 0
    if (-not [int]::TryParse($value, [ref]$parsed) -or $parsed -lt 0) {
        throw "$Name must be a non-negative integer."
    }
    return $parsed
}

function Test-PublicIpEndpointList {
    param([string]$Endpoints)

    if ([string]::IsNullOrWhiteSpace($Endpoints)) { return $false }
    $items = @($Endpoints -split ',')
    if ($items.Count -gt 3) { return $false }
    foreach ($endpoint in $items) {
        if ($endpoint -notmatch '^https://[A-Za-z0-9][A-Za-z0-9.-]*(/[A-Za-z0-9._~?=%/-]*)?$') { return $false }
        $endpointHost = (($endpoint -replace '^https://', '') -split '/')[0]
        if ($endpointHost -eq 'localhost' -or $endpointHost -like '*.local' -or $endpointHost -like '.*' -or $endpointHost -like '*.' -or $endpointHost -like '*..*' -or $endpointHost -notmatch '[A-Za-z]') { return $false }
    }
    return $true
}

$RefreshSeconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_REFRESH_SECONDS' -DefaultValue 2
$NetworkObservationFreshMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_OBSERVATION_FRESH_MS' -DefaultValue 5000
$NetworkDiagnosticIntervalMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_DIAGNOSTIC_INTERVAL_MS' -DefaultValue 30000
$NetworkDiagnosticTimeoutMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_DIAGNOSTIC_TIMEOUT_MS' -DefaultValue 2000
$NetworkReconciliationMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_NETWORK_RECONCILIATION_MS' -DefaultValue 5000
$NetworkEventDebounceMilliseconds = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS' -DefaultValue 250
$PublicIpIntervalMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS' -DefaultValue 300000
$PublicIpTimeoutMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_PUBLIC_IP_TIMEOUT_MS' -DefaultValue 3000
$PublicIpRetryLimit = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_PUBLIC_IP_RETRY_LIMIT' -DefaultValue 1
$PublicIpMonitoring = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_PUBLIC_IP_MONITORING')
$PublicIpv4Endpoints = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_PUBLIC_IPV4_ENDPOINTS')
$PublicIpv6Endpoints = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_PUBLIC_IPV6_ENDPOINTS')
$QualityMonitoring = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_QUALITY_MONITORING')
$QualityIpv4Destination = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_QUALITY_IPV4_DESTINATION')
$QualityIpv6Destination = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_QUALITY_IPV6_DESTINATION')
$QualityIntervalMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_INTERVAL_MS' -DefaultValue 30000
$QualityTimeoutMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_TIMEOUT_MS' -DefaultValue 5000
$QualityProbeTimeoutMilliseconds = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_PROBE_TIMEOUT_MS' -DefaultValue 1000
$QualitySampleCount = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_SAMPLE_COUNT' -DefaultValue 4
$QualityMinimumSamples = Get-ClaudeWatchPositiveIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_MINIMUM_SAMPLES' -DefaultValue 3
$QualityGoodRttMilliseconds = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_GOOD_RTT_MS' -DefaultValue 100
$QualityGoodJitterMilliseconds = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_GOOD_JITTER_MS' -DefaultValue 40
$QualityGoodLossPercent = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_GOOD_LOSS_PERCENT' -DefaultValue 5
$QualityFairRttMilliseconds = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_FAIR_RTT_MS' -DefaultValue 200
$QualityFairJitterMilliseconds = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_FAIR_JITTER_MS' -DefaultValue 80
$QualityFairLossPercent = Get-ClaudeWatchNonNegativeIntegerSetting -Name 'CLAUDE_WATCH_QUALITY_FAIR_LOSS_PERCENT' -DefaultValue 20
if ([string]::IsNullOrWhiteSpace($PublicIpMonitoring)) { $PublicIpMonitoring = 'disabled' }
if ([string]::IsNullOrWhiteSpace($PublicIpv4Endpoints)) { $PublicIpv4Endpoints = 'https://api.ipify.org' }
if ([string]::IsNullOrWhiteSpace($PublicIpv6Endpoints)) { $PublicIpv6Endpoints = 'https://api6.ipify.org' }
if ([string]::IsNullOrWhiteSpace($QualityMonitoring)) { $QualityMonitoring = 'disabled' }
if ([string]::IsNullOrWhiteSpace($QualityIpv4Destination)) { $QualityIpv4Destination = '1.1.1.1' }
if ([string]::IsNullOrWhiteSpace($QualityIpv6Destination)) { $QualityIpv6Destination = '2606:4700:4700::1111' }
if ($PublicIpMonitoring -notin @('disabled', 'enabled')) { throw 'CLAUDE_WATCH_PUBLIC_IP_MONITORING must be disabled or enabled.' }
if ($PublicIpIntervalMilliseconds -lt 30000 -or $PublicIpTimeoutMilliseconds -gt $PublicIpIntervalMilliseconds -or $PublicIpRetryLimit -gt 3) { throw 'Public IP timing configuration is out of bounds.' }
if (-not (Test-PublicIpEndpointList $PublicIpv4Endpoints) -or -not (Test-PublicIpEndpointList $PublicIpv6Endpoints)) { throw 'Public IP endpoints must be up to three safe HTTPS host URLs.' }
if ($QualityMonitoring -notin @('disabled', 'enabled')) { throw 'CLAUDE_WATCH_QUALITY_MONITORING must be disabled or enabled.' }
if ($QualityIntervalMilliseconds -lt 30000 -or $QualityTimeoutMilliseconds -gt $QualityIntervalMilliseconds -or $QualityProbeTimeoutMilliseconds -gt $QualityTimeoutMilliseconds -or $QualitySampleCount -lt 3 -or $QualitySampleCount -gt 10 -or $QualityMinimumSamples -lt 3 -or $QualityMinimumSamples -gt $QualitySampleCount -or $QualityGoodRttMilliseconds -gt $QualityFairRttMilliseconds -or $QualityGoodJitterMilliseconds -gt $QualityFairJitterMilliseconds -or $QualityGoodLossPercent -gt $QualityFairLossPercent) { throw 'Connection quality timing, sample, or threshold configuration is out of bounds.' }
$RequiredTimeZone = 'Eastern Standard Time'
$HomeTimeZone = 'Iran Standard Time'
$VpnAdapterPattern = '(?i)(vpn|wireguard|wintun|openvpn|tailscale|nordlynx|proton|mullvad|anyconnect|globalprotect|fortinet|tap[-_ ]|tun[-_ ])'
$VpnInterfaceIndexSetting = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_VPN_INTERFACE_INDEX')
$Ipv6Policy = [Environment]::GetEnvironmentVariable('CLAUDE_WATCH_IPV6_POLICY')
$script:ConfiguredVpnInterfaceIndex = $null
if ([string]::IsNullOrWhiteSpace($Ipv6Policy)) { $Ipv6Policy = 'required' }
if ($Ipv6Policy -notin @('required', 'disabled')) { throw 'CLAUDE_WATCH_IPV6_POLICY must be required or disabled.' }
if (-not [string]::IsNullOrWhiteSpace($VpnInterfaceIndexSetting)) {
    $script:ConfiguredVpnInterfaceIndex = 0
    if (-not [int]::TryParse($VpnInterfaceIndexSetting, [ref]$script:ConfiguredVpnInterfaceIndex) -or $script:ConfiguredVpnInterfaceIndex -le 0) {
        throw 'CLAUDE_WATCH_VPN_INTERFACE_INDEX must be a positive interface index.'
    }
}
$ClaudeDesktopPackageFamilyName = 'Claude_pzs8sxrjxfjjc'
$ClaudeDesktopExecutableName = 'Claude.exe'
$ClaudeTerminationMaxTargets = 16
$script:ClaudeWatchNetworkClock = New-Object System.Diagnostics.Stopwatch
$script:ClaudeWatchNetworkClock.Start()

if ($RefreshSeconds -le 0 -or $NetworkObservationFreshMilliseconds -le 0 -or
    $NetworkDiagnosticIntervalMilliseconds -le 0 -or $NetworkDiagnosticTimeoutMilliseconds -le 0) {
    throw 'Claude Watch timing configuration values must be positive.'
}
if ($NetworkReconciliationMilliseconds -lt 1000 -or $NetworkReconciliationMilliseconds -gt 300000 -or
    $NetworkEventDebounceMilliseconds -gt $NetworkReconciliationMilliseconds -or
    ($RefreshSeconds * 1000) -gt $NetworkReconciliationMilliseconds) {
    throw 'Claude Watch lifecycle timing configuration is out of bounds.'
}

function Get-ClaudeDesktopInstallLocations {
    param(
        [scriptblock]$PackageProvider = { Get-AppxPackage -Name Claude -ErrorAction Stop }
    )

    try {
        return @(& $PackageProvider |
            Where-Object {
                $_.PackageFamilyName -eq $ClaudeDesktopPackageFamilyName -and
                -not [string]::IsNullOrWhiteSpace([string]$_.InstallLocation)
            } |
            ForEach-Object { ([string]$_.InstallLocation).TrimEnd('\\') } |
            Sort-Object -Unique)
    }
    catch {
        return @()
    }
}

function Test-ClaudeProcessName {
    param([AllowEmptyString()][string]$Name)

    # This phase deliberately supports only the AppX/MSIX desktop entry point.
    # Generic runtimes and Electron helpers are not safe Windows targets until
    # their executable/signing relationship is validated on a Windows host.
    return ([IO.Path]::GetFileNameWithoutExtension($Name) -ieq 'Claude')
}

function Test-ClaudeProcess {
    param(
        [Parameter(Mandatory = $true)]
        $Process,

        [string[]]$ApprovedInstallLocations,

        [int]$CurrentProcessId = $PID
    )

    if ([int]$Process.ProcessId -eq $CurrentProcessId) {
        return $false
    }

    if (-not (Test-ClaudeProcessName -Name ([string]$Process.Name))) {
        return $false
    }

    if ([string]::IsNullOrWhiteSpace([string]$Process.ExecutablePath) -or
        [string]::IsNullOrWhiteSpace([string]$Process.CreationDate)) {
        return $false
    }

    try {
        $actualPath = [IO.Path]::GetFullPath([string]$Process.ExecutablePath)
    }
    catch {
        return $false
    }

    foreach ($installLocation in @($ApprovedInstallLocations)) {
        try {
            $expectedPath = [IO.Path]::GetFullPath((Join-Path $installLocation $ClaudeDesktopExecutableName))
            if ([string]::Equals($actualPath, $expectedPath, [StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
        catch {}
    }

    return $false
}

function Select-ClaudeProcesses {
    param(
        [object[]]$Processes,
        [string[]]$ApprovedInstallLocations,
        [int]$CurrentProcessId = $PID
    )

    return @($Processes | Where-Object {
        Test-ClaudeProcess -Process $_ -ApprovedInstallLocations $ApprovedInstallLocations -CurrentProcessId $CurrentProcessId
    })
}

function Get-ClaudeProcesses {
    param(
        [scriptblock]$CimProvider = { Get-CimInstance -ClassName Win32_Process -ErrorAction Stop },
        [scriptblock]$ProcessProvider = { Get-Process -ErrorAction Stop },
        [scriptblock]$PackageProvider = { Get-AppxPackage -Name Claude -ErrorAction Stop },
        [int]$CurrentProcessId = $PID
    )

    $approvedInstallLocations = @(Get-ClaudeDesktopInstallLocations -PackageProvider $PackageProvider)
    if ($approvedInstallLocations.Count -eq 0) {
        return @()
    }

    try {
        return @(Select-ClaudeProcesses -Processes @(& $CimProvider) -ApprovedInstallLocations $approvedInstallLocations -CurrentProcessId $CurrentProcessId)
    }
    catch {
        try {
            $fallbackProcesses = @(& $ProcessProvider | ForEach-Object {
                $executablePath = $null
                $creationDate = $null
                try { $executablePath = $_.Path } catch {}
                try { $creationDate = $_.StartTime.ToUniversalTime().ToString('o') } catch {}
                [pscustomobject]@{
                    ProcessId  = $_.Id
                    Name       = $_.ProcessName
                    ExecutablePath = $executablePath
                    CreationDate = $creationDate
                }
            })
            return @(Select-ClaudeProcesses -Processes $fallbackProcesses -ApprovedInstallLocations $approvedInstallLocations -CurrentProcessId $CurrentProcessId)
        }
        catch {
            return @()
        }
    }
}

function Get-NetworkNowMilliseconds {
    return [int64]$script:ClaudeWatchNetworkClock.ElapsedMilliseconds
}

function New-NetworkObservation {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('vpn', 'internet', 'dns', 'routing', 'protection', 'quality', 'traffic')]
        [string]$Kind,

        [Parameter(Mandatory = $true)]
    [ValidateSet('UNKNOWN', 'CANDIDATE', 'VERIFIED', 'ABSENT', 'ERROR', 'STALE', 'NOT_IMPLEMENTED', 'UNAVAILABLE', 'ENFORCED')]
        [string]$Status,

        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[A-Za-z0-9_.:-]+$')]
        [string]$Source,

        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[A-Za-z0-9_.:-]+$')]
        [string]$ReasonCode,

        [Parameter(Mandatory = $true)]
        [int64]$ObservedAt,

        [Parameter(Mandatory = $true)]
        [int64]$ValidFor,

        [Parameter(Mandatory = $true)]
        [int64]$Generation
    )

    if ($ObservedAt -lt 0 -or $ValidFor -lt 0 -or $Generation -lt 0) {
        throw 'Network observation timing and generation values cannot be negative.'
    }

    return [pscustomobject]@{
        Kind = $Kind
        Status = $Status
        Source = $Source
        ReasonCode = $ReasonCode
        ObservedAt = $ObservedAt
        ValidFor = $ValidFor
        Generation = $Generation
    }
}

function Test-NetworkObservationFresh {
    param(
        [Parameter(Mandatory = $true)]$Observation,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation
    )

    if ($null -eq $Observation -or $Now -lt 0 -or $Generation -lt 0) { return $false }
    foreach ($property in @('Kind', 'Status', 'Source', 'ReasonCode', 'ObservedAt', 'ValidFor', 'Generation')) {
        if ($null -eq $Observation.PSObject.Properties[$property]) { return $false }
    }
    if ($Observation.ObservedAt -lt 0 -or $Observation.ValidFor -lt 0 -or $Observation.Generation -lt 0) { return $false }
    if ([int64]$Observation.Generation -ne $Generation) { return $false }
    if ($Now -lt [int64]$Observation.ObservedAt) { return $false }
    return (($Now - [int64]$Observation.ObservedAt) -le [int64]$Observation.ValidFor)
}

function Get-NetworkObservationStatus {
    param(
        [Parameter(Mandatory = $true)]$Observation,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation
    )

    if (-not (Test-NetworkObservationFresh -Observation $Observation -Now $Now -Generation $Generation)) {
        return 'STALE'
    }
    return [string]$Observation.Status
}

# Phase 09 retains counts only. Resolver addresses, search suffixes, and flow
# metadata are not rendered or persisted by the monitor. This is configuration
# evidence, not evidence that DNS traffic reached any resolver.
function Get-DnsConfigurationSummary {
    param(
        [scriptblock]$DnsServerAddressProvider = { Get-DnsClientServerAddress -ErrorAction Stop }
    )

    try {
        $entries = @(& $DnsServerAddressProvider)
    }
    catch {
        return [pscustomobject]@{ Available = $false; ResolverCount = 0; Ipv4Count = 0; Ipv6Count = 0; ScopedCount = 0; SearchCount = 'UNAVAILABLE'; LocalStubCount = 0 }
    }

    $resolverCount = 0
    $ipv4Count = 0
    $ipv6Count = 0
    $localStubCount = 0
    $interfaces = @()
    foreach ($entry in $entries) {
        if ($null -ne $entry.PSObject.Properties['InterfaceIndex'] -and $null -ne $entry.InterfaceIndex) { $interfaces += [string]$entry.InterfaceIndex }
        foreach ($address in @($entry.ServerAddresses)) {
            $parsed = $null
            if (-not [System.Net.IPAddress]::TryParse([string]$address, [ref]$parsed)) { continue }
            $resolverCount++
            if ($parsed.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
                $ipv4Count++
                if ($parsed.Equals([System.Net.IPAddress]::Loopback)) { $localStubCount++ }
            }
            elseif ($parsed.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) {
                $ipv6Count++
                if ($parsed.Equals([System.Net.IPAddress]::IPv6Loopback)) { $localStubCount++ }
            }
        }
    }
    # Get-DnsClientServerAddress has no authoritative search-suffix view. Do
    # not render an unsupported source as a zero-count result.
    return [pscustomobject]@{ Available = $true; ResolverCount = $resolverCount; Ipv4Count = $ipv4Count; Ipv6Count = $ipv6Count; ScopedCount = @($interfaces | Select-Object -Unique).Count; SearchCount = 'UNAVAILABLE'; LocalStubCount = $localStubCount }
}

function Get-DnsConfigurationObservation {
    param($Summary, [int64]$ObservedAt, [int64]$Generation)
    if ($null -eq $Summary -or -not $Summary.Available) {
        return New-NetworkObservation -Kind dns -Status ERROR -Source DnsClient -ReasonCode dns-configuration-unavailable -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
    }
    if ($Summary.ResolverCount -eq 0) {
        return New-NetworkObservation -Kind dns -Status ABSENT -Source DnsClient -ReasonCode no-configured-resolvers -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
    }
    return New-NetworkObservation -Kind dns -Status CANDIDATE -Source DnsClient -ReasonCode configured-resolvers-observed -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
}

# These pure classifiers are reserved for an authorized, documented flow
# observer. A resolver configuration, route table, public IP, or successful
# query cannot reach a clean DNS-leak or per-application-path verdict.
function Get-DnsLeakObservationFromEvidence {
    param([ValidateSet('unauthorized', 'approved', 'approved-split', 'unknown', 'unavailable')][string]$Evidence, [int64]$ObservedAt, [int64]$Generation)
    $classification = switch ($Evidence) {
        'unauthorized' { @('ERROR', 'confirmed-unauthorized-dns-flow') }
        'approved' { @('VERIFIED', 'no-unauthorized-dns-observed') }
        'approved-split' { @('VERIFIED', 'approved-split-dns-exception') }
        'unknown' { @('UNKNOWN', 'dns-flow-attribution-incomplete') }
        default { @('UNAVAILABLE', 'dns-flow-visibility-unavailable') }
    }
    return New-NetworkObservation -Kind dns -Status $classification[0] -Source phase-09 -ReasonCode $classification[1] -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
}

function Get-TrafficPathObservationFromEvidence {
    param([ValidateSet('unauthorized', 'tunnel', 'delegated', 'unknown', 'unavailable')][string]$Evidence, [int64]$ObservedAt, [int64]$Generation)
    $classification = switch ($Evidence) {
        'unauthorized' { @('ERROR', 'confirmed-unauthorized-application-egress') }
        'tunnel' { @('VERIFIED', 'app-flow-on-selected-tunnel') }
        'delegated' { @('UNKNOWN', 'application-flow-attribution-incomplete') }
        'unknown' { @('UNKNOWN', 'application-flow-attribution-incomplete') }
        default { @('UNAVAILABLE', 'application-flow-visibility-unavailable') }
    }
    return New-NetworkObservation -Kind traffic -Status $classification[0] -Source phase-09 -ReasonCode $classification[1] -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
}

# Public IP values are deliberately an in-memory, separate observation model.
# They never become VPN, routing, connectivity, or process-policy evidence.
function Test-PublicIpAddress {
    param(
        [ValidateSet('ipv4', 'ipv6')][string]$Family,
        [string]$Address
    )

    $parsed = $null
    if (-not [System.Net.IPAddress]::TryParse($Address, [ref]$parsed)) { return $false }
    $bytes = $parsed.GetAddressBytes()
    if ($Family -eq 'ipv4') {
        if ($parsed.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork -or $Address -notmatch '^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$') { return $false }
        if ($bytes[0] -eq 0 -or $bytes[0] -eq 10 -or $bytes[0] -eq 127 -or $bytes[0] -ge 224) { return $false }
        if (($bytes[0] -eq 100 -and $bytes[1] -ge 64 -and $bytes[1] -le 127) -or ($bytes[0] -eq 169 -and $bytes[1] -eq 254) -or ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) -or ($bytes[0] -eq 192 -and $bytes[1] -in @(0,168))) { return $false }
        if (($bytes[0] -eq 192 -and $bytes[1] -eq 31 -and $bytes[2] -eq 196) -or ($bytes[0] -eq 192 -and $bytes[1] -eq 52 -and $bytes[2] -eq 193) -or ($bytes[0] -eq 192 -and $bytes[1] -eq 88 -and $bytes[2] -eq 99) -or ($bytes[0] -eq 192 -and $bytes[1] -eq 175 -and $bytes[2] -eq 48) -or ($bytes[0] -eq 198 -and $bytes[1] -in @(18,19)) -or ($bytes[0] -eq 198 -and $bytes[1] -eq 51 -and $bytes[2] -eq 100) -or ($bytes[0] -eq 203 -and $bytes[1] -eq 0 -and $bytes[2] -eq 113)) { return $false }
        return $true
    }
    if ($parsed.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetworkV6 -or $Address.Contains('%') -or $parsed.IsIPv6LinkLocal -or $parsed.IsIPv6Multicast -or $parsed.IsIPv6SiteLocal -or $parsed.Equals([System.Net.IPAddress]::IPv6None) -or $parsed.Equals([System.Net.IPAddress]::IPv6Loopback)) { return $false }
    if (($bytes[0] -band 0xfe) -eq 0xfc -or ($bytes[0] -eq 0x20 -and $bytes[1] -eq 0x01 -and $bytes[2] -eq 0x0d -and $bytes[3] -eq 0xb8)) { return $false }
    return (($bytes[0] -band 0xe0) -eq 0x20)
}

function ConvertTo-PublicIpResponse {
    param([ValidateSet('ipv4', 'ipv6')][string]$Family, [AllowEmptyString()][string]$Response)
    if ($null -eq $Response -or $Response.Length -gt 128) { return $null }
    $address = $Response.TrimEnd("`r")
    if ([string]::IsNullOrWhiteSpace($address) -or $address -match '[\r\n\t ]') { return $null }
    if (-not (Test-PublicIpAddress -Family $Family -Address $address)) { return $null }
    return $address
}

function New-PublicIpObservation {
    param(
        [ValidateSet('ipv4', 'ipv6')][string]$Family,
        [ValidateSet('DISABLED', 'UNAVAILABLE', 'BASELINE', 'CURRENT', 'CHANGED', 'STALE', 'ERROR', 'INCONSISTENT')][string]$Status,
        [AllowEmptyString()][string]$Current,
        [AllowEmptyString()][string]$Previous,
        [int64]$ObservedAt,
        [int64]$ValidFor,
        [ValidatePattern('^[A-Za-z0-9_.:-]+$')][string]$Source,
        [int64]$Generation,
        [ValidatePattern('^[A-Za-z0-9_.:-]+$')][string]$ReasonCode
    )
    if ($ObservedAt -lt 0 -or $ValidFor -lt 0 -or $Generation -lt 0) { throw 'Public IP observation timing cannot be negative.' }
    if ((-not [string]::IsNullOrEmpty($Current) -and -not (Test-PublicIpAddress $Family $Current)) -or (-not [string]::IsNullOrEmpty($Previous) -and -not (Test-PublicIpAddress $Family $Previous))) { throw 'Public IP observation contains a non-global or mismatched address.' }
    if ($Status -in @('BASELINE', 'CURRENT', 'CHANGED') -and [string]::IsNullOrEmpty($Current)) { throw 'A successful public IP observation needs a current address.' }
    return [pscustomobject]@{ Family = $Family; Status = $Status; Current = $Current; Previous = $Previous; ObservedAt = $ObservedAt; ValidFor = $ValidFor; Source = $Source; Generation = $Generation; ReasonCode = $ReasonCode }
}

function Get-PublicIpObservationStatus {
    param($Observation, [int64]$Now, [int64]$Generation)
    if ($null -eq $Observation -or $Now -lt $Observation.ObservedAt -or $Generation -ne $Observation.Generation -or ($Now - $Observation.ObservedAt) -gt $Observation.ValidFor) { return 'STALE' }
    return [string]$Observation.Status
}

function Update-PublicIpObservationSuccess {
    param($Observation, [string]$Address, [string]$Source, [int64]$Now, [int64]$ValidFor, [int64]$Generation)
    if (-not (Test-PublicIpAddress $Observation.Family $Address)) { throw 'Public IP result is invalid.' }
    if ([string]::IsNullOrEmpty($Observation.Current)) { return New-PublicIpObservation -Family $Observation.Family -Status BASELINE -Current $Address -Previous '' -ObservedAt $Now -ValidFor $ValidFor -Source $Source -Generation $Generation -ReasonCode initial-observation }
    if ($Observation.Current -eq $Address) { return New-PublicIpObservation -Family $Observation.Family -Status CURRENT -Current $Address -Previous $Observation.Previous -ObservedAt $Now -ValidFor $ValidFor -Source $Source -Generation $Generation -ReasonCode unchanged-observation }
    return New-PublicIpObservation -Family $Observation.Family -Status CHANGED -Current $Address -Previous $Observation.Current -ObservedAt $Now -ValidFor $ValidFor -Source $Source -Generation $Generation -ReasonCode address-changed
}

function Select-PublicIpConsensus {
    param([ValidateSet('ipv4', 'ipv6')][string]$Family, [object[]]$Candidates)
    $valid = @($Candidates | ForEach-Object {
        if ($_.PSObject.Properties['Source'] -and $_.PSObject.Properties['Address'] -and ([string]$_.Source) -match '^[A-Za-z0-9_.:-]+$') {
            $address = ConvertTo-PublicIpResponse -Family $Family -Response ([string]$_.Address)
            if ($null -ne $address) { [pscustomobject]@{ Source = $_.Source; Address = $address } }
        }
    })
    if ($valid.Count -eq 0) { return [pscustomobject]@{ Status = 'ERROR'; Address = $null } }
    $addresses = @($valid | ForEach-Object { [string]$_.Address } | Select-Object -Unique)
    if ($addresses.Count -ne 1) { return [pscustomobject]@{ Status = 'INCONSISTENT'; Address = $null } }
    return [pscustomobject]@{ Status = 'CONSENSUS'; Address = $addresses[0] }
}

function Update-PublicIpObservationCandidates {
    param($Observation, [object[]]$Candidates, [string]$Source, [int64]$Now, [int64]$ValidFor, [int64]$Generation)
    $consensus = Select-PublicIpConsensus -Family $Observation.Family -Candidates $Candidates
    if ($consensus.Status -eq 'CONSENSUS') { return Update-PublicIpObservationSuccess $Observation $consensus.Address $Source $Now $ValidFor $Generation }
    if ($consensus.Status -eq 'INCONSISTENT') { return Set-PublicIpObservationUnavailable $Observation INCONSISTENT endpoint-disagreement $Now $ValidFor $Generation }
    return Set-PublicIpObservationUnavailable $Observation ERROR all-endpoints-failed $Now $ValidFor $Generation
}

function Set-PublicIpObservationUnavailable {
    param($Observation, [ValidateSet('DISABLED', 'UNAVAILABLE', 'STALE', 'ERROR', 'INCONSISTENT')][string]$Status, [string]$ReasonCode, [int64]$Now, [int64]$ValidFor, [int64]$Generation)
    return New-PublicIpObservation -Family $Observation.Family -Status $Status -Current $Observation.Current -Previous $Observation.Previous -ObservedAt $Now -ValidFor $ValidFor -Source $Observation.Source -Generation $Generation -ReasonCode $ReasonCode
}

function Test-PublicIpProbeAllowed {
    param($VpnObservation, $RoutingObservation, $ProtectionObservation, [int64]$Now, [int64]$Generation)
    return ((Get-NetworkObservationStatus $VpnObservation $Now $Generation) -eq 'VERIFIED' -and (Get-NetworkObservationStatus $RoutingObservation $Now $Generation) -eq 'VERIFIED' -and (Get-NetworkObservationStatus $ProtectionObservation $Now $Generation) -eq 'ENFORCED')
}

# Phase 11 quality records remain independent from VPN/process policy.  They
# are retained in memory only and each record scopes one numeric destination,
# address family, method, and network generation.
function Test-QualityDestination {
    param([ValidateSet('ipv4', 'ipv6')][string]$Family, [string]$Destination)
    return (Test-PublicIpAddress -Family $Family -Address $Destination)
}

function Get-QualitySampleMetrics {
    param([string]$Samples)
    if ([string]::IsNullOrWhiteSpace($Samples)) { throw 'Quality samples are required.' }
    $sent = 0; $replies = @(); $timeouts = 0; $errors = 0; $cancelled = 0; $previous = $null; $deltas = @()
    foreach ($sample in $Samples -split ',') {
        if ($sample -match '^reply:([0-9]+(?:\.[0-9]{1,3})?)$') {
            $rtt = [double]$Matches[1]; if ($rtt -le 0 -or $rtt -gt 600000) { throw 'Quality RTT is out of range.' }
            $sent++; $replies += $rtt
            if ($null -ne $previous) { $deltas += [Math]::Abs($rtt - $previous) }
            $previous = $rtt
        } elseif ($sample -eq 'timeout') { $sent++; $timeouts++; $previous = $null
        } elseif ($sample -eq 'error') { $errors++; $previous = $null
        } elseif ($sample -eq 'cancelled') { $cancelled++; $previous = $null
        } else { throw 'Quality sample is malformed.' }
    }
    $median = $null
    if ($replies.Count -gt 0) { $ordered = @($replies | Sort-Object); $middle = [int]($ordered.Count / 2); $median = if (($ordered.Count % 2) -eq 1) { [double]$ordered[$middle] } else { ([double]$ordered[$middle - 1] + [double]$ordered[$middle]) / 2 } }
    $jitter = if ($deltas.Count -gt 0) { [double](($deltas | Measure-Object -Average).Average) } else { $null }
    $loss = if ($sent -gt 0) { 100.0 * $timeouts / $sent } else { $null }
    return [pscustomobject]@{ Sent = $sent; Replies = $replies.Count; Timeouts = $timeouts; Errors = $errors; Cancelled = $cancelled; MedianRttMilliseconds = $median; JitterMilliseconds = $jitter; LossPercent = $loss }
}

function Get-QualityClassification {
    param($Metrics, [int]$MinimumSamples, [int]$GoodRttMilliseconds = $QualityGoodRttMilliseconds, [int]$GoodJitterMilliseconds = $QualityGoodJitterMilliseconds, [int]$GoodLossPercent = $QualityGoodLossPercent, [int]$FairRttMilliseconds = $QualityFairRttMilliseconds, [int]$FairJitterMilliseconds = $QualityFairJitterMilliseconds, [int]$FairLossPercent = $QualityFairLossPercent)
    if ($null -eq $Metrics -or $Metrics.Sent -lt $MinimumSamples -or $Metrics.Replies -lt 2 -or $null -eq $Metrics.MedianRttMilliseconds -or $null -eq $Metrics.JitterMilliseconds -or $null -eq $Metrics.LossPercent) { return 'UNKNOWN' }
    if ($Metrics.MedianRttMilliseconds -le $GoodRttMilliseconds -and $Metrics.JitterMilliseconds -le $GoodJitterMilliseconds -and $Metrics.LossPercent -le $GoodLossPercent) { return 'GOOD' }
    if ($Metrics.MedianRttMilliseconds -le $FairRttMilliseconds -and $Metrics.JitterMilliseconds -le $FairJitterMilliseconds -and $Metrics.LossPercent -le $FairLossPercent) { return 'FAIR' }
    return 'POOR'
}

function Get-QualityStability {
    param([ValidateSet('GOOD', 'FAIR', 'POOR', 'UNKNOWN')][string]$Classification, $Metrics)
    if ($Classification -eq 'UNKNOWN' -or $null -eq $Metrics -or $Metrics.Sent -eq 0) { return 'UNKNOWN' }
    if ($Classification -eq 'GOOD' -and $Metrics.Replies -eq $Metrics.Sent) { return 'STABLE' }
    if ($Classification -eq 'POOR') { return 'UNSTABLE' }
    return 'VARIABLE'
}

function Get-QualityHysteresisNext {
    param([ValidateSet('GOOD', 'FAIR', 'POOR', 'UNKNOWN')][string]$Displayed, [ValidateSet('GOOD', 'FAIR', 'POOR', 'UNKNOWN')][string]$Pending, [int]$Count, [ValidateSet('GOOD', 'FAIR', 'POOR', 'UNKNOWN')][string]$Candidate)
    if ($Candidate -eq 'UNKNOWN') { return [pscustomobject]@{ Displayed = 'UNKNOWN'; Pending = 'UNKNOWN'; Count = 0 } }
    if ($Displayed -eq 'UNKNOWN' -or $Displayed -eq $Candidate) { return [pscustomobject]@{ Displayed = $Candidate; Pending = $Candidate; Count = 0 } }
    if ($Pending -eq $Candidate -and $Count -ge 1) { return [pscustomobject]@{ Displayed = $Candidate; Pending = $Candidate; Count = 0 } }
    return [pscustomobject]@{ Displayed = $Displayed; Pending = $Candidate; Count = 1 }
}

function New-QualityObservation {
    param([ValidateSet('ipv4', 'ipv6')][string]$Family, [string]$Destination, [ValidateSet('DISABLED', 'UNAVAILABLE', 'UNKNOWN', 'CURRENT')][string]$Status, [ValidateSet('GOOD', 'FAIR', 'POOR', 'UNKNOWN')][string]$Classification, [ValidateSet('STABLE', 'VARIABLE', 'UNSTABLE', 'UNKNOWN')][string]$Stability, [int]$Sent, [int]$Replies, [int]$Timeouts, [int]$Errors, [int]$Cancelled, $MedianRttMilliseconds, $JitterMilliseconds, $LossPercent, [int64]$LastSuccessAt, [int64]$ObservedAt, [int64]$ValidFor, [int64]$Generation, [ValidatePattern('^[A-Za-z0-9_.:-]+$')][string]$ReasonCode)
    if (-not (Test-QualityDestination $Family $Destination) -or $Sent -lt 0 -or $Replies -lt 0 -or $Timeouts -lt 0 -or $Errors -lt 0 -or $Cancelled -lt 0 -or $Replies + $Timeouts -ne $Sent -or $ObservedAt -lt 0 -or $ValidFor -lt 0 -or $Generation -lt 0) { throw 'Quality observation is invalid.' }
    return [pscustomobject]@{ Family = $Family; Destination = $Destination; Method = 'icmp-echo'; Status = $Status; Classification = $Classification; Stability = $Stability; Sent = $Sent; Replies = $Replies; Timeouts = $Timeouts; Errors = $Errors; Cancelled = $Cancelled; MedianRttMilliseconds = $MedianRttMilliseconds; JitterMilliseconds = $JitterMilliseconds; LossPercent = $LossPercent; LastSuccessAt = $LastSuccessAt; ObservedAt = $ObservedAt; ValidFor = $ValidFor; Generation = $Generation; ReasonCode = $ReasonCode }
}

function Set-QualityUnavailable {
    param($Observation, [ValidateSet('DISABLED', 'UNAVAILABLE', 'UNKNOWN')][string]$Status, [string]$ReasonCode, [int64]$Now, [int64]$Generation)
    return New-QualityObservation -Family $Observation.Family -Destination $Observation.Destination -Status $Status -Classification UNKNOWN -Stability UNKNOWN -Sent 0 -Replies 0 -Timeouts 0 -Errors 0 -Cancelled 0 -MedianRttMilliseconds $null -JitterMilliseconds $null -LossPercent $null -LastSuccessAt 0 -ObservedAt $Now -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation -ReasonCode $ReasonCode
}

function Get-QualityObservationStatus {
    param($Observation, [int64]$Now, [int64]$Generation)
    if ($null -eq $Observation -or $Now -lt $Observation.ObservedAt -or $Generation -ne $Observation.Generation -or ($Now - $Observation.ObservedAt) -gt $Observation.ValidFor) { return 'STALE' }
    return [string]$Observation.Status
}

function Format-QualityObservation {
    param($Observation, [int64]$Now, [int64]$Generation)
    $status = Get-QualityObservationStatus $Observation $Now $Generation
    if ($status -eq 'CURRENT') { return ('{0}/{1}: {2} {3} (rtt={4}ms; jitter={5}ms; loss={6}%; samples={7}/{8}; last={9}ms)' -f $Observation.Family, $Observation.Destination, $Observation.Classification, $Observation.Stability, $Observation.MedianRttMilliseconds, $Observation.JitterMilliseconds, $Observation.LossPercent, $Observation.Replies, $Observation.Sent, $Observation.ObservedAt) }
    return ('{0}/{1}: {2} ({3})' -f $Observation.Family, $Observation.Destination, $status, $Observation.ReasonCode)
}

if (-not (Test-QualityDestination ipv4 $QualityIpv4Destination) -or -not (Test-QualityDestination ipv6 $QualityIpv6Destination)) { throw 'Connection quality destinations must be global numeric IP addresses.' }

function Get-NetworkPolicyDecision {
    param(
        [Parameter(Mandatory = $true)]$VpnObservation,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation
    )

    $status = Get-NetworkObservationStatus -Observation $VpnObservation -Now $Now -Generation $Generation
    switch ($status) {
        'VERIFIED' { return [pscustomobject]@{ Action = 'AllowProcess'; ReasonCode = 'verified-vpn'; Status = $status } }
        'CANDIDATE' { return [pscustomobject]@{ Action = 'StopProcess'; ReasonCode = 'vpn-candidate-unverified'; Status = $status } }
        'ABSENT' { return [pscustomobject]@{ Action = 'StopProcess'; ReasonCode = 'legacy-vpn-absent'; Status = $status } }
        'ERROR' { return [pscustomobject]@{ Action = 'StopProcess'; ReasonCode = 'legacy-vpn-error'; Status = $status } }
        'STALE' { return [pscustomobject]@{ Action = 'StopProcess'; ReasonCode = 'legacy-vpn-stale'; Status = $status } }
        default { return [pscustomobject]@{ Action = 'StopProcess'; ReasonCode = 'legacy-vpn-unknown'; Status = $status } }
    }
}

function Test-PositiveVpnObservation {
    param(
        [Parameter(Mandatory = $true)]$Observation,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation
    )

    $status = Get-NetworkObservationStatus -Observation $Observation -Now $Now -Generation $Generation
    return ($status -eq 'VERIFIED')
}

function New-NetworkDiagnosticSchedule {
    return [pscustomobject]@{
        State = 'Idle'
        LastStartedAt = [int64]-1
        ActiveGeneration = [int64]-1
        ActiveStartedAt = [int64]-1
    }
}

function Start-NetworkDiagnosticSchedule {
    param(
        [Parameter(Mandatory = $true)]$Schedule,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation,
        [Parameter(Mandatory = $true)][int64]$Interval
    )

    if ($Schedule.State -ne 'Idle' -or $Now -lt 0 -or $Generation -lt 0 -or $Interval -le 0) { return $false }
    if ($Schedule.LastStartedAt -ge 0 -and ($Now -lt $Schedule.LastStartedAt -or ($Now - $Schedule.LastStartedAt) -lt $Interval)) { return $false }
    $Schedule.State = 'Running'
    $Schedule.LastStartedAt = $Now
    $Schedule.ActiveGeneration = $Generation
    $Schedule.ActiveStartedAt = $Now
    return $true
}

function Complete-NetworkDiagnosticSchedule {
    param(
        [Parameter(Mandatory = $true)]$Schedule,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$Generation,
        [Parameter(Mandatory = $true)][int64]$Timeout
    )

    if ($Schedule.State -ne 'Running' -or $Generation -ne $Schedule.ActiveGeneration -or $Timeout -le 0 -or
        $Now -lt $Schedule.ActiveStartedAt -or ($Now - $Schedule.ActiveStartedAt) -gt $Timeout) { return $false }
    $Schedule.State = 'Idle'
    $Schedule.ActiveGeneration = -1
    $Schedule.ActiveStartedAt = -1
    return $true
}

function Stop-NetworkDiagnosticSchedule {
    param([Parameter(Mandatory = $true)]$Schedule)

    $Schedule.State = 'Idle'
    $Schedule.ActiveGeneration = -1
    $Schedule.ActiveStartedAt = -1
}

# Phase 10 state contains only a normalized reason code.  It never retains an
# SSID, address, resolver, gateway, interface name, or route.  Events are an
# invalidation signal, not positive evidence or an authorization decision.
function New-NetworkLifecycleState {
    return [pscustomobject]@{
        Generation = [int64]0
        LastReason = 'startup'
        ChangedAt = [int64]0
        PendingRevalidation = $true
    }
}

function Update-NetworkLifecycleState {
    param(
        [Parameter(Mandatory = $true)]$State,
        [ValidateSet('network-event', 'network-fingerprint-changed', 'dns-configuration-changed', 'resume-detected', 'clock-change-detected', 'monitor-subscription-failed')]
        [string]$Reason,
        [Parameter(Mandatory = $true)][int64]$Now,
        [Parameter(Mandatory = $true)][int64]$DebounceMilliseconds
    )

    if ($Now -lt $State.ChangedAt -or $DebounceMilliseconds -lt 0) { throw 'Invalid lifecycle clock state.' }
    if ($Reason -eq $State.LastReason -and ($Now - $State.ChangedAt) -lt $DebounceMilliseconds) { return $State }
    $State.Generation = [int64]($State.Generation + 1)
    $State.LastReason = $Reason
    $State.ChangedAt = $Now
    $State.PendingRevalidation = $true
    return $State
}

function Complete-NetworkLifecycleRevalidation {
    param([Parameter(Mandatory = $true)]$State)
    $State.PendingRevalidation = $false
    return $State
}

# PowerShell 5.1 consumes .NET events through its session queue.  Registration
# failures are non-fatal because state reconciliation remains mandatory.
function Register-ClaudeWatchLifecycleSubscriptions {
    $subscriptions = New-Object System.Collections.ArrayList
    foreach ($item in @(
        @{ InputObject = [System.Net.NetworkInformation.NetworkChange]; EventName = 'NetworkAddressChanged'; SourceIdentifier = 'ClaudeWatch.NetworkAddress' },
        @{ InputObject = [System.Net.NetworkInformation.NetworkChange]; EventName = 'NetworkAvailabilityChanged'; SourceIdentifier = 'ClaudeWatch.NetworkAvailability' },
        @{ InputObject = [Microsoft.Win32.SystemEvents]; EventName = 'PowerModeChanged'; SourceIdentifier = 'ClaudeWatch.PowerMode' }
    )) {
        try {
            $subscription = Register-ObjectEvent -InputObject $item.InputObject -EventName $item.EventName -SourceIdentifier $item.SourceIdentifier -ErrorAction Stop
            [void]$subscriptions.Add($subscription)
        }
        catch {}
    }
    return @($subscriptions)
}

function Receive-ClaudeWatchLifecycleReason {
    $events = @(Get-Event -ErrorAction SilentlyContinue | Where-Object { $_.SourceIdentifier -like 'ClaudeWatch.*' })
    if ($events.Count -eq 0) { return $null }
    $reason = 'network-event'
    foreach ($event in $events) {
        if ($event.SourceIdentifier -eq 'ClaudeWatch.PowerMode') {
            if ($event.SourceEventArgs.Mode.ToString() -eq 'Resume') { $reason = 'resume-detected' }
        }
        Remove-Event -EventIdentifier $event.EventIdentifier -ErrorAction SilentlyContinue
    }
    return $reason
}

function Unregister-ClaudeWatchLifecycleSubscriptions {
    param([object[]]$Subscriptions)
    foreach ($subscription in @($Subscriptions)) {
        if ($null -ne $subscription) {
            Unregister-Event -SubscriptionId $subscription.SubscriptionId -ErrorAction SilentlyContinue
        }
    }
}

function Get-TargetTimeZone {
    param(
        [bool]$LegacyVpnCandidate,
        [bool]$IranHold = $false,
        [bool]$ClaudeRunning = $false
    )

    if (-not $LegacyVpnCandidate) {
        return $HomeTimeZone
    }

    if ($IranHold -and -not $ClaudeRunning) {
        return $HomeTimeZone
    }

    return $RequiredTimeZone
}

function Get-TimeZoneMismatchAction {
    param([bool]$Authorized)

    if ($Authorized) {
        return 'Change'
    }

    return 'Prompt'
}

function Set-ClaudeWatchTimeZone {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TimeZoneId
    )

    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        $isAdministrator = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

        if ($isAdministrator) {
            Set-TimeZone -Id $TimeZoneId -ErrorAction Stop
        }
        else {
            $escapedId = $TimeZoneId.Replace("'", "''")
            $command = "Set-TimeZone -Id '$escapedId' -ErrorAction Stop"
            $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
            Start-Process -FilePath powershell.exe -Verb RunAs -Wait `
                -ArgumentList "-NoProfile -EncodedCommand $encodedCommand" -ErrorAction Stop
        }
    }
    catch {}

    # A command or elevation process can report failure after Windows has
    # already applied the requested setting. Trust the verified system state.
    foreach ($attempt in 1..5) {
        try {
            if ((Get-TimeZone -ErrorAction Stop).Id -eq $TimeZoneId) {
                return $true
            }
        }
        catch {}

        if ($attempt -lt 5) {
            Start-Sleep -Milliseconds 200
        }
    }

    return $false
}

function Request-TimeZoneAction {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CurrentTimeZone,

        [Parameter(Mandatory = $true)]
        [string]$TargetTimeZone
    )

    try {
        [Console]::CursorVisible = $true
        [Console]::Clear()
        Write-Host 'Time-zone protection found a mismatch.' -ForegroundColor Yellow
        Write-Host ''
        Write-Host "Current time zone:  $CurrentTimeZone"
        Write-Host "Required time zone: $TargetTimeZone"
        Write-Host ''
        Write-Host 'Reading the current time zone does not require administrator access.'
        Write-Host 'Windows requires administrator approval only to change this system-wide setting.'
        Write-Host ''
        Write-Host '[C] Change the time zone (Windows UAC approval required)'
        Write-Host '[S] Skip time-zone protection for this session (no elevation)'
        Write-Host '[X] Exit Claude Watch'
        Write-Host ''
        Write-Host 'Choosing Change once enables automatic corrections for this monitor session.'
        Write-Host ''
        $choice = Read-Host 'Choice [C/S/X]'
    }
    catch {
        $choice = 'S'
    }
    finally {
        [Console]::Clear()
        [Console]::CursorVisible = $false
    }

    switch ($choice) {
        { $_ -match '(?i)^c$' } { return 'Change' }
        { $_ -match '(?i)^(x|q)$' } { return 'Exit' }
        default { return 'Skip' }
    }
}

function Test-VpnAdapter {
    param(
        [Parameter(Mandatory = $true)]
        $Adapter
    )

    $description = '{0} {1}' -f ([string]$Adapter.Name), ([string]$Adapter.InterfaceDescription)
    return ($description -match $VpnAdapterPattern)
}

function Get-LegacyVpnObservation {
    param(
        [Parameter(Mandatory = $true)][int64]$ObservedAt,
        [Parameter(Mandatory = $true)][int64]$Generation,
        [scriptblock]$CommandAvailable = { param([string]$Name) [bool](Get-Command -Name $Name -ErrorAction SilentlyContinue) },
        [scriptblock]$VpnConnectionProvider = {
            param([bool]$AllUser)
            if ($AllUser) { Get-VpnConnection -AllUserConnection -ErrorAction Stop }
            else { Get-VpnConnection -ErrorAction Stop }
        },
        [scriptblock]$NetAdapterProvider = { Get-NetAdapter -ErrorAction Stop },
        [scriptblock]$CimAdapterProvider = { Get-CimInstance -ClassName Win32_NetworkAdapter -ErrorAction Stop }
    )

    $failures = @()
    $sourcesAttempted = 0
    $vpnNames = @()
    $vpnCommandAvailable = $false

    try { $vpnCommandAvailable = [bool](& $CommandAvailable 'Get-VpnConnection') }
    catch { $failures += 'vpn-command-availability-failed' }
    if ($vpnCommandAvailable) {
        try {
            $sourcesAttempted++
            foreach ($connection in @(& $VpnConnectionProvider $false)) {
                if ($null -eq $connection.PSObject.Properties['ConnectionStatus'] -or $null -eq $connection.PSObject.Properties['Name']) {
                    $failures += 'vpn-output-malformed'
                    continue
                }
                if ($connection.ConnectionStatus -eq 'Connected' -and -not [string]::IsNullOrWhiteSpace([string]$connection.Name)) {
                    $vpnNames += [string]$connection.Name
                }
            }
        }
        catch { $failures += 'vpn-current-user-command-failed' }

        try {
            $sourcesAttempted++
            foreach ($connection in @(& $VpnConnectionProvider $true)) {
                if ($null -eq $connection.PSObject.Properties['ConnectionStatus'] -or $null -eq $connection.PSObject.Properties['Name']) {
                    $failures += 'vpn-output-malformed'
                    continue
                }
                if ($connection.ConnectionStatus -eq 'Connected' -and -not [string]::IsNullOrWhiteSpace([string]$connection.Name)) {
                    $vpnNames += [string]$connection.Name
                }
            }
        }
        catch { $failures += 'vpn-all-user-command-failed' }
    }

    $vpnNames = @($vpnNames | Where-Object { $_ } | Sort-Object -Unique)
    if ($vpnNames.Count -gt 0) {
        return New-NetworkObservation -Kind vpn -Status CANDIDATE -Source Get-VpnConnection -ReasonCode legacy-profile-connected -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
    }

    $adapterCommandAvailable = $false
    try { $adapterCommandAvailable = [bool](& $CommandAvailable 'Get-NetAdapter') }
    catch { $failures += 'adapter-command-availability-failed' }
    if ($adapterCommandAvailable) {
        try {
            $sourcesAttempted++
            $adapters = @(& $NetAdapterProvider |
                Where-Object { $_.Status -eq 'Up' -and (Test-VpnAdapter $_) })
            if ($adapters.Count -gt 0) {
                return New-NetworkObservation -Kind vpn -Status CANDIDATE -Source Get-NetAdapter -ReasonCode legacy-adapter-present -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
            }
        }
        catch { $failures += 'adapter-command-failed' }
    }

    try {
        $sourcesAttempted++
        $adapters = @(& $CimAdapterProvider |
            Where-Object { $_.NetConnectionStatus -eq 2 -and (Test-VpnAdapter $_) })
        if ($adapters.Count -gt 0) {
            return New-NetworkObservation -Kind vpn -Status CANDIDATE -Source Win32_NetworkAdapter -ReasonCode legacy-cim-adapter-present -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
        }
    }
    catch { $failures += 'cim-adapter-command-failed' }

    if ($failures.Count -gt 0) {
        return New-NetworkObservation -Kind vpn -Status ERROR -Source legacy-vpn -ReasonCode legacy-command-failed -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
    }
    if ($sourcesAttempted -eq 0) {
        return New-NetworkObservation -Kind vpn -Status UNKNOWN -Source legacy-vpn -ReasonCode legacy-sources-unavailable -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
    }
    return New-NetworkObservation -Kind vpn -Status ABSENT -Source legacy-vpn -ReasonCode legacy-no-candidate -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation
}

function Get-RouteCoverageForVpnInterface {
    param(
        [Parameter(Mandatory = $true)][object[]]$Routes,
        [Parameter(Mandatory = $true)][object[]]$IpInterfaces,
        [Parameter(Mandatory = $true)][int]$InterfaceIndex,
        [Parameter(Mandatory = $true)][ValidateSet('IPv4', 'IPv6')][string]$AddressFamily
    )

    $prefixes = if ($AddressFamily -eq 'IPv4') { @('0.0.0.0/0', '0.0.0.0/1', '128.0.0.0/1') } else { @('::/0') }
    $interfaceMetrics = @{}
    foreach ($ipInterface in @($IpInterfaces | Where-Object { $_.AddressFamily -eq $AddressFamily })) {
        if ($null -ne $ipInterface.InterfaceIndex -and $null -ne $ipInterface.InterfaceMetric) {
            $interfaceMetrics[[int]$ipInterface.InterfaceIndex] = [int64]$ipInterface.InterfaceMetric
        }
    }
    $selected = @{}
    foreach ($prefix in $prefixes) {
        $matching = @($Routes | Where-Object { $_.AddressFamily -eq $AddressFamily -and $_.DestinationPrefix -eq $prefix -and $_.State -ne 'Invalid' })
        if ($matching.Count -eq 0) { continue }
        $ranked = @($matching | ForEach-Object {
            $metric = [int64]$_.RouteMetric
            if ($interfaceMetrics.ContainsKey([int]$_.InterfaceIndex)) { $metric += $interfaceMetrics[[int]$_.InterfaceIndex] }
            [pscustomobject]@{ Route = $_; Metric = $metric }
        } | Sort-Object Metric)
        $best = $ranked[0].Metric
        $winners = @($ranked | Where-Object { $_.Metric -eq $best })
        if ($winners.Count -ne 1) { return 'ambiguous' }
        $selected[$prefix] = [int]$winners[0].Route.InterfaceIndex
    }

    if ($selected.ContainsKey('0.0.0.0/0') -or $selected.ContainsKey('::/0')) {
        if ($selected.Values -contains $InterfaceIndex) { return 'default' }
        return 'physical-fallback'
    }
    if ($AddressFamily -eq 'IPv4' -and $selected['0.0.0.0/1'] -eq $InterfaceIndex -and $selected['128.0.0.0/1'] -eq $InterfaceIndex) {
        return 'split-default'
    }
    return 'missing'
}

function Get-RouteVerifiedVpnObservation {
    param(
        [Parameter(Mandatory = $true)][int64]$ObservedAt,
        [Parameter(Mandatory = $true)][int64]$Generation,
        [scriptblock]$VpnConnectionProvider = { param([bool]$AllUser) if ($AllUser) { Get-VpnConnection -AllUserConnection -ErrorAction Stop } else { Get-VpnConnection -ErrorAction Stop } },
        [scriptblock]$NetAdapterProvider = { Get-NetAdapter -ErrorAction Stop },
        [scriptblock]$NetIPInterfaceProvider = { Get-NetIPInterface -ErrorAction Stop },
        [scriptblock]$NetIPAddressProvider = { Get-NetIPAddress -ErrorAction Stop },
        [scriptblock]$NetRouteProvider = { Get-NetRoute -ErrorAction Stop }
    )

    $profileCandidate = $false
    try {
        $profiles = @(& $VpnConnectionProvider $false) + @(& $VpnConnectionProvider $true)
        $profileCandidate = @($profiles | Where-Object { $_.ConnectionStatus -eq 'Connected' }).Count -gt 0
    }
    catch {}
    try {
        $adapters = @(& $NetAdapterProvider | Where-Object { $_.Status -eq 'Up' -and (Test-VpnAdapter $_) -and $null -ne $_.InterfaceIndex })
        $ipInterfaces = @(& $NetIPInterfaceProvider)
        $addresses = @(& $NetIPAddressProvider)
        $routes = @(& $NetRouteProvider)
    }
    catch {
        return [pscustomobject]@{
            Vpn = (New-NetworkObservation -Kind vpn -Status ERROR -Source NetTCPIP -ReasonCode route-or-interface-evidence-unavailable -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation)
            Routing = (New-NetworkObservation -Kind routing -Status ERROR -Source NetTCPIP -ReasonCode route-or-interface-evidence-unavailable -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation)
        }
    }

    $candidateIndexes = @($adapters | ForEach-Object { [int]$_.InterfaceIndex } | Sort-Object -Unique)
    if ($null -ne $script:ConfiguredVpnInterfaceIndex) {
        if ($candidateIndexes -notcontains $script:ConfiguredVpnInterfaceIndex) {
            return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status UNKNOWN -Source NetAdapter -ReasonCode explicit-interface-not-candidate -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status UNKNOWN -Source NetTCPIP -ReasonCode route-not-evaluated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
        }
        $interfaceIndex = $script:ConfiguredVpnInterfaceIndex
    }
    elseif ($candidateIndexes.Count -eq 1) { $interfaceIndex = $candidateIndexes[0] }
    elseif ($candidateIndexes.Count -gt 1) {
        return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status UNKNOWN -Source NetAdapter -ReasonCode ambiguous-tunnel-identity -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status UNKNOWN -Source NetTCPIP -ReasonCode route-not-evaluated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
    }
    elseif ($profileCandidate) {
        return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status CANDIDATE -Source Get-VpnConnection -ReasonCode profile-not-route-correlated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status UNKNOWN -Source NetTCPIP -ReasonCode no-tunnel-interface -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
    }
    else {
        return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status ABSENT -Source NetAdapter -ReasonCode no-vpn-candidate -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status ABSENT -Source NetTCPIP -ReasonCode no-tunnel-interface -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
    }

    $operational = @($ipInterfaces | Where-Object { $_.InterfaceIndex -eq $interfaceIndex -and $_.ConnectionState -eq 'Connected' })
    $usableAddress = @($addresses | Where-Object { $_.InterfaceIndex -eq $interfaceIndex -and $_.IPAddress -notmatch '^(fe80:|169\.254\.)' })
    if ($operational.Count -eq 0 -or $usableAddress.Count -eq 0) {
        return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status CANDIDATE -Source NetIPInterface -ReasonCode interface-not-operational -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status UNKNOWN -Source NetTCPIP -ReasonCode route-not-evaluated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
    }
    $ipv4 = Get-RouteCoverageForVpnInterface -Routes $routes -IpInterfaces $ipInterfaces -InterfaceIndex $interfaceIndex -AddressFamily IPv4
    $ipv6 = Get-RouteCoverageForVpnInterface -Routes $routes -IpInterfaces $ipInterfaces -InterfaceIndex $interfaceIndex -AddressFamily IPv6
    if ($ipv4 -notin @('default', 'split-default') -or ($Ipv6Policy -eq 'required' -and $ipv6 -ne 'default')) {
        return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status CANDIDATE -Source NetTCPIP -ReasonCode route-not-tunnel -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status CANDIDATE -Source NetTCPIP -ReasonCode route-coverage-incomplete -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
    }
    return [pscustomobject]@{ Vpn = (New-NetworkObservation -Kind vpn -Status VERIFIED -Source NetTCPIP -ReasonCode route-interface-correlated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation); Routing = (New-NetworkObservation -Kind routing -Status VERIFIED -Source NetTCPIP -ReasonCode route-correlated -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation) }
}

function Get-NetworkState {
    param(
        [Parameter(Mandatory = $true)][int64]$ObservedAt,
        [Parameter(Mandatory = $true)][int64]$Generation,
        [scriptblock]$CommandAvailable = { param([string]$Name) [bool](Get-Command -Name $Name -ErrorAction SilentlyContinue) },
        [scriptblock]$VpnConnectionProvider = { param([bool]$AllUser) if ($AllUser) { Get-VpnConnection -AllUserConnection -ErrorAction Stop } else { Get-VpnConnection -ErrorAction Stop } },
        [scriptblock]$NetAdapterProvider = { Get-NetAdapter -ErrorAction Stop },
        [scriptblock]$CimAdapterProvider = { Get-CimInstance -ClassName Win32_NetworkAdapter -ErrorAction Stop },
        [scriptblock]$NetIPInterfaceProvider = { Get-NetIPInterface -ErrorAction Stop },
        [scriptblock]$NetIPAddressProvider = { Get-NetIPAddress -ErrorAction Stop },
        [scriptblock]$NetRouteProvider = { Get-NetRoute -ErrorAction Stop },
        [scriptblock]$DnsServerAddressProvider = { Get-DnsClientServerAddress -ErrorAction Stop }
    )
    $routeEvidence = Get-RouteVerifiedVpnObservation -ObservedAt $ObservedAt -Generation $Generation -VpnConnectionProvider $VpnConnectionProvider -NetAdapterProvider $NetAdapterProvider -NetIPInterfaceProvider $NetIPInterfaceProvider -NetIPAddressProvider $NetIPAddressProvider -NetRouteProvider $NetRouteProvider
    $dnsConfigurationSummary = Get-DnsConfigurationSummary -DnsServerAddressProvider $DnsServerAddressProvider
    return [pscustomobject]@{
        Vpn = $routeEvidence.Vpn
        Internet = (New-NetworkObservation -Kind internet -Status NOT_IMPLEMENTED -Source phase-05 -ReasonCode deferred-phase-05 -ObservedAt $ObservedAt -ValidFor 0 -Generation $Generation)
        Dns = (New-NetworkObservation -Kind dns -Status NOT_IMPLEMENTED -Source phase-09 -ReasonCode deferred-phase-09 -ObservedAt $ObservedAt -ValidFor 0 -Generation $Generation)
        DnsConfiguration = (Get-DnsConfigurationObservation -Summary $dnsConfigurationSummary -ObservedAt $ObservedAt -Generation $Generation)
        DnsConfigurationSummary = $dnsConfigurationSummary
        DnsLeak = (Get-DnsLeakObservationFromEvidence -Evidence unavailable -ObservedAt $ObservedAt -Generation $Generation)
        Traffic = (Get-TrafficPathObservationFromEvidence -Evidence unavailable -ObservedAt $ObservedAt -Generation $Generation)
        Routing = $routeEvidence.Routing
        # This is intentionally an availability observation, not a WFP call.
        # Phase 06 requires an isolated, authorized Windows validation host
        # before a native WFP adapter can be introduced or reported active.
        Protection = (New-NetworkObservation -Kind protection -Status UNAVAILABLE -Source phase-07 -ReasonCode windows-wfp-adapter-unavailable -ObservedAt $ObservedAt -ValidFor $NetworkObservationFreshMilliseconds -Generation $Generation)
        Quality = (New-NetworkObservation -Kind quality -Status NOT_IMPLEMENTED -Source phase-11 -ReasonCode deferred-phase-11 -ObservedAt $ObservedAt -ValidFor 0 -Generation $Generation)
    }
}

# Compatibility shim. New monitor code consumes observations and policy rather
# than this collapsed result; callers cannot mistake a candidate for verified.
function Get-VpnStatus {
    param(
        [scriptblock]$CommandAvailable = { param([string]$Name) [bool](Get-Command -Name $Name -ErrorAction SilentlyContinue) },
        [scriptblock]$VpnConnectionProvider = { param([bool]$AllUser) if ($AllUser) { Get-VpnConnection -AllUserConnection -ErrorAction Stop } else { Get-VpnConnection -ErrorAction Stop } },
        [scriptblock]$NetAdapterProvider = { Get-NetAdapter -ErrorAction Stop },
        [scriptblock]$CimAdapterProvider = { Get-CimInstance -ClassName Win32_NetworkAdapter -ErrorAction Stop }
    )

    $now = Get-NetworkNowMilliseconds
    $observation = (Get-NetworkState -ObservedAt $now -Generation 0 -CommandAvailable $CommandAvailable -VpnConnectionProvider $VpnConnectionProvider -NetAdapterProvider $NetAdapterProvider -CimAdapterProvider $CimAdapterProvider).Vpn
    if (Test-PositiveVpnObservation -Observation $observation -Now $now -Generation 0) {
        return 'VPN routing verified (not internet or application traffic)'
    }
    return $null
}

function Test-ClaudeProcessIdentity {
    param(
        [Parameter(Mandatory = $true)]$Expected,
        [Parameter(Mandatory = $true)]$Actual
    )

    return ([int]$Expected.ProcessId -eq [int]$Actual.ProcessId) -and
        ([string]$Expected.CreationDate -eq [string]$Actual.CreationDate) -and
        [string]::Equals([string]$Expected.ExecutablePath, [string]$Actual.ExecutablePath, [StringComparison]::OrdinalIgnoreCase)
}

function Stop-ClaudeProcesses {
    param(
        [scriptblock]$ProcessProvider = { Get-ClaudeProcesses },
        [scriptblock]$GracefulStopProvider = {
            param($Process)
            $liveProcess = Get-Process -Id $Process.ProcessId -ErrorAction Stop
            if ($liveProcess.HasExited -or $liveProcess.MainWindowHandle -eq 0) {
                return $false
            }
            return [bool]$liveProcess.CloseMainWindow()
        },
        [scriptblock]$ForcedStopProvider = {
            param($Process)
            Stop-Process -Id $Process.ProcessId -Force -ErrorAction Stop
            return $true
        },
        [scriptblock]$SleepProvider = { Start-Sleep -Milliseconds 500 }
    )

    $targets = @(& $ProcessProvider)
    $targetsToProcess = @($targets | Select-Object -First $ClaudeTerminationMaxTargets)
    $requested = @()
    $forced = @()
    $stopped = 0
    $alreadyExited = 0
    $skippedUncertain = [Math]::Max(0, $targets.Count - $targetsToProcess.Count)
    $failed = 0

    foreach ($target in $targetsToProcess) {
        $sameIdentity = @(& $ProcessProvider | Where-Object {
            Test-ClaudeProcessIdentity -Expected $target -Actual $_
        })
        if ($sameIdentity.Count -eq 0) {
            $skippedUncertain++
            continue
        }

        try {
            if (& $GracefulStopProvider $target) {
                $requested += $target
            }
            else {
                $failed++
            }
        }
        catch {
            $failed++
        }
    }

    if ($requested.Count -gt 0) {
        & $SleepProvider
    }

    foreach ($target in $requested) {
        $sameProcessId = @(& $ProcessProvider | Where-Object { [int]$_.ProcessId -eq [int]$target.ProcessId })
        $sameIdentity = @($sameProcessId | Where-Object {
            Test-ClaudeProcessIdentity -Expected $target -Actual $_
        })
        if ($sameIdentity.Count -eq 0) {
            if ($sameProcessId.Count -gt 0) {
                $skippedUncertain++
            }
            else {
                $stopped++
            }
            continue
        }

        try {
            if (& $ForcedStopProvider $target) {
                $forced += $target
            }
            else {
                $failed++
            }
        }
        catch {
            $failed++
        }
    }

    if ($forced.Count -gt 0) {
        & $SleepProvider
    }

    foreach ($target in $forced) {
        $sameProcessId = @(& $ProcessProvider | Where-Object { [int]$_.ProcessId -eq [int]$target.ProcessId })
        $sameIdentity = @($sameProcessId | Where-Object {
            Test-ClaudeProcessIdentity -Expected $target -Actual $_
        })
        if ($sameIdentity.Count -gt 0) {
            $failed++
        }
        elseif ($sameProcessId.Count -gt 0) {
            $skippedUncertain++
        }
        else {
            $stopped++
        }
    }

    $remaining = @(& $ProcessProvider).Count
    return [pscustomobject]@{
        TargetCount = $targets.Count
        Stopped = $stopped
        AlreadyExited = $alreadyExited
        SkippedUncertain = $skippedUncertain
        Failed = $failed
        Remaining = $remaining
    }
}

function Format-ClaudeTerminationResult {
    param([Parameter(Mandatory = $true)]$Result)

    return ('targets={0} stopped={1} already-exited={2} skipped-uncertain={3} failed={4} remaining={5}' -f
        $Result.TargetCount, $Result.Stopped, $Result.AlreadyExited, $Result.SkippedUncertain, $Result.Failed, $Result.Remaining)
}

function Write-StatusLine {
    param(
        [AllowEmptyString()]
        [string]$Text,

        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )

    $width = [Math]::Max(20, [Console]::WindowWidth - 1)
    if ($Text.Length -gt $width) {
        $Text = $Text.Substring(0, $width)
    }

    Write-Host $Text.PadRight($width) -ForegroundColor $Color
}

function Format-PublicIpObservation {
    param($Observation, [int64]$Now, [int64]$Generation)
    $status = Get-PublicIpObservationStatus -Observation $Observation -Now $Now -Generation $Generation
    if ($status -in @('BASELINE', 'CURRENT', 'CHANGED')) {
        $previous = if ($status -eq 'CHANGED' -and -not [string]::IsNullOrEmpty($Observation.Previous)) { "; previous=$($Observation.Previous)" } else { '' }
        return ('{0}: {1} (last-success={2}ms; {3}){4}' -f $Observation.Family.ToUpperInvariant(), $Observation.Current, $Observation.ObservedAt, $status, $previous)
    }
    if (-not [string]::IsNullOrEmpty($Observation.Current)) {
        return ('{0}: last-known={1} (not current; last-success={2}ms; {3})' -f $Observation.Family.ToUpperInvariant(), $Observation.Current, $Observation.ObservedAt, $status)
    }
    return ('{0}: unavailable ({1})' -f $Observation.Family.ToUpperInvariant(), $Observation.ReasonCode)
}

function Show-Status {
    param(
        [object[]]$ClaudeProcesses,
        [Parameter(Mandatory = $true)]$VpnObservation,
        [Parameter(Mandatory = $true)]$ProtectionObservation,
        [Parameter(Mandatory = $true)]$DnsConfigurationObservation,
        [Parameter(Mandatory = $true)]$DnsConfigurationSummary,
        [Parameter(Mandatory = $true)]$DnsLeakObservation,
        [Parameter(Mandatory = $true)]$TrafficObservation,
        [Parameter(Mandatory = $true)]$PublicIpv4Observation,
        [Parameter(Mandatory = $true)]$PublicIpv6Observation,
        [Parameter(Mandatory = $true)]$QualityIpv4Observation,
        [Parameter(Mandatory = $true)]$QualityIpv6Observation,
        [Parameter(Mandatory = $true)][int64]$NetworkNow,
        [Parameter(Mandatory = $true)][int64]$NetworkGeneration,
        [Parameter(Mandatory = $true)]$NetworkLifecycle,
        [Parameter(Mandatory = $true)]$NetworkPolicy,
        [bool]$AutoKilled,
        [string]$AutoKillReason,
        [string]$CurrentTimeZone,
        [string]$TargetTimeZone,
        [bool]$TimeZoneSynced,
        [bool]$TimeZoneChangeFailed,
        [string]$TimeZoneChangedTo,
        [bool]$TimeZoneEnforced,
        [bool]$IranHold
    )

    [Console]::SetCursorPosition(0, 0)
    $vpnCandidate = ($NetworkPolicy.Action -eq 'AllowProcess')
    Write-StatusLine 'Claude Watch - Windows' Cyan
    Write-StatusLine ('Updated: {0:yyyy-MM-dd HH:mm:ss}  |  Refresh: {1}s' -f (Get-Date), $RefreshSeconds)
    Write-StatusLine ''

    if ($ClaudeProcesses.Count -eq 0) {
        Write-StatusLine 'No Claude processes are running.' Green
    }
    elseif ($vpnCandidate -and ((-not $TimeZoneEnforced) -or $CurrentTimeZone -eq $RequiredTimeZone)) {
        Write-StatusLine ('CLAUDE IS RUNNING: {0} process(es)' -f $ClaudeProcesses.Count) Yellow
    }
    else {
        Write-StatusLine ('CLAUDE IS RUNNING: {0} process(es)' -f $ClaudeProcesses.Count) Red
    }

    if ($AutoKilled) {
        Write-StatusLine ('Claude was automatically stopped because {0}.' -f $AutoKillReason) Red
    }
    else {
        Write-StatusLine ''
    }

    Write-StatusLine 'PROCESS IDENTITY: only verified AppX Claude.exe targets may be stopped; unknown variants are excluded.' Yellow

    Write-StatusLine ''
    if ($vpnCandidate) {
        Write-StatusLine ('VPN: Route verified ({0}) - no internet, traffic, leak, or enforcement claim' -f $VpnObservation.Source) Yellow
    }
    elseif ($NetworkPolicy.Status -eq 'ERROR') {
        Write-StatusLine 'VPN: Evidence collection error - Claude process stop is armed; no network enforcement' Red
    }
    elseif ($NetworkPolicy.Status -eq 'STALE') {
        Write-StatusLine 'VPN: Stale observation - Claude process stop is armed; no network enforcement' Red
    }
    else {
        Write-StatusLine 'VPN: Routing not verified - Claude auto-kill is armed' Red
    }

    $protectionStatus = Get-NetworkObservationStatus -Observation $ProtectionObservation -Now (Get-NetworkNowMilliseconds) -Generation $ProtectionObservation.Generation
    Write-StatusLine ('NETWORK ENFORCEMENT: {0} ({1}). No application-level kill switch is active.' -f $protectionStatus, $ProtectionObservation.ReasonCode) Red
    $dnsConfigurationStatus = Get-NetworkObservationStatus -Observation $DnsConfigurationObservation -Now $NetworkNow -Generation $NetworkGeneration
    Write-StatusLine ('DNS CONFIGURATION: {0} ({1}); resolvers={2}, IPv4={3}, IPv6={4}, scoped={5}, search={6}, local-stubs={7}. Configuration is not traffic evidence.' -f $dnsConfigurationStatus, $DnsConfigurationObservation.ReasonCode, $DnsConfigurationSummary.ResolverCount, $DnsConfigurationSummary.Ipv4Count, $DnsConfigurationSummary.Ipv6Count, $DnsConfigurationSummary.ScopedCount, $DnsConfigurationSummary.SearchCount, $DnsConfigurationSummary.LocalStubCount) Yellow
    $dnsLeakStatus = Get-NetworkObservationStatus -Observation $DnsLeakObservation -Now $NetworkNow -Generation $NetworkGeneration
    $trafficStatus = Get-NetworkObservationStatus -Observation $TrafficObservation -Now $NetworkNow -Generation $NetworkGeneration
    Write-StatusLine ('DNS LEAK VERIFICATION: {0} ({1}); no absence-of-leak claim without authorized flow evidence.' -f $dnsLeakStatus, $DnsLeakObservation.ReasonCode) Yellow
    Write-StatusLine ('APPLICATION TRAFFIC PATH: {0} ({1}); route and public-IP evidence do not prove per-application traversal.' -f $trafficStatus, $TrafficObservation.ReasonCode) Yellow
    Write-StatusLine ('PUBLIC IP MONITORING: {0}; {1}; {2}. Public IP never authorizes traffic or proves routing.' -f $PublicIpMonitoring, (Format-PublicIpObservation $PublicIpv4Observation $NetworkNow $NetworkGeneration), (Format-PublicIpObservation $PublicIpv6Observation $NetworkNow $NetworkGeneration)) Yellow
    Write-StatusLine ('CONNECTION QUALITY: {0}; {1}; {2}. ICMP quality is independent of VPN verification, diagnostics, and process policy.' -f $QualityMonitoring, (Format-QualityObservation $QualityIpv4Observation $NetworkNow $NetworkGeneration), (Format-QualityObservation $QualityIpv6Observation $NetworkNow $NetworkGeneration)) Yellow
    Write-StatusLine ('NETWORK LIFECYCLE: generation={0}; last-change={1}; reconciliation<={2}ms. Event hints never prove protection.' -f $NetworkLifecycle.Generation, $NetworkLifecycle.LastReason, $NetworkReconciliationMilliseconds) Yellow

    Write-StatusLine ''
    if (-not $TimeZoneEnforced) {
        Write-StatusLine ('TIME ZONE: {0} - protection skipped for this session' -f $CurrentTimeZone) Yellow
    }
    elseif ($TimeZoneSynced) {
        Write-StatusLine ('TIME ZONE: {0}' -f $CurrentTimeZone) Green
    }
    else {
        Write-StatusLine ('TIME ZONE: {0} - expected {1}' -f $CurrentTimeZone, $TargetTimeZone) Red
    }

    if ($TimeZoneChangeFailed) {
        if ($TargetTimeZone -eq $HomeTimeZone -and $ClaudeProcesses.Count -eq 0) {
            Write-StatusLine 'Time zone change failed. Press [I] to retry restoring Iran.' Red
        }
        else {
            Write-StatusLine 'Time zone change failed. Claude remains blocked; press [T] to retry.' Red
        }
    }
    elseif ($vpnCandidate -and $TimeZoneEnforced -and $IranHold -and $TimeZoneSynced -and $ClaudeProcesses.Count -eq 0) {
        Write-StatusLine 'STANDBY: Iran time is restored. Press [T] to prepare New York before opening Claude.' Yellow
    }
    elseif ($vpnCandidate -and -not $TimeZoneEnforced) {
        Write-StatusLine 'READY: VPN routing is verified. Internet and application traffic are not verified.' Yellow
    }
    elseif ($vpnCandidate -and $CurrentTimeZone -eq $RequiredTimeZone) {
        if ($TimeZoneChangedTo -eq $RequiredTimeZone) {
            Write-StatusLine 'READY: Time zone changed to New York. You can open Claude now.' Green
        }
        else {
            Write-StatusLine 'READY: VPN routing and New York time zone observed. Internet and application traffic are not verified.' Yellow
        }
    }
    elseif (-not $vpnCandidate -and -not $TimeZoneEnforced) {
        Write-StatusLine 'PROCESS POLICY: VPN routing is not verified. Claude is stopped; network traffic is not blocked.' Red
    }
    elseif (-not $vpnCandidate -and $TimeZoneSynced) {
        Write-StatusLine 'PROCESS POLICY: Tehran time is restored; Claude is stopped until VPN routing is verified.' Red
    }
    else {
        Write-StatusLine ''
    }

    Write-StatusLine ''
    if ($ClaudeProcesses.Count -eq 0) {
        Write-StatusLine 'Options: [K] Kill   [T] Prepare New York   [I] Restore Iran   [X] Exit'
    }
    else {
        Write-StatusLine 'Options: [K] Kill   [T] Prepare New York   [X] Exit'
    }
    Write-StatusLine 'Monitor keeps refreshing automatically.'
}

function Invoke-SelfTest {
    $networkSample = New-NetworkObservation -Kind vpn -Status VERIFIED -Source self-test -ReasonCode route-interface-correlated -ObservedAt 100 -ValidFor 50 -Generation 1
    if ((Get-NetworkObservationStatus -Observation $networkSample -Now 120 -Generation 1) -ne 'VERIFIED') { throw 'Fresh network observation failed.' }
    if ((Get-NetworkObservationStatus -Observation $networkSample -Now 151 -Generation 1) -ne 'STALE') { throw 'Expired network observation failed.' }
    if ((Get-NetworkPolicyDecision -VpnObservation $networkSample -Now 120 -Generation 1).Action -ne 'AllowProcess') { throw 'Network policy verified transition failed.' }
    $protectionSample = New-NetworkObservation -Kind protection -Status UNAVAILABLE -Source self-test -ReasonCode adapter-unavailable -ObservedAt 100 -ValidFor 50 -Generation 1
    if ((Get-NetworkObservationStatus -Observation $protectionSample -Now 120 -Generation 1) -ne 'UNAVAILABLE') { throw 'Enforcement availability transition failed.' }
    $diagnosticSchedule = New-NetworkDiagnosticSchedule
    if (-not (Start-NetworkDiagnosticSchedule -Schedule $diagnosticSchedule -Now 100 -Generation 1 -Interval 50)) { throw 'Diagnostic schedule start failed.' }
    if (Complete-NetworkDiagnosticSchedule -Schedule $diagnosticSchedule -Now 151 -Generation 1 -Timeout 50) { throw 'Diagnostic timeout was accepted.' }
    if (-not (Complete-NetworkDiagnosticSchedule -Schedule $diagnosticSchedule -Now 120 -Generation 1 -Timeout 50)) { throw 'Diagnostic completion failed.' }
    $lifecycle = New-NetworkLifecycleState
    $lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason network-event -Now 100 -DebounceMilliseconds 250
    if ($lifecycle.Generation -ne 1 -or -not $lifecycle.PendingRevalidation) { throw 'Lifecycle invalidation failed.' }
    $lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason network-event -Now 200 -DebounceMilliseconds 250
    if ($lifecycle.Generation -ne 1) { throw 'Lifecycle event coalescing failed.' }
    $lifecycle = Update-NetworkLifecycleState -State $lifecycle -Reason resume-detected -Now 200 -DebounceMilliseconds 250
    if ($lifecycle.Generation -ne 2) { throw 'Lifecycle resume generation failed.' }

    $claudeSample = [pscustomobject]@{
        ProcessId  = 10001
        Name       = 'Claude.exe'
        ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude.exe'
        CreationDate = '20261203160000.000000+000'
    }
    $commandSample = [pscustomobject]@{
        ProcessId  = 10002
        Name       = 'node.exe'
        ExecutablePath = 'C:\tools\node.exe'
        CreationDate = '20261203160000.000000+000'
    }
    $helperSample = [pscustomobject]@{
        ProcessId  = 10004
        Name       = 'Claude Helper.exe'
        ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude Helper.exe'
        CreationDate = '20261203160000.000000+000'
    }
    $otherSample = [pscustomobject]@{
        ProcessId  = 10003
        Name       = 'notepad.exe'
        ExecutablePath = 'C:\Windows\notepad.exe'
        CreationDate = '20261203160000.000000+000'
    }
    $vpnSample = [pscustomobject]@{
        Name                 = 'WireGuard Tunnel'
        InterfaceDescription = 'WireGuard Tunnel Adapter'
    }
    $ethernetSample = [pscustomobject]@{
        Name                 = 'Ethernet'
        InterfaceDescription = 'Intel Ethernet Controller'
    }

    $sampleInstallLocation = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc'
    if (-not (Test-ClaudeProcess -Process $claudeSample -ApprovedInstallLocations @($sampleInstallLocation))) { throw 'Verified desktop identity detection failed.' }
    if (Test-ClaudeProcess -Process $commandSample -ApprovedInstallLocations @($sampleInstallLocation)) { throw 'Command-line false-positive rejection failed.' }
    if (Test-ClaudeProcess -Process $helperSample -ApprovedInstallLocations @($sampleInstallLocation)) { throw 'Unsupported helper rejection failed.' }
    if (Test-ClaudeProcess -Process $otherSample -ApprovedInstallLocations @($sampleInstallLocation)) { throw 'Unrelated process detection failed.' }
    if (-not (Test-VpnAdapter $vpnSample)) { throw 'VPN adapter detection failed.' }
    if (Test-VpnAdapter $ethernetSample) { throw 'Unrelated adapter detection failed.' }
    if ((Get-TargetTimeZone $true $false $false) -ne $RequiredTimeZone) { throw 'VPN time-zone target failed.' }
    if ((Get-TargetTimeZone $true $true $false) -ne $HomeTimeZone) { throw 'Iran hold target failed.' }
    if ((Get-TargetTimeZone $true $true $true) -ne $RequiredTimeZone) { throw 'Claude release of Iran hold failed.' }
    if ((Get-TargetTimeZone $false $false $false) -ne $HomeTimeZone) { throw 'Disconnected time-zone target failed.' }
    if ((Get-TargetTimeZone $false $true $false) -ne $HomeTimeZone) { throw 'Disconnected Iran hold target failed.' }
    if ((Get-TargetTimeZone $false $true $true) -ne $HomeTimeZone) { throw 'Disconnected Claude target failed.' }
    if ((Get-TimeZoneMismatchAction $false) -ne 'Prompt') { throw 'Initial time-zone prompt action failed.' }
    if ((Get-TimeZoneMismatchAction $true) -ne 'Change') { throw 'Authorized automatic time-zone action failed.' }
    Write-Host 'Claude Watch Windows self-test passed.' -ForegroundColor Green
}

if ($SelfTest) {
    Invoke-SelfTest
    exit 0
}

function Start-ClaudeWatch {
param([switch]$NoTimeZone)

$originalCursorVisible = [Console]::CursorVisible
$exitRequested = $false
$timeZoneAttemptedFor = $null
$timeZoneChangedTo = $null
$timeZoneChangeFailed = $false
$timeZoneChangeAuthorized = $false
$timeZoneEnforcement = -not $NoTimeZone
$iranHold = $false
$networkGeneration = 0
$networkDiagnosticSchedule = New-NetworkDiagnosticSchedule
$networkLifecycle = New-NetworkLifecycleState
$networkFingerprint = $null
$lifecycleSubscriptions = @(Register-ClaudeWatchLifecycleSubscriptions)
$lifecycleSubscriptionFailureReported = $false
$publicIpv4Observation = New-PublicIpObservation -Family ipv4 -Status DISABLED -Current '' -Previous '' -ObservedAt 0 -ValidFor 0 -Source phase-08 -Generation 0 -ReasonCode monitoring-disabled
$publicIpv6Observation = New-PublicIpObservation -Family ipv6 -Status DISABLED -Current '' -Previous '' -ObservedAt 0 -ValidFor 0 -Source phase-08 -Generation 0 -ReasonCode monitoring-disabled
$qualityIpv4Observation = New-QualityObservation -Family ipv4 -Destination $QualityIpv4Destination -Status DISABLED -Classification UNKNOWN -Stability UNKNOWN -Sent 0 -Replies 0 -Timeouts 0 -Errors 0 -Cancelled 0 -MedianRttMilliseconds $null -JitterMilliseconds $null -LossPercent $null -LastSuccessAt 0 -ObservedAt 0 -ValidFor 0 -Generation 0 -ReasonCode monitoring-disabled
$qualityIpv6Observation = New-QualityObservation -Family ipv6 -Destination $QualityIpv6Destination -Status DISABLED -Classification UNKNOWN -Stability UNKNOWN -Sent 0 -Replies 0 -Timeouts 0 -Errors 0 -Cancelled 0 -MedianRttMilliseconds $null -JitterMilliseconds $null -LossPercent $null -LastSuccessAt 0 -ObservedAt 0 -ValidFor 0 -Generation 0 -ReasonCode monitoring-disabled

try {
    [Console]::Clear()
    [Console]::CursorVisible = $false

    while (-not $exitRequested) {
        $claudeProcesses = @(Get-ClaudeProcesses)
        $networkNow = Get-NetworkNowMilliseconds
        $lifecycleReason = Receive-ClaudeWatchLifecycleReason
        if ($null -eq $lifecycleReason -and $lifecycleSubscriptions.Count -eq 0 -and -not $lifecycleSubscriptionFailureReported) {
            $lifecycleReason = 'monitor-subscription-failed'
            $lifecycleSubscriptionFailureReported = $true
        }
        if ($null -ne $lifecycleReason) {
            $networkLifecycle = Update-NetworkLifecycleState -State $networkLifecycle -Reason $lifecycleReason -Now $networkNow -DebounceMilliseconds $NetworkEventDebounceMilliseconds
            Stop-NetworkDiagnosticSchedule -Schedule $networkDiagnosticSchedule
        }
        $networkGeneration = $networkLifecycle.Generation
        $networkState = Get-NetworkState -ObservedAt $networkNow -Generation $networkGeneration
        $currentFingerprint = '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $networkState.Vpn.Status, $networkState.Vpn.ReasonCode, $networkState.Routing.Status, $networkState.Routing.ReasonCode, $networkState.DnsConfigurationSummary.ResolverCount, $networkState.DnsConfigurationSummary.Ipv4Count, $networkState.DnsConfigurationSummary.Ipv6Count, $networkState.DnsConfigurationSummary.ScopedCount
        if ($null -ne $networkFingerprint -and $currentFingerprint -ne $networkFingerprint) {
            $networkLifecycle = Update-NetworkLifecycleState -State $networkLifecycle -Reason 'network-fingerprint-changed' -Now $networkNow -DebounceMilliseconds $NetworkEventDebounceMilliseconds
            $networkGeneration = $networkLifecycle.Generation
            Stop-NetworkDiagnosticSchedule -Schedule $networkDiagnosticSchedule
            $networkState = Get-NetworkState -ObservedAt $networkNow -Generation $networkGeneration
        }
        $networkFingerprint = $currentFingerprint
        $networkLifecycle = Complete-NetworkLifecycleRevalidation -State $networkLifecycle
        if ($PublicIpMonitoring -eq 'disabled') {
            $publicIpv4Observation = Set-PublicIpObservationUnavailable $publicIpv4Observation DISABLED monitoring-disabled $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
            $publicIpv6Observation = Set-PublicIpObservationUnavailable $publicIpv6Observation DISABLED monitoring-disabled $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
        }
        elseif (Test-PublicIpProbeAllowed $networkState.Vpn $networkState.Routing $networkState.Protection $networkNow $networkGeneration) {
            # No validated WFP adapter exists in this scope.  Do not add a
            # route-only HTTP path merely because the setting is enabled.
            $publicIpv4Observation = Set-PublicIpObservationUnavailable $publicIpv4Observation UNAVAILABLE public-ip-worker-unavailable $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
            $publicIpv6Observation = Set-PublicIpObservationUnavailable $publicIpv6Observation UNAVAILABLE public-ip-worker-unavailable $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
        }
        else {
            $publicIpv4Observation = Set-PublicIpObservationUnavailable $publicIpv4Observation UNAVAILABLE enforcement-or-route-unverified $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
            $publicIpv6Observation = Set-PublicIpObservationUnavailable $publicIpv6Observation UNAVAILABLE enforcement-or-route-unverified $networkNow $NetworkObservationFreshMilliseconds $networkGeneration
        }
        if ($QualityMonitoring -eq 'disabled') {
            $qualityIpv4Observation = Set-QualityUnavailable $qualityIpv4Observation DISABLED monitoring-disabled $networkNow $networkGeneration
            $qualityIpv6Observation = Set-QualityUnavailable $qualityIpv6Observation DISABLED monitoring-disabled $networkNow $networkGeneration
        }
        elseif (Test-PublicIpProbeAllowed $networkState.Vpn $networkState.Routing $networkState.Protection $networkNow $networkGeneration) {
            # No validated WFP adapter exists in this scope.  Do not add a
            # route-only Test-Connection path merely because this is enabled.
            $qualityIpv4Observation = Set-QualityUnavailable $qualityIpv4Observation UNAVAILABLE quality-worker-unavailable $networkNow $networkGeneration
            $qualityIpv6Observation = Set-QualityUnavailable $qualityIpv6Observation UNAVAILABLE quality-worker-unavailable $networkNow $networkGeneration
        }
        else {
            $qualityIpv4Observation = Set-QualityUnavailable $qualityIpv4Observation UNAVAILABLE enforcement-or-route-unverified $networkNow $networkGeneration
            $qualityIpv6Observation = Set-QualityUnavailable $qualityIpv6Observation UNAVAILABLE enforcement-or-route-unverified $networkNow $networkGeneration
        }
        $networkPolicy = Get-NetworkPolicyDecision -VpnObservation $networkState.Vpn -Now $networkNow -Generation $networkGeneration
        $vpnCandidate = ($networkPolicy.Action -eq 'AllowProcess')
        $autoKilled = $false
        $autoKillReason = $null
        $currentTimeZone = (Get-TimeZone).Id
        if ($claudeProcesses.Count -gt 0) {
            $iranHold = $false
        }

        $targetTimeZone = Get-TargetTimeZone $vpnCandidate $iranHold ($claudeProcesses.Count -gt 0)
        $timeZoneSynced = ($currentTimeZone -eq $targetTimeZone)

        if ($timeZoneSynced) {
            $timeZoneAttemptedFor = $null
            $timeZoneChangeFailed = $false
        }

        if ($claudeProcesses.Count -gt 0 -and $networkPolicy.Action -eq 'StopProcess') {
            $terminationResult = Stop-ClaudeProcesses
            $autoKilled = $true
            $autoKillReason = 'legacy VPN evidence is not positive ({0}; {1})' -f $networkPolicy.ReasonCode, (Format-ClaudeTerminationResult $terminationResult)
            $claudeProcesses = @(Get-ClaudeProcesses)
        }

        if ($timeZoneEnforcement -and -not $timeZoneSynced -and $timeZoneAttemptedFor -ne $targetTimeZone) {
            $timeZoneAttemptedFor = $targetTimeZone
            $timeZoneAction = Get-TimeZoneMismatchAction $timeZoneChangeAuthorized
            if ($timeZoneAction -eq 'Prompt') {
                $timeZoneAction = Request-TimeZoneAction -CurrentTimeZone $currentTimeZone -TargetTimeZone $targetTimeZone
            }
            switch ($timeZoneAction) {
                'Skip' {
                    $timeZoneEnforcement = $false
                    $timeZoneChangeFailed = $false
                }
                'Exit' {
                    $exitRequested = $true
                }
                'Change' {
                    # One explicit approval applies to automatic corrections
                    # for the remainder of this monitor session.
                    $timeZoneChangeAuthorized = $true
                    if ($claudeProcesses.Count -gt 0) {
                        $terminationResult = Stop-ClaudeProcesses
                        $autoKilled = $true
                        $autoKillReason = "time-zone protection requires $RequiredTimeZone ({0})" -f (Format-ClaudeTerminationResult $terminationResult)
                        $claudeProcesses = @(Get-ClaudeProcesses)
                    }

                    if (Set-ClaudeWatchTimeZone $targetTimeZone) {
                        $currentTimeZone = (Get-TimeZone).Id
                        $timeZoneSynced = $true
                        $timeZoneChangedTo = $targetTimeZone
                        $timeZoneChangeFailed = $false
                    }
                    else {
                        $currentTimeZone = (Get-TimeZone).Id
                        $timeZoneChangeFailed = $true
                    }
                }
            }
        }

        if ($exitRequested) {
            continue
        }

        if ($claudeProcesses.Count -gt 0 -and $vpnCandidate -and $timeZoneEnforcement -and
            $currentTimeZone -ne $RequiredTimeZone) {
            $terminationResult = Stop-ClaudeProcesses
            $autoKilled = $true
            $autoKillReason = "the time zone is $currentTimeZone, not $RequiredTimeZone ({0})" -f (Format-ClaudeTerminationResult $terminationResult)
            $claudeProcesses = @(Get-ClaudeProcesses)
        }

        Show-Status -ClaudeProcesses $claudeProcesses -VpnObservation $networkState.Vpn -ProtectionObservation $networkState.Protection -DnsConfigurationObservation $networkState.DnsConfiguration -DnsConfigurationSummary $networkState.DnsConfigurationSummary -DnsLeakObservation $networkState.DnsLeak -TrafficObservation $networkState.Traffic -PublicIpv4Observation $publicIpv4Observation -PublicIpv6Observation $publicIpv6Observation -QualityIpv4Observation $qualityIpv4Observation -QualityIpv6Observation $qualityIpv6Observation -NetworkNow $networkNow -NetworkGeneration $networkGeneration -NetworkLifecycle $networkLifecycle -NetworkPolicy $networkPolicy -AutoKilled $autoKilled `
            -AutoKillReason $autoKillReason -CurrentTimeZone $currentTimeZone `
            -TargetTimeZone $targetTimeZone -TimeZoneSynced $timeZoneSynced `
            -TimeZoneChangeFailed $timeZoneChangeFailed -TimeZoneChangedTo $timeZoneChangedTo `
            -TimeZoneEnforced $timeZoneEnforcement -IranHold $iranHold

        $deadline = (Get-NetworkNowMilliseconds) + ($RefreshSeconds * 1000)
        :waitLoop while ((Get-NetworkNowMilliseconds) -lt $deadline) {
            if ([Console]::KeyAvailable) {
                $key = [Console]::ReadKey($true).Key
                switch ($key) {
                    'K' {
                        $null = Stop-ClaudeProcesses
                        break waitLoop
                    }
                    'T' {
                        $timeZoneEnforcement = $true
                        $iranHold = $false
                        $timeZoneAttemptedFor = $null
                        $timeZoneChangedTo = $null
                        break waitLoop
                    }
                    'I' {
                        if ($claudeProcesses.Count -eq 0) {
                            $timeZoneEnforcement = $true
                            $iranHold = $true
                            $timeZoneAttemptedFor = $null
                            $timeZoneChangedTo = $null
                        }
                        break waitLoop
                    }
                    'X' {
                        $exitRequested = $true
                        break waitLoop
                    }
                    'Q' {
                        $exitRequested = $true
                        break waitLoop
                    }
                }
            }

            Start-Sleep -Milliseconds 100
        }
    }
}
finally {
    Stop-NetworkDiagnosticSchedule -Schedule $networkDiagnosticSchedule
    Unregister-ClaudeWatchLifecycleSubscriptions -Subscriptions $lifecycleSubscriptions
    [Console]::CursorVisible = $originalCursorVisible
    Write-Host 'Monitor stopped.' -ForegroundColor Cyan
}
}

if ($MyInvocation.InvocationName -ne '.') {
    Start-ClaudeWatch -NoTimeZone:$NoTimeZone
}
