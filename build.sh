#!/bin/bash

set -e
USE_PODMAN=""
CUSTOM_ARCH=""

while [[ $# -gt 0 ]] && [[ "$1" == "--"* ]]; do
    opt="$1";
    shift;
    case "${opt}" in
        "--") break 2;;
        "--podman") USE_PODMAN="$1";shift;;
        "--podman=*") USE_PODMAN="${opt#*=}";;
        "--custom-arch") CUSTOM_ARCH="$1";shift;;
        "--custom-arch=*") CUSTOM_ARCH="${opt#*=}";;
    *)
    esac;
done


if [[ "${USE_PODMAN}" -eq "0" ]];then
    USE_PODMAN=""
fi

echo "Building Docker image..."
if [[ -z "${USE_PODMAN}" ]]; then
    docker build -t translator-app:latest .
else
    podman build --build-arg "${CUSTOM_ARCH,,}-linux-android" -t translator-app:latest .
fi
echo "Running build in container..."
if [[ -z "${USE_PODMAN}" ]]; then
    docker run --rm \
           -v "$(pwd)":/build/build/dev.davidv.translator/ \
           --user "$(id -u):$(id -g)" \
           translator-app:latest \
           ./gradlew assembleRelease
else
    podman run --rm \
           -v "$(pwd)":/build/build/dev.davidv.translator/ \
           --userns=keep-id \
           translator-app:latest \
           ./gradlew assembleRelease

fi
echo "Build completed! APK files are in app/build/outputs/apk/"
