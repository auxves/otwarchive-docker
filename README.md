# Automated docker images for otwarchive

This repo builds docker images of the [otwarchive](https://github.com/otwcode/otwarchive) software.

## Configuration

### Environment Variables

#### Database Configuration

- `DB_HOST`: Database host (default: `db`)
- `DB_USERNAME`: Database username (default: `root`)
- `DB_PASSWORD`: Database password (default: `change_me`)

#### External Services

- `ES_URL`: Elasticsearch URL (default: `es:9200`)
- `MEMCACHED_SERVERS`: Memcached servers (default: `mc:11211`)
- `REDIS_HOST`: Redis host (default: `redis`)

#### Application Settings

- `RAILS_ENV`: Rails environment (`development`, `test`, `production`) (default: `development`)
- `RAILS_LOG_LEVEL`: Logging level (default: `error`)
- `ALLOWED_HOSTS`: Comma-separated list of allowed hosts. In development and test it replaces the allow-all default; in production it adds to `PERMITTED_HOSTS`
- `EXTRA_CONFIG`: Extra configuration text to be added to `config/local.yml`

`database.yml`, `local.yml`, and `redis.yml` are generated on every boot from the templates plus environment, so hand edits to those files are overwritten. Use `EXTRA_CONFIG` for additional `local.yml` settings.
