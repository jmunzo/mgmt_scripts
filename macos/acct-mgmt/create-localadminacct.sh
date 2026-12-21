#!/bin/zsh

##################################
# CREATE LOCAL ADMIN ACCOUNT
# Creates a local admin account
# from the User + Location fields,
# with a default password that
# needs to be changed on login
##################################

# CREATE A STANDARD USER IN JAMF CONSOLE AND SCOPE READ-ONLY PRIVS APPROPRIATELY

# Vars
user="$4" # API Username
pass="$5" # API Password
jssUrl="$6" # URL to JAMF instance - ex. - https://jamfpro.organization.org:443/
defPass="$7" # Default password for user account (must meet workstation password security standards)

# Check for root
if [[ $UID -ne 0 ]]; then echo "Please run $0 as root." && exit 1; fi

# Generate API base64 credentials:
apib64=$( printf "$user:$pass" | iconv -t ISO-8859-1 | base64 -i - )

# Hardware UDID
udid=$( /usr/sbin/ioreg -rd1 -c IOPlatformExpertDevice | awk '/IOPlatformUUID/ { split($0, line, "\""); printf("%s\n", line[4]); }' )

# Retrieve the read token from the JSON response and strip lines
jsonResponse=$( /usr/bin/curl -s "${jssUrl}api/v1/auth/token" -H "authorization: Basic ${apib64}" -X POST | tr -d "\n" )
token=$( /usr/bin/osascript -l 'JavaScript' -e "JSON.parse(\`$jsonResponse\`).token" )

# Use the token and UDID to get our computer record
computerRecord=$( /usr/bin/curl -s "${jssUrl}api/v1/computers-inventory?section=USER_AND_LOCATION&filter=udid%3D%3D%22${udid}%22" -H "authorization: Bearer ${token}" )

# Get the username from the record
userName=$( /usr/bin/osascript -l 'JavaScript' -e "JSON.parse(\`$computerRecord\`).results[0].userAndLocation.username" )

# Get the realname from the record
realName=$( /usr/bin/osascript -l 'JavaScript' -e "JSON.parse(\`$computerRecord\`).results[0].userAndLocation.realname" )

# Invalidate the token
/usr/bin/curl -s -k "${jssUrl}api/v1/auth/invalidate-token" -H "authorization: Bearer ${token}" -X POST

# Output
if [[ -z "$userName" ]] && [[ -z "$realName" ]]; then

echo "Username: $userName"
echo "Real Name: $realName"

# Check if the user exists
newUser=true
for d in /Users/* ; do
userDir=$(echo $d | cut -c 8- )
if [[ "$userDir" == "$userName" ]]; then
newUser=false
fi
done

# If it's a new username, then make the new user account
if $newUser; then

# Generate a UID for the account
maxID=$(dscl . -list /Users UniqueID | awk '{print $2}' | sort -ug | tail -1)
newID=$((maxID+1))

# Create account
dscl . -create /Users/$userName
dscl . -create /Users/$userName UserShell /bin/zsh
dscl . -create /Users/$userName RealName "$realName"
dscl . -create /Users/$userName UniqueID "$newID"
dscl . -create /Users/$userName PrimaryGroupID 20
dscl . -create /Users/$userName NFSHomeDirectory /Users/$userName
dscl . -passwd /Users/$userName "$defPass"
dscl . -append /Groups/admin GroupMembership $userName

# Set password policy
/usr/bin/pwpolicy -u $userName -setpolicy "newPasswordRequired=1"

else

echo "$userName already exists!"

fi

else

echo "No user specified!"
exit 1

fi
