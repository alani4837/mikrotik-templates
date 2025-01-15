# MikroTik Log Management and Export Scripts

######## Log Management Configuration ########
/system logging action
# Configure remote syslog server
add name=remote-syslog target=remote remote=<SYSLOG-SERVER> \
    remote-port=514 src-address=<ROUTER-IP>

# Configure local disk logging with rotation
add name=disk-detailed target=disk \
    disk-file-name=detailed-log disk-file-count=7 disk-lines-per-file=10000

# Configure memory logging for critical events
add name=memory-critical target=memory memory-lines=1000

######## Log Topics Configuration ########
/system logging
# Critical system events
add topics=system,error,critical action=memory-critical
add topics=system,error,critical action=remote-syslog

# Security events
add topics=firewall,warning,info action=disk-detailed
add topics=firewall,warning,info action=remote-syslog

# Interface events
add topics=interface action=disk-detailed
add topics=interface action=remote-syslog

# Authentication events
add topics=account action=disk-detailed
add topics=account action=remote-syslog

######## Log Export Script ########
/system script
add name="export-logs" source={
    :local date [/system clock get date]
    :local time [/system clock get time]
    :local datetime "$date-$time"
    
    # Format datetime for filename
    :set datetime ([:pick $datetime 0 [:find $datetime "/"]] . \
        [:pick $datetime ([:find $datetime "/"] + 1) [:find $datetime "/" 1]] . \
        [:pick $datetime ([:find $datetime "/" 1] + 1) [:len $datetime]])
    
    :local filename ("logs-" . $datetime . ".txt")
    
    # Export logs to file
    /log print file=$filename
    :delay 5s
    
    # Send logs via email
    /tool e-mail send to="<ADMIN-EMAIL>" subject=("Log Export " . \
        [/system identity get name]) file=$filename
    
    # Upload to FTP server if configured
    /tool fetch address=<FTP-SERVER> user=<FTP-USER> password=<FTP-PASSWORD> \
        src-path=$filename dst-path=("/logs/" . $filename) mode=ftp upload=yes
    
    # Clean up old log files
    /file remove [find name~"logs-" age-days>7]
}

######## Log Analysis Script ########
/system script
add name="analyze-logs" source={
    :local report "Log Analysis Report\r\n\r\n"
    :local errorCount 0
    :local warningCount 0
    :local criticalCount 0
    
    # Count different log types
    :foreach logEntry in=[/log find] do={
        :local message [/log get $logEntry message]
        :local topics [/log get $logEntry topics]
        
        :if ($topics ~ "error") do={
            :set errorCount ($errorCount + 1)
        }
        :if ($topics ~ "warning") do={
            :set warningCount ($warningCount + 1)
        }
        :if ($topics ~ "critical") do={
            :set criticalCount ($criticalCount + 1)
        }
    }
    
    # Create summary report
    :set report ($report . "Critical Events: $criticalCount\r\n")
    :set report ($report . "Errors: $errorCount\r\n")
    :set report ($report . "Warnings: $warningCount\r\n\r\n")
    
    # List critical events
    :set report ($report . "Recent Critical Events:\r\n")
    :foreach logEntry in=[/log find topics~"critical" limit=10] do={
        :local message [/log get $logEntry message]
        :local time [/log get $logEntry time]
        :set report ($report . "$time: $message\r\n")
    }
    
    # Send report
    /tool e-mail send to="<ADMIN-EMAIL>" subject="Log Analysis Report" \
        body=$report
}

######## Log Cleanup Script ########
/system script
add name="cleanup-logs" source={
    # Export logs before cleanup
    /system script run export-logs
    
    # Clear old logs
    /log print where time<[/system clock get time-24h]
    /log remove [find where time<[/system clock get time-24h]]
    
    :log info "Logs older than 24 hours have been cleaned up"
}

######## Schedule Log Management Tasks ########
/system scheduler
# Daily log export
add interval=1d name=daily-log-export on-event=export-logs \
    start-time=23:45:00

# Hourly log analysis
add interval=1h name=hourly-log-analysis on-event=analyze-logs \
    start-time=00:00:00

# Daily log cleanup
add interval=1d name=daily-log-cleanup on-event=cleanup-logs \
    start-time=23:30:00