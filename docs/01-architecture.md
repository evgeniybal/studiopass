# Часть 2. Спецификация и архитектура StudioPass (high-level design)

Здесь описано, **что мы строим, из каких частей, где какая технология Azure используется и как части общаются между собой**. Кода здесь нет. Реализация будет в уроках (часть 3), их ты будешь делать локально с Claude Code.

Документ написан так, чтобы его можно было читать подряд, как главу книги. Каждое решение объяснено: *почему так*, а не просто *что*.

---

## 2.1. Продукт в двух словах

**StudioPass** — платформа для танцевальной школы (сальса, бачата, кизомба). У школы несколько преподавателей и залов. Школа проводит три вида **активностей**:

- **урок** (`Class`) — регулярное занятие группы;
- **мастер-класс** (`Workshop`) — разовое занятие, часто с приглашённым преподавателем;
- **вечеринка** (`Party`) — социальные танцы, вход по билету.

### Кто пользуется

| Роль | Кто это | Что делает |
|---|---|---|
| **Гость** | Любой человек в интернете | Смотрит афишу, ищет занятия, читает о школе |
| **Ученик** (`Dancer`) | Зарегистрированный пользователь | Записывается и платит, получает билет с QR-кодом, смотрит видео разборов, отменяет запись |
| **Преподаватель** (`Teacher`) | Сотрудник школы | Загружает видео разборов, видит списки записавшихся |
| **Администратор** (`Admin`) | Владелец или менеджер | Создаёт активности, одобряет возвраты, смотрит отчёты |
| **Контролёр на входе** (`Door`) | Волонтёр на вечеринке | Сканирует билеты устройством или телефоном |

### Ключевые пользовательские истории

1. *Как гость*, я вижу афишу ближайших активностей с фильтром по стилю, уровню и дню недели.
2. *Как ученик*, я записываюсь на вечеринку, оплачиваю и через несколько секунд получаю билет с QR-кодом в Telegram.
3. *Как ученик*, если я не оплатил запись за 15 минут, место освобождается автоматически.
4. *Как ученик*, я прошу вернуть деньги, и администратор одобряет или отклоняет возврат.
5. *Как преподаватель*, я загружаю видео разбора связки (500 МБ и больше) прямо из браузера.
6. *Как ученик*, я смотрю видео разборов. Старые видео (старше полугода) нужно сначала «разморозить» — это займёт несколько часов, и потом придёт уведомление.
7. *Как администратор*, я делюсь альбомом фото с вечеринки по ссылке и могу эту ссылку отозвать.
8. *Как контролёр*, я сканирую QR-код, и система сразу говорит, действителен ли билет. Повторный проход по тому же билету запрещён.
9. *Как администратор*, я в реальном времени вижу, сколько людей пришло и сколько мест осталось.
10. *Как ученик*, я получаю напоминание за день до занятия.
11. *Как ученик* (бонус), я спрашиваю у ассистента «что есть для начинающих по бачате в четверг вечером?» и получаю ответ.

### Чего в продукте нет (вне скоупа)

- Настоящих платежей. Вместо них фейковый провайдер **FakePay**, который ведёт себя как настоящий.
- Мультиарендности (много школ). Но поле `studioId` есть везде, чтобы потом вырасти в портал для многих школ.
- Мобильного приложения. Есть адаптивный веб-интерфейс.

---

## 2.2. Нефункциональные требования

Это то, что делает архитектуру интересной. Без этих требований хватило бы одного ASP.NET-приложения с одной БД.

| # | Требование | Что из этого следует в архитектуре |
|---|---|---|
| NFR-1 | **Нельзя продать больше мест, чем есть**, даже когда 300 человек одновременно жмут «Записаться» в момент открытия записи | Оптимистичная конкурентность (ETag), очередь как буфер (load leveling), sessions |
| NFR-2 | **Ни одно событие не теряется**, даже если сервис упал между записью в БД и отправкой сообщения | Transactional outbox |
| NFR-3 | **Повторная доставка сообщения не ломает данные** (брокеры гарантируют at-least-once) | Inbox / идемпотентные обработчики |
| NFR-4 | Пользователь **не ждёт** окончания долгих операций | Асинхронность: `202 Accepted` + статус + уведомление |
| NFR-5 | Видео и фото **дешево хранить годами** | Тиры Blob, lifecycle policies, Archive |
| NFR-6 | **Никаких секретов в коде и конфиге** | Managed Identity, Key Vault, ротация |
| NFR-7 | Любой запрос можно **отследить через все сервисы** | OpenTelemetry, сквозной `traceparent` в сообщениях |
| NFR-8 | Вся инфраструктура **воспроизводима одной командой** и удаляется одной командой | Bicep + deployment stacks (`scripts/infra-deploy.sh` / `infra-destroy.sh`), ADR-0001 |
| NFR-9 | **Бюджет** учебного проекта — десятки евро в месяц, а не сотни | Serverless и бесплатные тиры; дорогие ресурсы только на время урока |

---

## 2.3. Контекстная диаграмма (C4, уровень 1)

Кто и что взаимодействует с системой снаружи.

```mermaid
flowchart LR
    guest(["Гость / Ученик<br/>браузер"])
    staff(["Преподаватель / Админ<br/>браузер"])
    door(["Контролёр<br/>Cardputer или телефон"])
    sp["StudioPass<br/>(Azure)"]
    tg["Telegram Bot API"]
    fp["FakePay<br/>фейковый платёжный провайдер"]
    extid["Entra External ID<br/>вход учеников"]
    entra["Entra ID<br/>вход сотрудников"]
    aoai["Azure OpenAI<br/>(бонус)"]

    guest -->|HTTPS| sp
    staff -->|HTTPS| sp
    door -->|HTTPS / MQTT| sp
    guest -.->|вход| extid
    staff -.->|вход| entra
    sp -->|уведомления| tg
    sp <-->|платёж и webhook| fp
    sp -->|embeddings, чат| aoai
```

---

## 2.4. Сервисы (C4, уровень 2)

Система разбита на сервисы по **bounded contexts**: у каждого своя зона ответственности и свои данные. Ни один сервис не лезет в базу другого. Общение только через HTTP API или сообщения.

**Хостинг у сервисов намеренно разный.** Цель — потрогать все варианты compute в Azure и уметь их сравнить на собеседовании.

| Сервис | Ответственность | Хостинг | Данные | Язык |
|---|---|---|---|---|
| **Web (BFF)** | Отдаёт React SPA, держит сессию пользователя, проксирует вызовы к API | **App Service** (Linux, S1 для slots) | — | C# |
| **Catalog** | Активности, расписание, преподаватели, залы. Публикует события об изменениях | **Functions, Flex Consumption** | Cosmos DB `activities`, Redis (кэш) | C# |
| **Booking** | Инвентарь мест, брони, сага бронирования | **Functions, Flex** (+ Durable) | Cosmos DB `booking` | C# |
| **Payments** | Платежи, webhook от провайдера, возвраты | **Container Apps** (ASP.NET Core) | Azure SQL `payments` | C# |
| **FakePay** | Имитация внешнего платёжного провайдера | **Container Apps** | In-memory / Table | C# |
| **Ticketing** | Выпуск QR-билетов (владелец документа `Ticket`), проверка на входе, live-счётчики | **Functions, Flex** | Blob `tickets`, Cosmos `attendance`, Event Hubs, SignalR | C# |
| **Media** | Загрузка видео и фото, обработка, альбомы, архив | **Functions, Flex** (+ Durable) | Blob `media`, Cosmos `media` | C# |
| **Notifications** | Telegram и email | **Functions, Flex** | Storage Queue, Table `inbox` | C# |
| **Reports** | Ежемесячные отчёты (CSV) | **Azure Container Instances** (разовый запуск) | Blob `reports` | C# |
| **Assistant** (бонус) | Поиск по смыслу, ответы по FAQ (RAG), MCP-сервер | **Container Apps** | Cosmos (векторы) / PostgreSQL + pgvector | **Python** |

### Общая инфраструктура

| Ресурс | Роль |
|---|---|
| **API Management** (Consumption) | Единая точка входа для всех API: проверка JWT, лимиты, версии |
| **Service Bus** (Standard) | Команды (очереди) и доменные события (топик с подписками) |
| **Event Grid** | Реакции на факты: загружен файл, опубликована активность, истекает секрет |
| **Event Hubs** (Standard, только на время урока) | Поток сканов с входа и кликстрим |
| **Storage Queue** | Простые задания на уведомления |
| **Key Vault** | Секреты: токен Telegram-бота, ключ HMAC FakePay |
| **App Configuration** | Настройки и feature flags |
| **Application Insights + Log Analytics** | Телеметрия, трассировка, KQL |
| **Container Registry** | Образы контейнеров |
| **Container Apps Environment** | Среда для Payments, FakePay, Assistant |
| **SignalR Service** (Free) | Push счётчиков мест в браузер |
| **Azure Managed Redis** | Кэш каталога (и векторы в бонусе) |

### Диаграмма сервисов и связей

Под именем каждого сервиса указаны его хостинг и хранилище. Сплошные стрелки — синхронные вызовы HTTP, толстые — асинхронные сообщения.

```mermaid
flowchart TB
    spa["React SPA"] --> web["Web BFF<br/>App Service"]
    dev["Сканер на входе"] --> apim
    web --> apim["API Management"]
    spa -. "загрузка по SAS" .-> blob[("Blob<br/>stmedia")]

    apim --> cat["Catalog<br/>Functions · Cosmos · Redis"]
    apim --> book["Booking<br/>Functions + Durable · Cosmos"]
    apim --> pay["Payments<br/>Container Apps · Azure SQL"]
    apim --> med["Media<br/>Functions + Durable · Blob · Cosmos"]
    apim --> tix["Ticketing<br/>Functions · Blob · Cosmos · SignalR"]
    apim --> ai["Assistant<br/>Container Apps · Python"]
    pay <--> fake["FakePay<br/>Container Apps"]

    book == "команды" ==> sbq[["Service Bus<br/>очереди"]]
    sbq ==> pay
    book == "события (outbox)" ==> sbt[["Service Bus<br/>топик"]]
    pay == "события (outbox)" ==> sbt
    sbt ==> book
    sbt ==> tix
    sbt ==> noti["Notifications<br/>Functions · Queue · Table"]

    cat == "ActivityPublished" ==> eg[["Event Grid"]]
    blob == "BlobCreated" ==> eg
    eg ==> med
    eg ==> book
    eg ==> ai

    tix == "сканы" ==> eh[["Event Hubs"]]
    eh ==> tix
    noti --> tg["Telegram"]
    rep["Reports<br/>ACI"] --> blob
```

> **Почему не один большой сервис?** Для бизнеса такого размера хватило бы модульного монолита. Это честный ответ на интервью. Но цель проекта — научиться работать с распределённой системой. Поэтому границы сервисов проведены так, как их провели бы в большой системе, и в каждом месте видна цена этого решения: eventual consistency, дубликаты сообщений, распределённые транзакции.

---

## 2.5. Модель данных и владение

### Принцип: database per service

Каждый сервис — единственный владелец своих данных. Для экономии Cosmos DB — **один аккаунт** (free tier даёт один аккаунт со скидкой), но у каждого сервиса **свои контейнеры**, и сервис ходит только в них. В проде у каждого сервиса был бы свой аккаунт или хотя бы своя database с отдельными правами. Права разграничиваем через Cosmos DB RBAC: managed identity сервиса получает доступ только к своим контейнерам.

**Throughput — общий на всю database.** Free tier бесплатно покрывает 1000 RU/s и 25 ГБ на аккаунт. Если дать каждому контейнеру собственный (dedicated) throughput, а это минимум 400 RU/s на контейнер, то семи контейнерам понадобится 2800 RU/s, и 1800 из них будут платными. Поэтому throughput задаём один раз на уровне database `studiopass`: **shared throughput 1000 RU/s** (в shared database может быть до 25 контейнеров), а у самих контейнеров своего throughput нет. Дополнительно на аккаунте включаем ограничение total throughput в 1000 RU/s, чтобы случайно не выйти за бесплатный объём. Цена shared throughput — «шумный сосед»: тяжёлый запрос в одном контейнере съедает RU у остальных. В проде нагруженным контейнерам дают dedicated throughput.

### Cosmos DB (API for NoSQL)

| Контейнер | Владелец | Partition key | Типы документов | Почему такой ключ |
|---|---|---|---|---|
| `activities` | Catalog | `/studioId` | `Activity`, `Teacher`, `Venue` | Сейчас одна школа, но запросы «афиша школы» идут в одну партицию. При росте до портала ключ остаётся правильным |
| `booking` | Booking | `/activityId` | `SeatInventory`, `Booking`, `OutboxMessage` | Всё, что меняется атомарно при записи, лежит в одной логической партиции. Это нужно для **transactional batch** |
| `my-bookings` | Booking (read-модель) | `/userId` | `UserBookingView` | Запрос «мои брони» идёт в одну партицию. Заполняется из change feed контейнера `booking` (CQRS) |
| `media` | Media | `/albumId` | `Album`, `MediaItem` | Альбом читается целиком |
| `attendance` | Ticketing | `/activityId` | `Ticket`, `AttendanceStats` | Билеты и агрегаты по активности. QR содержит `activityId` и `ticketId`, поэтому проверка на входе — point read (1 RU) |
| `leases` | Служебный | `/id` | Lease-документы change feed processor | Требование change feed |
| `assistant` (бонус) | Assistant | `/studioId` | `ActivityEmbedding`, `FaqChunk` | С векторным индексом (проверить в уроке 12, поддерживается ли vector index в shared-throughput database) |

**Ключевой документ — `SeatInventory`:**

```json
{
  "id": "inventory",
  "type": "SeatInventory",
  "activityId": "act-2026-12-20-bachata-party",
  "capacity": 120,
  "held": 7,
  "confirmed": 98,
  "_etag": "\"0000a1b2-...\""
}
```

Свободно = `capacity − held − confirmed`. Запись на активность одним transactional batch делает три вещи: условное обновление `SeatInventory` (с проверкой ETag), создание `Booking` в статусе `SeatHeld`, создание `OutboxMessage`. Либо выполнится всё, либо ничего.

**Консистентность.** На аккаунте — `Session` (значение по умолчанию: пользователь всегда видит свои записи). В уроке 2 сравниваем с `Strong` и `Eventual` по задержке и стоимости в RU.

**Indexing policy.** Для `activities` исключаем из индекса большие поля (`description`), добавляем составной индекс `(style, startsAt)` под запрос афиши. В уроке замеряем RU до и после.

**TTL.** `OutboxMessage` удаляется через 7 дней после публикации. Прошедшие `SeatInventory` — через 90 дней.

### Azure SQL (Payments)

Тир: **serverless, бесплатное предложение** Azure SQL Database (есть бесплатный месячный лимит vCore-секунд и хранилища). Таблицы:

| Таблица | Назначение |
|---|---|
| `Payments` | Платёж: `Id`, `BookingId`, `Amount`, `Currency`, `Status` (`Pending`, `Succeeded`, `Failed`, `Refunded`), `ProviderPaymentId`, `RowVersion` |
| `Refunds` | Возвраты и их статус |
| `Outbox` | `Id`, `Type`, `Payload` (JSON), `OccurredAt`, `PublishedAt` NULL, `TraceParent` |
| `Inbox` | `MessageId` (PK), `ReceivedAt` — дедупликация входящих сообщений и webhook |

Работа с БД — EF Core. Миграции применяются при деплое.

### Blob Storage

Отдельный storage account **`stmedia`** для бизнес-данных. У каждого function app есть ещё свой служебный storage account, их не смешиваем.

| Контейнер | Что лежит | Особенности |
|---|---|---|
| `uploads` | Сырые загрузки из браузера | Загрузка по user delegation SAS. Удаляются через 7 дней после обработки (lifecycle) |
| `media` | Обработанные видео и фото, превью | Index tags `activityId`, `albumId`, `kind`. Tiering: Hot → Cool (30 дней) → Cold (90) → Archive (180) |
| `albums` | Публичные альбомы | **Stored access policy** на контейнере, ссылки — service SAS, привязанные к политике (отзыв = удаление политики) |
| `tickets` | PNG/PDF с QR-кодами | Пишется output binding'ом функции. Удаление через 30 дней после даты активности |
| `receipts` | Квитанции об оплате | **Immutable storage** (time-based retention, WORM). В dev — только **unlocked** policy: locked policy необратима и блокирует удаление контейнера и всего storage account до конца срока |
| `audit` | Аудит-лог | **Append blobs**, один блоб на день |
| `reports` | Ежемесячные CSV | Пишет ACI-контейнер |
| `locks` | Пустые блобы для **lease** (leader election) | — |
| `door-capture` | Сырые данные Event Hubs | Пишет **Event Hubs Capture** (Avro) |
| `$web` | Альтернативный хостинг SPA | Static website (для сравнения с App Service) |

На аккаунте включены **versioning**, **soft delete** (блобы и контейнеры, 7 дней) и **change feed**. Избыточность в dev — **LRS**, в документации урока обсуждаем ZRS/GRS/RA-GZRS.

---

## 2.6. Обмен сообщениями

### Главная таблица «когда что» (это готовый ответ на интервью)

| Брокер | Модель | Когда использовать | Где у нас |
|---|---|---|---|
| **Service Bus queue** | Команда одному получателю, pull, peek-lock | Важные бизнес-команды: нужны транзакции, порядок (sessions), DLQ, отложенная доставка, дедупликация | `booking-commands`, `payment-commands` |
| **Service Bus topic** | Событие многим подписчикам, фильтры | Доменные события, на которые реагируют несколько сервисов | `studiopass-events` |
| **Storage Queue** | Простая очередь, pull | Дёшево, много сообщений, порядок не важен, нужен лог > 80 ГБ, нет требований к транзакциям | `notifications` |
| **Event Grid** | Push-уведомление о факте, фильтры, fan-out | Реакция на события ресурсов Azure (блоб создан, секрет истекает) и лёгкие доменные «сигналы» | Blob, Key Vault, кастомные события |
| **Event Hubs** | Журнал потока, партиции, replay | Телеметрия и поток большого объёма, нужно перечитывать и агрегировать | `door-scans` |

### Service Bus: сущности

| Сущность | Тип | Настройки | Кто пишет | Кто читает |
|---|---|---|---|---|
| `booking-commands` | Queue | **Sessions** (`SessionId = activityId`), duplicate detection 10 мин, max delivery count 5 → DLQ | BFF (через Booking API) | Booking |
| `payment-commands` | Queue | Duplicate detection, DLQ | Booking | Payments |
| `studiopass-events` | Topic | — | Booking и Payments (outbox), Ticketing (change feed) | Подписки ниже |
| ↳ `booking` | Subscription | SQL-фильтр `cloudEvents_type IN ('studiopass.payment.succeeded.v1', 'studiopass.payment.failed.v1', 'studiopass.payment.refunded.v1', 'studiopass.ticket.checkedin.v1')` | | Booking |
| ↳ `payments` | Subscription | SQL-фильтр `cloudEvents_type IN ('studiopass.booking.cancelled.v1', 'studiopass.refund.requested.v1')` | | Payments |
| ↳ `ticketing` | Subscription | Correlation filter `cloudEvents_type = 'studiopass.booking.confirmed.v1'` | | Ticketing |
| ↳ `notifications` | Subscription | Несколько correlation-правил по `cloudEvents_type` (`booking.confirmed`, `booking.rejected`, `booking.cancelled`; правила одной подписки объединяются через OR), **auto-forward** в отдельную очередь `notify-ingest` | | Notifications |
| ↳ `audit` | Subscription | `1=1` (все события) | | Аудит-функция → append blob |

Фильтры работают по application property `cloudEvents_type`, а не по телу сообщения: тело фильтрам Service Bus недоступно (см. «Контракт сообщения» ниже). Correlation filter проверяет точное равенство и дешевле для брокера, поэтому он выбран там, где нужен один тип или несколько точных значений. SQL-фильтр нужен для `IN`, `LIKE` и выражений.

**Возврат денег.** Booking решает, *нужен ли* возврат (админ одобрил, или оплата пришла после истечения брони), и публикует `RefundRequested`. Payments делает возврат в FakePay и публикует `PaymentRefunded`. Booking по этому событию переводит бронь в `Refunded`.

**Отложенное сообщение (scheduled message).** При резервировании места Booking отправляет в `booking-commands` команду `ExpireHold` с `ScheduledEnqueueTime = now + 15 минут`. Если к этому моменту оплата прошла, команда ничего не делает (идемпотентно). Если нет — бронь отменяется, место освобождается. Это первый способ реализовать таймаут. Второй — durable timer в оркестраторе, их сравниваем.

### Event Grid: топики и подписки

| Источник | Тип | События | Подписчик | Фильтр |
|---|---|---|---|---|
| `stmedia` | System topic | `BlobCreated` | Media (blob trigger на Event Grid) | `subjectBeginsWith=/blobServices/default/containers/uploads/` |
| `stmedia` | System topic | `BlobTierChanged` | Media (окончание rehydration) | контейнер `media` |
| Key Vault | System topic | `SecretNearExpiry` | Функция ротации | секрет `fakepay-hmac` |
| `egt-studiopass` | Custom topic, схема **CloudEvents 1.0** | `ActivityPublished`, `ActivityUpdated`, `MediaReady` | Booking (создать инвентарь), Catalog (сбросить кэш), Assistant (пересчитать embeddings) | по `type` |

Для каждой подписки настроены **retry policy** (max attempts, TTL) и **dead-letter** в blob-контейнер `eg-deadletter`.

> **Почему ActivityPublished идёт через Event Grid, а BookingConfirmed — через Service Bus?** `ActivityPublished` — это «сигнал»: подписчикам достаточно знать, что что-то поменялось, порядок не важен, транзакции не нужны. `BookingConfirmed` — часть бизнес-процесса с деньгами: нужны гарантии, DLQ, транзакция «получил + отправил». Это различие стоит проговорить на интервью.

### Контракт сообщения

Все сообщения — **CloudEvents 1.0** в JSON:

```json
{
  "specversion": "1.0",
  "id": "8f3c2a1e-...",
  "type": "studiopass.booking.confirmed.v1",
  "source": "/services/booking",
  "subject": "bookings/bk-123",
  "time": "2026-12-20T19:02:11Z",
  "datacontenttype": "application/json",
  "traceparent": "00-4bf92f35...-00f067aa...-01",
  "data": {
    "bookingId": "bk-123",
    "activityId": "act-2026-12-20-bachata-party",
    "userId": "u-42",
    "amount": 15.00,
    "currency": "EUR"
  }
}
```

- `id` → `MessageId` в Service Bus. Это ключ для duplicate detection и для **inbox** у потребителя.
- `traceparent` (W3C Trace Context) → сквозная трассировка через брокер.
- Версия в `type` (`.v1`) → эволюция контрактов без поломки потребителей.
- Схемы лежат в репозитории (`contracts/`), по ним идут контрактные тесты.
- **Как CloudEvent лежит в сообщении Service Bus.** Используем **binary content mode** из AMQP-биндинга спецификации CloudEvents: в теле сообщения только `data`, а атрибуты (`id`, `type`, `source`, `subject`, `time`, `traceparent`) лежат в application properties с префиксом `cloudEvents_` (проверить префикс по актуальной версии биндинга). Причина практическая: фильтры подписок Service Bus видят только свойства сообщения, тело им недоступно. Поэтому фильтр пишется так: `cloudEvents_type = 'studiopass.booking.confirmed.v1'`. В Event Grid событие уходит целиком (structured mode), и фильтры Event Grid сами работают по атрибутам CloudEvents.

### Правило публикации событий: никакого dual write

Доменное событие публикуется **только** из outbox или из change feed, а не «сразу после записи в БД». Иначе при падении процесса между записью и отправкой событие теряется (NFR-2). Как это обеспечивает каждый сервис:

| Сервис | Источник событий | Как |
|---|---|---|
| Catalog | Change feed контейнера `activities` | Функция с Cosmos DB trigger читает изменения и публикует `ActivityPublished` / `ActivityUpdated` в Event Grid. Отдельный outbox-документ не нужен: изменённый документ сам и есть событие |
| Booking | Документы `OutboxMessage` и change feed контейнера `booking` | Transactional batch атомарно пишет бронь и `OutboxMessage`, relay из change feed отправляет их в Service Bus |
| Payments | Таблица `Outbox` в Azure SQL | Одна SQL-транзакция; поллинг-relay в `BackgroundService` (опционально — SQL trigger) |
| Ticketing | Change feed контейнера `attendance` | Переход `Ticket` в `CheckedIn` → событие `TicketCheckedIn` в Service Bus |
| Media | Durable-оркестратор `ProcessUpload` | `MediaReady` отправляет activity оркестратора; Durable Functions гарантирует, что activity выполнится (at-least-once) |

Change feed в режиме latest version отдаёт только последнюю версию документа и не видит удалений. Для «сигналов» вроде `ActivityUpdated` этого достаточно, а удаление активности — это флаг `isDeleted`, а не физическое удаление. Тип события Catalog определяет по полю `revision` (1 → `ActivityPublished`, больше → `ActivityUpdated`). `id` события детерминированный, `{activityId}:{revision}`, чтобы потребитель мог отбросить дубликат.

Одно исключение сделано сознательно: сканы с входа уходят в Event Hubs через output binding сразу. Это телеметрия для дашборда, и потеря единичного скана допустима. Источник правды о проходе — документ `Ticket`.

---

## 2.7. Ключевые сценарии (взаимодействие сервисов)

### Сценарий A. Запись на вечеринку — сага через хореографию

Хореография: центрального координатора нет, каждый сервис реагирует на события других.

```mermaid
sequenceDiagram
    autonumber
    actor U as Ученик
    participant W as Web BFF
    participant A as APIM
    participant B as Booking
    participant SB as Service Bus
    participant P as Payments
    participant F as FakePay
    participant T as Ticketing
    participant N as Notifications

    U->>W: Записаться
    W->>A: POST /bookings
    A->>B: validate-jwt, rate-limit
    B->>SB: ReserveSeat (session = activityId)
    B-->>U: 202 Accepted + /bookings/{id}/status
    SB->>B: ReserveSeat
    Note over B: Transactional batch:<br/>SeatInventory.held+1 (ETag)<br/>Booking = SeatHeld<br/>OutboxMessage
    Note over B: change feed → outbox relay
    B->>SB: SeatHeld (event) + ChargePayment (command)
    B->>SB: ExpireHold (scheduled +15 мин)
    SB->>P: ChargePayment
    Note over P: Inbox check → Payment = Pending
    P->>F: Создать платёж
    F-->>U: Страница оплаты
    U->>F: Оплатить
    F->>P: Webhook (HMAC-подпись)
    Note over P: Inbox (дубли webhook)<br/>Payment = Succeeded + Outbox<br/>одна SQL-транзакция
    P->>SB: PaymentSucceeded
    SB->>B: PaymentSucceeded
    Note over B: Batch: held−1, confirmed+1<br/>Booking = Confirmed + Outbox
    B->>SB: BookingConfirmed
    par
        SB->>T: BookingConfirmed → QR в Blob
    and
        SB->>N: → Storage Queue → Telegram
    end
    T-->>U: SignalR: мест осталось N
```

**Компенсации (что если что-то пошло не так):**

| Ситуация | Кто замечает | Компенсирующее действие |
|---|---|---|
| Мест нет | Booking при ReserveSeat | `Booking = Rejected`, событие `BookingRejected` → уведомление |
| Оплата не прошла | Payments → `PaymentFailed` | Booking: `held − 1`, `Booking = Cancelled` |
| Оплата не пришла за 15 минут | Booking по `ExpireHold` | `held − 1`, `Booking = Expired`, `BookingCancelled` → Payments отменяет платёж в FakePay |
| Оплата пришла **после** истечения брони | Payments → `PaymentSucceeded`, Booking видит `Expired` | Booking публикует `RefundRequested` → автоматический возврат |
| Сообщение падает 5 раз подряд | Service Bus | Уходит в **DLQ**; функция-обработчик DLQ пишет алерт и сохраняет сообщение для ручного разбора |

### Состояния брони

```mermaid
stateDiagram-v2
    [*] --> Requested
    Requested --> SeatHeld: место есть
    Requested --> Rejected: мест нет
    SeatHeld --> Confirmed: PaymentSucceeded
    SeatHeld --> Cancelled: PaymentFailed
    SeatHeld --> Expired: ExpireHold (15 мин)
    Expired --> RefundPending: оплата пришла поздно
    Confirmed --> RefundPending: ученик просит возврат
    RefundPending --> Refunded: админ одобрил
    RefundPending --> Confirmed: админ отклонил
    Confirmed --> CheckedIn: TicketCheckedIn (от Ticketing)
    Rejected --> [*]
    Cancelled --> [*]
    Refunded --> [*]
    CheckedIn --> [*]
```

### Сценарий B. Та же запись — сага через оркестрацию (Durable Functions)

Тот же бизнес-процесс, но им управляет **оркестратор** в Booking. Переключение между хореографией и оркестрацией — **feature flag** `Booking.SagaMode` в App Configuration (`choreography` / `orchestration`). Это позволяет сравнить подходы на живой системе.

```mermaid
sequenceDiagram
    autonumber
    participant O as BookingSaga<br/>(orchestrator)
    participant AR as Activity: ReserveSeat
    participant AP as Activity: RequestPayment
    participant AC as Activity: ConfirmBooking
    participant AX as Activity: ReleaseSeat
    participant P as Payments (через Service Bus)

    O->>AR: CallActivityAsync
    AR-->>O: SeatHeld
    O->>AP: CallActivityAsync
    AP->>P: ChargePayment
    Note over O: WhenAny(<br/>WaitForExternalEvent("PaymentResult"),<br/>CreateTimer(+15 мин))
    P-->>O: RaiseEvent PaymentResult<br/>(функция-адаптер с Service Bus trigger)
    alt Оплачено
        O->>AC: ConfirmBooking
    else Отказ или таймаут
        O->>AX: ReleaseSeat (компенсация)
    end
```

**Возврат — human interaction.** Отдельный оркестратор `RefundApproval` отправляет админу уведомление со ссылками «Одобрить» / «Отклонить» и ждёт `WaitForExternalEvent("RefundDecision")` до 48 часов (durable timer). Не дождался — эскалация (повторное уведомление).

**Счётчик мест как durable entity.** Альтернатива ETag: сущность `SeatCounter@{activityId}` обрабатывает операции `Hold` / `Release` / `Confirm` строго последовательно. Сравниваем с оптимистичной блокировкой по пропускной способности и сложности.

| Критерий | Хореография | Оркестрация (Durable) |
|---|---|---|
| Где логика процесса | Размазана по сервисам | В одном месте (код оркестратора) |
| Связанность | Слабая | Сервисы знают про оркестратор |
| Таймауты, ручные шаги | Scheduled messages, отдельная логика | Встроены: `CreateTimer`, `WaitForExternalEvent` |
| Отладка | Трудно: нужна трассировка | Легко: история оркестрации в Durable Task Hub |
| Когда выбирать | 2–4 шага, простые ветки | Много шагов, таймеры, ручные действия |

### Сценарий C. Загрузка видео разбора

```mermaid
sequenceDiagram
    autonumber
    actor T as Преподаватель
    participant W as SPA
    participant M as Media API
    participant S as Blob (stmedia)
    participant EG as Event Grid
    participant O as ProcessUpload<br/>(Durable orchestrator)
    participant C as Cosmos media

    T->>W: Выбрать файл 800 МБ
    W->>M: POST /media/upload-url
    M->>M: GetUserDelegationKey (Managed Identity)
    M-->>W: user delegation SAS (write, 1 час, только этот блоб)
    W->>S: Put Block × N (по 8 МБ, параллельно)
    W->>S: Put Block List
    S->>EG: BlobCreated
    EG->>O: Blob trigger (source = EventGrid)
    par fan-out
        O->>O: ExtractMetadata (длительность, размер)
        O->>O: GenerateThumbnail
        O->>O: SetIndexTags (activityId, kind)
    end
    O->>S: Копия в media/ (Hot), удалить из uploads/
    O->>C: MediaItem (output binding)
    O->>EG: MediaReady (custom event)
```

**Что происходит дальше с файлом:**

- **Lifecycle policy** через 30 дней переводит его в Cool, через 90 — в Cold, через 180 — в Archive (правило по префиксу и по index tag `kind=video`).
- Ученик открывает старое видео → Media API видит `AccessTier = Archive` → запускает **rehydration** (`SetAccessTier(Hot, priority: Standard)`) → оркестратор-**monitor** раз в 30 минут проверяет `ArchiveStatus` (или ждёт события `BlobTierChanged`) → уведомление «видео готово».
- Админ случайно заменил файл → откат через **versioning**. Удалил → восстановление через **soft delete**.

### Сценарий D. Вход на вечеринку

```mermaid
flowchart LR
    scan["Cardputer / PWA<br/>сканирует QR"] -->|"POST /door/checkin"| apim["APIM<br/>(subscription key устройства)"]
    apim --> chk["Ticketing: CheckIn<br/>HTTP trigger"]
    chk -->|"патч Ticket: Issued → CheckedIn<br/>(ETag: защита от двойного прохода)"| tkt[("Cosmos attendance<br/>Ticket")]
    tkt -->|"change feed"| pub["Ticketing: Publish"]
    pub -->|"TicketCheckedIn"| sbt[["Service Bus<br/>studiopass-events"]]
    sbt --> bk["Booking:<br/>Booking = CheckedIn"]
    chk -->|"output binding"| eh[["Event Hubs<br/>door-scans<br/>4 партиции"]]
    gen["Генератор нагрузки<br/>(кликстрим)"] --> eh
    eh -->|"consumer group: stats"| agg["Ticketing: Aggregate<br/>Event Hubs trigger"]
    eh -->|"Capture"| cap[("Blob door-capture<br/>Avro")]
    agg --> att[("Cosmos attendance<br/>AttendanceStats")]
    agg -->|"SignalR output"| dash["Дашборд админа"]
```

- **Проверка билета** — point read документа `Ticket` по `activityId` и `ticketId` из QR, затем условный patch `Issued → CheckedIn` с `IfMatchEtag`. Если два сканера одновременно прочитали билет в статусе `Issued`, patch пройдёт только у одного, второй получит `412 Precondition Failed`. Повторный скан позже просто видит `CheckedIn`. Бронь в `CheckedIn` Booking переводит сам, по событию `TicketCheckedIn`: Ticketing в контейнер `booking` не ходит.
- **Партиционирование** Event Hubs: ключ партиции — `activityId`, порядок событий по активности сохраняется.
- **Consumer groups**: `stats` (агрегаты), `$Default` (отладка). Объясняем checkpointing.
- **Capture** складывает сырые данные в Blob — пригодится для аналитики.
- Опционально: устройство публикует по **MQTT** в **Event Grid namespace** (MQTT broker).

### Сценарий E. Ротация секрета

```mermaid
sequenceDiagram
    participant KV as Key Vault
    participant EG as Event Grid
    participant R as RotateSecret<br/>(Function)
    participant F as FakePay
    participant P as Payments

    KV->>EG: SecretNearExpiry (fakepay-hmac)
    EG->>R: Event Grid trigger
    R->>F: Зарегистрировать новый ключ (оба ключа активны)
    R->>KV: Новая версия секрета
    Note over P: Key Vault reference / App Configuration<br/>подтягивает новую версию без рестарта
    R->>F: Через N часов удалить старый ключ
```

---

## 2.8. API

Все внешние API идут через **API Management**. Базовый путь `/api/v1`.

| Метод и путь | Сервис | Доступ | Описание |
|---|---|---|---|
| `GET /activities?style=&level=&from=&to=` | Catalog | Публичный | Афиша. Кэш в Redis и в APIM (`cache-lookup`) |
| `GET /activities/{id}` | Catalog | Публичный | Карточка активности + свободные места |
| `POST /activities` | Catalog | `Admin` | Создать активность (событие `ActivityPublished`) |
| `POST /bookings` | Booking | `Dancer` | Записаться. Ответ `202` + `Location` статуса |
| `GET /bookings/{id}` | Booking | Владелец | Статус брони (polling для async request-reply) |
| `GET /me/bookings` | Booking | `Dancer` | Мои брони (read-модель) |
| `POST /bookings/{id}/refund` | Booking | Владелец | Запросить возврат |
| `POST /refunds/{id}/decision` | Booking | `Admin` | Одобрить / отклонить (`RaiseEvent` в оркестратор) |
| `POST /payments/webhook` | Payments | FakePay (HMAC) | Webhook провайдера. **Не через APIM-продукт пользователей**, отдельная операция с проверкой подписи |
| `POST /media/upload-url` | Media | `Teacher`, `Admin` | Выдать user delegation SAS |
| `GET /media/{id}` | Media | `Dancer` | Ссылка на просмотр или запуск rehydration |
| `POST /albums/{id}/share` / `DELETE` | Media | `Admin` | Выдать / отозвать ссылку на альбом |
| `POST /door/checkin` | Ticketing | Устройство (subscription key) | Проверка билета |
| `GET /negotiate` | Ticketing | `Dancer`, `Admin` | SignalR connection info |
| `POST /assistant/ask` | Assistant | `Dancer` | Вопрос ассистенту |

### Политики API Management

| Политика | Где | Зачем |
|---|---|---|
| `validate-jwt` | Все защищённые операции | Проверка токена Entra ID / External ID на шлюзе |
| `rate-limit-by-key` (по `sub` из токена) | `POST /bookings` | Защита от ботов в «час Х». **Нет в тире Consumption**, см. ниже |
| `cache-lookup` / `cache-store` | `GET /activities` | Кэш на шлюзе (сравнить с Redis). **В Consumption нет встроенного кэша**, только внешний Redis-совместимый (`caching-type="external"`) |
| `set-header`, `rewrite-uri` | Все | Маршрутизация на разные бэкенды |
| `mock-response` | `/assistant/*` до урока 12 | API-first: фронт работает раньше бэкенда |
| Versions `v1` / `v2`, revisions | Catalog | Эволюция API без поломки клиентов |
| Products: `public`, `dancers`, `devices`, `partners` | — | Разные лимиты и ключи подписки |
| `retry`, backend circuit breaker | Payments | Отказоустойчивость |

**Ограничения тира Consumption и решение.** Consumption стоит почти ноль и масштабируется до нуля, поэтому он — основной инстанс, который живёт всё время. Но в нём нет политик `rate-limit-by-key` и `quota-by-key` и нет встроенного кэша (проверено по Microsoft Learn, декабрь 2026). Доступны `rate-limit` и `quota` по подписке и внешний кэш. Варианты для урока 9:

| Вариант | Что показываем | Цена |
|---|---|---|
| **A.** Только Consumption | `rate-limit` по ключу подписки (продукт `devices`), внешний кэш на Azure Managed Redis из урока 5; `rate-limit-by-key` — только теорией | ~0 + Redis на время урока |
| **B.** Consumption + временный второй инстанс Developer или Basic v2 | Всё из A, плюс `rate-limit-by-key` по `sub` и встроенный кэш на живом шлюзе | Почасовая оплата второго инстанса (проверить в Pricing Calculator). Developer разворачивается долго, Basic v2 быстрее (проверить) |

Решение принимаем перед уроком 9.

---

## 2.9. Безопасность

### Идентичность пользователей

| Контур | Сервис идентичности | Кто | Что показываем |
|---|---|---|---|
| **Сотрудники** | **Microsoft Entra ID** (workforce, твой default tenant) | Админ, преподаватели, контролёры | App registrations, **app roles** (`Studio.Admin`, `Studio.Teacher`, `Studio.Door`), MSAL в SPA, Microsoft.Identity.Web в BFF, **on-behalf-of** из BFF в Catalog, **Microsoft Graph** (`/me`, фото профиля) |
| **Ученики** | **Microsoft Entra External ID** (external tenant) | Ученики | Self-service регистрация, вход по email или Google, user flows, кастомные атрибуты (уровень танцора) |

### Идентичность сервисов

- **Managed Identity везде.** Ни одной connection string с ключом в конфиге.
- Каждый сервис — своя **user-assigned managed identity**. Плюс: права выдаются до создания приложения, identity переживает пересоздание.
- Минимальные права (RBAC):

| Identity | Роль | Scope |
|---|---|---|
| `id-web` | Key Vault Secrets User; App Configuration Data Reader | Key Vault; App Configuration |
| `id-catalog` | Cosmos DB Built-in Data Contributor; EventGrid Data Sender | контейнеры `activities`, `leases`; топик `egt-studiopass` |
| `id-booking` | Cosmos DB Built-in Data Contributor; Azure Service Bus Data Sender/Receiver | контейнеры `booking`, `my-bookings`, `leases`; очереди и топик |
| `id-payments` | Service Bus Data Sender/Receiver; SQL (Entra-пользователь в БД) | `payment-commands`, топик; БД `payments` |
| `id-media` | Storage Blob Data Contributor; **Storage Blob Delegator**; Cosmos DB Built-in Data Contributor; EventGrid Data Sender | аккаунт `stmedia` (для user delegation SAS); контейнер `media`; топик `egt-studiopass` |
| `id-ticketing` | Storage Blob Data Contributor; Cosmos DB Built-in Data Contributor; Azure Service Bus Data Sender/Receiver; Azure Event Hubs Data Sender/Receiver; SignalR App Server | `tickets`; контейнеры `attendance`, `leases`; подписка `ticketing` и топик; `door-scans`; SignalR |
| `id-notify` | Azure Service Bus Data Receiver; Storage Queue Data Message Sender и Message Processor; Storage Table Data Contributor; Key Vault Secrets User | очередь `notify-ingest`; очередь `notifications`; таблица; секрет `telegram-bot-token` |
| `id-studiopass-github-dev`, `id-studiopass-github-prod` (federated credentials для GitHub environment, OIDC; создаёт платформа) | Contributor + Role Based Access Control Administrator (с условием: только роли из списка workload) | resource group своего окружения |
| Разработчик (`az login`) | Data-plane роли тех же сервисов, что у identity сервисов | **только dev**; в prod у людей доступа к данным нет |

Таблица — минимальный набор, а не исчерпывающий. Точные имена ролей проверяем по Microsoft Learn, когда пишем Bicep каждого урока.

### Секреты и конфигурация

- **Key Vault**: `telegram-bot-token`, `fakepay-hmac`, ключи FakePay. RBAC-модель доступа, не access policies. В dev: soft delete с минимальным retention (7 дней), **purge protection выключена**. Purge protection нельзя выключить после включения, и пока она включена, удалённый vault нельзя очистить: удаление окружения (`scripts/infra-destroy.sh`: удаление стека + purge) не сработает, а имя vault (оно глобально уникально) будет занято до конца retention. В проде purge protection обязательна.
- **Key Vault references** в App Service и Functions: `@Microsoft.KeyVault(SecretUri=...)`.
- **App Configuration**: настройки (`Booking:HoldMinutes=15`), **feature flags** (`Booking.SagaMode`, `Web.NewCheckoutPage`), dynamic refresh через sentinel-ключ. Ссылки из App Configuration на секреты Key Vault.
- **Ротация**: сценарий E.

---

## 2.10. Наблюдаемость

- **OpenTelemetry** во всех сервисах: в .NET — Azure Monitor OpenTelemetry Distro; в Python — `azure-monitor-opentelemetry`.
- **Сквозная трасса**: `traceparent` кладётся в CloudEvent при публикации и восстанавливается потребителем. В Application Insights видна одна транзакция от клика «Записаться» до сообщения в Telegram, через Service Bus, функции и контейнер.
- **KQL-запросы** (сохраняются в репозитории `ops/kql/`):
  - p95 времени от `POST /bookings` до `BookingConfirmed`;
  - количество сообщений в DLQ по очередям;
  - RU по контейнерам Cosmos;
  - ошибки FakePay по типам;
  - воронка: записались → оплатили → пришли.
- **Алерты**: сообщения в DLQ > 0; доля 5xx > 2%; p95 записи > 10 с.
- **Availability test** на `GET /activities`.
- **Workbook** «Здоровье саги».

---

## 2.11. Инфраструктура и деплой

### Структура репозитория

```text
studiopass/
├── CLAUDE.md                     # инструкции для Claude Code
├── Continuation.md               # где остановились, что дальше
├── bicepconfig.json              # линтер Bicep: правила как ошибки
├── docs/                         # эта спецификация + уроки
│   ├── adr/                      # архитектурные решения (ADR)
│   └── lessons/                  # HTML-уроки туториала
├── infra/                        # Bicep (ADR-0001)
│   ├── platform/                 # scope: подписка — RG окружений, Azure Policy, бюджет, CI identities
│   │   └── main.bicep
│   ├── workload/                 # scope: resource group — все ресурсы StudioPass (deployment stack)
│   │   ├── main.bicep
│   │   └── env/                  # dev.bicepparam, prod.bicepparam
│   └── modules/                  # свои модули: monitoring, keyvault, appconfig, web, cosmos, servicebus, ...
├── scripts/                      # те же команды, что в CI: platform-deploy, infra-whatif/deploy/destroy, app-deploy
├── src/
│   ├── StudioPass.AppHost/       # .NET Aspire: локальная оркестрация
│   ├── StudioPass.ServiceDefaults/  # OpenTelemetry, resilience, health checks
│   ├── StudioPass.Contracts/     # CloudEvents, DTO, схемы
│   ├── StudioPass.Web/           # BFF (ASP.NET Core) + ClientApp (React, Vite)
│   ├── StudioPass.Catalog/       # Function app
│   ├── StudioPass.Booking/       # Function app (+ Durable)
│   ├── StudioPass.Payments/      # ASP.NET Core, Dockerfile
│   ├── StudioPass.FakePay/       # ASP.NET Core, Dockerfile
│   ├── StudioPass.Ticketing/     # Function app
│   ├── StudioPass.Media/         # Function app (+ Durable)
│   ├── StudioPass.Notifications/ # Function app
│   ├── StudioPass.Reports/       # консольное приложение, Dockerfile (ACI)
│   └── assistant/                # Python, FastAPI, Dockerfile
├── tests/                        # unit, integration (эмуляторы), contract, load
├── contracts/                    # JSON-схемы событий
├── ops/kql/                      # сохранённые запросы
└── .github/workflows/            # CI/CD
```

### Окружения и деплой

Подход — максимально корпоративный; решение и альтернативы — в [ADR-0001](adr/0001-infrastructure-delivery.md).

- **Регион** — Germany West Central (`germanywestcentral`, код `gwc`): есть Flex Consumption (проверено `az functionapp list-flexconsumption-locations`, 2026-12-10), близко к разработчику — важно, потому что локальный код работает с настоящими ресурсами в Azure.
- **Платформа и workload** (как в Azure Landing Zones):
  - *Platform* (`infra/platform/`, scope — подписка, `az stack sub create`, деплоит человек с правами Owner, редко): resource groups `rg-studiopass-dev-gwc-01` и `rg-studiopass-prod-gwc-01`, назначения Azure Policy, бюджет, удостоверения CI с federated credentials и ролями на свою группу.
  - *Workload* (`infra/workload/`, scope — resource group): все ресурсы StudioPass, **deployment stack** `az stack group create --action-on-unmanage deleteAll`. Ресурс, убранный из Bicep, удаляется из Azure. Удаление окружения — `az stack group delete --action-on-unmanage deleteAll` + purge Key Vault; resource group остаётся.
- **Окружения**: `dev` — постоянно, без deny settings (можно исследовать руками). `prod` — тот же Bicep с `prod.bicepparam`, поднимается из pipeline по запросу с approval, deny settings `denyWriteAndDelete` (ручные изменения запрещены, CI в исключениях), после проверки удаляется.
- **Именование по CAF**: `<тип>-<workload>-<env>-<регион>-<номер>`: `rg-studiopass-dev-gwc-01`, `log-studiopass-dev-gwc-01`, `app-studiopass-web-dev-gwc-01`. Код `sp` для имён с ограничением длины (`kv-sp-dev-gwc-…`); для глобально уникальных имён — 4 символа `uniqueString(subscription().id, env)` вместо номера.
- **Теги** (обязательны, проверяются Azure Policy на resource groups): `workload=studiopass`, `environment`, `owner`, `costCenter=learning`, `managedBy=bicep`, `repo`.
- **Azure Policy** (встроенные, назначает платформа): разрешённые регионы; обязательные теги на resource groups; Key Vault только с RBAC; Storage без shared key. Регионы и теги — `Deny`, остальное на старте — `Audit`.
- **Флаги** для дорогих ресурсов в `.bicepparam`: `enableEventHubs`, `enableRedis`, `enableAks` и т.д. — ресурс живёт только во время урока.
- **CI/CD — GitHub Actions + OIDC** (без секретов, репозиторий публичный):
  - `ci.yml` на pull request: сборка, тесты (эмуляторы), `bicep lint`, stack what-if — комментарием в PR;
  - `cd.yml` после merge в `main`: стек dev → деплой приложений (zip / образы) → smoke-тест; prod — `workflow_dispatch` + GitHub environment `prod` с обязательным подтверждением;
  - ветка `main` защищена: только через PR, обязательные проверки;
  - сборка один раз, артефакт переиспользуется для всех окружений.
- **Локально** — те же команды в `scripts/`. azd не используем.
- **Aspire — только для локальной разработки** (оркестрация сервисов, дашборд OpenTelemetry, интеграционные тесты). Деплой через Aspire в Container Apps — отдельный эксперимент после урока 13 (см. план уроков).
- **ACR Tasks**: образы Payments, FakePay, Reports, Assistant собираются в облаке (`az acr build`), без локального Docker в CI.
- **App Service slots**: деплой BFF в `staging` → smoke-тест → **swap** в production.
- **Container Apps revisions**: новая версия Payments получает 20% трафика → проверка метрик → 100%.

### Локальная разработка

- **По умолчанию локальный код работает с настоящими dev-ресурсами в Azure** (`rg-studiopass-dev-gwc-01`). Цель проекта — понять Azure, поэтому всё, что делает код на ноутбуке, должно быть видно в портале: сообщения в очередях и подписках Service Bus (Service Bus Explorer), документы в Cosmos DB (Data Explorer), блобы, метрики.
- **.NET Aspire AppHost** поднимает сервисы и передаёт им адреса dev-ресурсов (endpoint, без ключей). Аутентификация — `DefaultAzureCredential`: локально это `az login` разработчика. Data-plane роли разработчику (Service Bus Data Sender/Receiver, Cosmos DB Built-in Data Contributor, Storage Blob Data Contributor и т.д.) выдаёт Bicep (параметр `developerPrincipalId` в `dev.bicepparam`), а не руками в портале. В prod такого параметра нет.
- **Эмуляторы** (Azurite, Cosmos DB, Service Bus, Event Hubs, Redis, SQL Server) — для автоматических интеграционных тестов и работы без интернета. Режим переключается в AppHost (например, `--use-emulators`).
- **Сначала портал, потом код**: каждый новый ресурс сначала создаём и разбираем в портале руками, затем описываем в Bicep, а ручной ресурс удаляем.
- Aspire Dashboard показывает логи, трассы и метрики локально — те же OpenTelemetry-данные, что потом уйдут в Application Insights.

### Ориентировочный бюджет (проверить в Pricing Calculator)

| Ресурс | Тир | Ориентир |
|---|---|---|
| Functions ×6 | Flex Consumption | Близко к 0 при учебной нагрузке |
| Cosmos DB | Free tier: shared throughput 1000 RU/s на database, 25 ГБ | 0, если не выйти за 1000 RU/s |
| Azure SQL | Free offer (serverless) | 0 |
| Storage | Standard LRS | Копейки |
| Service Bus | **Standard** (нужен для топиков) | ~10 €/мес |
| App Service | B1 → S1 только на урок со slots | 12–70 €/мес |
| Container Apps | Consumption, scale to zero | Близко к 0 |
| APIM | Consumption | Близко к 0 |
| Key Vault, App Configuration (Free), SignalR (Free), Event Grid | — | ~0 |
| Event Hubs Standard, Managed Redis, AKS, PostgreSQL, Azure OpenAI | **Только на время урока** | Удалять после |

**Budget alert** на подписке — обязательный шаг урока 0.

---

## 2.12. Матрица покрытия тем

Где в системе живёт каждая тема и в каком уроке она появляется. Колонка «Экзамен» показывает, откуда тема: **204** — классический AZ-204, **AI** — новый AI-200, **оба** — есть в обоих.

### Azure Functions: триггеры

| Триггер | Сервис и сценарий | Урок | Экзамен |
|---|---|---|---|
| HTTP | Все API, webhook FakePay (через Payments), check-in | 2 | оба |
| Timer | Напоминания, запуск отчёта | 5, 10 | оба |
| Blob (Event Grid source) | Обработка загрузок в Media | 3 | оба |
| Blob (classic polling) | Только локально на Azurite, для сравнения | 3 | 204 |
| Queue Storage | Отправка в Telegram, poison queue | 5 | 204 |
| Event Grid | Инвалидация кэша, создание инвентаря, ротация секрета | 5, 6, 9 | оба |
| Service Bus (вкл. sessions) | Команды саги, подписки топика, DLQ | 6, 7 | оба |
| Cosmos DB (change feed) | Публикация событий Catalog, outbox relay, read-модели, `TicketCheckedIn` | 5, 6, 10 | оба |
| Event Hubs | Агрегаты посещаемости | 10 | 204 |
| Durable (orchestration, activity, entity) | Обработка медиа, сага, возвраты, счётчик мест | 4, 8 | оба |
| Azure SQL | Альтернативный outbox Payments (опционально) | 7 | — |
| SignalR (negotiate) | Live-счётчики | 7 | — |
| MCP tool trigger | Инструменты ассистента | 12 | — |

### Azure Functions: bindings

| Binding | Input | Output | Урок |
|---|---|---|---|
| Blob | Шаблон билета | Превью, QR-билет | 3, 7 |
| Cosmos DB | Активность по id, запрос | Метаданные медиа, read-модели | 2, 3, 6 |
| Table Storage | Проверка inbox | Запись inbox | 5 |
| Queue Storage | — | Задание на уведомление | 5 |
| Service Bus | — | Команды и события, несколько outputs из одной функции | 6 |
| Event Grid | — | `ActivityPublished`, `MediaReady` | 5 |
| Event Hubs | — | Скан с входа | 10 |
| SignalR | Connection info | Счётчик мест | 7 |
| Durable client | — | Запуск оркестраций, `RaiseEvent` | 4, 8 |

### Остальные темы

| Тема | Где | Урок | Экзамен |
|---|---|---|---|
| App Service: планы, settings, KV references, логи | Web BFF | 1 | оба |
| App Service: slots, swap, autoscale, Easy Auth | Web BFF | 9, 11 | 204 |
| Flex Consumption, hosting plans, cold start | Все функции | 2 | оба |
| Durable Functions: все паттерны | Media, Booking | 4, 8 | 204 |
| Blob: типы, тиры, lifecycle, rehydration, SAS ×3, stored access policy, versioning, soft delete, lease, immutable, index tags | Media, Ticketing, Payments | 3, 4 | 204 |
| Cosmos DB: partition key, RU, consistency, indexing, SDK | Catalog | 2 | оба |
| Cosmos DB: transactional batch, ETag, patch, change feed, TTL | Booking | 6 | оба |
| Cosmos DB: vector search | Assistant | 12 | AI |
| Service Bus: всё | Booking, Payments | 6, 7 | оба |
| Storage Queue, Table Storage | Notifications | 5 | 204 |
| Event Grid: custom/system topics, фильтры, retry, dead-letter, CloudEvents | Catalog, Media, Key Vault | 5, 9 | оба |
| Event Hubs: партиции, consumer groups, checkpoint, Capture | Ticketing | 10 | 204 |
| ACR, ACR Tasks | Payments, FakePay, Reports, Assistant | 7 | оба |
| Container Apps: revisions, traffic split, KEDA | Payments | 7 | оба |
| ACI | Reports | 10 | 204 |
| AKS по манифестам | Payments (лаба) | 12 | AI |
| Managed Identity, RBAC | Везде | 1 | оба |
| Key Vault, ротация | Все сервисы | 1, 9 | оба |
| App Configuration, feature flags | Booking, Web | 1, 8 | оба |
| Entra ID, MSAL, app roles, OBO, Graph | Web, Catalog | 9 | 204 |
| Entra External ID | Web | 9 | — |
| API Management: политики, products, versions | Вход | 9 | 204 |
| Azure Managed Redis: кэш | Catalog | 5 | оба |
| Azure Managed Redis: векторы | Assistant | 12 | AI |
| PostgreSQL + pgvector, RAG | Assistant | 12 | AI |
| OpenTelemetry, Application Insights, KQL, alerts | Везде | 1, 11 | оба |
| Python | Assistant | 12 | AI |
| Паттерны: outbox ×3, inbox, saga ×2, CQRS, claim check, async request-reply, competing consumers, leader election | Booking, Payments, Media, Reports | 6–10 | — |
