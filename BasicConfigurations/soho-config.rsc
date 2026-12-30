# MikroTik SOHO (Small Office/Home Office) Configuration
# Staff and guest networks, separated with VLANs, with WiFi for both
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Start from an empty router:
#        /system reset-configuration no-defaults=yes skip-backup=yes \
#            run-after-reset=soho-config.rsc
#   3. Ports: ether1 = internet, ether2 = staff, ether3 = guests.
#   4. WiFi uses the /interface wifi menu (wifi-qcom and similar drivers).
#      Without such a radio the WiFi part is skipped.

######## Identity and time ########
/system identity
set name="SOHO-Router"

/system clock
set time-zone-name="<YOUR-TIMEZONE>"

/system ntp client
set enabled=yes servers=pool.ntp.org,time.cloudflare.com

######## Interfaces and VLANs ########
/interface ethernet
set [ find default-name=ether1 ] comment="WAN"
set [ find default-name=ether2 ] comment="LAN-STAFF"
set [ find default-name=ether3 ] comment="LAN-GUEST"

# VLAN filtering is turned on at the end, when everything is in place
/interface bridge
add name=bridge vlan-filtering=no

# Normal devices plug in here: the port adds the VLAN for them
/interface bridge port
add bridge=bridge interface=ether2 pvid=10 \
    frame-types=admit-only-untagged-and-priority-tagged
add bridge=bridge interface=ether3 pvid=20 \
    frame-types=admit-only-untagged-and-priority-tagged

/interface bridge vlan
add bridge=bridge tagged=bridge vlan-ids=10
add bridge=bridge tagged=bridge vlan-ids=20

/interface vlan
add interface=bridge name=vlan-staff vlan-id=10
add interface=bridge name=vlan-guest vlan-id=20

/interface list
add name=WAN comment="Internet side"
add name=LAN comment="Staff network"
add name=GUEST comment="Guest network"

/interface list member
add list=WAN interface=ether1
add list=LAN interface=vlan-staff
add list=GUEST interface=vlan-guest

######## Addresses ########
/ip dhcp-client
add interface=ether1 use-peer-dns=no use-peer-ntp=no disabled=no

/ip address
add address=192.168.1.1/24 interface=vlan-staff comment="Staff Network"
add address=192.168.2.1/24 interface=vlan-guest comment="Guest Network"

######## DNS and DHCP ########
/ip dns
set servers=1.1.1.1,8.8.8.8 allow-remote-requests=yes

/ip pool
add name=staff-pool ranges=192.168.1.10-192.168.1.250
add name=guest-pool ranges=192.168.2.10-192.168.2.250

/ip dhcp-server network
add address=192.168.1.0/24 gateway=192.168.1.1 dns-server=192.168.1.1
add address=192.168.2.0/24 gateway=192.168.2.1 dns-server=192.168.2.1

/ip dhcp-server
add name=staff-dhcp interface=vlan-staff address-pool=staff-pool disabled=no
add name=guest-dhcp interface=vlan-guest address-pool=guest-pool \
    lease-time=2h disabled=no

######## WiFi ########
/interface wifi security
add name=staff-security authentication-types=wpa2-psk,wpa3-psk \
    passphrase="<STAFF-WIFI-PASSWORD>"
add name=guest-security authentication-types=wpa2-psk,wpa3-psk \
    passphrase="<GUEST-WIFI-PASSWORD>"

# Guests cannot see each other
/interface wifi datapath
add name=guest-datapath client-isolation=yes

# Example country: Netherlands
/interface wifi configuration
add name=staff-wifi ssid="SOHO-Staff" country="<COUNTRY>" mode=ap \
    security=staff-security
add name=guest-wifi ssid="SOHO-Guest" country="<COUNTRY>" mode=ap \
    security=guest-security datapath=guest-datapath

# Every radio gets the staff network, plus a virtual guest network
:foreach radio in=[/interface wifi find where default-name~"^wifi"] do={
    :local radioName [/interface wifi get $radio name]
    :local guestName ("guest-" . $radioName)
    /interface wifi set $radio configuration=staff-wifi disabled=no
    /interface wifi add name=$guestName master-interface=$radioName \
        configuration=guest-wifi disabled=no
    /interface bridge port add bridge=bridge interface=$radioName pvid=10
    /interface bridge port add bridge=bridge interface=$guestName pvid=20
}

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
add chain=input action=accept in-interface-list=LAN \
    comment="input: accept staff"
add chain=input action=accept protocol=udp dst-port=53 \
    in-interface-list=GUEST comment="input: accept guest DNS (UDP)"
add chain=input action=accept protocol=tcp dst-port=53 \
    in-interface-list=GUEST comment="input: accept guest DNS (TCP)"
add chain=input action=drop \
    comment="input: drop everything else"

# Guests reach the internet only. The last rule keeps them out of the staff network.
add chain=forward action=accept connection-state=established,related,untracked \
    comment="forward: accept established"
add chain=forward action=drop connection-state=invalid \
    comment="forward: drop invalid"
add chain=forward action=jump jump-target=forward-custom \
    comment="forward: add-on rules"
add chain=forward action=accept in-interface-list=LAN out-interface-list=WAN \
    comment="forward: accept staff to internet"
add chain=forward action=accept in-interface-list=GUEST out-interface-list=WAN \
    comment="forward: accept guests to internet"
add chain=forward action=accept in-interface-list=WAN \
    connection-nat-state=dstnat comment="forward: accept port forwards"
add chain=forward action=drop \
    comment="forward: drop everything else"

/ip firewall nat
add chain=srcnat action=masquerade out-interface-list=WAN \
    ipsec-policy=out,none comment="NAT for All Networks"

# This template has no IPv6 firewall, so IPv6 is off.
# Add /ipv6 firewall filter rules before you turn it on.
/ipv6 settings
set disable-ipv6=yes

######## QoS ########
# Each guest device gets up to 2M upload and 5M download.
# Do not add a FastTrack rule: it bypasses queues.
/queue type
add name=pcq-up-guest kind=pcq pcq-rate=2M pcq-classifier=src-address
add name=pcq-down-guest kind=pcq pcq-rate=5M pcq-classifier=dst-address

# All guests together, in upload/download order
/queue simple
add name="Guest-Limit" target=192.168.2.0/24 \
    queue=pcq-up-guest/pcq-down-guest max-limit=10M/30M \
    comment="Limit Guest Network Bandwidth"

######## Router access ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set www-ssl disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=192.168.1.0/24
set winbox address=192.168.1.0/24

/ip ssh
set strong-crypto=yes

/ip neighbor discovery-settings
set discover-interface-list=LAN
/tool mac-server
set allowed-interface-list=LAN
/tool mac-server mac-winbox
set allowed-interface-list=LAN

/user
set [ find name=admin ] password="<STRONG-PASSWORD>"

######## Turn on VLAN filtering ########
/interface bridge
set [ find name=bridge ] vlan-filtering=yes

######## First backup ########
# The export leaves out passwords and keys
/system backup save name=soho-config password="<BACKUP-PASSWORD>"
/export file=soho-config
