#!/bin/bash
# Start a Fedora Rawhide fastboot image build on your fork of MCC45TR/uke-fedora-builder
# (GitHub's ARM64 runners, free for public repos). Needs the GitHub CLI (`gh auth login`).
#
#   image/start-image-build.sh [KERNEL_EVR]        default: 7.3.8-8.fc46
#
# The kernel must be a signed MCC45TR unstable COPR build. For another kernel, pass its
# source commit as UKE_SOURCE=... (on a system with that kernel installed:
# cat /usr/share/senemos/uke/<release>/source-commit).
set -eu
repo=${UKE_FORK:-$(gh api user -q .login)/uke-fedora-builder}
branch=${UKE_BRANCH:-build/rawhide-738}
evr=${1:-7.3.8-8.fc46}
release="${evr%.fc46}-unstable"
source=${UKE_SOURCE:-717f7d6c8fd26d3c066f936101b8c2011391cbf2}

[[ $evr =~ ^7\.3\.[0-9]+-[0-9]+\.fc46$ && $source =~ ^[0-9a-f]{40}$ ]] || { echo "bad kernel or source commit" >&2; exit 2; }
echo "Building on $repo ($branch): kernel $release, source $source"
gh workflow run source-contracts.yml -R "$repo" --ref "$branch" \
  -f fastboot_kernel_rpm="$evr" \
  -f fastboot_kernel_release="$release" \
  -f fastboot_kernel_source="$source" \
  -f fastboot_channel=unstable \
  -f fastboot_desktop=kde-plasma \
  -f fastboot_shell=zsh \
  -f fastboot_boot_avb=true
echo "Started. Watch it with:  gh run watch -R $repo \$(gh run list -R $repo -w source-contracts.yml -L 1 --json databaseId -q '.[0].databaseId')"
