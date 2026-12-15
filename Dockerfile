FROM serversideup/php:8.4-fpm-nginx AS composer-builder
WORKDIR /app

USER root
COPY composer.json composer.lock ./
RUN composer install \
    --no-dev \
    --no-interaction \
    --prefer-dist \
    --optimize-autoloader \
    --no-scripts

FROM node:22-bookworm-slim AS frontend-builder
WORKDIR /app

ARG VITE_APP_NAME="Rei's ERP"
ENV VITE_APP_NAME=$VITE_APP_NAME

COPY package.json package-lock.json ./
RUN npm ci

COPY vite.config.ts tsconfig.json components.json ./
COPY resources/ ./resources/
COPY public/ ./public/
COPY --from=composer-builder /app/vendor/tightenco/ziggy ./vendor/tightenco/ziggy

RUN npm run build

FROM serversideup/php:8.4-fpm-nginx

USER root
RUN docker-php-serversideup-set-id www-data 1000:1000 \
    && docker-php-serversideup-set-file-permissions --owner 1000:1000

WORKDIR /var/www/html

COPY --chown=www-data:www-data . /var/www/html
COPY --chown=www-data:www-data --from=composer-builder /app/vendor /var/www/html/vendor
COPY --chown=www-data:www-data --from=frontend-builder /app/public/build /var/www/html/public/build

RUN mkdir -p \
      /var/www/html/storage/app/public \
      /var/www/html/storage/framework/cache/data \
      /var/www/html/storage/framework/sessions \
      /var/www/html/storage/framework/views \
      /var/www/html/storage/logs \
      /var/www/html/bootstrap/cache \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache

USER www-data

RUN php artisan package:discover --ansi
