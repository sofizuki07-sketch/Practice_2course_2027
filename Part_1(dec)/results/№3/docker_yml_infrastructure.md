# Инфраструктура проекта сайта ЦБС Петроградского района

В `docker-compose.yml` описаны четыре сервиса, объединённые сетью Docker
`petrograd`. Каждый сервис выполняет отдельную задачу.

  
| Сервис            | Назначение                                     |
| ---               | ---                                            |
|`portal`           | Основной сайт на платформе Liferay             |
|`backupjob`        | Запланированные задачи резервного копирования и обслуживания журналов                                                |
|`elasticsearch`    | Индексирование данных и полнотекстовый поиск   |
|`locallore-service`|Отдельное Java-приложение, связанное с краеведческими ресурсами                                             |
----


``` yaml
networks:
  petrograd:
    name: petrograd
```

`networks` объявляет сеть, `name` задаёт её фактическое имя. Общая сеть
позволяет контейнерам обращаться друг к другу по сетевым именам, если
такое взаимодействие предусмотрено настройками приложений. Само наличие
общей сети не доказывает прямую связь всех сервисов между собой.

## 1. `portal` - основной сайт

Сервис запускает Liferay - платформу управления содержимым и функциями
сайта. Liferay отвечает за страницы портала, навигацию, публикацию
материалов и работу компонентов (портлетов).

### Образ и команда запуска

``` yaml
portal:
  image: registry.dev.esbo.adc.spb:5000/petrograd_portal_712_ga3:${PORTAL_TAG}
  command:
    - /bin/sh
    - /usr/local/bin/start-with-ca.sh
```

-   `image` задаёт Docker-образ, из которого создаётся контейнер. Образ
    хранится во внутреннем Docker Registry; `${PORTAL_TAG}` определяет
    тег (версию) образа.
-   `command` задаёт команду запуска: оболочка `/bin/sh` выполняет
    скрипт `start-with-ca.sh`. Судя по названию и подключённому каталогу
    сертификатов, скрипт связан с подготовкой доверенных
    CA-сертификатов. Точные действия можно установить только по
    содержимому скрипта.

### Подключаемые файлы и каталоги

`volumes` связывает пути хостовой машины с путями внутри контейнера.
Благодаря этому данные и конфигурация сохраняются отдельно от контейнера
и доступны после его пересоздания.


| Подключение | Назначение |
|---|---|
| `${DATA_DIR}/${CLS}/portal/data:/app/liferay/data:rw` | Данные Liferay |
| `${DEPLOY_CONFIGS}/${CLS}/portal/portal-ext.properties:/app/liferay/portal-ext.properties:ro` | Дополнительные настройки Liferay, включая возможные параметры БД |
| `${DEPLOY_CONFIGS}/${CLS}/portal/portal-setup-wizard.properties:/app/liferay/portal-setup-wizard.properties:rw` | Настройки мастера первоначальной конфигурации |
| `${DEPLOY_CONFIGS}/${CLS}/portal/osgi/configs:/app/liferay/osgi/configs:rw` | Конфигурации модулей OSGi |
| `${DATA_DIR}/${CLS}/portal/logs:/app/liferay/logs:rw` | Журналы портала |
| `${DEPLOY_CONFIGS}/${CLS}/portal/ca-certificates:/usr/local/share/ca-certificates/custom:ro` | Дополнительные доверенные сертификаты |
| `${DEPLOY_CONFIGS}/${CLS}/portal/start-with-ca.sh:/usr/local/bin/start-with-ca.sh:ro` | Скрипт запуска |

Режим `ro` означает «только чтение», `rw` - «чтение и запись». 

### Сеть, порты и сетевые имена

``` yaml
networks:
  petrograd:
    aliases:
      - portal-${CLS}
hostname: portal-${CLS}
ports:
  - "${LR_EXT_PORT}:8080"
```

-   `networks` подключает контейнер к сети `petrograd`.
-   `aliases` задаёт дополнительное сетевое имя контейнера.
-   `hostname` задаёт имя хоста внутри контейнера.
-   `ports` публикует порт приложения: `${LR_EXT_PORT}` на хосте
    перенаправляется на `8080` внутри контейнера.
-   `extra_hosts` добавляет соответствия имён хостов и IP-адресов
    (аналог записей в `hosts`). В конфигурации указаны
    `petrograd.esbo.adc.spb` и `ftp.libs.spb.ru`.

### Переменные окружения и контроль состояния

``` yaml
environment:
  TZ: Europe/Moscow
  CATALINA_OPTS: "$CATALINA_OPTS $CATALINA_EXT_OPTS"
  STAGE_NAME: petrograd
  CLS: ${CLS}
```

-   `TZ` задаёт часовой пояс.
-   `CATALINA_OPTS` передаёт дополнительные параметры запуска Tomcat ---
    сервера приложений, на котором работает Liferay. К текущим
    параметрам добавляется значение `CATALINA_EXT_OPTS`.
-   `STAGE_NAME` передаёт приложению название среды.
-   `CLS` передаёт идентификатор экземпляра ЦБС.

``` yaml
healthcheck:
  test: curl http://localhost:8080/c/portal/layout
  interval: 60s
  timeout: 60s
  retries: 3
restart: unless-stopped
stop_grace_period: 10s
```

-   `healthcheck` проверяет доступность страницы портала из контейнера:
    каждые 60 секунд, с тайм-аутом 60 секунд. После трёх неудачных
    проверок контейнер получает статус `unhealthy`.
-   `restart: unless-stopped` автоматически перезапускает контейнер
    после сбоя и при перезапуске Docker, если администратор не остановил
    его вручную.
-   `stop_grace_period` задаёт время на корректное завершение приложения
    --- 10 секунд.

## 2. `backupjob` - резервное копирование

Сервис выполняет фоновые задачи обслуживания данных. Он получает доступ
к данным Liferay и журналам нескольких компонентов, а также содержит
параметры подключения к PostgreSQL. Расписание хранится в отдельном
файле.

### Образ и подключаемые каталоги

``` yaml
backupjob:
  image: registry.dev.esbo.adc.spb:5000/backupjob-cls:0.1.6
volumes:
  - ${BACKUP_STORAGE}:/backup:rw
  - ${DATA_DIR}/${CLS}/portal/data:/liferay_data:ro
  - ${DATA_DIR}/${CLS}/portal/logs:/portal/logs:rw
  - ${DATA_DIR}/${CLS}/catalog-service/logs:/catalog/logs:rw
  - ${DATA_DIR}/${CLS}/locallore-service/logs:/locallore/logs:rw
```

-   `image` задаёт образ службы резервирования и его тег `0.1.6`.
-   `${BACKUP_STORAGE}:/backup:rw` - каталог для резервных копий.
-   `portal/data` подключается только для чтения (`ro`), чтобы служба
    могла получить данные, не изменяя оригиналы.
-   Каталоги журналов портала, каталожного и краеведческого сервисов
    подключаются с правом чтения и записи (`rw`).

Подключение каталога логов не запускает соответствующий сервис: оно
только предоставляет контейнеру доступ к каталогу на хосте.

### Подключение к PostgreSQL и расписание

``` yaml
environment:
  TZ: Europe/Moscow
  PGHOST: ${PG_HOST}
  PGUSER: postgres
  PGPORT: 5432
  PGPASSFILE: /run/secrets/pg_repl_pass
  RETENTION: ${DB_DUMP_RETENTION}
command: ["supercronic", "-debug", "/backup/${STAGE}/${CLS}/config/crontab"]
```

-   `PGHOST` - адрес сервера PostgreSQL.
-   `PGUSER` - имя пользователя БД (`postgres`).
-   `PGPORT` - порт PostgreSQL; стандартное значение - `5432`.
-   `PGPASSFILE` - путь к файлу с учётными данными для подключения к
    PostgreSQL.
-   `RETENTION` - параметр политики хранения резервных копий; значение
    задаётся через `DB_DUMP_RETENTION`.
-   `TZ` - часовой пояс.

**???** PostgreSQL не объявлен отдельным сервисом в этом Compose-файле:
`backupjob` подключается к серверу по адресу из `PG_HOST`. База может
работать на отдельном сервере или в другом проекте.

Команда запускает `supercronic` - планировщик задач, который читает
расписание из файла `crontab`. Само расписание и выполняемые команды в
Compose-файле не раскрыты. `${STAGE}` и `${CLS}` участвуют в
формировании пути к файлу расписания.

`restart: unless-stopped` задаёт автоматический перезапуск службы после
непредвиденного завершения. Сервис также подключён к сети `petrograd`.


## 3. `elasticsearch` --- поисковый движок

Elasticsearch предназначен для индексирования данных и быстрого поиска.
Это поисковый движок, а не реляционная СУБД. Он может обеспечивать поиск
для портала или отдельных приложений; конкретное использование нужно
подтвердить их настройками.

### Образ и параметры запуска

``` yaml
elasticsearch:
  image: registry.dev.esbo.adc.spb:5001/elasticsearch:6.5.4
  container_name: elasticsearch
  hostname: elasticsearch
```

-   `image` указывает образ Elasticsearch версии `6.5.4` из внутреннего
    Registry.
-   `container_name` задаёт фиксированное имя контейнера.
-   `hostname` задаёт имя хоста внутри контейнера.

``` yaml
environment:
  - "ES_JAVA_OPTS=-Xms2048m -Xmx2048m -XX:UseAVX=1"
  - bootstrap.memory_lock=false
  - cluster.name=esbo_es_service
  - discovery.type=single-node
  - xpack.security.enabled=false
  - xpack.monitoring.enabled=false
```

-   `ES_JAVA_OPTS` задаёт параметры JVM. `-Xms2048m` --- начальный,
    `-Xmx2048m` --- максимальный размер Java Heap (2 ГБ). Это размер
    кучи Java, а не ограничение всей оперативной памяти контейнера.
-   `bootstrap.memory_lock=false` отключает блокировку памяти процесса
    от выгрузки в swap.
-   `cluster.name` задаёт имя кластера Elasticsearch.
-   `discovery.type=single-node` включает режим одноузлового кластера.
-   `xpack.security.enabled=false` отключает встроенные средства
    безопасности X-Pack.
-   `xpack.monitoring.enabled=false` отключает мониторинг X-Pack.

### Порты, сеть и данные

``` yaml
ports:
  - 9300:9300
  - 9200:9200
volumes:
  - /data/elasticsearch/data:/usr/share/elasticsearch/data
labels:
  NAME: "elasticsearch"
```

-   `9200` --- HTTP API Elasticsearch, через которое приложения
    отправляют поисковые запросы.
-   `9300` --- транспортный порт для взаимодействия узлов Elasticsearch.
-   `volumes` сохраняет индексы и другие данные Elasticsearch в каталоге
    хостовой машины, чтобы они не терялись при пересоздании контейнера.
-   `labels` добавляет метаданные контейнеру; здесь задана метка
    `NAME=elasticsearch`.

Сервис подключён к сети `petrograd` и использует
`restart: unless-stopped`.

> Встроенная безопасность Elasticsearch отключена, а порты опубликованы
> на хосте. Следует проверить ограничения доступа на уровне сети и
> межсетевого экрана.

## 4. `locallore-service` --- краеведческое приложение

Это отдельное Java-приложение, связанное по названию и назначению с
краеведческими ресурсами проекта. Оно запускается независимо от Liferay.
Команда запуска показывает, что используется Spring Boot и внешний
конфигурационный файл `application.yml`.

### Образ и подключаемые файлы

``` yaml
locallore-service:
  image: registry.dev.esbo.adc.spb:5000/locallore-service:${LOCALLORE_SERVICE_TAG}
  hostname: locallore-service
  container_name: locallore-service
volumes:
  - ${DEPLOY_CONFIGS}/${CLS}/locallore-service/application.yml:/app/application.yml:ro
  - ${DATA_DIR}/${CLS}/locallore-service/logs:/app/logs:rw
```

-   `image` задаёт образ приложения; `${LOCALLORE_SERVICE_TAG}`
    определяет его версию.
-   `hostname` задаёт имя хоста контейнера, `container_name` ---
    фиксированное имя контейнера.
-   `application.yml` подключает конфигурацию приложения в режиме чтения
    (`ro`). В ней могут находиться настройки Spring Boot, БД и внешних
    сервисов.
-   Каталог `logs` подключает журналы приложения с правом чтения и
    записи (`rw`).
-   `extra_hosts` добавляет соответствие `petrograd.esbo.adc.spb` адресу
    `192.168.107.4`.

### Запуск Java-приложения

``` yaml
environment:
  TZ: Europe/Moscow
  JAVA_OPTS: ${LOCALLORE_JAVA_OPTS}

command: /opt/java/bin/java ${JAVA_OPTS} ${LOCALLORE_JMX_OPTS} -jar /app/locallore-service.jar --spring.config.location=file:/app/application.yml
```

-   `TZ` задаёт часовой пояс.
-   `JAVA_OPTS` передаёт параметры виртуальной машины Java.
-   `LOCALLORE_JMX_OPTS` добавляет параметры JMX --- технологии
    мониторинга и управления Java-приложениями.
-   `-jar` запускает приложение из файла `/app/locallore-service.jar`.
-   `--spring.config.location` указывает Spring Boot использовать
    подключённый файл `/app/application.yml`.

Иными словами, Java запускает JAR-файл, а Spring Boot загружает
настройки из внешнего YAML-файла.

### Сеть и проверка работоспособности

``` yaml
networks:
  petrograd:
    aliases:
      - locallore-service
restart: unless-stopped
healthcheck:
  test: curl http://localhost:8080/actuator/health
  interval: 10s
  timeout: 5s
  retries: 12
stop_grace_period: 60s
```

-   `networks` подключает сервис к общей сети, `aliases` задаёт его
    сетевое имя.
-   `restart: unless-stopped` включает автоматический перезапуск после
    непредвиденного завершения.
-   `healthcheck` обращается к `/actuator/health` --- стандартной
    проверке состояния приложения Spring Boot Actuator.
-   `interval: 10s` задаёт период проверки, `timeout: 5s` ---
    максимальное время ожидания ответа, `retries: 12` --- число
    неудачных попыток до статуса `unhealthy`.
-   `stop_grace_period: 60s` предоставляет приложению до 60 секунд на
    корректное завершение.

Статус `unhealthy` сам по себе не перезапускает контейнер: политика
`restart` реагирует на завершение процесса, а не только на неудачную
проверку здоровья.

## 5. Переменные окружения

Переменные вида `${NAME}` подставляются при обработке Compose-файла. Их
значения могут задаваться в `.env`, окружении запуска или средствами
системы развёртывания.

  Переменная                Назначение
  ------------------------- -----------------------------------------------------
  `PORTAL_TAG`              Тег Docker-образа Liferay
  `DATA_DIR`                Корневой каталог данных на хосте
  `CLS`                     Идентификатор экземпляра ЦБС
  `DEPLOY_CONFIGS`          Каталог конфигурационных файлов
  `LR_EXT_PORT`             Внешний порт портала
  `CATALINA_EXT_OPTS`       Дополнительные параметры Tomcat
  `BACKUP_STORAGE`          Каталог резервных копий
  `PG_HOST`                 Адрес сервера PostgreSQL
  `DB_DUMP_RETENTION`       Параметр срока хранения дампов
  `STAGE`                   Идентификатор среды в пути к расписанию `backupjob`
  `LOCALLORE_SERVICE_TAG`   Тег образа краеведческого сервиса
  `LOCALLORE_JAVA_OPTS`     Параметры JVM краеведческого сервиса
  `LOCALLORE_JMX_OPTS`      Параметры JMX краеведческого сервиса

Также используются `JAVA_OPTS`, `CATALINA_OPTS` и `STAGE_NAME`: первые
две относятся к запуску Java/Tomcat, последняя передаёт приложению имя
среды.

## 6. Основные технологии и их роли

  -----------------------------------------------------------------------
  Технология                          Роль в проекте
  ----------------------------------- -----------------------------------
  Liferay                             Платформа сайта: страницы,
                                      содержимое и компоненты портала

  PostgreSQL                          Реляционная СУБД; в Compose явно
                                      видны параметры подключения к ней у
                                      `backupjob`

  Elasticsearch                       Поисковый движок и хранилище
                                      поисковых индексов

  Spring Boot                         Java-фреймворк, на котором
                                      запускается `locallore-service`

  Supercronic                         Планировщик задач по расписанию для
                                      `backupjob`

  Tomcat                              Сервер приложений Java,
                                      используемый Liferay

  Docker Compose                      Описание и совместный запуск
                                      контейнеров
  -----------------------------------------------------------------------

**ИРБИС в представленном `docker-compose.yml` не описан.** Нельзя
считать, что он запускается одним из этих четырёх контейнеров. Его
наличие, адрес и связь с сайтом следует устанавливать по другим
конфигурациям и программному коду проекта.

## 7. Что изучить для уточнения архитектуры

Compose-файл показывает состав контейнеров и часть настроек, но не
раскрывает все связи приложений. Для более полного понимания проекта
следует проверить:

1.  `portal-ext.properties` --- параметры Liferay, в том числе настройки
    подключения к БД.
2.  `application.yml` --- конфигурацию `locallore-service`, его БД и
    внешние зависимости.
3.  `start-with-ca.sh` --- фактические действия скрипта запуска портала.
4.  Файл `crontab` и вызываемые им скрипты --- расписание и состав
    операций резервирования.
5.  `.env` и другие файлы окружения --- реальные значения переменных
    Compose.
6.  Конфигурацию Elasticsearch в приложениях --- какие компоненты
    используют его для поиска.

## Краткий итог

Проект включает четыре контейнерных сервиса: `portal` предоставляет сайт
на Liferay, `backupjob` выполняет запланированные операции
резервирования, `elasticsearch` обеспечивает поисковую инфраструктуру, а
`locallore-service` запускает отдельное краеведческое Java-приложение.
Все они подключены к сети `petrograd`, но конкретные связи между
приложениями и используемые ими базы данных необходимо подтверждать по
конфигурационным файлам.
