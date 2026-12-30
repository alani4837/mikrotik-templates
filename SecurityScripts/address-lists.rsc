# MikroTik Address Lists for Common Threats
# A daily blocklist, bogon networks, and automatic lists for scanners
# For RouterOS 7.20 or later
#
# Needs the WAN interface list and the add-on chains from BasicConfigurations or
# from firewall-template.rsc. The import stops with a message if they are missing.
# The SSH blacklist is in firewall-template.rsc.

:if ([:len [/ip firewall filter find where jump-target="input-custom"]] = 0) do={
    :error "The add-on chain input-custom is missing. See the README, section Add-on chains."
}

######## Bogon networks ########
# Addresses that never belong on the internet
/ip firewall address-list
add address=0.0.0.0/8 list=bogons comment="RFC 1122 this network"
add address=10.0.0.0/8 list=bogons comment="RFC 1918 private"
add address=100.64.0.0/10 list=bogons comment="RFC 6598 carrier NAT"
add address=127.0.0.0/8 list=bogons comment="RFC 1122 loopback"
add address=169.254.0.0/16 list=bogons comment="RFC 3927 link-local"
add address=172.16.0.0/12 list=bogons comment="RFC 1918 private"
add address=192.0.0.0/24 list=bogons comment="RFC 6890 special purpose"
add address=192.0.2.0/24 list=bogons comment="RFC 5737 documentation"
add address=192.168.0.0/16 list=bogons comment="RFC 1918 private"
add address=198.18.0.0/15 list=bogons comment="RFC 2544 benchmarking"
add address=198.51.100.0/24 list=bogons comment="RFC 5737 documentation"
add address=203.0.113.0/24 list=bogons comment="RFC 5737 documentation"
add address=224.0.0.0/4 list=bogons comment="RFC 5771 multicast"
add address=240.0.0.0/4 list=bogons comment="RFC 1112 reserved"

######## Automatic lists ########
# Only traffic from the internet counts, so your own devices are never listed.
# These rules see new connections only. A faked scan in the name of your DNS
# server can therefore not block its answers to you.
/ip firewall filter
add chain=input-custom action=drop in-interface-list=WAN \
    src-address-list=port_scanners comment="Drop port scanners"
add chain=input-custom action=drop in-interface-list=WAN \
    src-address-list=dos_blacklist comment="Drop DoS blacklist"
add chain=forward-custom action=drop in-interface-list=WAN \
    src-address-list=port_scanners comment="Drop port scanners"
add chain=forward-custom action=drop in-interface-list=WAN \
    src-address-list=dos_blacklist comment="Drop DoS blacklist"
add chain=input-custom action=add-src-to-address-list protocol=tcp \
    psd=21,3s,3,1 in-interface-list=WAN address-list=port_scanners \
    address-list-timeout=2w comment="Port scanners to list"
add chain=input-custom action=add-src-to-address-list protocol=tcp \
    tcp-flags=syn connection-limit=100,32 in-interface-list=WAN \
    address-list=dos_blacklist address-list-timeout=1d \
    comment="Too many connections to list"

######## Fixed drop rules ########
# The raw table drops packets before connection tracking, which costs little CPU.
# The bogon rule works on the WAN side only. Without that limit it would block
# your own network, because private addresses are on the list too.
#
# The bogon rule is off at first. Turn it on only when your WAN address is a
# public one. Behind another router or carrier NAT it can cut your connection:
#   /ip firewall raw enable [find comment="Drop bogons from internet"]
/ip firewall raw
add chain=prerouting action=accept protocol=udp src-port=67 dst-port=68 \
    in-interface-list=WAN comment="Accept DHCP from provider"
add chain=prerouting action=drop in-interface-list=WAN \
    src-address-list=bogons disabled=yes comment="Drop bogons from internet"
add chain=prerouting action=drop in-interface-list=WAN \
    src-address-list=threat_feed comment="Drop blocklist, incoming"
add chain=prerouting action=drop in-interface-list=!WAN \
    dst-address-list=threat_feed comment="Drop blocklist, outgoing"

######## Daily blocklist ########
# Downloads the Spamhaus DROP list: networks run by spammers and criminals.
# Fixed addresses go out of date fast, so this list renews itself. When the
# download fails, the old entries stay for up to 3 days. Entries with a timeout
# live in memory, so they do not wear out the flash and are gone after a reboot.
# Needs "fetch" and "scheduler" in /system device-mode.
/system script
add name="update-blocklist" source={
    :local listUrl "https://www.spamhaus.org/drop/drop.txt"
    :local listName "threat_feed"
    :local entryTimeout 3d

    :onerror fetchError in={
        :local reply [/tool fetch url=$listUrl check-certificate=yes output=user as-value]
        :local body ($reply->"data")
        :local bodyLength [:len $body]
        :local position 0
        :local entryCount 0

        :if ($bodyLength < 1000) do={ :error "the list is too short" }
        /ip firewall address-list remove [find where list=$listName and dynamic=yes]

        :while ($position < $bodyLength) do={
            :local lineEnd [:find $body "\n" ($position - 1)]
            :if ([:typeof $lineEnd] != "num") do={ :set lineEnd $bodyLength }
            :local textLine [:pick $body $position $lineEnd]
            :set position ($lineEnd + 1)

            # A line looks like: 192.0.2.0/24 ; SBL123456
            :local separator [:find $textLine " ;"]
            :if ([:typeof $separator] = "num") do={
                :local network [:pick $textLine 0 $separator]
                :if ($network ~ "^[0-9.]+/[0-9]+\$") do={
                    :do {
                        /ip firewall address-list add list=$listName address=$network timeout=$entryTimeout
                        :set entryCount ($entryCount + 1)
                    } on-error={
                        :log warning ("Blocklist entry skipped: " . $network)
                    }
                }
            }
        }
        :log info ("Blocklist updated: " . $entryCount . " networks")
    } do={
        :log warning ("Blocklist update failed: " . $fetchError)
    }
}

/system scheduler
add name=update-blocklist interval=1d start-time=02:00:00 on-event=update-blocklist
add name=update-blocklist-startup start-time=startup \
    on-event=":delay 2m; /system script run update-blocklist"
