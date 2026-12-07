FROM python:3.13.18-alpine3.24 AS build

# flexisettings and celery-message-consumer exist only as sdists: build their
# wheels here, from hash-checked sources, with pinned build tools
COPY build-requirements.txt requirements-sdist.txt /tmp/
RUN pip install --root-user-action=ignore --no-cache-dir --require-hashes \
      -r /tmp/build-requirements.txt \
 && pip wheel --no-cache-dir --no-build-isolation --no-deps --require-hashes \
      -r /tmp/requirements-sdist.txt -w /wheels


FROM python:3.13.18-alpine3.24

# /opt/celery keeps a copy of celeryconfig.py importable when /home/celery is
# replaced by an empty volume (e.g. with a read-only root filesystem);
# ~/.local/bin holds the scripts of REQUIREMENTS
ENV PYTHONPATH=/opt/celery \
    PATH=$PATH:/home/celery/.local/bin \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

COPY requirements.txt /opt/celery/
COPY --from=build /wheels /tmp/wheels

# bash, gcc and musl-dev as in the earlier images: REQUIREMENTS may need to
# compile packages
RUN addgroup -g 500 celery \
 && adduser -S -D -G celery -u 500 celery \
 && apk upgrade --no-cache \
 && apk add --no-cache \
    su-exec \
    bash \
    gcc \
    musl-dev \
 && pip install --root-user-action=ignore --require-hashes --only-binary=:all: \
      -r /opt/celery/requirements.txt \
 && pip install --root-user-action=ignore --no-deps --no-index /tmp/wheels/*.whl \
 && rm -rf /tmp/wheels \
 && python -c "import event_consumer.handlers"

COPY celeryconfig.py /home/celery/
COPY celeryconfig.py /opt/celery/
COPY tasks.py docker-entrypoint.sh /

WORKDIR /home/celery
USER 500:500

ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["celery", "-A", "tasks", "worker", "-l", "info"]
