# MikroTik Router Basic Configuration Template
# Replace values in <brackets> with your specific configuration

# Reset configuration (uncomment if needed)
# /system reset-configuration no-defaults=yes skip-backup=yes

# Set system identity
/system identity
set name="<YOUR-ROUTER-NAME>"

# Set system time
/system clock
set time-zone-name="<YOUR-TIMEZONE>"

# Secure the router
# Change admin password
/user set admin password="<YOUR-STRONG-PASSWORD>"

# Disable unused services
/ip service
set telnet disabled=yes
set ftp disabled=yes
set www-ssl certificate=none disabled=no
set api disabled=yes
set api-ssl disabled=yes

# Configure interfaces
# WAN interface (usually ether1)
/interface ethernet
set [ find default-name=ether1 ] comment="WAN"

# LAN interface (usually ether2)
/interface ethernet
set [ find default-name=ether2 ] comment="LAN"

# Configure IP addresses
# WAN IP (for dynamic IP via DHCP)
/ip dhcp-client
add interface=ether1 disabled=no

# LAN IP
/ip address
add address=192.168.1.1/24 interface=ether2 network=192.168.1.0

# Configure DNS
/ip dns
set servers=8.8.8.8,8.8.4.4
set allow-remote-requests=yes

# Configure DHCP Server
/ip pool
add name=dhcp_pool1 ranges=192.168.1.2-192.168.1.254

/ip dhcp-server network
add address=192.168.1.0/24 gateway=192.168.1.1 dns-server=192.168.1.1

/ip dhcp-server
add address-pool=dhcp_pool1 interface=ether2 name=dhcp1

# Basic Firewall Rules
/ip firewall filter
# Drop invalid connections
add chain=input connection-state=invalid action=drop comment="drop invalid connections"

# Accept established/related connections
add chain=input connection-state=established,related action=accept comment="accept established/related connections"

# Accept ICMP
add chain=input protocol=icmp action=accept comment="accept ICMP"

# Allow DNS
add chain=input protocol=udp port=53 action=accept comment="allow DNS"

# Drop all other incoming connections
add chain=input action=drop comment="drop all other incoming connections"

# NAT Configuration
/ip firewall nat
add chain=srcnat out-interface=ether1 action=masquerade comment="NAT for LAN"

# Basic QoS (PCQ)
/queue type
add kind=pcq name=pcq-download pcq-rate=0
add kind=pcq name=pcq-upload pcq-rate=0

/queue simple
add name="PCQ_Download" target=192.168.1.0/24 dst=0.0.0.0/0 queue=pcq-download/pcq-upload

# Bandwidth monitoring
/tool graphing interface
add interface=ether1
add interface=ether2

# Enable automatic updates
/system package update
set channel=long-term

# Basic NTP client setup
/system ntp client
set enabled=yes primary-ntp=pool.ntp.org secondary-ntp=time.google.com

# Backup configuration
/system backup
save name=initial-config

# Export configuration
/export file=initial-config

# Additional Security Measures
# Block common attack ports
/ip firewall filter
add chain=input protocol=tcp psd=21,3s,3,1 action=drop comment="drop port scan"
add chain=input protocol=tcp dst-port=23 action=drop comment="drop telnet"
add chain=input protocol=tcp dst-port=22 src-address-list=!allowed-ssh action=drop comment="drop ssh"

# Add address-list for SSH access (replace with your trusted IP)
/ip firewall address-list
add address=<YOUR-TRUSTED-IP> list=allowed-ssh comment="Trusted IP for SSH"

# Enable SSH with stronger security
/ip ssh
set strong-crypto=yes

# Configure logging
/system logging
add action=disk topics=error
add action=disk topics=warning
add action=disk topics=info