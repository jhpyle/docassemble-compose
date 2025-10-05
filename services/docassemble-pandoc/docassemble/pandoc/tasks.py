# do not pre-load
from docassemble.webapp.worker_common import workerapp, ReturnValue
import os
import subprocess

@workerapp.task
def run_pandoc(subprocess_arguments, tempdir, input_content=None, mode=0):
    result = ReturnValue()
    if mode == 0:
        try:
            result.content = subprocess.check_output(['pandoc', '--pdf-engine=' + os.environ['PANDOC_ENGINE']] + subprocess_arguments, cwd=tempdir, stderr=subprocess.STDOUT).decode('utf-8', 'ignore')
            result.ok = True
        except subprocess.CalledProcessError as err:
            result.error_message = err.output.decode()
            result.ok = False
        return result
    elif mode == 1:
        p = subprocess.Popen(
            ['pandoc'] + subprocess_arguments,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            cwd=tempdir
        )
        result.content = p.communicate(bytearray(input_content, encoding='utf-8'))[0].decode()
        result.ok = True
        return result
    try:
        result = subprocess.run(['pandoc', '--pdf-engine=' + os.environ['PANDOC_ENGINE']] + subprocess_arguments, cwd=tempdir, timeout=60, check=False).returncode
    except subprocess.TimeoutExpired:
        result = 1
    return result
