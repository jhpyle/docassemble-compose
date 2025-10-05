#! /bin/bash

source /app/venv/bin/activate

export HOME=/var/www
export CRONTYPE=${1:-cron_daily}

source /dev/stdin < <(python -m docassemble.base.read_config /config/config.yml)

set -- $LOCALE
export LANG=$1

echo "running cron job: $CRONTYPE"

nice -n 19 python -m docassemble.webapp.cron /config/config.yml -type $CRONTYPE

if [ "$CRONTYPE" == "cron_hourly" ]; then

    for old_dir in $( find /tempdata -maxdepth 1 -type d -mmin +60 -path "/tempdata/SavedFile*" ); do
	rm -rf "$old_dir"
    done

    for old_file in $( find /tempdata -maxdepth 1 -type f -mmin +60 -path "/tempdata/datemp*" ); do
	rm -f "$old_file"
    done

    if [ -d /tempdata/files ]; then
	for old_file in $( find /tempdata/files -type f -amin +120 ); do
	    rm -f "$old_file"
	done
	for old_file in $( find /tempdata/files -type l -amin +120 ); do
	    rm -f "$old_file"
	done
	find /tempdata/files -type d -empty -delete
    fi

    python -m docassemble.webapp.cleanup_sessions /config/config.yml
fi

