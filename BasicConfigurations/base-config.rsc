# MikroTik Router Basic Configuration Template
# For RouterOS 7.20 or later
#
# Before you import:
#   1. Replace every value in <BRACKETS>.
#   2. Start from an empty router, or the addresses and firewall rules here
#      will clash with the default configuration:
#        /system reset-configuration no-defaults=yes skip-backup=yes \
#            run-after-reset=base-config.rsc
#   3. ether1 = internet, ether2 = local network. Change them if yours differ.

######## Identity and time ########
/system identity
set name="<YOUR-ROUTER-NAME>"

# Example: Europe/Amsterdam
/system clock
set time-zone-name="<YOUR-TIMEZONE>"

/system ntp client
set enabled=yes servers=pool.ntp.org,time.cloudflare.com

######## Interfaces ########
/interface ethernet
set [ find default-name=ether1 ] comment="WAN"
set [ find default-name=ether2 ] comment="LAN"

# The firewall uses these lists, so a new port only has to be added here
/interface list
add name=WAN comment="Internet side"
add name=LAN comment="Trusted local side"

/interface list member
add list=WAN interface=ether1
add list=LAN interface=ether2

######## Addresses ########
# WAN address from the provider
/ip dhcp-client
add interface=ether1 use-peer-dns=no use-peer-ntp=no disabled=no

# LAN address
/ip address
add address=192.168.1.1/24 interface=ether2

######## DNS and DHCP ########
# The router answers DNS for the LAN. The firewall below blocks DNS from the WAN.
/ip dns
set servers=1.1.1.1,8.8.8.8 allow-remote-requests=yes

/ip pool
add name=dhcp_pool1 ranges=192.168.1.10-192.168.1.254

/ip dhcp-server network
add address=192.168.1.0/24 gateway=192.168.1.1 dns-server=192.168.1.1

/ip dhcp-server
add name=dhcp1 interface=ether2 address-pool=dhcp_pool1 disabled=no

######## Firewall ########
# Only this address may use SSH
/ip firewall address-list
add list=allowed-ssh address="<YOUR-TRUSTED-IP>" comment="Trusted IP for SSH"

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
add chain=input action=accept protocol=tcp dst-port=22 \
    src-address-list=allowed-ssh comment="input: accept SSH from trusted IP"
add chain=input action=drop protocol=tcp dst-port=22 \
    comment="input: drop other SSH"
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

# ipsec-policy keeps IPsec tunnel traffic out of the NAT
/ip firewall nat
add chain=srcnat action=masquerade out-interface-list=WAN \
    ipsec-policy=out,none comment="NAT for LAN"

# This template has no IPv6 firewall, so IPv6 is off.
# Add /ipv6 firewall filter rules before you turn it on.
/ipv6 settings
set disable-ipv6=yes

######## Router access ########
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www disabled=yes
set www-ssl disabled=yes
set api disabled=yes
set api-ssl disabled=yes
set ssh address=192.168.1.0/24,<YOUR-TRUSTED-IP>/32
set winbox address=192.168.1.0/24

/ip ssh
set strong-crypto=yes

# Do not show the router or accept MAC logins on the internet side
/ip neighbor discovery-settings
set discover-interface-list=LAN
/tool mac-server
set allowed-interface-list=LAN
/tool mac-server mac-winbox
set allowed-interface-list=LAN

######## QoS ########
# PCQ shares the line fairly between devices. It only works with a max-limit a
# little below your real line speed, for example max-limit=45M/95M.
# Order is upload/download. Do not add a FastTrack rule: it bypasses queues.
/queue simple
add name="LAN-Fair-Share" target=192.168.1.0/24 \
    queue=pcq-upload-default/pcq-download-default \
    max-limit=<UPLOAD-LIMIT>/<DOWNLOAD-LIMIT>

######## Monitoring and logging ########
# See the graphs in WinBox under Tools > Graphing
/tool graphing interface
add interface=ether1 allow-address=192.168.1.0/24
add interface=ether2 allow-address=192.168.1.0/24

# Info and warning messages already go to memory. Only errors go to disk,
# because constant writing wears out the flash memory.
/system logging
add action=disk topics=critical
add action=disk topics=error

######## Updates ########
# Sets the channel only. Install with: /system package update install
/system package update
set channel=long-term

######## Admin password ########
/user
set [ find name=admin ] password="<YOUR-STRONG-PASSWORD>"

######## First backup ########
# The export leaves out passwords and keys
/system backup save name=initial-config password="<BACKUP-PASSWORD>"
/export file=initial-config
