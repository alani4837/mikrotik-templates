# MikroTik Complete Layer 7 Protocol Filtering Configuration

# Layer 7 Protocol Definitions
/ip firewall layer7-protocol

# Social Media Platforms
add name=facebook regexp="^.*(facebook.com|fbcdn.net).*\$"
add name=instagram regexp="^.*(instagram.com|cdninstagram.com).*\$"
add name=twitter regexp="^.*(twitter.com|twimg.com).*\$"
add name=tiktok regexp="^.*(tiktok.com|musically.com).*\$"
add name=snapchat regexp="^.*(snapchat.com|snap.com).*\$"
add name=linkedin regexp="^.*(linkedin.com|licdn.com).*\$"

# Video Streaming
add name=youtube regexp="^.*(youtube.com|ytimg.com|googlevideo.com).*\$"
add name=netflix regexp="^.*(netflix.com|nflxvideo.net).*\$"
add name=prime-video regexp="^.*(primevideo.com|amazonvideo.com).*\$"
add name=disney-plus regexp="^.*(disneyplus.com|disney-plus.net).*\$"
add name=hulu regexp="^.*(hulu.com|hulustream.com).*\$"
add name=twitch regexp="^.*(twitch.tv|ttvnw.net).*\$"

# Messaging Applications
add name=whatsapp regexp="^.*(whatsapp.com|whatsapp.net).*\$"
add name=telegram regexp="^.*(telegram.org|telegram.me|t.me).*\$"
add name=signal regexp="^.*(signal.org|signal.me).*\$"
add name=discord regexp="^.*(discord.com|discordapp.com).*\$"
add name=skype regexp="^.*(skype.com|skypeassets.com).*\$"

# Video Conferencing
add name=zoom regexp="^.*(zoom.us|zoom.com).*\$"
add name=meet regexp="^.*(meet.google.com).*\$"
add name=teams regexp="^.*(teams.microsoft.com|teams.live.com).*\$"
add name=webex regexp="^.*(webex.com|webexcontent.com).*\$"

# Gaming Platforms
add name=steam regexp="^.*(steampowered.com|steamcontent.com).*\$"
add name=epic-games regexp="^.*(epicgames.com|unrealengine.com).*\$"
add name=battle-net regexp="^.*(battle.net|blizzard.com).*\$"
add name=origin regexp="^.*(origin.com|ea.com).*\$"
add name=playstation regexp="^.*(playstation.com|psn.com).*\$"
add name=xbox regexp="^.*(xbox.com|xboxlive.com).*\$"

# File Sharing and Storage
add name=bittorrent regexp="^.*(bittorrent|\.torrent|tracker).*\$"
add name=dropbox regexp="^.*(dropbox.com|dropboxusercontent.com).*\$"
add name=google-drive regexp="^.*(drive.google.com|docs.google.com).*\$"
add name=onedrive regexp="^.*(onedrive.com|1drv.com).*\$"

# Music Streaming
add name=spotify regexp="^.*(spotify.com|spotifycdn.com).*\$"
add name=apple-music regexp="^.*(music.apple.com|itunes.apple.com).*\$"
add name=soundcloud regexp="^.*(soundcloud.com|sndcdn.com).*\$"

# Implementation Rules
/ip firewall filter

# Business Hours Restrictions (8AM-5PM, Mon-Fri)
add chain=forward action=drop comment="Business Hours Social Media Block" \
    layer7-protocol=facebook time=8h-17h,mon-fri
add chain=forward action=drop comment="Business Hours Social Media Block" \
    layer7-protocol=instagram time=8h-17h,mon-fri
add chain=forward action=drop comment="Business Hours Social Media Block" \
    layer7-protocol=twitter time=8h-17h,mon-fri

# Bandwidth Management for Streaming
add chain=forward action=jump jump-target=streaming-limit comment="Streaming Traffic" \
    layer7-protocol=youtube
add chain=forward action=jump jump-target=streaming-limit comment="Streaming Traffic" \
    layer7-protocol=netflix
add chain=streaming-limit action=limit limit=10M/20M

# Gaming Traffic Priority
add chain=forward action=jump jump-target=gaming-priority comment="Gaming Traffic" \
    layer7-protocol=steam
add chain=forward action=jump jump-target=gaming-priority comment="Gaming Traffic" \
    layer7-protocol=battle-net
add chain=gaming-priority action=mark-connection new-connection-mark=gaming-conn

# File Sharing Restrictions
add chain=forward action=drop comment="Block BitTorrent" \
    layer7-protocol=bittorrent
add chain=forward action=limit limit=1M/2M comment="Limit File Storage" \
    layer7-protocol=dropbox
add chain=forward action=limit limit=1M/2M comment="Limit File Storage" \
    layer7-protocol=google-drive

# Video Conference QoS
add chain=forward action=mark-connection new-connection-mark=vidconf-conn \
    layer7-protocol=zoom passthrough=yes
add chain=forward action=mark-connection new-connection-mark=vidconf-conn \
    layer7-protocol=teams passthrough=yes
add chain=forward action=mark-connection new-connection-mark=vidconf-conn \
    layer7-protocol=meet passthrough=yes

# Queue Configuration for Marked Connections
/queue tree
add name="Gaming Priority" parent=global packet-mark=gaming-conn priority=1
add name="Video Conference" parent=global packet-mark=vidconf-conn priority=2
add name="Streaming Limited" parent=global packet-mark=streaming-conn priority=6

# Address Lists for Different Access Levels
/ip firewall address-list
add list=unrestricted-access address=<MANAGEMENT-SUBNET>
add list=limited-access address=<STAFF-SUBNET>
add list=restricted-access address=<GUEST-SUBNET>

# Application Rules Based on Access Levels
/ip firewall filter
# Unrestricted Access
add chain=forward action=accept src-address-list=unrestricted-access

# Limited Access
add chain=forward action=drop src-address-list=limited-access \
    layer7-protocol=bittorrent
add chain=forward action=drop src-address-list=limited-access \
    layer7-protocol=facebook time=8h-17h,mon-fri

# Restricted Access
add chain=forward action=accept src-address-list=restricted-access \
    layer7-protocol=!facebook,!youtube,!netflix

# Logging Rules
add chain=forward action=log layer7-protocol=bittorrent \
    log-prefix="BLOCKED-TORRENT"