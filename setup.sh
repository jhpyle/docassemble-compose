#! /bin/bash

set -a

error_exit() {
    echo "ERROR: $1" >&2
    if [ "NGINX_RUNNING" == "true" ]; then
	if [ -f nginx.conf.bak ]; then
	    mv nginx.conf.bak nginx.conf
	fi
	echo -e "Unable to configure intial certificate.\nNote that the nginx service may still be running." >&2
	exit 1
    fi
    rm -rf docker-compose.yml initial-config.yml nginx.conf initial-creds.sh
    exit 1
}

NGINX_RUNNING=false

if [ -f docker-compose.yml ]; then
    echo -e "You have already run the setup process.\nPlease edit the configuration files instead.\nIf you want to re-run the setup script and overwrite your configuration,\ndelete docker-compose.yml first.\nExiting." >&2
    exit 1
fi

echo -e "This script will set up the configuration files for deploying docassemble\nwith Docker Compose:\n- docker-compose.yml\n- initial-config.yml\n- nginx.conf\n- initial-creds.sh"

echo -e "\nWhen the docassemble server starts, a user account with admin privileges"
echo -e "will be created.\n\nPlease provide an email address and password for this account.\n"

read -p "Email address: " DA_ADMIN_EMAIL
read -p "Password: " DA_ADMIN_PASSWORD

echo -e "\nDo you want to define an initial API key that belongs to the admin user?\n"

read -p "Yes* or No: " yes_or_no
case $yes_or_no in
    [yY]*)
	DA_USE_API_KEY=true
	DA_ADMIN_API_KEY=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 32)
	;;
    [nN]*)
        DA_USE_API_KEY=false
	;;
    "")
	DA_USE_API_KEY=true
	DA_ADMIN_API_KEY=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 32)
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

echo -e "\nDo you want to assemble documents from Markdown? If so, a Pandoc service\nwill be installed.\n"

read -p "Yes* or No: " yes_or_no
case $yes_or_no in
    [yY]*)
	USE_PANDOC=true
	;;
    [nN]*)
	USE_PANDOC=false
	;;
    "")
	USE_PANDOC=true
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

echo -e "
Do you need a LibreOffice service in addition to Gotenberg?

This is necessary only if:
- You need to convert DOCX or RTF documents to a format other than PDF;
- You want to update references in a DOCX file that you are not converting
  to PDF;
- You want to be able to extract fields from a DOCX template, for example in
  the Playground Wizard or the Utilities page;
- You want to use the assemble_docx() function with output_format set to 'md'.
- You want 'Convert to .md' buttons to be available on the Playground
  Templates page; or
- You want to run the .fix_up() method on a DAFile or related object, where
  the file is an .odt, .doc, or .rtf file.
"

read -p "Yes* or No: " yes_or_no
case $yes_or_no in
    [yY]*)
	USE_LIBREOFFICE=true
	;;
    [nN]*)
	USE_LIBREOFFICE=false
	;;
    "")
	USE_LIBREOFFICE=true
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

echo -e "
Do you need a Tesseract service for optical character recognition (OCR)?

Using Google Cloud Vision instead is recommended, but API fees may
be a consideration.
"

read -p "Yes* or No: " yes_or_no
case $yes_or_no in
    [yY]*)
	USE_TESSERACT=true
	;;
    [nN]*)
	USE_TESSERACT=false
	;;
    "")
	USE_TESSERACT=true
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

echo -e "\nDo you want to use HTTPS with Let's Encrypt?\n"

read -p "Yes or No*: " yes_or_no
case $yes_or_no in
    [yY]*)
	USE_HTTPS=true
	;;
    [nN]*)
	USE_HTTPS=false
	;;
    "")
	USE_HTTPS=false
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

if [ "$USE_HTTPS" == "true" ]; then
    echo -e "\nIn order to use Let's Encrypt, you need to provide the external hostname\nof this server.\n"
    read -p "Hostname: " HOSTNAME
    echo -e "\nLet's Encrypt requires your email address for registration purposes.\n"
    read -p "Email address: " EMAILADDRESS
else
    echo -e "\nAt what hostname will the site be accessible?"
    read -e -i "localhost" -p "Hostname: " HOSTNAME
fi

echo -e "\nReview your selections.\n"

echo "- Email address of admin user: $DA_ADMIN_EMAIL"
echo "- Password of admin user: $DA_ADMIN_PASSWORD"
if [ "$DA_USE_API_KEY" == "true" ]; then
    echo "- API key of admin user: $DA_ADMIN_API_KEY"
fi
if [ "$USE_PANDOC" == "true" ]; then
    echo "- Deploy Pandoc server: yes"
else
    echo "- Deploy Pandoc server: no"
fi
if [ "$USE_LIBREOFFICE" == "true" ]; then
    echo "- Deploy LibreOffice server: yes"
else
    echo "- Deploy LibreOffice server: no"
fi
if [ "$USE_TESSERACT" == "true" ]; then
    echo "- Deploy Tesseract server: yes"
else
    echo "- Deploy Tesseract server: no"
fi
if [ "$USE_HTTPS" == "true" ]; then
    echo "- You are going to use Let's Encrypt."
    echo "- DNS is configured so that this machine is accessible from the"
    echo "  outside world at: $HOSTNAME"
    echo -e "- The email address that will be registered with Let's Encrypt\n  is: $EMAILADDRESS"
else
    echo "- You are not going to use Let's Encrypt."
    echo "- Hostname of the site: $HOSTNAME"
fi

echo -e "\nDo you want to continue with this configuration?"

read -p "Yes* or No: " yes_or_no
case $yes_or_no in
    [yY]*)
	echo
	;;
    [nN]*)
	echo "No files changed."
	exit 0
	;;
    "")
	echo
	;;
    *)
	echo "Exiting."
	exit 0
	;;
esac

awk 'BEGIN { do_print=1; } { if (/^# include if /){ sub(/# include if /, "", $0); if (ENVIRON[$0]=="false"){ do_print = 0 } next} else if (/^# endinclude/){ do_print=1 } else { if(do_print){print $0} } }' templates/initial-config.yml.template > initial-config.yml || error_exit "Could not write to initial-config.yml"
echo "Created initial-config.yml from templates/initial-config.yml.template."
sed -i -e 's/^secretkey:.*/secretkey: '$(tr -dc A-Za-z0-9 </dev/urandom | head -c 32)'/' initial-config.yml || error_exit "Could not update initial-config.yml"
echo "Updated the secretkey in initial-config.yml."
if [ "$USE_HTTPS" == "true" ]; then
    sed -i 's/example.com/'${HOSTNAME}'/g' initial-config.yml || error_exit "Could not update initial-config.yml"
    sed -i 's/^url root: .*/url root: https:\/\/'${HOSTNAME}'/g' initial-config.yml || error_exit "Could not update initial-config.yml"
    echo "Updated initial-config.yml with your hostname."
else
    sed -i 's/^url root: .*/url root: http:\/\/'${HOSTNAME}'/g' initial-config.yml || error_exit "Could not update initial-config.yml"
    echo "Updated initial-config.yml with your hostname."
fi
awk 'BEGIN { do_print=1; } { if (/^# include if /){ sub(/# include if /, "", $0); if (ENVIRON[$0]=="false"){ do_print = 0 } next} else if (/^# endinclude/){ do_print=1 } else { if(do_print){print $0} } }' templates/docker-compose.yml.template > docker-compose.yml || error_exit "Could not write to docker-compose.yml"
echo "Created docker-compose.yml from templates/docker-compose.yml.template."
if [ "$USE_HTTPS" == "true" ]; then
    sed -i 's/admin@example.com/'${EMAILADDRESS}'/g' docker-compose.yml || error_exit "Could not update docker-compose.yml"
    echo "Updated docker-compose.yml with your Let's Encrypt registration email address."
fi
awk 'BEGIN { do_print=1; } { if (/^# include if /){ sub(/# include if /, "", $0); if (ENVIRON[$0]=="false"){ do_print = 0 } next} else if (/^# endinclude/){ do_print=1 } else { if(do_print){print $0} } }' templates/nginx.conf.template > nginx.conf || error_exit "Could not write to nginx.conf"
echo "Created nginx.conf from templates/nginx.conf.template."
if [ "$USE_HTTPS" == "true" ]; then
    sed -i 's/example.com/'${HOSTNAME}'/g' nginx.conf || error_exit "Could not update nginx.conf"
    echo "Updated nginx.conf with your hostname."
fi
set | grep '^DA_ADMIN' > initial-creds.sh || error_exit "Could not write to initial-creds.sh"
echo "Created initial-creds.sh with the credentials of the admin user"

if [ "$USE_HTTPS" == "true" ]; then
    echo -e "\nDo you want to try to obtain a certificate from Let's Encrypt now?\nIf you already have a certificate for the site, say No here."

    read -p "Yes* or No: " yes_or_no
    case $yes_or_no in
	[yY]*)
	    GET_CERTIFICATE=true
	    ;;
	[nN]*)
	    GET_CERTIFICATE=false
	    ;;
	"")
	    GET_CERTIFICATE=true
	    ;;
	*)
	    echo "Exiting."
	    exit 0
	    ;;
    esac
    if [ "$GET_CERTIFICATE" == "true" ]; then
	echo "Starting nginx in order to configure Let's Encrypt."
	NGINX_RUNNING=true
	mv nginx.conf nginx.conf.bak || error_exit "Could not back up nginx.conf"
	cp templates/nginx.initial.conf.template nginx.conf || error_exit "Could not copy initial nginx.conf to be used for ssl purposes"
	sed -i 's/example.com/'${HOSTNAME}'/g' nginx.conf || error_exit "Could not update initial nginx.conf to be used for ssl purposes"
	docker compose up -d nginx || error_exit "Could not start nginx"
	docker compose exec nginx mkdir -p /var/www/certbot || error_exit "Could not create /var/www/certbot"
	echo "Running certbot to obtain a certificate."
	docker compose run --rm --entrypoint="certbot" certbot certonly \
	  --webroot \
	  --webroot-path=/var/www/certbot \
	  -d "$HOSTNAME" \
	  --email "$EMAILADDRESS" \
	  --agree-tos \
	  --non-interactive || error_exit "Could not obtain certificate using certbot"
	echo "Shutting down nginx."
	docker compose down nginx || error_exit "Could not shut down nginx"
	mv nginx.conf.bak nginx.conf || error_exit "Could not restore nginx.conf"
	echo "Finished obtaining certificates."
    fi
fi

echo -e "\nTo customize your server further, edit the following files:\n- docker-compose.yml\n- initial-config.yml\n- nginx.conf\n- initial-creds.sh"
echo -e "\nWhen ready, start your docassemble server by running:"
echo "docker compose up --build --detach"
