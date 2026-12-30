# MikroTik Log Management and Export Scripts
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Email: set up /tool e-mail first (see bandwidth-monitor.rsc).
#   3. Check /system device-mode: it must allow scheduler, email and fetch.
#   4. If "/file print" shows a folder named "flash", put "flash/" in front of
#      detailedlog below and in filePrefix.
#
# Do not import this file together with the logging part of another file from this
# repository. Every message would be sent twice.
#
# There is no cleanup script: RouterOS cannot delete single log lines, and it does
# not have to. Every log has a fixed size, and the oldest lines make room by
# themselves.

######## Log Destinations ########
# Names of actions can have letters and digits only
/system logging action
add name=remotesyslog target=remote remote=<SYSLOG-SERVER> remote-port=514 \
    src-address=<ROUTER-IP>

# 7 files of 5000 lines. Use a USB disk for more, because writing a lot wears out
# the internal flash memory.
add name=diskdetailed target=disk disk-file-name=detailedlog \
    disk-file-count=7 disk-lines-per-file=5000

# Critical messages get their own memory, so that others cannot push them out
add name=memorycritical target=memory memory-lines=1000

######## Log Topics ########
# One rule per topic. A rule with topics=error,critical matches only messages
# that have both topics at the same time.
/system logging
# Problems
add action=memorycritical topics=critical
add action=memorycritical topics=error
add action=remotesyslog topics=critical
add action=remotesyslog topics=error
add action=remotesyslog topics=warning

# Firewall rules with log=yes
add action=diskdetailed topics=firewall
add action=remotesyslog topics=firewall

# Ports that go up and down
add action=diskdetailed topics=interface
add action=remotesyslog topics=interface

# Logins, logouts and failed logins
add action=diskdetailed topics=account
add action=remotesyslog topics=account

######## Log Export Script ########
/system script
add name="export-logs" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local filePrefix ""
    :local keepDays 7
    :local sendEmail true

    # Copy to an SFTP server: set sendSftp to true and fill in the values
    :local sendSftp false
    :local sftpUrl "sftp://<SFTP-SERVER>/logs/"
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
    :local logName ($filePrefix . "logs-" . $stamp . ".txt")

    /log print file=$logName
    :delay 5s
    :log info ("Log exported: " . $logName)

    :if ($sendEmail) do={
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=("Log export: " . $routerName) \
                body=("Log of " . $stamp) file=$logName
            :delay 10s
        } do={
            :log error ("Log email failed: " . $mailError)
        }
    }

    :if ($sendSftp) do={
        :onerror uploadError in={
            /tool fetch upload=yes url=($sftpUrl . $routerName . "-" . $stamp . ".txt") \
                src-path=$logName user=$sftpUser password=$sftpPassword
        } do={
            :log error ("Log upload failed: " . $uploadError)
        }
    }

    # Remove old exports
    :local todayNumber [$dayNumber $today]
    :foreach oldFile in=[/file find where name~"logs-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"] do={
        :local oldName [/file get $oldFile name]
        :local datePos [:find $oldName "logs-"]
        :local fileDate [:pick $oldName ($datePos + 5) ($datePos + 15)]
        :if (($todayNumber - [$dayNumber $fileDate]) > $keepDays) do={
            /file remove $oldFile
            :log info ("Removed old log export: " . $oldName)
        }
    }
}

######## Log Analysis Script ########
# Counts the problems that are in memory now and lists the last critical ones.
# An email is sent only when there is something critical or an error.
add name="analyze-logs" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local listCount 10

    :local criticalEntries [/log find where buffer=memorycritical and topics~"critical"]
    :local errorCount [:len [/log find where buffer=memorycritical and topics~"error"]]
    :local warningCount [:len [/log find where buffer=memory and topics~"warning"]]
    :local criticalCount [:len $criticalEntries]

    :local report ("Log analysis of " . [/system identity get name] . "\r\n\r\n")
    :set report ($report . "Critical: " . $criticalCount . "\r\n")
    :set report ($report . "Errors: " . $errorCount . "\r\n")
    :set report ($report . "Warnings: " . $warningCount . "\r\n")

    :if ($criticalCount > 0) do={
        :set report ($report . "\r\nLast critical messages:\r\n")
        :local firstEntry ($criticalCount - $listCount)
        :if ($firstEntry < 0) do={ :set firstEntry 0 }
        :foreach entry in=[:pick $criticalEntries $firstEntry $criticalCount] do={
            :set report ($report . [/log get $entry time] . ": " . [/log get $entry message] . "\r\n")
        }
    }

    :log info ("Log analysis: " . $criticalCount . " critical, " . $errorCount . " errors, " . $warningCount . " warnings")
    :if (($criticalCount + $errorCount) > 0) do={
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=("Log analysis: " . [/system identity get name]) body=$report
        } do={
            :log error ("Log analysis email failed: " . $mailError)
        }
    }
}

######## Schedule Log Management Tasks ########
/system scheduler
# Export every day
add name=daily-log-export interval=1d start-time=23:45:00 on-event=export-logs

# Analysis every day. The counts include everything still in memory.
add name=daily-log-analysis interval=1d start-time=07:00:00 on-event=analyze-logs
