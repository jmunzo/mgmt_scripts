#!/bin/bash

##################################
# REMOVE LOCAL USER ACCOUNTS
# Purges all local user accounts
# after creating a compressed
# archive at the specified 
# management location.  Omits
# specified account names.
##################################

# Vars
manageDir="$4" # ex. - /Library/Management
raw_specialAccounts="$5" # ex. - "special1" "important2" "admin3"

# Parse raw_ports to array
IFS=',' read -ra specialAccounts <<< "$raw_specialAccounts"

# TAR up files of user dirs to a backup directory
backupDir=${manageDir}/UserBackups

cd /Users
for d in */ ; do
  userDir=$(sed s'/.$//' <<< "$d")
  if id -Gn $userDir | grep -q -w admin;
  then
    # it's an admin account, do nothing
  else
    if printf '%s\n' "${specialAccounts[@]}" | grep -Fxq -- "$userDir"; then
      # it's a special account, do nothing
    else
      # not an admin account, TAR up the dir with a timestamp
      chmod -R a+rwx /Users/$userDir
      cd /Users/$userDir && tar -czf ${backupDir}/$userDir.`date "+%F_%H.%M.%S"`.tgz Desktop Documents Downloads Pictures Movies
      cd /
      /bin/rm -Rf /Users/$userDir
    fi
  fi

done
