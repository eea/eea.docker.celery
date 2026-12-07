import os

# RabbitMQ Broker
broker_url = os.environ.get('CELERY_BROKER_URL', 'amqp://guest@rabbit')
# Keep retrying when the broker is not up yet (the Celery 5 behaviour)
broker_connection_retry_on_startup = True

# Redis Backend
result_backend = os.environ.get("CELERY_BACKEND_URL", "redis://redis")

# Worker processes; Celery's default is the number of CPUs, which in a
# container is the host's, not the container's limit
if os.environ.get("CELERY_WORKER_CONCURRENCY"):
    worker_concurrency = int(os.environ["CELERY_WORKER_CONCURRENCY"])

# Timezone
timezone = os.environ.get("TZ", "Europe/Copenhagen")
