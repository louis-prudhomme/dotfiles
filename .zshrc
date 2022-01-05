function Load () {
    source "$PERSO/$1_aliases"
}

export EDITOR='nano'
export VISUAL='nano'


timestamp_file=".hello_timestamp"
if [ -s "$timestamp_file" ]; then
    current=$(date +%d.%m.%y)
    last=$(cat "$timestamp_file")

    if [ "$current" != "$last" ]; then
        Clean
        echo "$current" > "$timestamp_file"
    fi
else
    Clean
    echo "$current" > "$timestamp_file"
fi
