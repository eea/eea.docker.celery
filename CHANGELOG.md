# Changelog

## 2026-12-07 (5.7-1.0)

- Celery 5.7.0, Python 3.13, Alpine 3.24
- celery-message-consumer 1.2.1 on Python 3.13: attrdict3 replaces attrdict
- requests and redis included; pip 26.3
- All packages pinned with hashes (`./lock.sh`); the source-only ones are built
  in a separate stage; Alpine packages upgraded at build time
- Runs as the `celery` user (500), also with a read-only root filesystem (the
  home and `/tmp` writable); started as root, the entrypoint drops to that
  user. `REQUIREMENTS` go in the user's site-packages.
- `REQUIREMENTS` are installed only when set
- `broker_connection_retry_on_startup` set
- `CELERY_WORKER_CONCURRENCY` sets the number of worker processes
- The entrypoint writes `tasks.py` in the working directory, with the
  requirements files
- README: celery-message-consumer settings are not read from environment
  variables (they never were); how to set them

## 2019-04-03 (4.3-1.0)

- Initial public release

  - Celery 4.3.0
  - Python 3.7
  - Alpine 3.9
