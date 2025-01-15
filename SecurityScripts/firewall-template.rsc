# MikroTik Comprehensive Firewall Templates
# Different scenarios for various security needs

###### Basic Security Template ######
/ip firewall filter
# Input Chain - Default Drop
add chain=input action=drop comment="Drop Invalid" connection-state=invalid
add chain=input action=accept comment="Accept Established" connection-state=established,related
add chain=input action=accept comment="Accept ICMP" protocol=icmp limit=50/5s,2
add chain=input action=drop comment="Drop All Other Input" log=yes log-prefix="DROP INPUT"

# Forward Chain - Default Drop
add chain=forward action=drop comment="Drop Invalid" connection-state=invalid
add chain=forward action=accept comment="Accept Established" connection-state=established,related
add chain=forward action=drop comment="Drop All Other Forward" log=yes log-prefix="DROP FORWARD"

###### Advanced Security Template ######
/ip firewall filter
# Anti-spoofing
add chain=input action=drop comment="Drop Invalid SRC IP" src-address=127.0.0.0/8
add chain=input action=drop comment="Drop Invalid SRC IP" src-address=224.0.0.0/4
add chain=input action=drop comment="Drop Invalid SRC IP" src-address=172.16.0.0/12
add chain=input action=drop comment="Drop Invalid SRC IP" src-address=192.168.0.0/16

# Port Scan Detection
add chain=input action=drop comment="Drop Port Scanners" protocol=tcp psd=21,3s,3,1
add chain=input action=add-src-to-address-list address-list="port_scanners" \
    address-list-timeout=2w comment="Port Scanners to List" protocol=tcp psd=21,3s,3,1

# SYN Flood Protection
add chain=input action=accept comment="Accept SYN" connection-state=new \
    protocol=tcp tcp-flags=syn limit=50/5s
add chain=input action=drop comment="Drop SYN Flood" connection-state=new \
    protocol=tcp tcp-flags=syn

# SSH Brute Force Prevention
add chain=input action=accept comment="Accept SSH" connection-state=new \
    dst-port=22 protocol=tcp src-address-list=ssh_whitelist
add chain=input action=add-src-to-address-list address-list=ssh_blacklist \
    address-list-timeout=1w comment="SSH Blacklist" connection-state=new \
    dst-port=22 protocol=tcp src-address-list=ssh_stage3
add chain=input action=add-src-to-address-list address-list=ssh_stage3 \
    address-list-timeout=1m comment="SSH Stage 3" connection-state=new \
    dst-port=22 protocol=tcp src-address-list=ssh_stage2
add chain=input action=add-src-to-address-list address-list=ssh_stage2 \
    address-list-timeout=1m comment="SSH Stage 2" connection-state=new \
    dst-port=22 protocol=tcp src-address-list=ssh_stage1
add chain=input action=add-src-to-address-list address-list=ssh_stage1 \
    address-list-timeout=1m comment="SSH Stage 1" connection-state=new \
    dst-port=22 protocol=tcp
add chain=input action=drop comment="Drop SSH Brute Force" dst-port=22 \
    protocol=tcp src-address-list=ssh_blacklist

###### DMZ Template ######
/ip firewall filter
# DMZ Rules
add chain=forward action=accept comment="Allow WWW from WAN to DMZ" \
    connection-state=new dst-address=<DMZ-SUBNET> dst-port=80,443 \
    protocol=tcp src-address=!<LAN-SUBNET>
add chain=forward action=accept comment="Allow DNS from DMZ" \
    dst-port=53 protocol=udp src-address=<DMZ-SUBNET>
add chain=forward action=drop comment="Drop DMZ to LAN" \
    src-address=<DMZ-SUBNET> dst-address=<LAN-SUBNET>

###### IoT Network Template ######
/ip firewall filter
# IoT Protection
add chain=forward action=accept comment="Allow IoT DNS" \
    dst-port=53 protocol=udp src-address=<IOT-SUBNET>
add chain=forward action=accept comment="Allow IoT NTP" \
    dst-port=123 protocol=udp src-address=<IOT-SUBNET>
add chain=forward action=accept comment="Allow IoT HTTPS" \
    dst-port=443 protocol=tcp src-address=<IOT-SUBNET>
add chain=forward action=drop comment="Drop IoT to LAN" \
    src-address=<IOT-SUBNET> dst-address=<LAN-SUBNET>
add chain=forward action=drop comment="Drop IoT Other" \
    src-address=<IOT-SUBNET>

###### Guest Network Template ######
/ip firewall filter
# Guest Network Protection
add chain=forward action=accept comment="Allow Guest DNS" \
    dst-port=53 protocol=udp src-address=<GUEST-SUBNET>
add chain=forward action=accept comment="Allow Guest Web" \
    dst-port=80,443 protocol=tcp src-address=<GUEST-SUBNET>
add chain=forward action=drop comment="Drop Guest to LAN" \
    src-address=<GUEST-SUBNET> dst-address=<LAN-SUBNET>
add chain=forward action=drop comment="Drop Guest to Internal" \
    src-address=<GUEST-SUBNET> dst-address=!<GUEST-SUBNET>

###### Rate Limiting Template ######
/ip firewall filter
# ICMP Rate Limiting
add chain=icmp action=accept comment="Accept Limited ICMP" \
    limit=50/5s,2 protocol=icmp
add chain=icmp action=drop comment="Drop Excess ICMP" protocol=icmp

# Connection Rate Limiting
add chain=input action=accept comment="Accept Limited Connections" \
    connection-state=new limit=100/5s
add chain=input action=drop comment="Drop Excess Connections" \
    connection-state=new