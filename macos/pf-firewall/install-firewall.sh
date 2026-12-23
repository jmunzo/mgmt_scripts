#!/bin/bash

##################################
# PF FIREWALL INSTALL
# Restricts specified ports to
# local lan addresses using the
# built-in firewall
##################################

# Vars
org="$4" # ex. - "organization"
raw_ports="$5" # ex. - "22,3283,5900"

# Parse raw_ports to array
IFS=',' read -ra ports <<< "$raw_ports"

# Check for root
if [[ $UID -ne 0 ]]; then echo "Please run $0 as root." && exit 1; fi

##################################
# PFSETTINGS
# This is our custom settings
# for the firewall
##################################
> "/etc/pf.anchors/org.$org.pfsettings"

for port in "${ports[@]}"; do
/bin/cat << EOF >> "/etc/pf.anchors/org.$org.pfsettings"
# Restrict port $port
block return in proto { udp, tcp } from any to any port $port
pass in inet proto { udp, tcp } from 10.0.0.0/8 to any port $port
pass in inet proto { udp, tcp } from 192.168.0.0/16 to any port $port

EOF
done

# Set rights
chown -R root:wheel "/etc/pf.anchors/org.$org.pfsettings"
chmod -R a+rx "/etc/pf.anchors/org.$org.pfsettings"

##################################
# CONF FILE
# This takes our custom settings
# and loads them into pf.conf
##################################
/bin/cat > "/etc/pf.org.$org.conf" << EOF
anchor "org.$org.pf"
load anchor "org.$org.pf" from "/etc/pf.anchors/org.$org.pfsettings"
EOF

# Set rights
chown -R root:wheel "/etc/pf.org.$org.conf"
chmod -R a+rx "/etc/pf.org.$org.conf"

##################################
# SHELL SCRIPT
# This kicks off pfctl with our
# custom configuration
##################################
if [ ! -d "/usr/local/bin" ]
then
    mkdir -p "/usr/local/bin"
fi

/bin/cat > "/usr/local/bin/firewall.sh" <<EOF
#!/bin/bash
/bin/sleep 5
/usr/sbin/ipconfig waitall
/sbin/pfctl -E -f /etc/pf.org.$org.conf
EOF

# Set rights
chown -R root:wheel "/usr/local/bin/firewall.sh"
chmod -R a+rx "/usr/local/bin/firewall.sh"

##################################
# LAUNCHDAEMON
# Triggers shell script on boot
# to launch firewall consistently
##################################
/bin/cat > "/Library/LaunchDaemons/org.$org.pfctl.plist" << EOF
<?xml version="1.0" encoding="UTF-8" ?>
<!DOCTYPE plist PUBLIC "-//Apple Computer/DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
        <string>org.$org.pfctl.plist</string>
    <key>Program</key>
        <string>/usr/local/bin/firewall.sh</string>
    <key>RunAtLoad</key>
        <true/>
    <key>LaunchOnlyOnce</key>
        <true/>
    <key>StandardOutPath</key>
        <string>/usr/local/bin/pfctl_log.log</string>
    <key>StandardErrorPath</key>
        <string>/usr/local/bin/pfctl_error.log</string>
</dict>
</plist>
EOF

# Set rights
chown -R root:wheel "/Library/LaunchDaemons/org.$org.pfctl.plist"
chmod -R a+rx "/Library/LaunchDaemons/org.$org.pfctl.plist"

# Load the LaunchDaemon
launchctl load -w "/Library/LaunchDaemons/org.$org.pfctl.plist"
