@{
    CimProcesses = @(
        @{ ProcessId = 101; Name = 'Claude.exe'; ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude.exe'; CreationDate = '20261203160000.000000+000' },
        @{ ProcessId = 102; Name = 'Claude.exe'; ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude.exe'; CreationDate = '20261203160100.000000+000' },
        @{ ProcessId = 103; Name = 'Claude Helper.exe'; ExecutablePath = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc\Claude Helper.exe'; CreationDate = '20261203160200.000000+000' },
        @{ ProcessId = 104; Name = 'node.exe'; ExecutablePath = 'C:\tools\node.exe'; CreationDate = '20261203160300.000000+000' },
        @{ ProcessId = 105; Name = 'Claude.exe'; ExecutablePath = 'C:\Temp\Claude.exe'; CreationDate = '20261203160400.000000+000' }
    )
    ClaudePackage = @{ PackageFamilyName = 'Claude_pzs8sxrjxfjjc'; InstallLocation = 'C:\Program Files\WindowsApps\Claude_1.0.0.0_x64__pzs8sxrjxfjjc' }
    VpnConnections = @(
        @{ Name = 'Fixture VPN'; ConnectionStatus = 'Connected' }
    )
    VpnAdapter = @{ Name = 'WireGuard Tunnel'; InterfaceDescription = 'WireGuard Tunnel Adapter'; Status = 'Up'; NetConnectionStatus = 2; InterfaceIndex = 42 }
    EthernetAdapter = @{ Name = 'Ethernet'; InterfaceDescription = 'Ethernet Controller'; Status = 'Up'; NetConnectionStatus = 2 }
    NetIPInterfaces = @(
        @{ InterfaceIndex = 42; AddressFamily = 'IPv4'; ConnectionState = 'Connected'; InterfaceMetric = 5 },
        @{ InterfaceIndex = 42; AddressFamily = 'IPv6'; ConnectionState = 'Connected'; InterfaceMetric = 5 },
        @{ InterfaceIndex = 7; AddressFamily = 'IPv4'; ConnectionState = 'Connected'; InterfaceMetric = 20 },
        @{ InterfaceIndex = 7; AddressFamily = 'IPv6'; ConnectionState = 'Connected'; InterfaceMetric = 20 }
    )
    NetIPAddresses = @(
        @{ InterfaceIndex = 42; AddressFamily = 'IPv4'; IPAddress = '10.8.0.2' },
        @{ InterfaceIndex = 42; AddressFamily = 'IPv6'; IPAddress = '2001:db8:42::2' }
    )
    NetRoutes = @(
        @{ InterfaceIndex = 42; AddressFamily = 'IPv4'; DestinationPrefix = '0.0.0.0/0'; RouteMetric = 5; State = 'Alive' },
        @{ InterfaceIndex = 42; AddressFamily = 'IPv6'; DestinationPrefix = '::/0'; RouteMetric = 5; State = 'Alive' },
        @{ InterfaceIndex = 7; AddressFamily = 'IPv4'; DestinationPrefix = '0.0.0.0/0'; RouteMetric = 50; State = 'Alive' },
        @{ InterfaceIndex = 7; AddressFamily = 'IPv6'; DestinationPrefix = '::/0'; RouteMetric = 50; State = 'Alive' }
    )
    DnsServerAddresses = @(
        @{ InterfaceIndex = 42; ServerAddresses = @('10.8.0.53', '2001:db8:53::53') },
        @{ InterfaceIndex = 7; ServerAddresses = @('127.0.0.1') }
    )
}
