# MikroTik Bandwidth Monitoring Scripts

######## Interface Traffic Monitor ########
/system script
add name="interface-traffic-monitor" source={
    # Get current date and time
    :local datetime [/system clock get date]
    :set datetime ($datetime . " " . [/system clock get time])
    
    # Initialize report
    :local report "Bandwidth Usage Report - $datetime\r\n\r\n"
    
    # Collect interface statistics
    :foreach interface in=[/interface find] do={
        :local ifname [/interface get $interface name]
        :local rxbytes [/interface get $interface rx-byte]
        :local txbytes [/interface get $interface tx-byte]
        :local rxpackets [/interface get $interface rx-packet]
        :local txpackets [/interface get $interface tx-packet]
        
        # Convert to MB
        :local rxmb ($rxbytes / 1048576)
        :local txmb ($txbytes / 1048576)
        
        # Add to report
        :set report ($report . "Interface: $ifname\r\n")
        :set report ($report . "Received: $rxmb MB ($rxpackets packets)\r\n")
        :set report ($report . "Transmitted: $txmb MB ($txpackets packets)\r\n\r\n")
    }
    
    # Log report
    :log info $report
    
    # Email report if configured
    /tool e-mail send to="<ADMIN-EMAIL>" subject="Daily Bandwidth Report" \
        body=$report
}

######## Queue Monitor ########
/system script
add name="queue-monitor" source={
    :local report "Queue Usage Report\r\n\r\n"
    
    :foreach queue in=[/queue simple find] do={
        :local qname [/queue simple get $queue name]
        :local qtarget [/queue simple get $queue target]
        :local qbytes [/queue simple get $queue bytes]
        :local qrate [/queue simple monitor $queue once as-value]
        
        :set report ($report . "Queue: $qname\r\n")
        :set report ($report . "Target: $qtarget\r\n")
        :set report ($report . "Total Usage: $qbytes bytes\r\n")
        :set report ($report . "Current Rate: $qrate\r\n\r\n")
    }
    
    :log info $report
}

######## Top Users Monitor ########
/system script
add name="top-users-monitor" source={
    # Initialize arrays for storing data
    :local uploads [:toarray ""]
    :local downloads [:toarray ""]
    :local totalusage [:toarray ""]
    :local ips [:toarray ""]
    
    # Collect data from connection tracking
    :foreach c in=[/ip firewall connection tracking find] do={
        :local ipaddr [/ip firewall connection tracking get $c src-address]
        :local bytes [/ip firewall connection tracking get $c bytes]
        
        # Add to arrays
        :set ($uploads->$ipaddr) ($uploads->$ipaddr + $bytes)
        :set ($ips->$ipaddr) ""
    }
    
    # Sort and create report
    :local report "Top 10 Users by Bandwidth Usage\r\n\r\n"
    
    # Sort users by usage
    :local sorted [:toarray ""]
    :foreach ip,v in=$uploads do={
        :set ($sorted->$ip) $v
    }
    
    # Get top 10
    :local count 0
    :foreach ip,bytes in=$sorted do={
        :if ($count < 10) do={
            :set report ($report . "$ip: $bytes bytes\r\n")
        }
        :set count ($count + 1)
    }
    
    :log info $report
}

######## Bandwidth Alert Script ########
/system script
add name="bandwidth-alert" source={
    :local threshold 80
    
    :foreach interface in=[/interface find] do={
        :local ifname [/interface get $interface name]
        :local maxrx [/interface get $interface rx-byte]
        :local maxtx [/interface get $interface tx-byte]
        
        # Calculate percentage used
        :local rxpercent ($maxrx * 100 / $threshold)
        :local txpercent ($maxtx * 100 / $threshold)
        
        # Check if threshold exceeded
        :if ($rxpercent > $threshold) do={
            :log warning "High bandwidth usage on $ifname: RX at $rxpercent%"
            # Send email alert
            /tool e-mail send to="<ADMIN-EMAIL>" \
                subject="Bandwidth Alert - $ifname" \
                body="High bandwidth usage detected on $ifname\r\nRX Usage: $rxpercent%"
        }
        
        :if ($txpercent > $threshold) do={
            :log warning "High bandwidth usage on $ifname: TX at $txpercent%"
            # Send email alert
            /tool e-mail send to="<ADMIN-EMAIL>" \
                subject="Bandwidth Alert - $ifname" \
                body="High bandwidth usage detected on $ifname\r\nTX Usage: $txpercent%"
        }
    }
}

######## Schedule Monitoring Scripts ########
/system scheduler
# Daily interface traffic report
add interval=1d name=daily-traffic-report on-event=interface-traffic-monitor \
    start-time=00:00:00

# Hourly queue monitoring
add interval=1h name=hourly-queue-monitor on-event=queue-monitor \
    start-time=00:00:00

# Top users monitoring every 6 hours
add interval=6h name=top-users-monitor on-event=top-users-monitor \
    start-time=00:00:00

# Bandwidth alerts every 5 minutes
add interval=5m name=bandwidth-alert-check on-event=bandwidth-alert \
    start-time=00:00:00

######## Email Configuration ########
/tool e-mail
set address=<SMTP-SERVER> from=<FROM-EMAIL> password=<SMTP-PASSWORD> \
    port=587 start-tls=yes user=<SMTP-USER>