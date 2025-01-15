# MikroTik SOHO (Small Office/Home Office) Configuration
# Suitable for small businesses and home offices with basic security and management needs

# System Identity
/system identity
set name="SOHO-Router"

# Basic Security Settings
/user set admin password="<STRONG-PASSWORD>"
/ip service disable telnet,ftp,api,api-ssl

# Interface Configuration
/interface ethernet
set [ find default-name=ether1 ] comment="WAN"
set [ find default-name=ether2 ] comment="LAN-MAIN"
set [ find default-name=ether3 ] comment="LAN-GUEST"

# VLAN Configuration for Network Separation
/interface vlan
add interface=ether2 name=vlan-staff vlan-id=10
add interface=ether3 name=vlan-guest vlan-id=20

# IP Address Configuration
# WAN Configuration (DHCP Client)
/ip dhcp-client
add interface=ether1 disabled=no

# LAN Configuration
/ip address
add address=192.168.1.1/24 interface=vlan-staff network=192.168.1.0 comment="Staff Network"
add address=192.168.2.1/24 interface=vlan-guest network=192.168.2.0 comment="Guest Network"

# DNS Configuration
/ip dns
set servers=8.8.8.8,1.1.1.1
set allow-remote-requests=yes

# DHCP Server Configuration
# Staff Network DHCP
/ip pool
add name=staff-pool ranges=192.168.1.10-192.168.1.250
/ip dhcp-server network
add address=192.168.1.0/24 gateway=192.168.1.1 dns-server=192.168.1.1
/ip dhcp-server
add address-pool=staff-pool interface=vlan-staff name=staff-dhcp disabled=no

# Guest Network DHCP
/ip pool
add name=guest-pool ranges=192.168.2.10-192.168.2.250
/ip dhcp-server network
add address=192.168.2.0/24 gateway=192.168.2.1 dns-server=192.168.2.1
/ip dhcp-server
add address-pool=guest-pool interface=vlan-guest name=guest-dhcp disabled=no

# Wireless Configuration
/interface wireless security-profiles
add authentication-types=wpa2-psk mode=dynamic-keys name=staff-security \
    wpa2-pre-shared-key="<STAFF-WIFI-PASSWORD>"
add authentication-types=wpa2-psk mode=dynamic-keys name=guest-security \
    wpa2-pre-shared-key="<GUEST-WIFI-PASSWORD>"

/interface wireless
add disabled=no name=staff-wifi security-profile=staff-security ssid=SOHO-Staff \
    frequency=auto band=2ghz-b/g/n
add disabled=no name=guest-wifi security-profile=guest-security ssid=SOHO-Guest \
    frequency=auto band=2ghz-b/g/n

# Firewall Configuration
/ip firewall filter
# Default Drop Rule
add chain=input action=drop comment="Drop all incoming not explicitly allowed"

# Allow Established Connections
add chain=input connection-state=established,related action=accept

# Allow ICMP
add chain=input protocol=icmp action=accept

# Allow DNS
add chain=input protocol=udp port=53 action=accept

# Guest Network Restrictions
add chain=forward src-address=192.168.2.0/24 dst-address=192.168.1.0/24 action=drop \
    comment="Prevent Guest to Staff Network Access"

# NAT Configuration
/ip firewall nat
add chain=srcnat out-interface=ether1 action=masquerade comment="NAT for All Networks"

# QoS Basic Configuration
/queue type
add kind=pcq name=pcq-up-guest pcq-rate=2M
add kind=pcq name=pcq-down-guest pcq-rate=5M

/queue simple
add name="Guest-Limit" target=192.168.2.0/24 queue=pcq-up-guest/pcq-down-guest \
    comment="Limit Guest Network Bandwidth"

# Backup Configuration
/system backup
save name=soho-config

# Export Configuration
/export file=soho-config