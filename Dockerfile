FROM php:8.2-apache-bookworm

RUN apt-get update \
    && apt-get install -y --no-install-recommends mariadb-client curl git \
    && docker-php-ext-install pdo_mysql \
    && git config --system --add safe.directory /var/www/html \
    && sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/ports.conf \
    && sed -i 's/<VirtualHost \*:80>/<VirtualHost *:8080>/' /etc/apache2/sites-available/000-default.conf \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html

COPY docker/apache/fitcontrol.conf /etc/apache2/conf-available/fitcontrol.conf
RUN a2enconf fitcontrol

ENV APACHE_RUN_DIR=/tmp \
    APACHE_LOCK_DIR=/tmp \
    APACHE_PID_FILE=/tmp/apache2.pid \
    APACHE_LOG_DIR=/var/log/apache2

USER www-data

EXPOSE 8080
