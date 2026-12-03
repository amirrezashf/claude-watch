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
Assert-True (Test-ClaudeProcessName -Name 'Claude Helper.exe') 'Claude helper process name'
Assert-True (-not (Test-ClaudeProcessName -Name 'node.exe')) 'unrelated process name'
Assert-True (-not (Test-ClaudeProcessName -Name 'node.exe C:\tools\claude-helper.js')) 'command-line text is not a process name'

$selected = @(Select-ClaudeProcesses -Processes $Fixtures.CimProcesses -CurrentProcessId 101)
Assert-Equal 1 $selected.Count 'current process exclusion and fixture selection'
Assert-Equal 102 $selected[0].ProcessId 'helper process selected'

$fallback = @(Get-ClaudeProcesses -CimProvider { throw 'CIM unavailable' } -ProcessProvider {
    @(
        [pscustomobject]@{ Id = 201; ProcessName = 'Claude' },
        [pscustomobject]@{ Id = 202; ProcessName = 'notepad' }
    )
} -CurrentProcessId 999)
Assert-Equal 1 $fallback.Count 'CIM failure falls back to process provider'
Assert-Equal 201 $fallback[0].ProcessId 'fallback process value'

$unavailable = @(Get-ClaudeProcesses -CimProvider { throw 'CIM unavailable' } -ProcessProvider { throw 'process provider unavailable' })
Assert-Equal 0 $unavailable.Count 'unavailable process providers are empty'

$vpnStatus = Get-VpnStatus -CommandAvailable { param($Name) $Name -eq 'Get-VpnConnection' } -VpnConnectionProvider {
    param($AllUser)
    $Fixtures.VpnConnections
} -NetAdapterProvider { throw 'not called' } -CimAdapterProvider { throw 'not called' }
Assert-Equal 'Connected: Fixture VPN' $vpnStatus 'VPN connection fixture'

$adapterStatus = Get-VpnStatus -CommandAvailable { param($Name) $Name -eq 'Get-NetAdapter' } -VpnConnectionProvider { throw 'not called' } -NetAdapterProvider {
    [pscustomobject]$Fixtures.VpnAdapter
} -CimAdapterProvider { throw 'not called' }
Assert-Equal 'Connected (active adapter: WireGuard Tunnel)' $adapterStatus 'adapter fallback fixture'

$noVpn = Get-VpnStatus -CommandAvailable { param($Name) $true } -VpnConnectionProvider { throw 'VPN command unavailable' } -NetAdapterProvider { throw 'adapter command unavailable' } -CimAdapterProvider { throw 'CIM unavailable' }
Assert-Equal $null $noVpn 'unavailable VPN commands'
Assert-True (Test-VpnAdapter ([pscustomobject]$Fixtures.VpnAdapter)) 'VPN adapter matching'
Assert-True (-not (Test-VpnAdapter ([pscustomobject]$Fixtures.EthernetAdapter))) 'Ethernet adapter rejection'

Assert-Equal 'Eastern Standard Time' (Get-TargetTimeZone 'Connected: Fixture VPN' $false $false) 'connected time-zone target'
Assert-Equal 'Iran Standard Time' (Get-TargetTimeZone $null $false $true) 'disconnected time-zone target'
Assert-Equal 'Prompt' (Get-TimeZoneMismatchAction $false) 'unauthorized time-zone action'
Assert-Equal 'Change' (Get-TimeZoneMismatchAction $true) 'authorized time-zone action'

$stopped = New-Object System.Collections.ArrayList
$sleepCalls = 0
Stop-ClaudeProcesses -ProcessProvider {
    @([pscustomobject]@{ ProcessId = 401 })
} -StopProvider {
    param($ProcessId)
    [void]$stopped.Add($ProcessId)
} -SleepProvider {
    $script:sleepCalls++
} | Out-Null
Assert-Equal '401,401' ($stopped -join ',') 'mock termination dispatch'
Assert-Equal 1 $sleepCalls 'mock termination retry delay'

if ($Failures -gt 0) {
    exit 1
}

Write-Host 'Claude Watch Windows fixture tests passed.' -ForegroundColor Green
