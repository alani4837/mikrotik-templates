# MikroTik Backup Automation Scripts
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Email: set up /tool e-mail first (see bandwidth-monitor.rsc).
#   3. Check /system device-mode: it must allow scheduler, email and fetch.
#      Home routers block these at first.
#   4. If "/file print" shows a folder named "flash", set filePrefix to "flash/"
#      in every script. Files outside that folder are lost at a reboot.
#
# Two kinds of files are made:
#   backup-DATE-TIME.backup  Whole router, encrypted. Restore on the same router.
#   config-DATE-TIME.rsc     Readable text, without passwords and keys.

######## Complete Backup Script ########
/system script
add name="complete-backup" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local backupPassword "<BACKUP-PASSWORD>"
    :local filePrefix ""
    :local keepDays 7
    :local sendEmail true

    # Copy to an SFTP server: set sendSftp to true and fill in the values
    :local sendSftp false
    :local sftpUrl "sftp://<SFTP-SERVER>/backup/"
    :local sftpUser "<SFTP-USER>"
    :local sftpPassword "<SFTP-PASSWORD>"

    # Turns a date such as 2026-12-30 into a day number, so that dates can be
    # subtracted. The 1 in front keeps 08 and 09 from being read as bad numbers.
    :local dayNumber do={
        :local yearPart [:tonum [:pick $1 0 4]]
        :local monthPart ([:tonum ("1" . [:pick $1 5 7])] - 100)
        :local dayPart ([:tonum ("1" . [:pick $1 8 10])] - 100)
        :if ($monthPart < 3) do={
            :set yearPart ($yearPart - 1)
            :set monthPart ($monthPart + 12)
        }
        :local leapDays (($yearPart / 4) - ($yearPart / 100) + ($yearPart / 400))
        :return ((365 * $yearPart) + $leapDays + (((153 * $monthPart) - 457) / 5) + $dayPart)
    }

    :local routerName [/system identity get name]
    :local today [:tostr [/system clock get date]]
    :local now [:tostr [/system clock get time]]
    :local stamp ($today . "-" . [:pick $now 0 2] . [:pick $now 3 5] . [:pick $now 6 8])
    :local backupName ($filePrefix . "backup-" . $stamp)
    :local exportName ($filePrefix . "config-" . $stamp)

    /system backup save name=$backupName password=$backupPassword
    /export file=$exportName
    :delay 2s
    :set backupName ($backupName . ".backup")
    :set exportName ($exportName . ".rsc")
    :log info ("Backup created: " . $backupName . " and " . $exportName)

    :if ($sendEmail) do={
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=("Router backup: " . $routerName) \
                body=("Encrypted backup of " . $stamp) file=$backupName
            :delay 10s
            /tool e-mail send to=$mailTo subject=("Router config: " . $routerName) \
                body=("Configuration export of " . $stamp) file=$exportName
            :delay 10s
        } do={
            :log error ("Backup email failed: " . $mailError)
        }
    }

    :if ($sendSftp) do={
        :onerror uploadError in={
            /tool fetch upload=yes url=($sftpUrl . $routerName . "-" . $stamp . ".backup") \
                src-path=$backupName user=$sftpUser password=$sftpPassword
            /tool fetch upload=yes url=($sftpUrl . $routerName . "-" . $stamp . ".rsc") \
                src-path=$exportName user=$sftpUser password=$sftpPassword
        } do={
            :log error ("Backup upload failed: " . $uploadError)
        }
    }

    # Remove old files. Only names with a date are touched, so a file such as
    # backup-version-7.25.3.backup stays.
    :local todayNumber [$dayNumber $today]
    :foreach oldFile in=[/file find where name~"(backup|config)-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"] do={
        :local oldName [/file get $oldFile name]
        :local datePos [:find $oldName "backup-"]
        :if ([:typeof $datePos] != "num") do={ :set datePos [:find $oldName "config-"] }
        :local fileDate [:pick $oldName ($datePos + 7) ($datePos + 17)]
        :if (($todayNumber - [$dayNumber $fileDate]) > $keepDays) do={
            /file remove $oldFile
            :log info ("Removed old backup file: " . $oldName)
        }
    }
}

######## Pre-Change Backup Script ########
# Run by hand before you change something: /system script run pre-change-backup
# It replaces the files of the last run.
add name="pre-change-backup" source={
    :local backupPassword "<BACKUP-PASSWORD>"
    :local filePrefix ""

    :local changeName ($filePrefix . "PRE-CHANGE-" . [/system identity get name])
    /system backup save name=$changeName password=$backupPassword
    /export file=$changeName
    :log info ("Pre-change backup created: " . $changeName)
}

######## Daily Export Script ########
# A small text export for the days between the full backups.
# complete-backup removes the old ones.
add name="scheduled-backup" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local filePrefix ""
    :local sendEmail true

    :local today [:tostr [/system clock get date]]
    :local now [:tostr [/system clock get time]]
    :local exportName ($filePrefix . "config-" . $today . "-" . [:pick $now 0 2] . [:pick $now 3 5] . [:pick $now 6 8])

    /export file=$exportName
    :delay 2s
    :log info ("Daily configuration export created: " . $exportName . ".rsc")

    :if ($sendEmail) do={
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=("Daily config: " . [/system identity get name]) \
                body=("Configuration export of " . $today) file=($exportName . ".rsc")
        } do={
            :log error ("Export email failed: " . $mailError)
        }
    }
}

######## Version Control Script ########
# Makes a backup when the RouterOS version has changed since the last check.
# The last version is kept in the file last-version.txt.
add name="version-control" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local backupPassword "<BACKUP-PASSWORD>"
    :local filePrefix ""

    :local currentVersion [:tostr [/system package update get installed-version]]
    :local stateName ($filePrefix . "last-version.txt")
    :local stateFile [/file find where name=$stateName]

    :if ([:len $stateFile] = 0) do={
        # First run: only remember the version
        /file add name=$stateName contents=$currentVersion
    } else={
        :local lastVersion [/file get $stateFile contents]
        :if ($currentVersion != $lastVersion) do={
            :log warning ("RouterOS version changed from " . $lastVersion . " to " . $currentVersion)

            :local versionBackup ($filePrefix . "backup-version-" . $currentVersion)
            :local versionExport ($filePrefix . "config-version-" . $currentVersion)
            /system backup save name=$versionBackup password=$backupPassword
            /export file=$versionExport
            /file set $stateFile contents=$currentVersion

            :onerror mailError in={
                /tool e-mail send to=$mailTo \
                    subject=("RouterOS updated: " . [/system identity get name]) \
                    body=("RouterOS changed from " . $lastVersion . " to " . $currentVersion . \
                        "\r\nBackups created: " . $versionBackup . " and " . $versionExport)
            } do={
                :log error ("Version email failed: " . $mailError)
            }
        }
    }
}

######## Backup Verification Script ########
# Checks that there is a recent backup and that no file is suspiciously small.
# It cannot prove that a backup restores. Test that on a spare router.
# An email is sent only when something is wrong.
add name="verify-backup" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local minimumBackupSize 1000
    :local minimumConfigSize 100

    :local problems ""
    :local backupFiles [/file find where name~"backup-[0-9]" and name~"[.]backup\$"]
    :local configFiles [/file find where name~"config-[0-9]" and name~"[.]rsc\$"]

    :if ([:len $backupFiles] = 0) do={ :set problems ($problems . "No backup file found\r\n") }
    :if ([:len $configFiles] = 0) do={ :set problems ($problems . "No configuration export found\r\n") }

    :foreach item in=$backupFiles do={
        :if ([/file get $item size] < $minimumBackupSize) do={
            :set problems ($problems . "Backup is too small: " . [/file get $item name] . "\r\n")
        }
    }
    :foreach item in=$configFiles do={
        :if ([/file get $item size] < $minimumConfigSize) do={
            :set problems ($problems . "Export is too small: " . [/file get $item name] . "\r\n")
        }
    }

    :if ([:len $problems] > 0) do={
        :log error "Backup check found problems, see the email"
        :onerror mailError in={
            /tool e-mail send to=$mailTo \
                subject=("ALERT backup problem: " . [/system identity get name]) body=$problems
        } do={
            :log error ("Backup check email failed: " . $mailError)
        }
    } else={
        :log info ("Backup check passed: " . [:len $backupFiles] . " backups, " . [:len $configFiles] . " exports")
    }
}

######## Schedule Backup Tasks ########
/system scheduler
# Full backup every Sunday (4 January 2026 was a Sunday)
add name=weekly-full-backup interval=7d start-date=2026-01-04 \
    start-time=22:00:00 on-event=complete-backup

# Text export every day
add name=daily-backup interval=1d start-time=23:00:00 on-event=scheduled-backup

# Check of the files every day
add name=verify-backup interval=1d start-time=23:30:00 on-event=verify-backup

# RouterOS version check every day
add name=version-check interval=1d start-time=00:10:00 on-event=version-control
