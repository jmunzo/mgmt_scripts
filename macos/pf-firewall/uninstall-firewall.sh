#!/bin/bash

##################################
# UNINSTALL PF FIREWALL
# Removes the files created by
# pf firewall installation script
# and unloads the launchdaemon
##################################

# Vars
org="organization"

# Check for root
if [[ $UID -ne 0 ]]; then echo "Please run $0 as root." && exit 1; fi

##################################
# LAUNCHDAEMON
##################################

# Unload the LaunchDaemon
launchctl unload -w "/Library/LaunchDaemons/org.$org.pfctl.plist"

# Delete the LaunchDaemon
rm -Rf "/Library/LaunchDaemons/org.$org.pfctl.plist"

##################################
# SHELL SCRIPT
##################################

# Delete the Shell Script
rm -Rf "/usr/local/bin/firewall.sh"

##################################
# CONF FILE
##################################

# Delete the configuration file
rm -Rf "/etc/pf.org.$org.conf"

##################################
# PFSETTINGS
##################################

# Delete the settings file
rm -Rf "/etc/pf.anchors/org.$org.pfsettings"
