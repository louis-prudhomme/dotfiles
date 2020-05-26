#!/bin/bash
function file_into_array {
    apps=()
    while IFS= read -r line; do 
        apps+=( "$line" )
    done < "$1"
}

function log {
    echo "[$1]: $2" | tee -a "$logs"
}

function logn {
    echo -n "[$1]: $2" | tee -a "$logs"
}

function ex_n_log {
    log "$1" "Starting $2"
    logn "$1" "$2"
    $3 2>&1 | tee -a "$logs" | while read l; do echo -n .; done;
    echo "."
    if [[ $! -eq 0 ]]; then
        log "$1" "Done with $2"
    else
        log "$1" "Error with $2"
        exit 1
    fi
}

workdir=`pwd`

if [[ -z $1 ]]; then
    log "ERROR" "A homedir must be specified"
    exit 1
fi

homedir="$1"

if [[ $homedir =~ /$ ]]; then
    homedir=${homedir::-1}
fi

logs="$workdir/setup.log"

ex_n_log "SUDO" "Requesting sudo" "sudo ls"

ex_n_log "NODE" "WGET" "wget -qO- https://deb.nodesource.com/setup_14.x | sudo -E bash -"

ex_n_log "VIVALDI" "DEB" "wget -qO- http://repo.vivaldi.com/stable/linux_signing_key.pub | sudo apt-key add -"
ex_n_log "VIVALDI" "REPO" "sudo add-apt-repository 'deb [arch=i386,amd64] http://repo.vivaldi.com/stable/deb/ stable main'"

declare -a apps

ex_n_log "APT" "UPDATE" "sudo apt update"
ex_n_log "APT" "UPGRADE" "sudo apt upgrade -y"

file_into_array "$workdir/app_apt"
ex_n_log "APT" "INSTALL" "sudo apt install -y ${apps[*]}"

file_into_array "$workdir/app_snap"
ex_n_log "SNAP" "INSTALL" "sudo snap install ${apps[*]}"

file_into_array "$workdir/app_snap_classic"
for app in ${apps[@]}; do
    ex_n_log "SNAP-CLASSIC" "$app" "sudo snap install $app --classic"
done

ex_n_log "DOCKER" "SYSCTL" "sudo systemctl enable --now docker"

ex_n_log "DOCKER" "GROUP" "sudo usermod -aG docker $USER"

bashrc_string="[[ -f ~/.git_aliases ]] && . ~/.git_aliases"
if [[ ! -f $homedir/.git_aliases ]] ; then
    log "ALIASES" "git_aliases file not present"
    echo -e "\n$bashrc_string" >> "$homedir/.bashrc"
    ex_n_log "ALIASES" "Copying file" "cp $workdir/.git_aliases $homedir/.git_aliases"
else
    log "ALIASES" "git_aliases file present"
fi
