# List the commands available under "just". Eg, "just check".
default:
    @just --list --justfile {{justfile()}}

alias check := test
test:
    nix flake check

# Regenerate `nuget-deps.json`.
update-hashes:
    nix build .#schemazen.passthru.fetch-deps
    ./result ./nuget-deps.json
    rm result
