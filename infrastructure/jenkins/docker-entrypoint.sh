#!/bin/bash
set -e

if [ -S /var/run/docker.sock ]; then
  DOCKER_GID=$(stat -c '%g' /var/run/docker.sock)
  if getent group docker >/dev/null 2>&1; then
    groupmod -g "$DOCKER_GID" docker
  else
    groupadd -g "$DOCKER_GID" docker
  fi
  usermod -aG docker jenkins
fi

exec gosu jenkins /usr/local/bin/jenkins.sh "$@"
