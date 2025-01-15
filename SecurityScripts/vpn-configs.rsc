# MikroTik VPN Configurations

######## IPsec Site-to-Site VPN Configuration ########
# IPsec Proposal Configuration
/ip ipsec proposal
add auth-algorithms=sha512 enc-algorithms=aes-256-gcm name=ipsec-phase2
add auth-algorithms=sha256 enc-algorithms=aes-256-cbc name=ipsec-mobile

# IPsec Peer Configuration
/ip ipsec peer
add address=<REMOTE-PUBLIC-IP>/32 name=site2site-peer1 \
    local-address=<LOCAL-PUBLIC-IP> profile=default
add address=0.0.0.0/0 name=mobile-clients local-address=<LOCAL-PUBLIC-IP> \
    profile=default

# IPsec Policy Configuration
/ip ipsec policy
add peer=site2site-peer1 src-address=<LOCAL-SUBNET> dst-address=<REMOTE-SUBNET> \
    tunnel=yes protocol=all
add peer=mobile-clients src-address=<LOCAL-SUBNET> dst-address=<VPN-CLIENT-POOL> \
    tunnel=yes protocol=all

# IPsec Identity for Mobile Clients
/ip ipsec identity
add peer=mobile-clients policy=mobile-policy-template \
    secret=<SHARED-KEY> generate-policy=port-strict

# IPsec Mode Config
/ip ipsec mode-config
add address-pool=vpn-pool name=mobile-mode \
    split-include=<LOCAL-SUBNET>

######## OpenVPN Server Configuration ########
# Certificate Creation
/certificate
add name=ca-template common-name=<CA-NAME> days-valid=3650 key-usage=key-cert-sign,crl-sign
add name=server-template common-name=<SERVER-NAME> days-valid=3650
sign ca-template name=ca
sign server-template name=server ca=ca

# OpenVPN Server Profile
/ppp profile
add name=ovpn-profile local-address=<VPN-SERVER-IP> remote-address=ovpn-pool \
    use-encryption=required

# OpenVPN Server
/interface ovpn-server server
set certificate=server default-profile=ovpn-profile enabled=yes \
    netmask=24 port=1194

# IP Pool for OpenVPN
/ip pool
add name=ovpn-pool ranges=<VPN-IP-RANGE>

# OpenVPN Authentication
/ppp secret
add name=<VPN-USER> password=<VPN-PASSWORD> profile=ovpn-profile \
    service=ovpn

######## WireGuard Configuration ########
# WireGuard Interface
/interface wireguard
add listen-port=13231 mtu=1420 name=wireguard1

# WireGuard Peer Configuration
/interface wireguard peers
add allowed-address=<PEER-SUBNET> endpoint-address=<PEER-PUBLIC-IP> \
    endpoint-port=13231 interface=wireguard1 \
    public-key="<PEER-PUBLIC-KEY>"

# WireGuard IP Address
/ip address
add address=<WIREGUARD-IP>/24 interface=wireguard1 network=<WIREGUARD-NETWORK>

######## Common VPN Firewall Rules ########
/ip firewall filter
# IPsec Rules
add chain=input action=accept protocol=ipsec-esp
add chain=input action=accept protocol=udp dst-port=500,4500

# OpenVPN Rules
add chain=input action=accept protocol=tcp dst-port=1194
add chain=input action=accept protocol=udp dst-port=1194

# WireGuard Rules
add chain=input action=accept protocol=udp dst-port=13231

# Forward Rules for VPN Traffic
add chain=forward action=accept connection-state=established,related
add chain=forward action=accept src-address=<VPN-CLIENT-POOL>
add chain=forward action=accept dst-address=<VPN-CLIENT-POOL>

######## NAT Rules for VPN ########
/ip firewall nat
add chain=srcnat action=masquerade src-address=<VPN-CLIENT-POOL>

######## VPN Monitoring and Logging ########
/system logging
add action=disk topics=ipsec
add action=disk topics=ovpn
add action=disk topics=wireguard

######## VPN Status Script ########
/system script
add name="vpn-status" source={
    :local vpnStatus "VPN Status Report\r\n"
    :set vpnStatus ($vpnStatus . "IPsec Connections:\r\n")
    :foreach i in=[/ip ipsec active-peers find] do={
        :local peer [/ip ipsec active-peers get $i peer]
        :set vpnStatus ($vpnStatus . "$peer\r\n")
    }
    :set vpnStatus ($vpnStatus . "\r\nOpenVPN Connections:\r\n")
    :foreach i in=[/interface ovpn-server find] do={
        :local user [/interface ovpn-server get $i name]
        :set vpnStatus ($vpnStatus . "$user\r\n")
    }
    :log info $vpnStatus
}