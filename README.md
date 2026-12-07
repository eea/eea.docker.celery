## Celery Docker Image (w/ support for non-Celery tasks/messages)

Celery is an open source asynchronous task queue/job queue based on distributed message passing.
It is focused on real-time operation, but supports scheduling as well.

This image allows you to run Celery worker together with your custom **Python dependencies**
by passing **requirements** and **constraints** via environment variables `REQUIREMENTS` respectively `CONSTRAINTS`.
It also has the ability to consume **vanilla AMQP messages** (i.e. **not** Celery tasks) based on
[celery-message-consumer](https://pypi.org/project/celery-message-consumer/)

This image is generic, thus you can obviously re-use it within your non-related EEA projects.

  - Celery **5.7.0**
  - Python **3.13**
  - Alpine **3.24**
  - requests and redis included

The container runs as the `celery` user (uid 500), as Celery did in the
earlier images; started as root, the entrypoint drops to that user first.
`REQUIREMENTS` are installed in the user's site-packages. The root filesystem
can be read-only, as long as `/home/celery` and `/tmp` are writable (the
entrypoint writes `tasks.py` in the home).

All packages are pinned with hashes: edit `requirements.in` (or
`requirements-sdist.in`, for the packages published only as sources), then
run `./lock.sh` to regenerate the `.txt` files.


### Supported tags and respective Dockerfile links

  - `:latest` [*Dockerfile*](https://github.com/eea/eea.docker.celery/blob/master/Dockerfile)


### Stable and immutable tags

  - `:5.7-1.0` [*Dockerfile*](https://github.com/eea/eea.docker.celery/tree/5.7-1.0/Dockerfile)
  - `:5.2-1.0` [*Dockerfile*](https://github.com/eea/eea.docker.celery/tree/5.2-1.0/Dockerfile)

See [older versions](https://github.com/eea/eea.docker.celery/releases)


### Changes

 - [CHANGELOG.md](https://github.com/eea/eea.docker.celery/blob/master/CHANGELOG.md)


### Base docker image

 - [hub.docker.com](https://hub.docker.com/r/eeacms/celery)


### Source code

  - [github.com](http://github.com/eea/eea.docker.celery)


### Installation

1. Install [Docker](https://www.docker.com/)
2. Install [Docker Compose](https://docs.docker.com/compose/install/).

## Usage


### Run with Docker Compose

Here is a basic example of a `docker-compose.yml` file using the `eeacms/celery` docker image:

```yaml
  services:
    celery:
      image: eeacms/celery:5.7-1.0
      read_only: true
      tmpfs:
      - /home/celery:uid=500,gid=500
      - /tmp
      cap_drop:
      - ALL
      security_opt:
      - no-new-privileges:true
      environment:
        TZ: "Europe/Copenhagen"
        CELERY_BROKER_URL: "amqp://admin:admin@rabbit"
        CELERY_BACKEND_URL: "redis://redis"
        TASKS: |
          import requests

          @message_handler('req_queue')
          def handle_req(url):
            res = requests.get(url, timeout=30)
            status = res.status_code
            print("Got %s status code while calling %s" % (status, url))
            return status
      depends_on:
      - redis
      - rabbit

    redis:
      image: valkey/valkey:7.2.16-alpine

    rabbit:
      image: rabbitmq:3.13-management-alpine
      ports:
      - "127.0.0.1:15672:15672"
      environment:
        TZ: Europe/Copenhagen
        RABBITMQ_DEFAULT_USER: admin
        RABBITMQ_DEFAULT_PASS: admin
```


Run your stack with `docker-compose` and check the logs to see when the application is ready to handle requests:

```
  $ docker-compose up -d
  $ docker-compose logs -f
```

The RabbitMQ management interface can be checked in a browser, navigating to http://localhost:15672 (user/password `admin:admin`)

You can also start Celery inside container with different arguments by passing them via Docker `command`. See:

```
  $ docker run -it --rm eeacms/celery --help
```

## Sending messages to RabbitMQ

You can either add Celery to your application and use it to add tasks by using the `@add.task` decorator (see [Celery docs](http://docs.celeryproject.org/en/latest/getting-started/first-steps-with-celery.html#application)), or you can send **vanilla AMQP messages**
that will be catched and processed by `message handlers` defined via `TASKS` environment variable. For example:

```
  $ docker run -it --rm --network=eeadockercelery_default --link=rabbit:rabbit python:3 bash
  $ pip install eea.rabbitmq.client pika==0.10.0
  $ python
```

```python
  >>> from eea.rabbitmq.client import RabbitMQConnector

  >>> rabbit_config = {
        'rabbit_host': "rabbit",
        'rabbit_port': 5672,
        'rabbit_username': "admin",
        'rabbit_password': "admin"}

  >>> rabbit = RabbitMQConnector(**rabbit_config)
  >>> rabbit.open_connection()

  >>> rabbit.declare_queue("req_queue")
  >>> rabbit.send_message("req_queue", "http://google.com")

  >>> rabbit.close_connection()
```

See Celery logs:
```
  # docker-compose logs -f celery
```

## Failure handling

If a message handler fails, `celery-message-consumer` will **retry** it, by default for **4 times** with an increasing TTL. First retry it after `200 ms`, then `1s`, then `1m`, then every `30m`.

If the handler still fails after the max-retries, the message is moved to `queue.archived` and kept there by default for `24 days`, after which RabbitMQ deletes it. This gives opportunity for someone to manually retry the archived messages, perhaps after a code fix has been deployed.

celery-message-consumer does **not** read its settings from environment variables. Set them in `TASKS`, before the handlers:

```python
from event_consumer.conf import settings
settings.MAX_RETRIES = 10
settings.BACKOFF_FUNC = lambda retry_count: 120  # seconds
```

or in a Python module named by `EVENT_CONSUMER_APP_CONFIG`, with the settings prefixed by `EVENT_CONSUMER_` (e.g. `EVENT_CONSUMER_MAX_RETRIES = 10`). The archive expiry is part of the `.archived` queue's arguments (`EVENT_CONSUMER_ARCHIVE_QUEUE_ARGS`): RabbitMQ refuses to declare an existing queue with other arguments, so changing it means deleting the queue first. See the [celery-message-consumer docs](https://pypi.org/project/celery-message-consumer/).


## Supported environment variables ##

Celery can be configured by modifying the following env variables, either when running the container or in a `docker-compose.yml` file.

  * `CELERY_BROKER_URL` - Celery RabbitMQ broker URL - default `amqp://guest@rabbit`
  * `CELERY_BACKEND_URL` - Celery backend URL - default `redis://redis`
  * `CELERY_WORKER_CONCURRENCY` - Number of worker processes - default: the number of CPUs, which in a container is the host's
  * `REQUIREMENTS` - Python pip's `requirements.txt`: extra packages installed from PyPI at every start, in the `celery` user's site-packages
  * `CONSTRAINTS` - Python pip's `constraints.txt`, used with `REQUIREMENTS`
  * `TASKS` - Celery worker's `tasks.py`
  * `EVENT_CONSUMER_APP_CONFIG` - Python module with the **celery-message-consumer** settings, prefixed by `EVENT_CONSUMER_` (see Failure handling)


## Copyright and license

The Initial Owner of the Original Code is European Environment Agency (EEA).
All Rights Reserved.

The Original Code is free software;
you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation;
either version 2 of the License, or (at your option) any later
version.


## Funding

[European Environment Agency (EU)](http://eea.europa.eu)
