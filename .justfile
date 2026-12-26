import? "~/.justfile"
import? "~/Justfile"

set dotenv-load
set lazy

# Variables
recipe_dir := "./recipes/images"
ctf   := "./containerfiles"

# Config targets

# Generate bootc-image-builder config.toml
config:
    #!/usr/bin/env bash
    if [[ ! -e ./config.toml ]]; then
        echo "Generating config.toml..."
        cat <<EOF >> ./config.toml
    [[customizations.user]]
    name = $USERNAME
    password = $PASSWORD
    groups = ["wheel"]
    EOF
        echo "config.toml generated."
    else
        echo "config.toml already exists."
    fi

# Build targets

# Build an image from a recipe YAML file in ./recipes/images/<args>.yml
build *args:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -e Containerfile.{{args}} ]]; then
        rm Containerfile.{{args}}
    fi
    bluebuild generate -o Containerfile.{{args}} {{recipe_dir}}/{{args}}.yml --skip-validation
    podman build -t {{args}}:$TAG --file Containerfile.{{args}} --no-cache --squash . 2>&1 | tee {{recipe_dir}}/{{args}}.log
    rm Containerfile.{{args}}
    rm -rf ./.bluebuild-*
    podman rmi -f {{args}}:$TAG

# Build a Containerfile stored in containerfiles/argument/<args>/Containerfile
ctf *args:
    #!/usr/bin/env bash
    set -euo pipefail
    podman build -f {{ctf}}/{{args}}/Containerfile -t {{args}}:$TAG . 2>&1 | tee {{ctf}}/{{args}}/{{args}}.log

# Create a tarball archive of the image (slower, useful for testing recipes cleanly)
targz *args:
    #!/usr/bin/env bash
    set -euo pipefail
    bluebuild build --skip-validation -s -c zstd -a ./ {{recipe_dir}}/{{args}}.yml
    rm -f ./tmp.tar.gz
    rm -rf ./.bluebuild-scripts_*

# Export a QCOW2 VM image for testing in VirtualBox/VMware
qcow2 *args: config
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -e {{recipe_dir}}/{{args}}.yml ]]; then
        sudo podman build -t {{args}}:$TAG --file {{ctf}}/{{args}}/Containerfile . 2>&1 | tee {{ctf}}/{{args}}/{{args}}.log
        sudo chown 1000:1000 {{ctf}}/{{args}}/{{args}}.log
    else
        bluebuild generate -o Containerfile.{{args}} {{recipe_dir}}/{{args}}.yml
        sudo podman build -t {{args}}:$TAG --file Containerfile.{{args}}
    fi
    sudo podman run --rm -it --privileged \
        --pull=newer \
        --security-opt label=type:unconfined_t \
        -v /var/lib/containers/storage:/var/lib/containers/storage \
        -v .:/output \
        -v ./config.toml:/config.toml:ro \
        quay.io/centos-bootc/bootc-image-builder:latest \
        --rootfs btrfs \
        --use-librepo=True \
        --chown 1000:1000 \
        localhost/{{args}}:$TAG
    if [[ ! -e {{recipe_dir}}/{{args}}.yml ]]; then
        sudo rm -rf ./.bluebuild*
        rm Containerfile.{{args}}
    fi
    sudo rm ./manifest*

# Management targets

# Save a Podman container to a .gz file for inspection
save *args:
    #!/usr/bin/env bash
    set -euo pipefail
    podman save {{args}}:$TAG | gzip > {{args}}.gz

# Completely clean user & system-level Podman image registry & temp files
scrub:
    #!/usr/bin/env bash
    set -uo pipefail
    rm -rf ./qcow2 ./.bluebuild-scripts_* \
           ./tmp.tar.gz ./config.toml
    podman rmi -f $(podman images -f "dangling=true" -q)
    sudo rm -f manifest-qcow2.json
    sudo podman rmi -f $(sudo podman images -f "dangling=true" -q)

# Restore SELinux context to /var/lib/containers
restorecon:
    #!/usr/bin/env bash
    set -uo pipefail
    sudo restorecon -R -F /var/lib/containers
