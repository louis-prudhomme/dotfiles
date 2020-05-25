#!/bin/bash
function file_into_array {
    apps=()
    while IFS= read -r line; do 
        apps+=( "$line" )
    done < "$1"
}

function log {
    echo "[$1]: $2"
}

function logn {
    echo -n "[$1]: $2"
}

function ex_n_log {
    log "$1" "Starting $2"
    $3 2>&1 | while read l; do echo -n .; done;
    echo "."
    log "$1" "Done with $2"
}

workdir=`pwd`

wget -qO- https://deb.nodesource.com/setup_14.x | sudo -E bash -

wget -qO- http://repo.vivaldi.com/stable/linux_signing_key.pub | sudo apt-key add -
sudo add-apt-repository "deb [arch=i386,amd64] http://repo.vivaldi.com/stable/deb/ stable main"

declare -a apps

ex_n_log "APT" "UPDATE" "sudo apt update"
ex_n_log "APT" "UPGRADE" "sudo apt upgrade -y"

file_into_array "$workdir/app_apt"
ex_n_log "APT" "INSTALL" "sudo apt install -y ${apps[@]}"

file_into_array "$workdir/app_snap"
ex_n_log "SNAP" "INSTALL" "sudo snap install ${apps[@]}"

file_into_array "$workdir/app_snap_classic"
for app in ${app_snap_classic[@]}; do
    ex_n_log "SNAP-CLASSIC" "INSTALL" "sudo snap install $app --classic"
done

sudo systemctl enable --now docker

sudo usermod -aG docker $USER

