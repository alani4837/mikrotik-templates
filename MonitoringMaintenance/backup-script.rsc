# MikroTik Backup Automation Scripts

######## Complete Backup Script ########
/system script
add name="complete-backup" source={
    :local backupName
    :local exportName
    
    # Get current date for filename
    :local date [/system clock get date]
    :local time [/system clock get time]
    :local datetime "$date-$time"
    :set datetime ([:pick $datetime 0 [:find $datetime "/"]] . \
        [:pick $datetime ([:find $datetime "/"] + 1) [:find $datetime "/" 1]] . \
        [:pick $datetime ([:find $datetime "/" 1] + 1) [:len $datetime]])
    
    # Create backup filename with date
    :set backupName ("backup-" . $datetime . ".backup")
    :set exportName ("config-" . $datetime . ".rsc")
    
    # Create system backup
    /system backup save name=$backupName
    :log info "System backup created: $backupName"
    
    # Export configuration
    /export file=$exportName
    :log info "Configuration exported: $exportName"
    
    # Optional: Send via email
    :delay 5s
    /tool e-mail send to="<ADMIN-EMAIL>" subject=("Router Backup " . \
        [/system identity get name]) file=$backupName
    /tool e-mail send to="<ADMIN-EMAIL>" subject=("Router Config " . \
        [/system identity get name]) file=$exportName
    
    # Optional: Upload to FTP server
    /tool fetch address=<FTP-SERVER> user=<FTP-USER> password=<FTP-PASSWORD> \
        src-path=$backupName dst-path=("/backup/" . $backupName) mode=ftp \
        upload=yes
    
    # Clean up old backups (keep last 7 days)
    :local backupFiles [/file find name~"backup-"]
    :local configFiles [/file find name~"config-"]
    
    :foreach backupFile in=$backupFiles do={
        :local filename [/file get $backupFile name]
        :local filedate [:pick $filename 7 17]
        :local fileage
        :set fileage (([:pick $datetime 0 10] - [:pick $filedate 0 10]))
        :if ($fileage > 7) do={
            /file remove $backupFile
            :log info "Removed old backup: $filename"
        }
    }
    
    :foreach configFile in=$configFiles do={
        :local filename [/file get $configFile name]
        :local filedate [:pick $filename 7 17]
        :local fileage
        :set fileage (([:pick $datetime 0 10] - [:pick $filedate 0 10]))
        :if ($fileage > 7) do={
            /file remove $configFile
            :log info "Removed old config: $filename"
        }
    }
}

######## Pre-Change Backup Script ########
/system script
add name="pre-change-backup" source={
    :local changeName "PRE-CHANGE-$[/system identity get name]"
    
    # Create specific backup and export
    /system backup save name=($changeName . ".backup")
    /export file=($changeName . ".rsc")
    
    :log info "Pre-change backup created: $changeName"
}

######## Scheduled Backup Script ########
/system script
add name="scheduled-backup" source={
    :local backupName
    
    # Weekly full backup
    :if ([/system clock get weekday] = "sunday") do={
        /system script run complete-backup
    } else={
        # Daily configuration export only
        :local date [/system clock get date]
        :local time [/system clock get time]
        :set backupName ("config-" . $date . "-" . $time . ".rsc")
        
        /export file=$backupName
        :log info "Daily configuration backup created: $backupName"
        
        # Send via email
        /tool e-mail send to="<ADMIN-EMAIL>" subject=("Daily Config " . \
            [/system identity get name]) file=$backupName
    }
}

######## Version Control Script ########
/system script
add name="version-control" source={
    :local currentVersion [/system package get [find name=routeros] version]
    :local lastVersion
    
    # Try to read last version from file
    :if ([/file find name="last-version.txt"] != "") do={
        :set lastVersion [/file get [find name="last-version.txt"] contents]
    } else={
        :set lastVersion $currentVersion
    }
    
    # If version changed, create backup
    :if ($currentVersion != $lastVersion) do={
        :log info "RouterOS version changed from $lastVersion to $currentVersion"
        
        # Create version-specific backup
        :local versionBackup ("backup-version-" . $currentVersion . ".backup")
        /system backup save name=$versionBackup
        
        # Create version-specific export
        :local versionExport ("config-version-" . $currentVersion . ".rsc")
        /export file=$versionExport
        
        # Update version file
        /file print file="last-version.txt" where contents=$currentVersion
        
        # Notify admin
        /tool e-mail send to="<ADMIN-EMAIL>" \
            subject=("RouterOS Updated: " . [/system identity get name]) \
            body=("RouterOS updated from $lastVersion to $currentVersion\r\n\
                Backups created: $versionBackup and $versionExport")
    }
}

######## Backup Verification Script ########
/system script
add name="verify-backup" source={
    :local backupFiles [/file find name~"backup-"]
    :local configFiles [/file find name~"config-"]
    :local report "Backup Verification Report\r\n\r\n"
    
    # Check backup files
    :foreach backupFile in=$backupFiles do={
        :local filename [/file get $backupFile name]
        :local size [/file get $backupFile size]
        
        :if ($size < 1000) do={
            :set report ($report . "WARNING: Backup file $filename may be corrupt \
                (size: $size bytes)\r\n")
        } else={
            :set report ($report . "OK: Backup file $filename (size: $size bytes)\r\n")
        }
    }
    
    # Check config files
    :foreach configFile in=$configFiles do={
        :local filename [/file get $configFile name]
        :local size [/file get $configFile size]
        
        :if ($size < 100) do={
            :set report ($report . "WARNING: Config file $filename may be corrupt \
                (size: $size bytes)\r\n")
        } else={
            :set report ($report . "OK: Config file $filename (size: $size bytes)\r\n")
        }
    }
    
    :log info $report
    /tool e-mail send to="<ADMIN-EMAIL>" subject="Backup Verification Report" \
        body=$report
}

######## Schedule Backup Tasks ########
/system scheduler
# Daily scheduled backup
add interval=1d name=daily-backup on-event=scheduled-backup start-time=23:00:00

# Weekly full backup
add interval=7d name=weekly-full-backup on-event="complete-backup" \
    start-time=22:00:00

# Daily backup verification
add interval=1d name=verify-backup on-event=verify-backup start-time=23:30:00

# Version control check
add interval=1d name=version-check on-event=version-control start-time=00:00:00