-- PostgreSQL database bootstrap.
-- For manual setup, run this file while connected to the administrative 'postgres' database.

SELECT 'CREATE DATABASE tracking_cf'
WHERE NOT EXISTS (
  SELECT FROM pg_database WHERE datname = 'tracking_cf'
)\gexec
