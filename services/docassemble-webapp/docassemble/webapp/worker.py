import celery
from docassemble.webapp.worker_common import workerapp
try:
    import docassemble.pandoc.tasks
except ImportError:
    pass
try:
    import docassemble.tesseract.tasks
except ImportError:
    pass
try:
    import docassemble.libreoffice.tasks
except ImportError:
    pass
