ARG PHP_VERSION=8.3.21
FROM php:${PHP_VERSION}-apache-bookworm

RUN apt-get update && apt-get install -y \
    curl \
    default-mysql-client \
    less \
    git \
    unzip \
    libzip-dev \
    nano \
  && docker-php-ext-install mysqli pdo_mysql zip \
  && a2enmod rewrite \
  && pecl install xdebug \
  && rm -rf /var/lib/apt/lists/*

COPY init-wordpress.sh /usr/local/bin/init-wordpress.sh
RUN chmod +x /usr/local/bin/init-wordpress.sh

WORKDIR /var/www/html

CMD ["bash", "-lc", "init-wordpress.sh && apache2-foreground"]
