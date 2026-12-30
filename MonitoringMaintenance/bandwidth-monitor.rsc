# MikroTik Bandwidth Monitoring Scripts
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Set the interface and the line speed in bandwidth-alert, and your network
#      in top-users-monitor.
#   3. Check /system device-mode: it must allow scheduler and email.

######## Email Configuration ########
# Port 587 with starttls works for most providers. Use tls=yes for port 465.
/tool e-mail
set server="<SMTP-SERVER>" port=587 tls=starttls from="<FROM-EMAIL>" \
    user="<SMTP-USER>" password="<SMTP-PASSWORD>"

######## Interface Traffic Monitor ########
# The counters run since the last reboot or counter reset
/system script
add name="interface-traffic-monitor" source={
    :local mailTo "<ADMIN-EMAIL>"

    :local report ("Bandwidth usage on " . [/system identity get name] . "\r\n")
    :set report ($report . [/system clock get date] . " " . [/system clock get time] . "\r\n")
    :set report ($report . "Totals since the last reboot, uptime " . [/system resource get uptime] . "\r\n\r\n")

    :foreach item in=[/interface find where running=yes] do={
        :local ifName [/interface get $item name]
        :local rxMb ([/interface get $item rx-byte] / 1048576)
        :local txMb ([/interface get $item tx-byte] / 1048576)
        :set report ($report . $ifName . ": received " . $rxMb . " MiB, sent " . $txMb . " MiB\r\n")
    }

    :onerror mailError in={
        /tool e-mail send to=$mailTo subject="Daily Bandwidth Report" body=$report
    } do={
        :log error ("Bandwidth report email failed: " . $mailError)
    }
}

######## Queue Monitor ########
# Values are in upload/download order
add name="queue-monitor" source={
    :foreach item in=[/queue simple find where disabled=no] do={
        :local queueName [/queue simple get $item name]
        :local queueBytes [/queue simple get $item bytes]
        :local queueRate [/queue simple get $item rate]
        :log info ("Queue " . $queueName . ": total " . $queueBytes . " bytes, now " . $queueRate . " bps")
    }
}

######## Top Users Monitor ########
# Adds up the open connections of every device. Closed connections are not
# counted, so this shows who is busy now and not who used the most today.
# With thousands of connections this takes some CPU time.
add name="top-users-monitor" source={
    :local lanNetwork 192.168.1.0/24
    :local topCount 10

    :local usage [:toarray ""]
    :foreach item in=[/ip firewall connection find] do={
        # A connection can close while the script runs, so errors are skipped
        :do {
            :local host [:tostr [/ip firewall connection get $item src-address]]
            :local portPos [:find $host ":"]
            :if ([:typeof $portPos] = "num") do={ :set host [:pick $host 0 $portPos] }
            :if ([:toip $host] in $lanNetwork) do={
                :local total ([/ip firewall connection get $item orig-bytes] + [/ip firewall connection get $item repl-bytes])
                :local known ($usage->$host)
                :if ([:typeof $known] = "num") do={ :set total ($total + $known) }
                :set ($usage->$host) $total
            }
        } on-error={}
    }

    # Take the largest value out of the list, again and again
    :log info ("Top " . $topCount . " users by open connections:")
    :for rank from=1 to=$topCount do={
        :local bestHost ""
        :local bestBytes -1
        :foreach host,total in=$usage do={
            :if ($total > $bestBytes) do={
                :set bestHost $host
                :set bestBytes $total
            }
        }
        :if ($bestBytes >= 0) do={
            :log info ("  " . $rank . ". " . $bestHost . ": " . ($bestBytes / 1048576) . " MiB")
            :set ($usage->$bestHost) -1
        }
    }
}

######## Bandwidth Alert Script ########
# Compares the current speed with the line speed. One email when the line
# becomes busy and one when it is normal again, not one every 5 minutes.
add name="bandwidth-alert" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local wanInterface "ether1"

    # Line speed in bits per second: 100 Mbps down and 20 Mbps up
    :local downloadSpeed 100000000
    :local uploadSpeed 20000000
    :local threshold 80

    :global bandwidthAlertActive
    :if ([:typeof $bandwidthAlertActive] != "bool") do={ :set bandwidthAlertActive false }

    # Average of 5 samples, so that a short peak does not count
    :local rxTotal 0
    :local txTotal 0
    :for sample from=1 to=5 do={
        :local traffic [/interface monitor-traffic $wanInterface once as-value]
        :set rxTotal ($rxTotal + ($traffic->"rx-bits-per-second"))
        :set txTotal ($txTotal + ($traffic->"tx-bits-per-second"))
        :delay 2s
    }
    :local rxPercent ((($rxTotal / 5) * 100) / $downloadSpeed)
    :local txPercent ((($txTotal / 5) * 100) / $uploadSpeed)
    :local isBusy (($rxPercent > $threshold) || ($txPercent > $threshold))

    :if ($isBusy != $bandwidthAlertActive) do={
        :set bandwidthAlertActive $isBusy
        :local state "normal again"
        :if ($isBusy) do={ :set state "busy" }
        :local message ("Line " . $wanInterface . " is " . $state . ": download " . $rxPercent . " percent, upload " . $txPercent . " percent")
        :log warning $message
        :onerror mailError in={
            /tool e-mail send to=$mailTo body=$message \
                subject=("Bandwidth " . $state . ": " . [/system identity get name])
        } do={
            :log error ("Bandwidth alert email failed: " . $mailError)
        }
    }
}

######## Schedule Monitoring Scripts ########
/system scheduler
# Interface report every day
add name=daily-traffic-report interval=1d start-time=00:05:00 \
    on-event=interface-traffic-monitor

# Queues every hour
add name=hourly-queue-monitor interval=1h start-time=00:00:00 \
    on-event=queue-monitor

# Top users every 6 hours
add name=top-users-monitor interval=6h start-time=00:00:00 \
    on-event=top-users-monitor

# Bandwidth check every 5 minutes
add name=bandwidth-alert-check interval=5m start-time=00:00:00 \
    on-event=bandwidth-alert
