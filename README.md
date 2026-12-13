# TrackingCF Database

Repositorio dedicado al esquema y migraciones SQL de **TrackingCF** (PostgreSQL 18).

## Estructura

```text
TrackingCF-database/
├── migrations/
│   ├── 001_initial_schema.sql
│   ├── 002_triggers_and_functions.sql
│   └── 003_indexes_and_metadata_defaults.sql
├── scripts/
│   ├── migrate.ps1          # Ejecutor idempotente para Windows PowerShell
│   ├── migrate.sh           # Ejecutor idempotente para Linux/macOS (bash)
│   ├── bootstrap_db.sql     # Creación manual de la base de datos tracking_cf
│   └── grant_privileges.sql # Permisos para rol de aplicación dedicado
├── docker-compose.yml       # PostgreSQL 18 local opcional para desarrollo
├── schema.sql               # Snapshot consolidado de referencia
└── .env.example
```

## Cómo agregar futuras migraciones

1. Crea un archivo SQL nuevo dentro de `migrations/` siguiendo el orden numérico incremental:
   - `004_<descripcion_corta>.sql`
   - `005_<descripcion_corta>.sql`
2. Escribe SQL idempotente cuando sea posible (`IF NOT EXISTS`, `ON CONFLICT DO NOTHING`, etc.).
3. Ejecuta el migrador: el script crea y consulta la tabla `schema_migrations`, aplica únicamente las versiones pendientes en una transacción atómica (`ON_ERROR_STOP=1 --single-transaction`) y registra cada versión aplicada.

## Ejecutar migraciones

### Contra una instancia local (`.env` o variables)

En Windows PowerShell:

```powershell
cp .env.example .env
.\scripts\migrate.ps1
```

En Linux / macOS:

```bash
cp .env.example .env
./scripts/migrate.sh
```

### Contra la base de datos remota en Dokploy

En Windows PowerShell:

```powershell
.\scripts\migrate.ps1 -DatabaseUrl "postgres://postgres:<PASSWORD>@<VPS_IP>:<PORT>/tracking_cf"
```

En Linux / macOS:

```bash
DATABASE_URL="postgres://postgres:<PASSWORD>@<VPS_IP>:<PORT>/tracking_cf" ./scripts/migrate.sh
```
