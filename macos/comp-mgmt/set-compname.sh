#!/bin/zsh

##################################
# SET COMPUTER NAME
# Forces the computer to set
# the name defined in JAMF as
# the computer name, hostname,
# and localhostname
##################################

# Vars
user="$4" # API Username
pass="$5" # API Password
jssUrl="$6" # URL to JAMF instance - ex. - https://jamfpro.organization.org:443/

# Check for root
if [[ $UID -ne 0 ]]; then echo "Please run $0 as root." && exit 1; fi

# Generate API base64 credentials:
apib64=$( printf "$user:$pass" | iconv -t ISO-8859-1 | base64 -i - )

# Hardware UDID
udid=$( /usr/sbin/ioreg -rd1 -c IOPlatformExpertDevice | awk '/IOPlatformUUID/ { split($0, line, "\""); printf("%s\n", line[4]); }' )

# Retrieve the read token from the JSON response and strip lines
jsonResponse=$( /usr/bin/curl -s "${jssUrl}api/v1/auth/token" -H "authorization: Basic ${apib64}" -X POST | tr -d "\n" )
token=$( /usr/bin/osascript -l 'JavaScript' -e "JSON.parse(\`$jsonResponse\`).token" )

# Use the token and UDID to get our record
computerRecord=$( /usr/bin/curl -s "${jssUrl}api/v1/computers-inventory?section=GENERAL&filter=udid%3D%3D%22${udid}%22" -H "authorization: Bearer ${token}" )

# Get the Computer Name from the record
jamfCompName=$( /usr/bin/osascript -l 'JavaScript' -e "JSON.parse(\`$computerRecord\`).results[0].general.name" )

# Invalidate the token
/usr/bin/curl -s -k "${jssUrl}api/v1/auth/invalidate-token" -H "authorization: Bearer ${token}" -X POST

# Output
if [[ -n $jamfCompName ]] ; then

echo "JAMF Name: $jamfCompName"

# Get Local Values
computerName=$(scutil --get ComputerName)
hostName=$(scutil --get HostName)
localHost=$(scutil --get LocalHostName)

# Check & Update Computer Name
if [[ "$computerName" == "$jamfCompName" ]] ; then
    echo "Computer Name matches JAMF Name, $jamfCompName"
else
    echo "Current Computer Name: $computerName"
    echo "Computer Name does not meet standards"
    echo "Changing Computer Name to match JAMF Name"
    scutil --set ComputerName "$jamfCompName"
fi;

# Check & Update Host Name
if [[ "$hostName" == "$jamfCompName" ]] ; then
    echo "Host Name matches JAMF Name, $jamfCompName"
else
    echo "Current Host Name: $hostName"
    echo "Host Name does not meet standards"
    echo "Changing Host Name to match JAMF Name"
    scutil --set HostName "$jamfCompName"
fi;

# Check & Update Local Host
if [[ "$localHost" == "$jamfCompName" ]] ; then
    echo "Local Host matches JAMF Name, $jamfCompName"
else
    echo "Current Local Host: $localHost"
    echo "Local Host does not meet standards"
    echo "Changing Local Host to match JAMF Name"
    scutil --set LocalHostName "$jamfCompName"
fi;

# Final Check
computerName2=$(scutil --get ComputerName)
hostName2=$(scutil --get HostName)
localHost2=$(scutil --get LocalHostName)

echo "----"
echo "JAMF Name: $jamfCompName"
echo "Computer Name: $computerName2"
echo "Host Name: $hostName2"
echo "Local Host: $localHost2"
if [[ "$computerName2" == "$jamfCompName" ]] && [[ "$hostName2" == "$jamfCompName" ]] && [[ "$localHost2" == "$jamfCompName" ]]
then
    echo "Computer Name satisfies naming standards!"
    exit 0
else
    echo "Computer does not meet naming standards..."
    exit 1
fi;

else
    echo "Could not determine JAMF Computer Name..."
    exit 1
fi;
