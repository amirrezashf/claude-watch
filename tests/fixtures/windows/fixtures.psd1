@{
    CimProcesses = @(
        @{ ProcessId = 101; Name = 'Claude.exe' },
        @{ ProcessId = 102; Name = 'Claude Helper.exe' },
        @{ ProcessId = 103; Name = 'node.exe' }
    )
    VpnConnections = @(
        @{ Name = 'Fixture VPN'; ConnectionStatus = 'Connected' }
    )
    VpnAdapter = @{ Name = 'WireGuard Tunnel'; InterfaceDescription = 'WireGuard Tunnel Adapter'; Status = 'Up'; NetConnectionStatus = 2 }
    EthernetAdapter = @{ Name = 'Ethernet'; InterfaceDescription = 'Ethernet Controller'; Status = 'Up'; NetConnectionStatus = 2 }
}
