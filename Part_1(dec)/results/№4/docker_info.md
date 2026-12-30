# Dockerfile для PostgreSQL

```dockerfile
FROM postgres:16-alpine

COPY schema.sql /docker-entrypoint-initdb.d/01_schema.sql
COPY seed.sql /docker-entrypoint-initdb.d/02_seed.sql

ENV LANG=ru_RU.UTF-8
ENV TZ=Europe/Moscow

EXPOSE 5432
```

Файлы в `/docker-entrypoint-initdb.d/` выполняются автоматически только при **первом** создании тома данных.

---

# `docker-compose.yml`

```yaml
services:
  postgres:
    build: .
    container_name: pr_cbs_postgres
    environment:
      POSTGRES_DB: pr_cbs
      POSTGRES_USER: pr_cbs_user
      POSTGRES_PASSWORD: pr_cbs_password
      TZ: Europe/Moscow
    ports:
      - "5432:5432"
    volumes:
      - pr_cbs_pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U pr_cbs_user -d pr_cbs"]
      interval: 5s
      timeout: 5s
      retries: 10

volumes:
  pr_cbs_pgdata:
```

!!!! Пароль в примере — учебный. В рабочей среде его нужно заменить и не хранить в репозитории.

---

# Инструкция по развёртыванию БД через Docker

1. Создайте каталог проекта, например `pr_cbs_db`.
2. Поместите в него файлы: `Dockerfile`, `docker-compose.yml`, `schema.sql` (скрипт создания БД), `seed.sql` (скрипт заполнения БД).
3. В каталоге проекта выполните:

```bash
docker compose up -d --build
```

4. Дождитесь статуса `healthy`:

```bash
docker compose ps
```

5. Проверьте, что данные загрузились:

```bash
docker compose exec postgres psql -U pr_cbs_user -d pr_cbs -c "SELECT count(*) FROM libraries;"
```

Ожидается `9`.

6. Подключение из хоста: `localhost:5432`, база `pr_cbs`, пользователь `pr_cbs_user`, пароль `pr_cbs_password`.

**Если нужно пересоздать БД с нуля (исправленными файлами!):**

```bash
docker compose down -v
docker compose up -d --build
```

`down -v` удаляет том с данными, после чего init-скрипты выполняются заново.

---
