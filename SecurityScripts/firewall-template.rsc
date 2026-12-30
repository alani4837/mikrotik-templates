# MikroTik Firewall Templates
# A basic firewall, plus sections for extra protection, a DMZ, IoT and guests
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Delete the sections you do not need and replace the values in <BRACKETS>.
#   2. The basic firewall is only added to a router without any filter rules.
#      The files in BasicConfigurations already contain it.
#   3. Networks are matched by address, so they work with any interface name.
#
# How it works: rules run from top to bottom. The basic firewall ends with a
# drop rule, so a rule added after it would never run. That is why the sections
# below use the chains "input-custom" and "forward-custom". The basic firewall
# jumps to them before its own accept and drop rules.

######## Basic Security Template ########
:if ([:len [/ip firewall filter find where jump-target="input-custom"]] = 0) do={
    :if ([:len [/ip firewall filter find where dynamic=no]] > 0) do={
        :error "This router has a firewall without the add-on chains. See the README, section Add-on chains."
    }

    # Interface lists: change ether1 and ether2 if your ports differ
    :if ([:len [/interface list find where name="WAN"]] = 0) do={
        /interface list add name=WAN
        /interface list member add list=WAN interface=ether1
    }
    :if ([:len [/interface list find where name="LAN"]] = 0) do={
        /interface list add name=LAN
        /interface list member add list=LAN interface=ether2
    }

    /ip firewall filter
    add chain=input action=accept connection-state=established,related,untracked \
        comment="input: accept established"
    add chain=input action=drop connection-state=invalid \
        comment="input: drop invalid"
    add chain=input action=jump jump-target=input-custom \
        comment="input: add-on rules"
    add chain=input action=accept protocol=icmp \
        comment="input: accept ICMP"
    add chain=input action=accept in-interface-list=LAN \
        comment="input: accept LAN"
    add chain=input action=drop \
        comment="input: drop everything else"

    add chain=forward action=accept connection-state=established,related,untracked \
        comment="forward: accept established"
    add chain=forward action=drop connection-state=invalid \
        comment="forward: drop invalid"
    add chain=forward action=jump jump-target=forward-custom \
        comment="forward: add-on rules"
    add chain=forward action=accept in-interface-list=LAN out-interface-list=WAN \
        comment="forward: accept LAN to internet"
    add chain=forward action=accept in-interface-list=WAN \
        connection-nat-state=dstnat comment="forward: accept port forwards"
    add chain=forward action=drop \
        comment="forward: drop everything else"
}

######## Advanced Security Template ########
# Flood protection. "limit=!" matches only the traffic above the limit.
/ip settings
set tcp-syncookies=yes

/ip firewall filter
add chain=input-custom action=drop protocol=icmp in-interface-list=WAN \
    limit=!50/5s,10:packet comment="Drop ICMP flood"
add chain=input-custom action=drop protocol=tcp connection-state=new \
    in-interface-list=WAN limit=!100/1s,50:packet comment="Drop SYN flood"

# SSH brute force: the fourth new connection within a few minutes puts the
# address on the blacklist for a week. Your own addresses go on the whitelist.
/ip firewall address-list
add list=ssh_whitelist address="<YOUR-TRUSTED-IP>" comment="Never blocked for SSH"

/ip firewall filter
add chain=input-custom action=accept protocol=tcp dst-port=22 \
    src-address-list=ssh_whitelist comment="Accept SSH from whitelist"
add chain=input-custom action=drop src-address-list=ssh_blacklist \
    in-interface-list=WAN comment="Drop SSH Blacklist"
add chain=input-custom action=add-src-to-address-list protocol=tcp dst-port=22 \
    connection-state=new in-interface-list=WAN src-address-list=ssh_stage3 \
    address-list=ssh_blacklist address-list-timeout=1w comment="SSH Blacklist"
add chain=input-custom action=add-src-to-address-list protocol=tcp dst-port=22 \
    connection-state=new in-interface-list=WAN src-address-list=ssh_stage2 \
    address-list=ssh_stage3 address-list-timeout=1m comment="SSH Stage 3"
add chain=input-custom action=add-src-to-address-list protocol=tcp dst-port=22 \
    connection-state=new in-interface-list=WAN src-address-list=ssh_stage1 \
    address-list=ssh_stage2 address-list-timeout=1m comment="SSH Stage 2"
add chain=input-custom action=add-src-to-address-list protocol=tcp dst-port=22 \
    connection-state=new in-interface-list=WAN \
    address-list=ssh_stage1 address-list-timeout=1m comment="SSH Stage 1"

######## DMZ Template ########
# Public servers. Add a dst-nat rule for each server that has a private address.
/ip firewall filter
add chain=forward-custom action=accept protocol=tcp dst-port=80,443 \
    connection-state=new in-interface-list=WAN dst-address=<DMZ-SUBNET> \
    comment="Allow web from internet to DMZ"
add chain=forward-custom action=accept in-interface-list=LAN \
    dst-address=<DMZ-SUBNET> comment="Allow LAN to DMZ"
add chain=forward-custom action=accept protocol=udp dst-port=53,123 \
    src-address=<DMZ-SUBNET> out-interface-list=WAN \
    comment="Allow DNS and time from DMZ"
add chain=forward-custom action=accept protocol=tcp dst-port=53,80,443 \
    src-address=<DMZ-SUBNET> out-interface-list=WAN \
    comment="Allow DNS and updates from DMZ"
add chain=forward-custom action=drop src-address=<DMZ-SUBNET> \
    comment="Drop DMZ to everything else"

######## IoT Network Template ########
# Devices reach the internet for DNS, time and HTTPS only
/ip firewall filter
add chain=input-custom action=accept protocol=udp dst-port=53 \
    src-address=<IOT-SUBNET> comment="Allow IoT DNS to router (UDP)"
add chain=input-custom action=accept protocol=tcp dst-port=53 \
    src-address=<IOT-SUBNET> comment="Allow IoT DNS to router (TCP)"
add chain=input-custom action=drop src-address=<IOT-SUBNET> \
    comment="Drop other IoT to router"
add chain=forward-custom action=accept src-address=<LAN-SUBNET> \
    dst-address=<IOT-SUBNET> comment="Allow LAN to IoT"
add chain=forward-custom action=accept protocol=udp dst-port=53,123 \
    src-address=<IOT-SUBNET> out-interface-list=WAN \
    comment="Allow IoT DNS and time"
add chain=forward-custom action=accept protocol=tcp dst-port=443 \
    src-address=<IOT-SUBNET> out-interface-list=WAN comment="Allow IoT HTTPS"
add chain=forward-custom action=drop src-address=<IOT-SUBNET> \
    comment="Drop IoT to everything else"

######## Guest Network Template ########
# Web only. This also blocks most file sharing. UDP 443 is used by HTTP/3.
/ip firewall filter
add chain=input-custom action=accept protocol=udp dst-port=53 \
    src-address=<GUEST-SUBNET> comment="Allow guest DNS to router (UDP)"
add chain=input-custom action=accept protocol=tcp dst-port=53 \
    src-address=<GUEST-SUBNET> comment="Allow guest DNS to router (TCP)"
add chain=input-custom action=drop src-address=<GUEST-SUBNET> \
    comment="Drop other guest to router"
add chain=forward-custom action=accept protocol=tcp dst-port=80,443 \
    src-address=<GUEST-SUBNET> out-interface-list=WAN comment="Allow guest web"
add chain=forward-custom action=accept protocol=udp dst-port=53,443 \
    src-address=<GUEST-SUBNET> out-interface-list=WAN \
    comment="Allow guest DNS and HTTP/3"
add chain=forward-custom action=drop src-address=<GUEST-SUBNET> \
    comment="Drop guest to everything else"
