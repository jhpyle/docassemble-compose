#! /bin/bash

rm -f /tmp/cronfifo
mkfifo /tmp/cronfifo
chmod o+w /tmp/cronfifo

sleep infinity > /tmp/cronfifo &
SLEEP_PID=$!

cat /tmp/cronfifo &
CAT_PID=$!

/usr/sbin/cron -f &
CRON_PID=$!

su www-data -c "/app/run-www.sh" &
WWW_PID=$!

function stopfunc {
    echo "run.sh: stopping" >&2
    kill -INT $WWW_PID
    kill -INT $SLEEP_PID
    kill -INT $CRON_PID
    echo "run.sh: waiting for cron to stop" >&2
    wait $CRON_PID
    kill -INT $CAT_PID
    echo "run.sh: waiting for cat to stop" >&2
    wait $CAT_PID
    rm -f /tmp/cronfifo
    echo "run.sh: waiting for run-www.sh to stop" >&2
    wait $WWW_PID
    echo "run.sh: stopped" >&2
    exit 0
}

trap stopfunc SIGINT SIGTERM

wait $WWW_PID
