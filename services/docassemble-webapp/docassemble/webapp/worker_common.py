from celery import Celery
import os
backend = os.environ['REDIS']
broker = os.environ['RABBITMQ']

class ReturnValue:

    def __init__(self, **kwargs):
        self.extra = kwargs.get('extra', None)
        self.value = kwargs.get('value', None)
        for key, val in kwargs.items():
            if key not in ['extra', 'value']:
                setattr(self, key, val)

    def __str__(self):
        if hasattr(self, 'ok') and self.ok and hasattr(self, 'content'):
            return str(self.content)
        if hasattr(self, 'error_message'):
            return str(self.error_message)
        return str(self.value)

workerapp = Celery('docassemble.webapp.worker', backend=backend, broker=broker)
workerapp.conf.update(
    broker_heartbeat=30,
    task_serializer='pickle',
    accept_content=['pickle'],
    result_serializer='pickle',
    timezone='America/New_York',
    enable_utc=True,
    broker_connection_retry=True,
    broker_connection_retry_on_startup=True,
    task_default_queue='pandoc',
    worker_concurrency=1,
    task_routes = {
        "docassemble.pandoc.tasks.run_pandoc": {"queue": "pandoc"},
        "docassemble.libreoffice.tasks.run_libreoffice": {"queue": "libreoffice"},
        "docassemble.tesseract.tasks.run_tesseract": {"queue": "tesseract"},
        "docassemble.tesseract.tasks.run_gs": {"queue": "tesseract"}
        }
)
