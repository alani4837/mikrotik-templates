# MikroTik ISP CPE (Customer Premises Equipment) Configuration
# Customer router managed by the provider: a service VLAN and a management VLAN
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Start from an empty router:
#        /system reset-configuration no-defaults=yes skip-backup=yes \
#            run-after-reset=isp-cpe.rsc
#   3. Ports: ether1 = provider line, ether2 = customer network.

######## Identity and time ########
/system identity
set name="CPE-<CUSTOMER-ID>"

/system clock
set time-zone-name="<YOUR-TIMEZONE>"

/system ntp client
set enabled=yes servers=pool.ntp.org,time.cloudflare.com

######## Interfaces ########
/interface ethernet
set [ find default-name=ether1 ] comment="ISP-UPLINK"
set [ find default-name=ether2 ] comment="CUSTOMER-LAN"

/interface vlan
add interface=ether1 name=vlan-service vlan-id=<SERVICE-VLAN-ID>
add interface=ether1 name=vlan-mgmt vlan-id=<MGMT-VLAN-ID>

/interface list
add name=WAN comment="Customer internet service"
add name=LAN comment="Customer network"
add name=MGMT comment="Provider management"

/interface list member
add list=WAN interface=vlan-service
add list=LAN interface=ether2
add list=MGMT interface=vlan-mgmt

######## Addresses and routes ########
/ip address
add address=<SERVICE-IP>/30 interface=vlan-service comment="WAN Service VLAN"
add address=<MGMT-IP>/24 interface=vlan-mgmt comment="Management VLAN"
add address=192.168.88.1/24 interface=ether2 comment="Customer LAN"

# Internet through the service VLAN, provider networks through the management VLAN
/ip route
add dst-address=0.0.0.0/0 gateway=<SERVICE-GATEWAY> comment="Internet"
add dst-address=<ISP-MGMT-NETWORK> gateway=<MGMT-GATEWAY> \
    comment="Provider management network"
add dst-address=<ISP-MONITORING-NETWORK> gateway=<MGMT-GATEWAY> \
    comment="Provider monitoring network"

######## DNS and DHCP ########
/ip dns
set servers=<ISP-PRIMARY-DNS>,<ISP-SECONDARY-DNS> allow-remote-requests=yes

/ip pool
add name=customer-pool ranges=192.168.88.10-192.168.88.250

/ip dhcp-server network
add address=192.168.88.0/24 gateway=192.168.88.1 dns-server=192.168.88.1

/ip dhcp-server
add name=customer-dhcp interface=ether2 address-pool=customer-pool disabled=no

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
add chain=input action=accept protocol=tcp dst-port=22,8291 \
    src-address=<ISP-MGMT-NETWORK> in-interface-list=MGMT \
    comment="input: accept provider management"
add chain=input action=accept protocol=udp dst-port=161 \
    src-address=<ISP-MONITORING-NETWORK> in-interface-list=MGMT \
    comment="input: accept SNMP"
add chain=input action=accept protocol=udp dst-port=53 \
    in-interface-list=LAN comment="input: accept customer DNS (UDP)"
add chain=input action=accept protocol=tcp dst-port=53 \
    in-interface-list=LAN comment="input: accept customer DNS (TCP)"
add chain=input action=drop \
    comment="input: drop everything else"

add chain=forward action=accept connection-state=established,related,untracked \
    comment="forward: accept established"
add chain=forward action=drop connection-state=invalid \
    comment="forward: drop invalid"
add chain=forward action=jump jump-target=forward-custom \
    comment="forward: add-on rules"
add chain=forward action=accept in-interface-list=LAN out-interface-list=WAN \
    comment="forward: accept customer to internet"
add chain=forward action=accept in-interface-list=WAN \
    connection-nat-state=dstnat comment="forward: accept port forwards"
add chain=forward action=drop \
    comment="forward: drop everything else"

/ip firewall nat
add chain=srcnat action=masquerade out-interface-list=WAN \
    ipsec-policy=out,none comment="NAT for Customer LAN"

# This template has no IPv6 firewall, so IPv6 is off.
# Add /ipv6 firewall filter rules before you turn it on.
/ipv6 settings
set disable-ipv6=yes

######## Customer speed ########
# max-limit is the speed of the whole subscription, in upload/download order,
# for example max-limit=20M/100M. PCQ shares it fairly between the devices.
# Do not add a FastTrack rule: it bypasses queues.
/queue simple
add name="Customer-Plan" target=192.168.88.0/24 \
    queue=pcq-upload-default/pcq-download-default \
    max-limit=<UPLOAD-LIMIT>/<DOWNLOAD-LIMIT>

######## Monitoring ########
# See the graphs in WinBox under Tools > Graphing
/tool graphing interface
add interface=ether1 allow-address=<ISP-MGMT-NETWORK>
add interface=ether2 allow-address=<ISP-MGMT-NETWORK>
/tool graphing queue
add simple-queue="Customer-Plan" allow-address=<ISP-MGMT-NETWORK>

# SNMPv3 with login and encryption. The default "public" community is turned off.
/snmp community
set [ find default=yes ] disabled=yes
add name="<SNMP-USER>" addresses=<ISP-MONITORING-NETWORK> security=private \
    authentication-protocol=SHA1 authentication-password="<SNMP-AUTH-PASSWORD>" \
    encryption-protocol=AES encryption-password="<SNMP-ENCRYPTION-PASSWORD>" \
    read-access=yes write-access=no

/snmp
set enabled=yes contact="<ISP-NOC-CONTACT>" location="<CUSTOMER-LOCATION>" \
    trap-version=3 trap-community="<SNMP-USER>"

######## Remote logging ########
# "remote" is a built-in action, so it is changed and not added.
# One rule per topic: topics=error,warning would only match messages with both.
/system logging action
set [ find name=remote ] remote=<ISP-SYSLOG-SERVER>

/system logging
add action=remote topics=critical
add action=remote topics=error
add action=remote topics=warning
add action=remote topics=info

######## Router access ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set www-ssl disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=<ISP-MGMT-NETWORK>
set winbox address=<ISP-MGMT-NETWORK>

/ip ssh
set strong-crypto=yes

/ip neighbor discovery-settings
set discover-interface-list=MGMT
/tool mac-server
set allowed-interface-list=none
/tool mac-server mac-winbox
set allowed-interface-list=none

# Only the provider can reach the router, so both users are provider accounts
/user
add name=isp-admin group=full password="<ISP-ADMIN-PASSWORD>"
set [ find name=admin ] password="<ADMIN-PASSWORD>"

######## Updates ########
# Sets the channel only. Install with: /system package update install
/system package update
set channel=long-term

######## Backups ########
# The daily backup replaces the one from the day before
/system scheduler
add name=daily-backup interval=1d start-time=03:00:00 \
    on-event="/system backup save name=backup_daily password=\"<BACKUP-PASSWORD>\""

/system backup save name=initial-config password="<BACKUP-PASSWORD>"
/export file=cpe-config
