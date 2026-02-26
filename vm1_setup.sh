#!/bin/bash
set -e

echo "Updating apt..."
apt-get update -y > /dev/null

echo "Installing PostgreSQL and dependencies..."
apt-get install -y postgresql postgresql-contrib postgresql-server-dev-all make gcc > /dev/null

# Get installed PG version
PG_VERSION=$(psql -V | grep -oP '\d+\.\d+' | head -1 | cut -d. -f1)
if [ -z "$PG_VERSION" ]; then
    PG_VERSION=$(psql -V | grep -oP '\d+' | head -1) # e.g. 16 from "psql (PostgreSQL) 16.4"
fi
echo "PostgreSQL Version: $PG_VERSION"

# Install hypopg extension via apt if available, else from source or PGXN
echo "Installing postgresql-$PG_VERSION-hypopg..."
apt-get install -y postgresql-$PG_VERSION-hypopg || echo "Warning: Could not install hypopg package."

# Configure PostgreSQL properties in postgresql.conf
CONF_FILE=$(find /etc/postgresql -name postgresql.conf | head -n 1)
HBA_FILE=$(find /etc/postgresql -name pg_hba.conf | head -n 1)

echo "Configuring PostgreSQL listening and preloads in $CONF_FILE..."
# Ensure listen_addresses is set
sed -i "s/^#listen_addresses = 'localhost'/listen_addresses = '*'/g" $CONF_FILE
sed -i "s/^listen_addresses = 'localhost'/listen_addresses = '*'/g" $CONF_FILE

# Ensure shared_preload_libraries has pg_stat_statements
if grep -q "^shared_preload_libraries" $CONF_FILE; then
    sed -i "s/^shared_preload_libraries = '\(.*\)'/shared_preload_libraries = '\1, pg_stat_statements'/g" $CONF_FILE
else
    echo "shared_preload_libraries = 'pg_stat_statements'" >> $CONF_FILE
fi

# Allow any network in pg_hba.conf (using MD5 for readonly user)
echo "host    all             all             0.0.0.0/0               md5" >> $HBA_FILE
echo "host    all             all             ::/0                    md5" >> $HBA_FILE

echo "Restarting PostgreSQL service..."
systemctl restart postgresql
sleep 2

echo "Running SQL setup commands..."
sudo -u postgres psql -c "CREATE EXTENSION IF NOT EXISTS pg_stat_statements;"
sudo -u postgres psql -c "CREATE EXTENSION IF NOT EXISTS hypopg;"

# Dummy database setup
sudo -u postgres psql -c "CREATE DATABASE dummy_db;" || echo "(Ignored if db already exists)"

# Create readonly user and grant permissions
sudo -u postgres psql -c "CREATE ROLE readonly_user WITH LOGIN PASSWORD 'your_secure_password';" || echo "(Ignored if role exists)"
sudo -u postgres psql -d dummy_db -c "GRANT CONNECT ON DATABASE dummy_db TO readonly_user;"
sudo -u postgres psql -d dummy_db -c "GRANT USAGE ON SCHEMA public TO readonly_user;"
sudo -u postgres psql -d dummy_db -c "GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;"
sudo -u postgres psql -d dummy_db -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO readonly_user;"

# Populate dummy_db with some data (since instructions say: "Populate your database with dummy tables and data.")
sudo -u postgres psql -d dummy_db -c "
CREATE TABLE IF NOT EXISTS users (id SERIAL PRIMARY KEY, name VARCHAR(100), email VARCHAR(100));
CREATE TABLE IF NOT EXISTS orders (id SERIAL PRIMARY KEY, user_id INT, amount DECIMAL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
INSERT INTO users (name, email) VALUES ('Alice', 'alice@example.com'), ('Bob', 'bob@example.com') ON CONFLICT DO NOTHING;
INSERT INTO orders (user_id, amount) VALUES (1, 100.50), (2, 50.00), (1, 75.25);
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;
"

echo "Setup script completed successfully."
