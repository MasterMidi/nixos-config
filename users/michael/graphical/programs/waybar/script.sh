#!/usr/bin/env bash

json_to_nix() {
    jq -r '

        tostring

        | gsub(":"; "=")
        | gsub(","; ";")
				| gsub("};"; ";};")

        | gsub("\\{\n\\s+\"\\*\": "; "{\n\"*\"= ")

        | gsub("\"([a-zA-Z0-9_-]+)\": "; "\\1= ")

        | gsub("//"; "#")
    ' <<< "$1"
}

remove_comments() {

    sed -E '/^[[:space:]]*\/\//d' <<< "$1"
}

input_json=$(cat "$1")

clean_json=$(remove_comments "$input_json")

converted_nix=$(json_to_nix "$clean_json")
echo "$converted_nix"
