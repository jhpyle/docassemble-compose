# do not pre-load
from docassemble.webapp.worker_common import workerapp, ReturnValue
import subprocess

@workerapp.task
def run_tesseract(subprocess_arguments, mode=0, file_path=None):
    result = ReturnValue()
    if mode == 0:
        with open(file_path, 'rb') as file_to_read:
            try:
                result.content = subprocess.check_output(['tesseract'] + subprocess_arguments, stdin=file_to_read).decode('utf-8', 'ignore')
                result.ok = True
            except subprocess.CalledProcessError as err:
                result.error_message = err.output.decode()
                result.ok = False
        return result
    if mode == 1:
        try:
            result.content = subprocess.check_output(['tesseract'] + subprocess_arguments, stderr=subprocess.STDOUT).decode()
            result.ok = True
        except subprocess.CalledProcessError as err:
            result.error_message = err.output.decode()
            result.ok = False
        return result
    try:
        result.content = subprocess.run(['tesseract'] + subprocess_arguments, timeout=60*60, check=False).returncode
        result.ok = True
    except subprocess.TimeoutExpired:
        result.error_message = 'Timeout'
        result.ok = False
    return result

@workerapp.task
def run_gs(subprocess_arguments):
    try:
        result = subprocess.run(['gs'] + subprocess_arguments, timeout=60*60, check=False).returncode
    except subprocess.TimeoutExpired:
        result = 1
    return result
