FROM php:8.2-apache-bookworm

RUN apt-get update \
    && apt-get install -y --no-install-recommends mariadb-client curl git \
    && docker-php-ext-install pdo_mysql \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html

COPY docker/apache/fitcontrol.conf /etc/apache2/conf-available/fitcontrol.conf
RUN a2enconf fitcontrol

EXPOSE 80
