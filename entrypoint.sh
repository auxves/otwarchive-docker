#!/usr/bin/env bash
set -euo pipefail

export RUBYOPT="-W0"

: "${DB_HOST:=db}"
: "${DB_USERNAME:=root}"
: "${DB_PASSWORD:=change_me}"
: "${ES_URL:=es:9200}"
: "${MEMCACHED_SERVERS:=mc:11211}"
: "${REDIS_HOST:=redis}"
: "${RAILS_ENV:=production}"

secret() {
    local name=$1 default=${2:-} warn=${3:-}
    if [ -z "${!name:-}" ]; then
        [ -n "$warn" ] && echo "WARNING: using default (insecure) $name"
        printf -v "$name" '%s' "$default"
    fi
}

secret ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY bEZjYLY9tCYGh6WlcMtEJpIi7GO2plZC warn
secret ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY PpLWizzsQHIWnIihtECw8nDHZQd0amzf warn
secret ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT 3S99KdpdEWLnCYudBgUfdCFDBWePWCud warn
secret SESSION_KEY _otwarchive_session
secret SESSION_SECRET 898f6d0363863ec79d782238cd1c5767636d712cc0d138238bcd5bfc9d2672fb852380050e52c03a0401175d909c09dba48512a119d46b126a84c2dd05716eb5 warn

export ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT SESSION_KEY SESSION_SECRET

SECRET_KEYS=(
    ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY
    ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY
    ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT
    SESSION_KEY
    SESSION_SECRET
)

render_configs() {
    if [ ! -f /otwa/config/database.yml ]; then
        sed -e "s/host: db/host: ${DB_HOST}/g" \
            -e "s/username: root/username: ${DB_USERNAME}/g" \
            -e "s/password: change_me/password: ${DB_PASSWORD}/g" \
            /otwa/config/docker/database.yml > /otwa/config/database.yml
    fi

    if [ ! -f /otwa/config/local.yml ]; then
        sed -e "s/ES_URL: es:9200/ES_URL: ${ES_URL}/g" \
            -e "s/MEMCACHED_SERVERS: mc:11211/MEMCACHED_SERVERS: ${MEMCACHED_SERVERS}/g" \
            /otwa/config/docker/local.yml > /otwa/config/local.yml

        if [ -n "${EXTRA_CONFIG:-}" ]; then
            printf '\n%s\n' "$EXTRA_CONFIG" >> /otwa/config/local.yml
        fi
    fi

    if [ ! -f /otwa/config/redis.yml ]; then
        sed "s/redis:6379/${REDIS_HOST}:6379/g" \
            /otwa/config/docker/redis.yml > /otwa/config/redis.yml
    fi
}

inject_env_config() {
    local env_config=/otwa/config/environments/$RAILS_ENV.rb
    if ! grep -q 'RAILS_LOG_LEVEL' "$env_config"; then
        sed -i '/Rails\.application\.configure do/a\
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "error")\
  config.hosts << /.*/' "$env_config"
    fi
}

update_local_secrets() {
    local pattern
    pattern="^($(IFS='|'; echo "${SECRET_KEYS[*]}")):"
    sed -i -E "/${pattern}/d" /otwa/config/local.yml
    for key in "${SECRET_KEYS[@]}"; do
        echo "${key}: ${!key}" >> /otwa/config/local.yml
    done
}

database_exists() {
    local output
    output=$(MYSQL_PWD="$DB_PASSWORD" mysql -h "$DB_HOST" -u "$DB_USERNAME" \
        -e "show databases like '$1';")
    [ -n "$output" ]
}

seed_db_if_fresh() {
    if database_exists "otwarchive_${RAILS_ENV}"; then
        return
    fi

    bundle exec rake db:create db:schema:load

    if [[ "$RAILS_ENV" =~ ^(development|test)$ ]]; then
        bundle exec rake db:otwseed

        for index in tags works pseuds bookmarks admin_users collections; do
            bundle exec rake "search:index_${index}"
        done
    fi

    bundle exec rake skins:load_site_skins
}

start_workers() {
    export QUEUE='*'
    bundle exec rake environment resque:scheduler &
    bundle exec rake environment resque:work &
}

main() {
    render_configs
    inject_env_config
    update_local_secrets
    seed_db_if_fresh

    bundle exec rake db:migrate

    start_workers

    exec bundle exec rails server -p 3000 -b 0.0.0.0
}

main
