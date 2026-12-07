#!/bin/bash
set -e

# The image runs as the celery user (uid 500); started as root, the entrypoint
# drops to that user first
if [ "$(id -u)" = 0 ]; then
  exec su-exec celery "$0" "$@"
fi

# Extra packages, in the celery user's site-packages
if [ -n "$REQUIREMENTS" ]; then
  printf '%s\n' "$REQUIREMENTS" > requirements.txt
  printf '%s\n' "$CONSTRAINTS" > constraints.txt
  pip install --user --no-warn-script-location \
    -r requirements.txt -c constraints.txt
fi

# in the working directory, where the requirements files go and where
# "celery -A tasks" finds the module
cp /tasks.py tasks.py
if [ -n "$TASKS" ]; then
  printf '%s\n' "$TASKS" >> tasks.py
fi

if [[ "$1" == "-"* ]]; then
  set -- celery "$@"
fi

exec "$@"
