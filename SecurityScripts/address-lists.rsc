# MikroTik Address Lists for Common Threats
# Includes both static and dynamic address lists

# Create Static Address Lists
/ip firewall address-list

# Known Malware Command & Control Servers
add address=185.130.5.201 list=malware_cnc comment="Known malware C&C"
add address=192.99.142.232 list=malware_cnc comment="Known malware C&C"
add address=195.123.209.81 list=malware_cnc comment="Known malware C&C"

# Known Spam Sources
add address=91.200.12.0/24 list=spam_sources comment="Known spam source"
add address=194.67.210.0/24 list=spam_sources comment="Known spam source"

# Tor Exit Nodes (example entries)
add address=171.25.193.20 list=tor_exits comment="Tor exit node"
add address=171.25.193.25 list=tor_exits comment="Tor exit node"

# Bogon Networks
add address=0.0.0.0/8 list=bogons comment="RFC 1700"
add address=10.0.0.0/8 list=bogons comment="RFC 1918"
add address=100.64.0.0/10 list=bogons comment="RFC 6598"
add address=127.0.0.0/8 list=bogons comment="RFC 1122"
add address=169.254.0.0/16 list=bogons comment="RFC 3927"
add address=172.16.0.0/12 list=bogons comment="RFC 1918"
add address=192.0.0.0/24 list=bogons comment="RFC 6890"
add address=192.0.2.0/24 list=bogons comment="RFC 5737"
add address=192.168.0.0/16 list=bogons comment="RFC 1918"
add address=198.18.0.0/15 list=bogons comment="RFC 2544"
add address=198.51.100.0/24 list=bogons comment="RFC 5737"
add address=203.0.113.0/24 list=bogons comment="RFC 5737"
add address=224.0.0.0/4 list=bogons comment="RFC 5771"
add address=240.0.0.0/4 list=bogons comment="RFC 1112"

# Dynamic Address Lists Rules
/ip firewall filter

# Port Scan Detection
add chain=input action=add-src-to-address-list address-list="port_scanners" \
    address-list-timeout=2w comment="Port Scanners" protocol=tcp psd=21,3s,3,1

# SSH Brute Force Protection
add chain=input action=add-src-to-address-list address-list="ssh_blacklist" \
    address-list-timeout=1w comment="SSH Blacklist" connection-state=new \
    dst-port=22 protocol=tcp src-address-list=ssh_stage3

# Web Brute Force Protection
add chain=input action=add-src-to-address-list address-list="http_blacklist" \
    address-list-timeout=1d comment="HTTP Blacklist" connection-state=new \
    dst-port=80 protocol=tcp src-address-list=http_attacker

# DOS Protection
add chain=input action=add-src-to-address-list address-list="dos_blacklist" \
    address-list-timeout=1d comment="DOS Blacklist" connection-limit=30,32 \
    protocol=tcp

# Apply Address Lists
/ip firewall filter

# Block Malware C&C
add chain=forward action=drop comment="Drop Known Malware C&C" \
    src-address-list=malware_cnc
add chain=forward action=drop comment="Drop Known Malware C&C" \
    dst-address-list=malware_cnc

# Block Spam Sources
add chain=forward action=drop comment="Drop Known Spam Sources" \
    src-address-list=spam_sources

# Block Tor Exit Nodes
add chain=forward action=drop comment="Drop Tor Exit Nodes" \
    src-address-list=tor_exits

# Block Bogons
add chain=input action=drop comment="Drop Bogon Networks" \
    src-address-list=bogons

# Block Dynamic Lists
add chain=forward action=drop comment="Drop Port Scanners" \
    src-address-list=port_scanners
add chain=forward action=drop comment="Drop SSH Blacklist" \
    src-address-list=ssh_blacklist
add chain=forward action=drop comment="Drop HTTP Blacklist" \
    src-address-list=http_blacklist
add chain=forward action=drop comment="Drop DOS Blacklist" \
    src-address-list=dos_blacklist

# Address List Maintenance Script
/system script
add name="clean-address-lists" source={
    /ip firewall address-list remove [find dynamic=yes]
    :log info "Address lists cleaned."
}

# Schedule Address List Maintenance
/system scheduler
add interval=1d name=clean-lists on-event=clean-address-lists \
    start-time=02:00:00