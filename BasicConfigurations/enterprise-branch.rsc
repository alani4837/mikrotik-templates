# MikroTik Enterprise Branch Office Configuration
# Suitable for enterprise branch offices with advanced security and management needs

# System Identity
/system identity
set name="BRANCH-ROUTER-01"

# Enhanced Security Settings
/user add name=admin-backup group=full password="<BACKUP-ADMIN-PASSWORD>"
/user set admin password="<STRONG-ADMIN-PASSWORD>"
/ip service disable telnet,ftp,api,api-ssl
/ip service set ssh address=<HQ-MANAGEMENT-SUBNET>

# NTP Configuration
/system ntp client
set enabled=yes primary-ntp=pool.ntp.org secondary-ntp=time.google.com
/system clock
set time-zone-name=America/New_York

# Interface Configuration
/interface ethernet
set [ find default-name=ether1 ] comment="WAN-PRIMARY"
set [ find default-name=ether2 ] comment="WAN-BACKUP"
set [ find default-name=ether3 ] comment="LAN-CORE"
set [ find default-name=ether4 ] comment="LAN-ACCESS"
set [ find default-name=ether5 ] comment="MGMT"

# VLAN Configuration
/interface vlan
add interface=ether3 name=vlan-data vlan-id=10
add interface=ether3 name=vlan-voice vlan-id=20
add interface=ether3 name=vlan-guest vlan-id=30
add interface=ether5 name=vlan-mgmt vlan-id=99

# Bridge Configuration
/interface bridge
add name=bridge-core
/interface bridge port
add bridge=bridge-core interface=ether3
add bridge=bridge-core interface=ether4

# IP Address Configuration
# WAN Configuration
/ip dhcp-client
add interface=ether1 disabled=no comment="Primary WAN"
add interface=ether2 disabled=no comment="Backup WAN"

# LAN Configuration
/ip address
add address=10.10.10.1/24 interface=vlan-data network=10.10.10.0 comment="Data VLAN"
add address=10.10.20.1/24 interface=vlan-voice network=10.10.20.0 comment="Voice VLAN"
add address=10.10.30.1/24 interface=vlan-guest network=10.10.30.0 comment="Guest VLAN"
add address=10.10.99.1/24 interface=vlan-mgmt network=10.10.99.0 comment="Management VLAN"

# OSPF Configuration for Internal Routing
/routing ospf instance
set [ find default=yes ] router-id=10.10.99.1
/routing ospf network
add area=backbone network=10.10.10.0/24
add area=backbone network=10.10.20.0/24
add area=backbone network=10.10.99.0/24

# BGP Configuration for WAN Redundancy
/routing bgp instance
set default as=65530
/routing bgp peer
add name=upstream1 instance=default remote-address=<PRIMARY-ISP-IP> remote-as=<PRIMARY-ISP-AS>
add name=upstream2 instance=default remote-address=<BACKUP-ISP-IP> remote-as=<BACKUP-ISP-AS>

# DHCP Server Configuration
# Data VLAN DHCP
/ip pool
add name=data-pool ranges=10.10.10.100-10.10.10.200
/ip dhcp-server network
add address=10.10.10.0/24 gateway=10.10.10.1 dns-server=10.10.10.1
/ip dhcp-server
add address-pool=data-pool interface=vlan-data name=data-dhcp disabled=no

# Voice VLAN DHCP
/ip pool
add name=voice-pool ranges=10.10.20.100-10.10.20.200
/ip dhcp-server network
add address=10.10.20.0/24 gateway=10.10.20.1 dns-server=10.10.20.1
/ip dhcp-server
add address-pool=voice-pool interface=vlan-voice name=voice-dhcp disabled=no

# IPSec VPN Configuration
/ip ipsec proposal
add auth-algorithms=sha256 enc-algorithms=aes-256-cbc name=proposal1
/ip ipsec peer
add address=<HQ-VPN-IP>/32 name=HQ-VPN
/ip ipsec policy
add dst-address=<HQ-SUBNET> peer=HQ-VPN src-address=10.10.10.0/24 tunnel=yes

# Advanced Firewall Configuration
/ip firewall filter
# Default Drop Rules
add chain=input action=drop comment="Drop all incoming not explicitly allowed"
add chain=forward action=drop comment="Drop all forward not explicitly allowed"

# Allow Established Connections
add chain=input connection-state=established,related action=accept
add chain=forward connection-state=established,related action=accept

# Allow IPSec VPN
add chain=input protocol=ipsec-esp action=accept
add chain=input protocol=udp dst-port=500 action=accept
add chain=input protocol=udp dst-port=4500 action=accept

# Allow Management Access Only from Management VLAN
add chain=input src-address=10.10.99.0/24 dst-port=22 protocol=tcp action=accept comment="SSH from Management"
add chain=input src-address=10.10.99.0/24 dst-port=8291 protocol=tcp action=accept comment="Winbox from Management"

# VLAN Isolation
add chain=forward src-address=10.10.30.0/24 dst-address=10.10.10.0/24 action=drop comment="Block Guest to Data"
add chain=forward src-address=10.10.30.0/24 dst-address=10.10.20.0/24 action=drop comment="Block Guest to Voice"

# QoS Configuration
/queue type
add kind=pcq name=pcq-voice-up pcq-rate=512k pcq-classifier=src-address
add kind=pcq name=pcq-voice-down pcq-rate=512k pcq-classifier=dst-address

/queue tree
add name=QOS-MAIN parent=bridge-core
add name=VOICE parent=QOS-MAIN priority=1 queue=pcq-voice-up/pcq-voice-down

# SNMP Configuration for Monitoring
/snmp
set enabled=yes trap-community=<SNMP-COMMUNITY> trap-version=2
/snmp community
add addresses=<MONITORING-SERVER> name=<SNMP-COMMUNITY>

# Logging Configuration
/system logging action
add name=remote remote=<SYSLOG-SERVER> target=remote
/system logging
add action=remote topics=error,info,warning

# Backup Configuration
/system backup
save name=branch-config
# Schedule daily backups
/system scheduler
add interval=1d name=daily-backup on-event="/system backup save name=daily-backup"

# Export Configuration
/export file=branch-config