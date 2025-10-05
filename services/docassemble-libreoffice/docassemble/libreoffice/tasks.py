# do not pre-load
from docassemble.webapp.worker_common import workerapp
import subprocess

@workerapp.task
def run_libreoffice(subprocess_arguments, tempdir):
    try:
        completed_process = subprocess.run(['libreoffice'] + subprocess_arguments, cwd=tempdir, timeout=120, check=False, capture_output=True)
        result = completed_process.returncode
    except subprocess.TimeoutExpired:
        result = 1234
    return result
