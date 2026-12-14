FROM php:8.3.36-fpm-alpine

# Install dependencies (PHP и большинство расширений уже есть в официальном образе: php -m)
RUN apk add --no-cache \
    nginx \
    supervisor \
    curl \
    bash \
    dcron

RUN docker-php-ext-install pdo_mysql \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

# PHP2Shell (CVE-2026-109618/109619): вектор атаки — session.upload_progress, приложению он не нужен
RUN echo "session.upload_progress.enabled=0" > "$PHP_INI_DIR/conf.d/zz-hardening.ini"

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
ENV COMPOSER_ALLOW_SUPERUSER=1

# Create app directory
WORKDIR /app

# Copy application files
COPY . /app/

RUN chmod -R 777 /app

# Install PHP dependencies with PHPMailer
RUN composer install --no-interaction --prefer-dist

# Create necessary directories
RUN mkdir -p /var/log/supervisor \
    && mkdir -p /app/storage/logs \
    && chmod -R 777 /app/storage

RUN chown -R nobody:nobody /app

# Copy nginx configuration
COPY docker/nginx.conf /etc/nginx/nginx.conf
COPY docker/default.conf /etc/nginx/conf.d/default.conf

# Copy PHP-FPM configuration (официальный образ; listen = 127.0.0.1:9000 задаёт этот файл)
COPY docker/www.conf /usr/local/etc/php-fpm.d/www.conf

# Copy supervisor configuration
COPY docker/supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Copy entrypoint script
COPY docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && \
    sed -i 's/\r$//' /entrypoint.sh

# Setup cron for daily reports
RUN mkdir -p /etc/cron.d

# Expose port
EXPOSE 80

# Run entrypoint
CMD ["/entrypoint.sh"]
