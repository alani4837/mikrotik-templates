# MikroTik Network Health Check Scripts

######## Comprehensive Health Check Script ########
/system script
add name="health-check" source={
    :local report "Network Health Check Report\r\n"
    :local criticalIssues 0
    :set report ($report . "Time: " . [/system clock get time] . "\r\n\r\n")

    # CPU Load Check
    :local cpuLoad [/system resource get cpu-load]
    :set report ($report . "CPU Load: $cpuLoad%\r\n")
    :if ($cpuLoad > 80) do={
        :set criticalIssues ($criticalIssues + 1)
        :set report ($report . "WARNING: High CPU usage detected\r\n")
    }

    # Memory Check
    :local memoryTotal [/system resource get total-memory]
    :local memoryFree [/system resource get free-memory]
    :local memoryUsage (100 - (($memoryFree * 100) / $memoryTotal))
    :set report ($report . "Memory Usage: $memoryUsage%\r\n")
    :if ($memoryUsage > 90) do={
        :set criticalIssues ($criticalIssues + 1)
        :set report ($report . "WARNING: High memory usage detected\r\n")
    }

    # Disk Space Check
    :local diskTotal [/system resource get total-hdd-space]
    :local diskFree [/system resource get free-hdd-space]
    :local diskUsage (100 - (($diskFree * 100) / $diskTotal))
    :set report ($report . "Disk Usage: $diskUsage%\r\n")
    :if ($diskUsage > 90) do={
        :set criticalIssues ($criticalIssues + 1)
        :set report ($report . "WARNING: High disk usage detected\r\n")
    }

    # Interface Status Check
    :set report ($report . "\r\nInterface Status:\r\n")
    :foreach interface in=[/interface find] do={
        :local ifname [/interface get $interface name]
        :local ifstatus [/interface get $interface running]
        :if ($ifstatus = false) do={
            :set criticalIssues ($criticalIssues + 1)
            :set report ($report . "WARNING: Interface $ifname is down\r\n")
        } else={
            :set report ($report . "Interface $ifname is up\r\n")
        }
    }

    # DNS Check
    :set report ($report . "\r\nDNS Check:\r\n")
    :do {
        :resolve "google.com"
        :set report ($report . "DNS resolution working\r\n")
    } on-error={
        :set criticalIssues ($criticalIssues + 1)
        :set report ($report . "WARNING: DNS resolution failed\r\n")
    }

    # Gateway Ping Check
    :local gateway [/ip route get [find default=yes] gateway]
    :set report ($report . "\r\nGateway Check:\r\n")
    :do {
        :local pingResult [/ping $gateway count=4]
        :if ($pingResult = 0) do={
            :set criticalIssues ($criticalIssues + 1)
            :set report ($report . "WARNING: Gateway $gateway not responding\r\n")
        } else={
            :set report ($report . "Gateway $gateway responding\r\n")
        }
    } on-error={
        :set criticalIssues ($criticalIssues + 1)
        :set report ($report . "WARNING: Gateway ping failed\r\n")
    }

    # DHCP Lease Check
    :set report ($report . "\r\nDHCP Status:\r\n")
    :local dhcpLeases [/ip dhcp-server lease print count-only]
    :set report ($report . "Active DHCP leases: $dhcpLeases\r\n")

    # PPP Connection Check (if applicable)
    :if ([/interface ppp-client find] != "") do={
        :set report ($report . "\r\nPPP Status:\r\n")
        :foreach ppp in=[/interface ppp-client find] do={
            :local pppname [/interface ppp-client get $ppp name]
            :local pppstatus [/interface ppp-client get $ppp running]
            :if ($pppstatus = false) do={
                :set criticalIssues ($criticalIssues + 1)
                :set report ($report . "WARNING: PPP connection $pppname is down\r\n")
            } else={
                :set report ($report . "PPP connection $pppname is up\r\n")
            }
        }
    }

    # VPN Check (if applicable)
    :if ([/interface ovpn-server find] != "") do={
        :set report ($report . "\r\nVPN Status:\r\n")
        :local vpnClients [/interface ovpn-server print count-only]
        :set report ($report . "Active VPN clients: $vpnClients\r\n")
    }

    # System Temperature Check (if supported)
    :if ([/system health find] != "") do={
        :local temp [/system health get temperature]
        :set report ($report . "\r\nSystem Temperature: $temp C\r\n")
        :if ($temp > 70) do={
            :set criticalIssues ($criticalIssues + 1)
            :set report ($report . "WARNING: High system temperature detected\r\n")
        }
    }

    # Send report based on severity
    :if ($criticalIssues > 0) do={
        /tool e-mail send to="<ADMIN-EMAIL>" subject="ALERT: Network Health Issues Detected" \
            body=$report
    } else={
        /tool e-mail send to="<ADMIN-EMAIL>" subject="Network Health Check Report" \
            body=$report
    }

    # Log results
    :log info "Health check completed. Critical issues found: $criticalIssues"
}

######## Quick Health Check Script ########
/system script
add name="quick-health-check" source={
    :local criticalIssues 0
    :local report "Quick Health Check Results:\r\n"

    # Essential checks only
    :local cpuLoad [/system resource get cpu-load]
    :local memoryFree [/system resource get free-memory]
    :local uptime [/system resource get uptime]

    :if ($cpuLoad > 80) do={ :set criticalIssues ($criticalIssues + 1) }
    :if ($memoryFree < 10000000) do={ :set criticalIssues ($criticalIssues + 1) }

    :foreach interface in=[/interface find running=no] do={
        :set criticalIssues ($criticalIssues + 1)
    }

    :if ($criticalIssues > 0) do={
        /tool e-mail send to="<ADMIN-EMAIL>" subject="ALERT: Quick Health Check Failed" \
            body="Critical issues detected: $criticalIssues"
    }
}

######## Connection Quality Check Script ########
/system script
add name="connection-quality" source={
    :local targets {"8.8.8.8"; "1.1.1.1"; "<ISP-GATEWAY>"}
    :local report "Connection Quality Report:\r\n\r\n"
    
    :foreach target in=$targets do={
        :local pingMin 0
        :local pingAvg 0
        :local pingMax 0
        :local lossPercent 0
        
        :set report ($report . "Testing $target:\r\n")
        
        :do {
            :local pingResult [/ping $target count=10 as-value]
            :set pingMin ($pingResult->"min-rtt")
            :set pingAvg ($pingResult->"avg-rtt")
            :set pingMax ($pingResult->"max-rtt")
            :set lossPercent ($pingResult->"packet-loss")
            
            :set report ($report . "Min/Avg/Max: $pingMin/$pingAvg/$pingMax ms\r\n")
            :set report ($report . "Packet Loss: $lossPercent%\r\n\r\n")
            
            :if ($lossPercent > 20) do={
                :log warning "High packet loss to $target: $lossPercent%"
            }
        } on-error={
            :set report ($report . "Failed to ping $target\r\n\r\n")
            :log error "Failed to ping $target"
        }
    }
    
    /tool e-mail send to="<ADMIN-EMAIL>" subject="Connection Quality Report" \
        body=$report
}

######## Schedule Health Checks ########
/system scheduler
# Regular full health check
add interval=1h name=hourly-health-check on-event=health-check \
    start-time=00:00:00

# Quick health check every 5 minutes
add interval=5m name=quick-health-check on-event=quick-health-check \
    start-time=00:00:00

# Connection quality check every 30 minutes
add interval=30m name=connection-quality-check on-event=connection-quality \
    start-time=00:15:00