# MikroTik Wireless ISP (WISP) Configuration
# Tower with two sector antennas and a wireless link to the backbone (Nv2)
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Nv2 needs the "wireless" package and a radio that supports it
#      (802.11n and most 802.11ac models). It does not work with wifi-qcom.
#   3. Start from an empty router:
#        /system reset-configuration no-defaults=yes skip-backup=yes \
#            run-after-reset=wisp-config.rsc
#   4. Radios: wlan1 = sector 1, wlan2 = sector 2, wlan3 = backbone link.
#      Delete the lines of a radio that you do not have.
#   5. The client network is routed, not translated: this router has no NAT.

######## Identity and time ########
/system identity
set name="WISP-AP-<LOCATION>"

/system clock
set time-zone-name="<YOUR-TIMEZONE>"

/system ntp client
set enabled=yes servers=<PRIMARY-NTP>,<SECONDARY-NTP>

######## Interfaces ########
/interface ethernet
set [ find default-name=ether1 ] comment="SPARE (wired backbone)"
set [ find default-name=ether2 ] comment="LOCAL-MGMT"

######## Wireless ########
# Nv2 does not use security profiles. It has its own key: nv2-preshared-key.
# default-forwarding=no stops clients from reaching each other.
/interface wireless
set [ find default-name=wlan1 ] name=sector1 mode=ap-bridge \
    ssid="WISP-<SECTOR1-NAME>" band=5ghz-a/n frequency=<FREQ> \
    country="<COUNTRY>" installation=outdoor wireless-protocol=nv2 \
    nv2-security=enabled nv2-preshared-key="<CLIENT-KEY>" \
    default-forwarding=no disabled=no comment="Sector 1"
set [ find default-name=wlan2 ] name=sector2 mode=ap-bridge \
    ssid="WISP-<SECTOR2-NAME>" band=5ghz-a/n frequency=<FREQ2> \
    country="<COUNTRY>" installation=outdoor wireless-protocol=nv2 \
    nv2-security=enabled nv2-preshared-key="<CLIENT-KEY>" \
    default-forwarding=no disabled=no comment="Sector 2"
set [ find default-name=wlan3 ] name=backbone1 mode=station-bridge \
    ssid="BACKBONE-<NAME>" band=5ghz-a/n frequency=<BACKBONE-FREQ> \
    country="<COUNTRY>" installation=outdoor wireless-protocol=nv2 \
    nv2-security=enabled nv2-preshared-key="<BACKBONE-KEY>" \
    disabled=no comment="Backbone Link"

# Clients need a signal of -75 dBm or better. The last rules refuse the others.
/interface wireless access-list
add interface=sector1 signal-range=-75..120 authentication=yes \
    forwarding=no comment="Sector 1: good signal"
add interface=sector2 signal-range=-75..120 authentication=yes \
    forwarding=no comment="Sector 2: good signal"
add interface=sector1 authentication=no comment="Sector 1: signal too weak"
add interface=sector2 authentication=no comment="Sector 2: signal too weak"

######## Bridge ########
# The same horizon on both sectors blocks traffic between them.
# The backbone stays out of the bridge, because it is a routed link.
/interface bridge
add name=bridge1
/interface bridge port
add bridge=bridge1 interface=sector1 horizon=1
add bridge=bridge1 interface=sector2 horizon=1

/interface list
add name=BACKBONE comment="Towards the core network"
add name=CLIENTS comment="Customer side"
add name=MGMT comment="Local management"

/interface list member
add list=BACKBONE interface=backbone1
add list=CLIENTS interface=bridge1
add list=MGMT interface=ether2

######## Addresses ########
/ip address
add address=<BACKBONE-IP>/30 interface=backbone1 comment="Backbone"
add address=<MGMT-IP>/24 interface=ether2 comment="Management"
add address=<CLIENT-GATEWAY-IP>/24 interface=bridge1 comment="Client Network"

######## OSPF ########
# The client network is advertised, but passive: customers get no OSPF packets
/routing ospf instance
add name=ospf-wisp version=2 router-id=<ROUTER-ID>

/routing ospf area
add name=backbone area-id=0.0.0.0 instance=ospf-wisp

/routing ospf interface-template
add area=backbone interfaces=backbone1 type=ptp
add area=backbone interfaces=bridge1 passive

######## Firewall ########
# Rules run from top to bottom, so the drop rules must stay last.
# The scripts in SecurityScripts add their rules to the "-custom" chains.
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked \
    comment="input: accept established"
add chain=input action=drop connection-state=invalid \
    comment="input: drop invalid"
add chain=input action=jump jump-target=input-custom \
    comment="input: add-on rules"
add chain=input action=accept protocol=icmp \
    comment="input: accept ICMP"
add chain=input action=accept protocol=ospf in-interface-list=BACKBONE \
    comment="input: accept OSPF"
add chain=input action=accept protocol=tcp dst-port=22,8291 \
    src-address=<NOC-NETWORK> comment="input: accept NOC"
add chain=input action=accept protocol=udp dst-port=161 \
    src-address=<NOC-NETWORK> comment="input: accept SNMP"
add chain=input action=accept in-interface-list=MGMT \
    comment="input: accept local management"
add chain=input action=drop \
    comment="input: drop everything else"

# Customers have public or routed addresses, so new connections are allowed in
# both directions. Delete the second accept rule to block incoming connections.
add chain=forward action=accept connection-state=established,related,untracked \
    comment="forward: accept established"
add chain=forward action=drop connection-state=invalid \
    comment="forward: drop invalid"
add chain=forward action=jump jump-target=forward-custom \
    comment="forward: add-on rules"
add chain=forward action=accept in-interface-list=CLIENTS \
    out-interface-list=BACKBONE src-address=<CLIENT-NETWORK>/24 \
    comment="forward: accept clients to backbone"
add chain=forward action=accept in-interface-list=BACKBONE \
    out-interface-list=CLIENTS comment="forward: accept backbone to clients"
add chain=forward action=drop \
    comment="forward: drop everything else"

# This template has no IPv6 firewall, so IPv6 is off.
# Add /ipv6 firewall filter rules before you turn it on.
/ipv6 settings
set disable-ipv6=yes

######## Service plans ########
# pcq-rate is the speed of each client address in the target range.
# Do not add a FastTrack rule: it bypasses queues.
/queue type
add name=pcq-up-basic kind=pcq pcq-rate=5M pcq-classifier=src-address
add name=pcq-down-basic kind=pcq pcq-rate=15M pcq-classifier=dst-address
add name=pcq-up-premium kind=pcq pcq-rate=10M pcq-classifier=src-address
add name=pcq-down-premium kind=pcq pcq-rate=30M pcq-classifier=dst-address

# Example targets: 100.64.10.0/25 for basic and 100.64.10.128/25 for premium
/queue simple
add name="Basic-Plan" target=<BASIC-CLIENTS-RANGE> \
    queue=pcq-up-basic/pcq-down-basic
add name="Premium-Plan" target=<PREMIUM-CLIENTS-RANGE> \
    queue=pcq-up-premium/pcq-down-premium

######## Monitoring ########
# See the graphs in WinBox under Tools > Graphing
/tool graphing interface
add interface=sector1 allow-address=<NOC-NETWORK>
add interface=sector2 allow-address=<NOC-NETWORK>
add interface=backbone1 allow-address=<NOC-NETWORK>

# SNMPv3 with login and encryption. The default "public" community is turned off.
/snmp community
set [ find default=yes ] disabled=yes
add name="<SNMP-USER>" addresses=<NOC-NETWORK> security=private \
    authentication-protocol=SHA1 authentication-password="<SNMP-AUTH-PASSWORD>" \
    encryption-protocol=AES encryption-password="<SNMP-ENCRYPTION-PASSWORD>" \
    read-access=yes write-access=no

/snmp
set enabled=yes contact="<NOC-CONTACT>" location="<TOWER-LOCATION>" \
    trap-version=3 trap-community="<SNMP-USER>"

# Logs every client with a signal below the limit
/system script
add name=signal-monitor source={
    :local minimumSignal -75
    :foreach client in=[/interface wireless registration-table find] do={
        :local signalText [:tostr [/interface wireless registration-table get $client signal-strength]]
        :local clientMac [/interface wireless registration-table get $client mac-address]
        :local unitPos [:find $signalText "dBm"]
        :if ([:typeof $unitPos] = "num") do={
            :set signalText [:pick $signalText 0 $unitPos]
        }
        :local signalValue [:tonum $signalText]
        :if (([:typeof $signalValue] = "num") && ($signalValue < $minimumSignal)) do={
            :log warning ("Weak signal: " . $clientMac . " at " . $signalValue . " dBm")
        }
    }
}

######## Remote logging ########
# "remote" is a built-in action, so it is changed and not added.
# One rule per topic: topics=error,warning would only match messages with both.
/system logging action
set [ find name=remote ] remote=<SYSLOG-SERVER>

/system logging
add action=remote topics=critical
add action=remote topics=error
add action=remote topics=warning
add action=remote topics=info

######## Email ########
/tool e-mail
set server="<SMTP-SERVER>" port=587 tls=starttls from="<FROM-EMAIL>" \
    user="<SMTP-USER>" password="<SMTP-PASSWORD>"

######## Router access ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set www-ssl disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=<NOC-NETWORK>,<MGMT-NETWORK>/24
set winbox address=<NOC-NETWORK>,<MGMT-NETWORK>/24

/ip ssh
set strong-crypto=yes

/ip neighbor discovery-settings
set discover-interface-list=MGMT
/tool mac-server
set allowed-interface-list=MGMT
/tool mac-server mac-winbox
set allowed-interface-list=MGMT

/user
add name=noc-admin group=full password="<NOC-ADMIN-PASSWORD>"
set [ find name=admin ] password="<ADMIN-PASSWORD>"

######## Updates ########
# Sets the channel only. Install with: /system package update install
/system package update
set channel=long-term

######## Scheduled tasks and backups ########
# The daily backup replaces the one from the day before
/system scheduler
add name=daily-backup interval=1d start-time=03:00:00 \
    on-event="/system backup save name=backup_daily password=\"<BACKUP-PASSWORD>\""
add name=signal-monitor interval=5m start-time=00:00:00 on-event=signal-monitor

/system backup save name=wisp-config password="<BACKUP-PASSWORD>"
/export file=wisp-config
