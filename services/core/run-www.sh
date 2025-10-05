#! /bin/bash
source /app/venv/bin/activate

touch /app/docassemble.restart

if [ ! -f /config/config.yml ]; then
    cp /etc/initial-config.yml /config/config.yml || { echo "initial configuration not found" && exit 1; }
    FIRST_TIME=true
else
    FIRST_TIME=false
fi

source /dev/stdin < <(python -m docassemble.base.read_config --limited /config/config.yml)

set -- $LOCALE
export LANG=$1

export HOME=/var/www

NUMPROCS=$(nproc --all)
if ((NUMPROCS > DAMAXCELERYWORKERS));
then
    NUMPROCS=${DAMAXCELERYWORKERS}
fi
NUMPROCS=${DACELERYWORKERS:-${NUMPROCS}}
NUMPROCS=$(expr $NUMPROCS - 1)
if ((NUMPROCS < 1));
then
    NUMPROCS=1
fi

function stopchildren {
    echo "Sending stop signal to uwsgi" >&2
    kill -INT $UWSGI_PID
    echo "Waiting for uwsgi to stop" >&2
    wait $UWSGI_PID
    echo "uwsgi stopped" >&2
    echo "Sending stop signal to websockets" >&2
    kill -TERM $WEBSOCKETS_PID
    echo "Waiting for websockets to stop" >&2
    wait $WEBSOCKETS_PID
    echo "websockets stopped" >&2
    echo "Sending stop signals to celery" >&2
    kill -INT $CELERY_PID
    kill -INT $CELERY_SINGLE_PID
    echo "Waiting for celery to stop" >&2
    wait $CELERY_PID
    wait $CELERY_SINGLE_PID
    echo "celery stopped" >&2
}

function stopfunc {
    echo "run-www.sh: stopping child processes" >&2
    stopchildren
    exit 0
}

if [ "$FIRST_TIME" == "true" ] && [ -f /run/secrets/initial-creds ]; then
    set -a
    source /run/secrets/initial-creds
    set +a
    python -m docassemble.webapp.create_tables /config/config.yml
    unset DA_ADMIN_EMAIL
    unset DA_ADMIN_PASSWORD
    unset DA_ADMIN_API_KEY
else
    python -m docassemble.webapp.create_tables /config/config.yml
fi

python -m docassemble.webapp.update /config/config.yml initialize

trap stopfunc SIGINT SIGTERM

while true; do
    celery -A docassemble.webapp.worker worker --loglevel=INFO --concurrency=$NUMPROCS -Q celery &
    CELERY_PID=$!
    celery -A docassemble.webapp.worker worker --loglevel=INFO --concurrency=1 -Q single -n worker1@%h &
    CELERY_SINGLE_PID=$!
    uwsgi --ini /app/docassemble.ini &
    UWSGI_PID=$!
    python -u -m docassemble.webapp.socketserver &
    WEBSOCKETS_PID=$!
    inotifywait -e attrib /app/docassemble.restart
    python -m docassemble.webapp.restart
    stopchildren
done
