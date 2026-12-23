#!/bin/bash
# Installs what osTicket needs on Ubuntu 24.04 and copies its files into place.
# Run as root, with osTicket-v1.18.5.zip in the same folder. It asks for a database password.
# After this, finish the setup in a browser at http://tickets.mapleridge.test/setup/
set -e

read -rsp "Password for the osTicket database user: " dbpass
echo

apt-get update
apt-get install -y apache2 mariadb-server unzip libapache2-mod-php \
    php-mysql php-gd php-imap php-intl php-mbstring php-xml php-apcu php-zip

# database and a user that can only use that database
mysql <<SQL
CREATE DATABASE IF NOT EXISTS osticket CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS 'osticket'@'localhost' IDENTIFIED BY '$dbpass';
GRANT ALL PRIVILEGES ON osticket.* TO 'osticket'@'localhost';
SQL

unzip -q -o osTicket-v1.18.5.zip -d /tmp/osticket
mkdir -p /var/www/osticket
cp -r /tmp/osticket/upload/. /var/www/osticket/

# the installer needs to write to this file, so it gets locked again after setup
cd /var/www/osticket
cp -n include/ost-sampleconfig.php include/ost-config.php
chown -R root:www-data /var/www/osticket
chmod 660 include/ost-config.php

cat > /etc/apache2/sites-available/osticket.conf <<'CONF'
<VirtualHost *:80>
    ServerName tickets.mapleridge.test
    DocumentRoot /var/www/osticket
    <Directory /var/www/osticket>
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
CONF

a2dissite 000-default
a2ensite osticket
a2enmod rewrite
systemctl restart apache2

echo "Now open /setup/ in a browser. When it's done, run:"
echo "  rm -r /var/www/osticket/setup"
echo "  chmod 640 /var/www/osticket/include/ost-config.php"
