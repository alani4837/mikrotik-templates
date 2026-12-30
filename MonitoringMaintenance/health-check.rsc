# MikroTik Network Health Check Scripts
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Email: set up /tool e-mail first (see bandwidth-monitor.rsc).
#   3. List the ports that must always be up in monitoredPorts, in health-check
#      and in quick-health-check. Ports that are not listed are ignored.
#   4. Check /system device-mode: it must allow scheduler and email.

######## Comprehensive Health Check Script ########
/system script
add name="health-check" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local monitoredPorts {"ether1"; "ether2"}
    :local cpuLimit 80
    :local memoryLimit 90
    :local diskLimit 90

    # Set to true to get the report every time, also when all is well
    :local alwaysSend false

    :local issues 0
    :local report ("Health check of " . [/system identity get name] . "\r\n")
    :set report ($report . [/system clock get date] . " " . [/system clock get time] . "\r\n\r\n")

    # CPU
    :local cpuLoad [/system resource get cpu-load]
    :set report ($report . "CPU load: " . $cpuLoad . " percent\r\n")
    :if ($cpuLoad > $cpuLimit) do={
        :set issues ($issues + 1)
        :set report ($report . "WARNING: high CPU load\r\n")
    }

    # Memory
    :local memoryTotal [/system resource get total-memory]
    :local memoryFree [/system resource get free-memory]
    :local memoryUsed (100 - (($memoryFree * 100) / $memoryTotal))
    :set report ($report . "Memory used: " . $memoryUsed . " percent\r\n")
    :if ($memoryUsed > $memoryLimit) do={
        :set issues ($issues + 1)
        :set report ($report . "WARNING: high memory use\r\n")
    }

    # Disk
    :local diskTotal [/system resource get total-hdd-space]
    :local diskFree [/system resource get free-hdd-space]
    :local diskUsed (100 - (($diskFree * 100) / $diskTotal))
    :set report ($report . "Disk used: " . $diskUsed . " percent\r\n")
    :if ($diskUsed > $diskLimit) do={
        :set issues ($issues + 1)
        :set report ($report . "WARNING: disk almost full\r\n")
    }

    # Ports that must be up
    :set report ($report . "\r\nPorts:\r\n")
    :foreach portName in=$monitoredPorts do={
        :if ([:len [/interface find where name=$portName and running=yes]] > 0) do={
            :set report ($report . $portName . " is up\r\n")
        } else={
            :set issues ($issues + 1)
            :set report ($report . "WARNING: " . $portName . " is down\r\n")
        }
    }

    # DNS
    :set report ($report . "\r\n")
    :do {
        :local resolved [:resolve "mikrotik.com"]
        :set report ($report . "DNS works\r\n")
    } on-error={
        :set issues ($issues + 1)
        :set report ($report . "WARNING: DNS does not work\r\n")
    }

    # Gateway. A PPPoE line has an interface as gateway, which cannot be pinged.
    :local defaultRoutes [/ip route find where dst-address=0.0.0.0/0 and active=yes]
    :if ([:len $defaultRoutes] = 0) do={
        :set issues ($issues + 1)
        :set report ($report . "WARNING: no active default route\r\n")
    }
    :foreach item in=$defaultRoutes do={
        :local gatewayText [:tostr [/ip route get $item gateway]]
        :if ([:typeof [:toip $gatewayText]] = "ip") do={
            :local replies 0
            :do { :set replies [/ping address=[:toip $gatewayText] count=4] } on-error={}
            :if ($replies = 0) do={
                :set issues ($issues + 1)
                :set report ($report . "WARNING: gateway " . $gatewayText . " does not answer\r\n")
            } else={
                :set report ($report . "Gateway " . $gatewayText . " answers\r\n")
            }
        } else={
            :set report ($report . "Gateway is " . $gatewayText . "\r\n")
        }
    }

    # PPPoE lines
    :foreach item in=[/interface pppoe-client find where disabled=no] do={
        :local lineName [/interface pppoe-client get $item name]
        :if ([/interface pppoe-client get $item running]) do={
            :set report ($report . "PPPoE " . $lineName . " is up\r\n")
        } else={
            :set issues ($issues + 1)
            :set report ($report . "WARNING: PPPoE " . $lineName . " is down\r\n")
        }
    }

    # Clients
    :set report ($report . "\r\nDHCP leases in use: " . [:len [/ip dhcp-server lease find where status=bound]] . "\r\n")
    :set report ($report . "VPN users online: " . [:len [/ppp active find]] . "\r\n")

    :log info ("Health check completed. Issues found: " . $issues)

    :if (($issues > 0) || $alwaysSend) do={
        :local mailSubject ("Health report: " . [/system identity get name])
        :if ($issues > 0) do={ :set mailSubject ("ALERT health check: " . [/system identity get name]) }
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=$mailSubject body=$report
        } do={
            :log error ("Health check email failed: " . $mailError)
        }
    }
}

######## Quick Health Check Script ########
# Runs often, so it sends one email when a problem starts and one when it is over
add name="quick-health-check" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local monitoredPorts {"ether1"; "ether2"}
    :local cpuLimit 90
    :local minimumFreeMemory 10000000

    :global quickHealthProblems
    :if ([:typeof $quickHealthProblems] != "str") do={ :set quickHealthProblems "" }

    :local problems ""
    :if ([/system resource get cpu-load] > $cpuLimit) do={ :set problems ($problems . "High CPU load. ") }
    :if ([/system resource get free-memory] < $minimumFreeMemory) do={ :set problems ($problems . "Low memory. ") }
    :foreach portName in=$monitoredPorts do={
        :if ([:len [/interface find where name=$portName and running=yes]] = 0) do={
            :set problems ($problems . "Port " . $portName . " is down. ")
        }
    }

    :if ($problems != $quickHealthProblems) do={
        :set quickHealthProblems $problems
        :local message $problems
        :local mailSubject ("ALERT: " . [/system identity get name])
        :if ([:len $problems] = 0) do={
            :set message "All checks are normal again."
            :set mailSubject ("Resolved: " . [/system identity get name])
        }
        :log warning ("Quick health check: " . $message)
        :onerror mailError in={
            /tool e-mail send to=$mailTo subject=$mailSubject body=$message
        } do={
            :log error ("Quick health check email failed: " . $mailError)
        }
    }
}

######## Temperature Check Script ########
# A separate script, because virtual routers (CHR) and x86 have no such sensors.
# Delete it and its schedule there.
add name="temperature-check" source={
    :local mailTo "<ADMIN-EMAIL>"
    :local temperatureLimit 75

    :global temperatureAlertActive
    :if ([:typeof $temperatureAlertActive] != "bool") do={ :set temperatureAlertActive false }

    :local isHot false
    :local message ""
    :foreach item in=[/system health find where name~"temperature"] do={
        :local sensorName [/system health get $item name]
        :local sensorValue [:tonum [/system health get $item value]]
        :set message ($message . $sensorName . ": " . $sensorValue . " C\r\n")
        :if ($sensorValue > $temperatureLimit) do={ :set isHot true }
    }

    :if ($isHot != $temperatureAlertActive) do={
        :set temperatureAlertActive $isHot
        :local state "normal again"
        :if ($isHot) do={ :set state "too high" }
        :log warning ("Router temperature is " . $state)
        :onerror mailError in={
            /tool e-mail send to=$mailTo body=$message \
                subject=("Temperature " . $state . ": " . [/system identity get name])
        } do={
            :log error ("Temperature email failed: " . $mailError)
        }
    }
}

######## Connection Quality Check Script ########
# Sends 10 pings to every target. The results go to the log. High loss is a warning.
add name="connection-quality" source={
    :local targets {"1.1.1.1"; "8.8.8.8"; "<ISP-GATEWAY>"}
    :local pingCount 10
    :local lossLimit 20

    :foreach target in=$targets do={
        :local received 0
        :local totalUs 0
        :local minUs 0
        :local maxUs 0

        :do {
            :foreach reply in=[/ping address=$target count=$pingCount as-value] do={
                :local replyTime ($reply->"time")
                :if ([:typeof $replyTime] = "time") do={
                    :local replyUs ([:tonsec $replyTime] / 1000)
                    :set received ($received + 1)
                    :set totalUs ($totalUs + $replyUs)
                    :if (($minUs = 0) || ($replyUs < $minUs)) do={ :set minUs $replyUs }
                    :if ($replyUs > $maxUs) do={ :set maxUs $replyUs }
                }
            }
        } on-error={
            :log error ("Cannot ping " . $target)
        }

        :local loss (100 - (($received * 100) / $pingCount))
        :local result ("Quality " . $target . ": loss " . $loss . " percent")
        :if ($received > 0) do={
            :set result ($result . ", min/avg/max " . $minUs . "/" . ($totalUs / $received) . "/" . $maxUs . " us")
        }
        :if ($loss > $lossLimit) do={
            :log warning $result
        } else={
            :log info $result
        }
    }
}

######## Schedule Health Checks ########
/system scheduler
# Full check every hour
add name=hourly-health-check interval=1h start-time=00:00:00 \
    on-event=health-check

# Quick check every 5 minutes
add name=quick-health-check interval=5m start-time=00:02:00 \
    on-event=quick-health-check

# Temperature every 10 minutes
add name=temperature-check interval=10m start-time=00:04:00 \
    on-event=temperature-check

# Connection quality every 30 minutes
add name=connection-quality-check interval=30m start-time=00:15:00 \
    on-event=connection-quality
