# Часть 3. План туториала: 14 уроков от нуля до работающей системы (+ урок 14 по желанию)

## 3.1. Как устроен туториал

Приложение строится **по нарастающей**. Каждый урок добавляет к системе новый кусок и новую группу тем Azure. Правила такие:

1. **После каждого урока всё задеплоено в Azure и работает.** Никаких «доделаем потом». Если остановиться после любого урока, у тебя есть живая система и готовые истории для собеседования.
2. **Каждый урок начинается с бизнес-задачи**, а не с технологии. Сначала «школе нужно X», потом «для этого в Azure есть Y, вот почему именно он».
3. **Каждый урок заканчивается вопросами с собеседований** по его темам. На них надо ответить своими словами, опираясь на то, что сделал руками.
4. **Сначала понять, потом автоматизировать.** Новый ресурс сначала смотрим в портале или через Azure CLI, потом описываем в Bicep.
5. **Дорогие ресурсы живут только на время урока.** В конце урока есть раздел «Уборка».

Темы классического AZ-204 — уроки 1–11. Темы нового AI-200 — урок 12. Урок 13 — подведение итогов. Урок 14 — миграция инфраструктуры с Bicep на Terraform (по желанию, после финала).

### Карта уроков

```mermaid
flowchart LR
    L0["0. Подготовка"] --> L1["1. Фундамент"]
    L1 --> L2["2. Каталог<br/>Functions + Cosmos"]
    L2 --> L3["3. Медиа I<br/>Blob + SAS"]
    L3 --> L4["4. Медиа II<br/>Durable + тиры"]
    L2 --> L5["5. События и кэш<br/>Event Grid, Redis, Queue"]
    L4 --> L6
    L5 --> L6["6. Бронирование<br/>Service Bus + outbox"]
    L6 --> L7["7. Платежи<br/>контейнеры + сага"]
    L7 --> L8["8. Оркестрация<br/>Durable-сага"]
    L7 --> L9["9. Безопасность<br/>Entra + APIM"]
    L7 --> L10["10. Поток<br/>Event Hubs + ACI"]
    L8 & L9 & L10 --> L11["11. Наблюдаемость<br/>и надёжность"]
    L11 --> L12["12. AI-200 бонус"]
    L12 --> L13["13. Финал"]
    L13 -.-> L14["14. Terraform<br/>(по желанию)"]
```

### Ориентировочная трудоёмкость

| Урок | Объём | Вечеров (по 2–3 часа) |
|---|---|---|
| 0–1 | Подготовка и фундамент (платформа, pipeline, первый сервис) | 5–6 |
| 2–5 | Ядро P1 | 8–10 |
| 6–8 | Сообщения и саги | 8–10 |
| 9–11 | Безопасность, поток, наблюдаемость | 6–8 |
| 12–13 | Бонус и финал | 4–6 |
| 14 | Миграция на Terraform (по желанию) | 3–4 |
| **Итого** | | **~32–42 вечера** (+3–4 на урок 14) |

---

## Урок 0. Подготовка окружения

**Бизнес-задача.** Пока никакой: готовим рабочее место и защищаемся от неожиданного счёта.

**Что делаем:**

- Подписка Azure, **budget alert** (например, 30 € с уведомлениями на 50%, 80%, 100%). Resource groups и бюджет как код появятся в уроке 1 (платформенный слой).
- Регистрация resource providers (`Microsoft.App`, `Microsoft.DocumentDB`, `Microsoft.ServiceBus`, `Microsoft.EventGrid` и другие).
- Инструменты: .NET 10 SDK, Azure CLI (с Bicep: `az bicep install`), GitHub CLI (`gh`), Azure Functions Core Tools v4, Docker Desktop, Bicep, Node.js LTS, .NET Aspire workload/templates, Python 3.12 (для урока 12), VS Code или Rider с расширениями Azure.
- GitHub-репозиторий `studiopass`, `CLAUDE.md` и эта спецификация в `docs/`.

**Темы:** подписки, resource groups, resource providers, Cost Management, регионы (проверить, где есть Flex Consumption).

**Готово, когда:** `az account show`, `az bicep version`, `gh auth status`, `func --version`, `dotnet --version` работают; бюджет настроен; репозиторий создан.

**Вопросы с собеседований:**
- Чем отличаются subscription, resource group и management group?
- Как контролировать расходы в Azure?

---

## Урок 1. Фундамент: платформа, процесс доставки, первый сервис

**Бизнес-задача.** Школе нужен сайт. Пока это пустая страница «StudioPass скоро откроется». Но выкатываться она должна так же, как будет выкатываться вся будущая система и как это делают в компании: из кода, через pull request с предпросмотром изменений, автоматически в dev, с подтверждением в prod, без единого секрета. Подход описан в [ADR-0001](adr/0001-infrastructure-delivery.md).

Урок большой, поэтому он в двух частях. Каждая заканчивается работающим результатом.

### Часть A. Платформа и процесс доставки

**Что строим:**

- Solution: `AppHost` (Aspire), `ServiceDefaults` (OpenTelemetry, health checks, resilience), `Web` (ASP.NET Core, заглушка). `Directory.Build.props`, `.gitignore`.
- **Платформенный слой** `infra/platform/main.bicep` (scope — подписка, `az stack sub create`, деплоит человек с правами Owner): resource groups `rg-studiopass-dev-gwc-01` и `rg-studiopass-prod-gwc-01`; назначения **Azure Policy** (регионы, обязательные теги, Key Vault RBAC, Storage без shared key); бюджет как код; удостоверения CI `id-studiopass-github-dev/prod` (user-assigned MI) с **federated credentials** на GitHub environments и ролями только на свою группу.
- **Workload-стек** `infra/workload/main.bicep` (scope — resource group, **deployment stack**): пока только Log Analytics + Application Insights. `env/dev.bicepparam`, `env/prod.bicepparam`, `bicepconfig.json`.
- **CAF-именование и теги**.
- Скрипты `scripts/` — те же команды, что в CI: `platform-deploy`, `infra-whatif`, `infra-deploy`, `infra-destroy`.
- **GitHub**: environments `dev` и `prod` (approval), защита ветки `main`, переменные (ID подписки, tenant, client ID — не секреты).
- **`ci.yml`** (pull request): сборка, тесты, `bicep lint`, stack what-if комментарием в PR. **`cd.yml`** (merge в `main`): стек dev; prod — `workflow_dispatch` + approval.

**Готово, когда:** PR показывает what-if комментарием; после merge стек dev обновляется pipeline'ом; ресурс без обязательных тегов не создаётся (Policy); `scripts/infra-destroy.sh dev` удаляет всё, `infra-deploy.sh dev` возвращает.

### Часть B. Первый сервис: App Service, Key Vault, App Configuration

**Что строим:**

- В workload-стеке: user-assigned managed identity `id-web`, Key Vault (RBAC, без purge protection в dev), App Configuration (Free, без access keys), App Service Plan (B1 Linux) + Web App, роли; diagnostic settings в Log Analytics.
- В Web: чтение настройки из App Configuration и секрета из Key Vault через managed identity (`DefaultAzureCredential`). Страница показывает «настройка прочитана» и не показывает сам секрет. Два механизма ссылок на Key Vault (App Service и App Configuration) — для сравнения.
- Локальный запуск против настоящих dev-ресурсов (`az login`, роли разработчику только в dev).
- `cd.yml`: сборка один раз → zip deploy в dev → smoke-тест; тот же артефакт — в prod после approval. Проверка prod с deny settings, затем удаление prod.

**Готово, когда:** push в `main` → через несколько минут страница обновилась в dev; prod поднимается и проверяется по approval и удаляется; в коде и в GitHub нет ни одного секрета; в Application Insights видны запросы.

**Темы Azure:**

- **Azure Landing Zones** (обзорно): платформа и workload, management groups, subscription vending.
- **Azure Policy**: definitions, initiatives, assignments, эффекты `Deny` / `Audit` / `Modify` / `DeployIfNotExists`, compliance.
- **ARM / Bicep**: scopes, модули, параметры `.bicepparam`, линтер, what-if, режимы деплоя; **deployment stacks**: managed resources, `actionOnUnmanage`, **deny settings**; Azure Verified Modules (сравнение).
- **CAF**: именование, теги.
- **App Service**: планы и тиры (Free, Basic, Standard, Premium), Linux vs Windows, app settings, connection strings, **Key Vault references**, диагностические логи, Kudu, zip deploy.
- **Managed Identity**: system-assigned vs user-assigned, `DefaultAzureCredential` и цепочка источников учётных данных.
- **Key Vault**: секреты, ключи, сертификаты; RBAC vs access policies; soft delete и purge protection (в dev purge protection **не включаем**: это необратимо и мешает удалять окружение).
- **App Configuration**: ключи, labels, ссылки на Key Vault.
- **Application Insights** через OpenTelemetry; diagnostic settings.
- **Workload identity federation (OIDC)** для GitHub Actions; least privilege (Contributor + RBAC Administrator с условием); GitHub environments и защита веток.

**Вопросы с собеседований:**
- Как приложение в Azure получает секреты без хранения паролей?
- System-assigned или user-assigned managed identity — когда какую?
- Что такое Key Vault reference и когда приложение подхватывает новую версию секрета?
- Как настроить CI/CD в Azure без хранения секретов в GitHub?
- Как в компании разделены платформенная команда и продуктовые команды в Azure? Что такое landing zone?
- Как запретить создавать ресурсы без тегов или в «чужом» регионе?
- Что такое deployment stack и чем он отличается от обычного ARM-деплоя? Как защитить prod от ручных изменений?
- Как дать pipeline право выдавать роли, но не любые?
- Как устроено продвижение изменений dev → prod и где в нём approval?

---

## Урок 2. Каталог: Azure Functions и Cosmos DB

**Бизнес-задача.** Админ создаёт активности (уроки, мастер-классы, вечеринки), гости смотрят афишу с фильтрами.

**Что строим:**

- Function app `Catalog` (Flex Consumption, .NET 10 isolated).
- HTTP-функции: `GET /activities`, `GET /activities/{id}`, `POST /activities`.
- Cosmos DB аккаунт (free tier, ограничение total throughput 1000 RU/s), database `studiopass` с **shared throughput 1000 RU/s**, контейнер `activities` (`/studioId`) без собственного throughput.
- Одна и та же операция сделана двумя способами: через **input binding** Cosmos DB и через **Cosmos SDK** (`CosmosClient`). Сравниваем.
- Сидирование тестовых данных: 30 активностей на 2 месяца.
- Своя indexing policy и замер RU до и после.

**Темы Azure:**

- **Azure Functions**: модель триггеров и bindings; `function.json` vs атрибуты; **isolated worker vs in-process** (почему in-process убрали); `host.json`; `local.settings.json`; middleware в isolated worker; DI.
- **Hosting plans**: Consumption, **Flex Consumption**, Premium, Dedicated, Container Apps. Холодный старт, always ready instances, per-function scaling, ограничения Flex (нет slots, blob trigger только через Event Grid).
- **HTTP trigger**: уровни авторизации (`anonymous`, `function`, `admin`), маршруты.
- **Cosmos DB**: модель ресурсов (account → database → container → item); **partition key** и логические/физические партиции; **RU**; provisioned (dedicated на контейнер vs shared на database), autoscale, serverless; **5 уровней консистентности**; indexing policy; SDK: `ReadItemAsync` vs query, point read = 1 RU.

**Готово, когда:** админ через Swagger/HTTP-файл создаёт активность, гость получает афишу с фильтром; в Application Insights видна зависимость Cosmos с RU.

**Вопросы с собеседований:**
- Перечисли триггеры и bindings Azure Functions. Чем input binding отличается от output?
- Чем Flex Consumption отличается от Consumption и Premium? Что такое cold start и как с ним бороться?
- Как выбрать partition key? Что такое hot partition?
- Назови уровни консистентности Cosmos DB и их компромиссы.
- Сколько RU стоит point read и почему query дороже?
- Dedicated или shared throughput — когда что? Что такое «шумный сосед»?

---

## Урок 3. SPA и медиатека, часть 1: Blob Storage

**Бизнес-задача.** Появляется настоящий фронтенд. Преподаватели загружают видео разборов и фото с вечеринок, ученики их смотрят.

**Что строим:**

- React SPA (Vite) в `Web/ClientApp`: афиша, карточка активности, страница медиатеки. BFF отдаёт сборку.
- Storage account `stmedia`, контейнеры `uploads`, `media`.
- Function app `Media`: `POST /media/upload-url` выдаёт **user delegation SAS** на один блоб.
- Загрузка из браузера **блоками** (`@azure/storage-blob`, `uploadData` с `blockSize` и параллелизмом) прямо в Blob, минуя сервер.
- **Blob trigger через Event Grid**: новый файл в `uploads` → функция создаёт превью и пишет его через **Blob output binding**, метаданные пишет через **Cosmos output binding**.
- Index tags (`activityId`, `kind`), metadata, properties.
- **CORS** на storage account.

**Темы Azure:**

- **Storage account**: типы (Standard general-purpose v2, Premium block blob), **избыточность** (LRS, ZRS, GRS, RA-GRS, GZRS, RA-GZRS).
- **Типы блобов**: block, append, page. Block blob: Put Block / Put Block List, лимиты.
- **Доступ**: ключ аккаунта, **SAS** (account, service, **user delegation**), Entra ID RBAC. Почему user delegation SAS — лучший выбор.
- Metadata vs properties vs **index tags** (поиск по тегам: `FindBlobsByTags`).
- **Blob trigger**: classic (polling) vs Event Grid source — разбираем классический локально на Azurite.
- Static website и Azure Static Web Apps как альтернатива App Service для SPA.

**Готово, когда:** преподаватель загружает видео на 500 МБ из браузера, через несколько секунд в медиатеке появляется превью.

**Вопросы с собеседований:**
- Какие виды SAS бывают и чем user delegation SAS безопаснее?
- Block, append, page blob — когда какой?
- Почему загружать большие файлы лучше напрямую в Blob, а не через свой API?
- Как работает blob trigger и почему с Event Grid он быстрее?
- Чем metadata отличается от index tags?

---

## Урок 4. Медиатека, часть 2: Durable Functions и жизненный цикл данных

**Бизнес-задача.** Видео копятся, хранение дорожает. Старые записи надо хранить дёшево, но уметь достать. Альбомы с вечеринок раздаются друзьям по ссылке, которую можно отозвать.

**Что строим:**

- **Durable Functions** в Media: оркестратор `ProcessUpload` (fan-out/fan-in: метаданные, превью, теги параллельно) вместо одной функции из урока 3.
- **Lifecycle policy** (Bicep): Hot → Cool (30 дней) → Cold (90) → Archive (180); удаление `uploads` через 7 дней. В dev — короткие сроки (0–1 день), но политика выполняется **раз в сутки** и начинает действовать в течение 24 часов после создания или изменения. Поэтому сначала меняем тиры вручную (`SetAccessTier`), а срабатывание политики проверяем на следующий день.
- **Rehydration**: `GET /media/{id}` на архивном файле запускает восстановление; оркестратор-**monitor** проверяет статус (или ждёт `BlobTierChanged` через Event Grid) и шлёт уведомление. В уроке используем **High priority**: для блобов меньше 10 ГБ это обычно меньше часа, но дороже. Standard priority (до 15 часов) — в теории и в проде.
- **Альбомы**: контейнер `albums`, **stored access policy**, service SAS на её основе, отзыв ссылки.
- **Versioning**, **soft delete**, **snapshots**: откат заменённой афиши, восстановление удалённого фото.
- **Append blob**: функция-аудит пишет события дня в `audit/2026-12-20.log`.
- **Lease**: демонстрация блокировки блоба (пригодится для leader election в уроке 10).
- **Immutable storage**: контейнер `receipts` с time-based retention, только **unlocked** policy. Команду lock разбираем, но не выполняем: locked policy необратима и не даст удалить storage account до конца срока.
- **Page blob**: маленькое демо через SDK (запись страницами по 512 байт) и объяснение, почему в приложении ему нет места.

**Темы Azure:**

- **Durable Functions**: orchestrator, activity, entity, client; **детерминизм** оркестратора и replay; паттерны: chaining, fan-out/fan-in, async HTTP API, monitor, human interaction; Task Hub и storage providers (Azure Storage, Durable Task Scheduler).
- **Тиры доступа** Hot, Cool, Cold, Archive: стоимость хранения vs доступа, минимальные сроки хранения, early deletion fee; **rehydration** (Standard vs High priority, копирование vs смена тира).
- **Lifecycle management policies**: фильтры по префиксу и index tags, `daysAfterModificationGreaterThan`, `daysAfterLastAccessTimeGreaterThan` (last access tracking).
- **Защита данных**: versioning, snapshots, soft delete, point-in-time restore, immutable storage (time-based retention, legal hold).
- **Leases**: эксклюзивная запись и блокировка удаления.

**Готово, когда:** файл уехал в Archive по lifecycle policy (проверяем на второй вечер); ученик запросил архивный файл и получил уведомление после восстановления; ссылка на альбом работает и перестаёт работать после отзыва. Урок рассчитан на **два вечера**: lifecycle policy нельзя ускорить.

**Вопросы с собеседований:**
- Что такое Durable Functions и почему оркестратор должен быть детерминированным?
- Назови паттерны Durable Functions с примерами.
- Чем отличаются тиры Blob? Сколько ждать восстановления из Archive?
- Как отозвать выданный SAS-токен?
- Чем versioning отличается от snapshots и soft delete?

---

## Урок 5. События, кэш и уведомления

**Бизнес-задача.** Ученики хотят получать напоминания в Telegram. Афишу открывают тысячи раз в день — нужно кэширование. Когда админ меняет активность, другие части системы должны об этом узнать.

**Что строим:**

- **Event Grid custom topic** `egt-studiopass` (схема CloudEvents): Catalog публикует `ActivityPublished` и `ActivityUpdated` через **Event Grid output binding**. Сначала наивно, из HTTP-функции сразу после записи в Cosmos, и показываем **dual write**: убиваем процесс между записью и отправкой, и событие потеряно. Потом правильно: публикует функция с **Cosmos DB trigger (change feed)** на контейнере `activities`. Тип события определяется по полю `revision`, `id` события — `{activityId}:{revision}`.
- **Azure Managed Redis**: cache-aside для `GET /activities` и `GET /activities/{id}`, TTL, **инвалидация** по `ActivityUpdated` (Event Grid trigger в Catalog). Сравнение с кэшем в APIM (урок 9).
- Function app `Notifications`:
  - **Storage Queue trigger** `notifications` → отправка в Telegram;
  - **poison queue** и обработчик;
  - **Table Storage** как inbox (дедупликация по `messageId`) через **Table input/output bindings**;
  - **Timer trigger**: в 18:00 напоминания о занятиях на завтра;
  - токен бота — из Key Vault.
- Telegram-бот через BotFather (первый шаг урока; токен сразу в Key Vault). Если Telegram не нужен — замена на e-mail через Azure Communication Services, архитектура та же.
- Привязка Telegram-аккаунта ученика (команда `/start <код>` в боте).
- Dead-letter Event Grid в blob-контейнер.

**Темы Azure:**

- **Event Grid**: топики (system, custom, partner), подписки, **фильтры** (event type, subject, advanced), **retry policy** и **dead-lettering**, схемы (Event Grid vs CloudEvents), валидация webhook-подписки, Event Grid namespaces (pull delivery, MQTT) — обзорно.
- **Storage Queues**: размеры сообщений, visibility timeout, dequeue count, poison messages, сравнение с Service Bus.
- **Table Storage**: PartitionKey/RowKey, когда хватает Table вместо Cosmos.
- **Timer trigger**: CRON-выражения (6 полей), `RunOnStartup`, singleton.
- **Cosmos DB change feed** (первое знакомство): trigger, lease container, доставка at-least-once и почему потребитель должен быть идемпотентным.
- **Кэширование**: cache-aside, TTL, инвалидация, stampede; **Azure Managed Redis** vs Azure Cache for Redis (которую выводят из эксплуатации).

**Готово, когда:** админ поменял время вечеринки → кэш сброшен → в афише новое время; накануне занятия в Telegram пришло напоминание; повторное сообщение из очереди не даёт второго уведомления.

**Вопросы с собеседований:**
- Event Grid, Service Bus, Storage Queue — когда что?
- Как Event Grid гарантирует доставку? Что происходит, если подписчик недоступен?
- Что такое poison message и как его обрабатывать?
- Как реализовать cache-aside и как инвалидировать кэш в распределённой системе?
- Как сделать обработчик сообщений идемпотентным?
- Что такое dual write и почему «записал в БД, потом отправил событие» теряет события?

---

## Урок 6. Бронирование: Service Bus, outbox и конкурентность

**Бизнес-задача.** Ученики записываются на активности. Нельзя продать больше мест, чем есть, даже если 300 человек жмут кнопку одновременно. Неоплаченная бронь снимается через 15 минут.

**Что строим:**

- Service Bus namespace (**Standard**): очередь `booking-commands` (**sessions**, duplicate detection, DLQ), топик `studiopass-events` с подписками, **SQL- и correlation-фильтрами** по application property `cloudEvents_type`.
- В `Contracts`: отправка CloudEvents в Service Bus в **binary content mode** (атрибуты в application properties, в теле только `data`), потому что фильтры подписок не видят тело сообщения.
- Function app `Booking`:
  - `POST /bookings` → команда `ReserveSeat` в очередь → ответ **`202 Accepted`** + URL статуса (**async request-reply**);
  - **Service Bus trigger** (session-enabled) обрабатывает команду: **transactional batch** в Cosmos (`SeatInventory` + `Booking` + `OutboxMessage`) с проверкой **ETag**;
  - **Cosmos DB trigger (change feed)** = **outbox relay**: публикует события из `OutboxMessage` в топик, помечает отправленными;
  - **scheduled message** `ExpireHold` через 15 минут;
  - вторая функция на change feed строит read-модель `my-bookings` (`/userId`) — **CQRS**;
  - обработчик **DLQ**;
  - Event Grid trigger на `ActivityPublished` создаёт `SeatInventory`. Идемпотентно: на повторное событие создание документа с тем же `id` получает `409 Conflict`, и ничего не ломается.
- В SPA: кнопка «Записаться», статус брони, «Мои записи».
- Нагрузочный тест «час Х»: 300 параллельных записей на 100 мест → ровно 100 успешных.

**Темы Azure:**

- **Service Bus**: namespace, тиры (Basic — без топиков, Standard, Premium); queue vs topic/subscription; **фильтры** (SQL, correlation, boolean) и actions; **peek-lock vs receive-and-delete**, complete/abandon/dead-letter/defer; **sessions** (порядок FIFO, блокировка сессии); **duplicate detection**; **scheduled messages**; TTL; **DLQ** и причины попадания; auto-forward; транзакции.
- **Service Bus trigger** в Functions: `autoCompleteMessages`, `maxConcurrentCalls`, `maxConcurrentSessions`, retry.
- **Cosmos DB**: **transactional batch** (одна логическая партиция), **оптимистичная конкурентность** (ETag, `IfMatchEtag`), **patch**, **change feed** (Functions trigger, lease container, start from beginning), **TTL**.
- Паттерны: **transactional outbox**, **async request-reply**, **CQRS / materialized view**, **competing consumers**, **load leveling**.

**Готово, когда:** нагрузочный тест даёт ровно `capacity` подтверждённых мест; неоплаченная бронь через 15 минут (в dev — 2 минуты) становится `Expired`; падение relay-функции не теряет событий (проверить, убив её посреди работы).

**Вопросы с собеседований:**
- Как атомарно сохранить данные и отправить сообщение? Что такое transactional outbox?
- Как защититься от овербукинга? Оптимистичная или пессимистичная блокировка?
- Peek-lock vs receive-and-delete. Что происходит, если обработчик упал?
- Что такое sessions в Service Bus и когда они нужны?
- Как работает change feed в Cosmos DB? Видит ли он удаления?
- Что такое DLQ, почему сообщение туда попадает и что с ним делать?

---

## Урок 7. Платежи в контейнерах и сага-хореография

**Бизнес-задача.** Брони надо оплачивать. Платёжный провайдер внешний и ненадёжный: присылает webhook дважды, иногда с задержкой, иногда падает. После оплаты ученик получает билет с QR-кодом.

**Что строим:**

- **FakePay** (ASP.NET Core): страница «оплатить», webhook с **HMAC-подписью**, настройки хаоса (задержка, 500, дубликаты, события не по порядку).
- **Payments** (ASP.NET Core в контейнере):
  - **Service Bus processor** (`ServiceBusProcessor` в `BackgroundService`) читает `payment-commands`;
  - **Azure SQL** + EF Core, вход по **Entra-аутентификации** (managed identity, без пароля);
  - **inbox** (таблица `Inbox`) для команд и webhook;
  - **outbox** (таблица `Outbox`) + **поллинг-relay** `BackgroundService`;
  - опционально: `func-payments-relay` с **SQL trigger** — сравнение.
- **Dockerfile** (multi-stage), сборка через **ACR Tasks** (`az acr build`), **Container Apps** environment, приложения Payments и FakePay.
- **KEDA**: Payments масштабируется по длине очереди `payment-commands` (scale rule azure-servicebus), scale to zero.
- **Revisions**: деплой v2 Payments, **traffic split** 80/20, откат.
- **Ticketing** (Functions): подписка `ticketing` → документ `Ticket` (`Issued`) в Cosmos `attendance` и генерация QR (в QR — `activityId` и `ticketId`) → **Blob output binding**; **SignalR output binding** — live-счётчик мест; `negotiate`.
- Сага замыкается целиком (сценарий A из части 2), включая все компенсации.

**Темы Azure:**

- **Контейнеры**: образы, слои, multi-stage build; **ACR** (тиры, теги, retention), **ACR Tasks** (сборка в облаке, задачи по коммиту и по обновлению базового образа).
- **Azure Container Apps**: environment, apps vs jobs, ingress (внешний и внутренний), **revisions** (single vs multiple mode), **traffic splitting**, **KEDA scale rules** (HTTP, Service Bus, CPU), secrets и managed identity, Dapr (обзорно).
- **Azure SQL**: serverless, auto-pause, Entra-аутентификация, managed identity.
- **SignalR Service**: serverless-режим, negotiate, output binding.
- Паттерны: **saga (хореография)**, **компенсирующие транзакции**, **inbox / idempotent consumer**, **outbox (поллинг)**, проверка webhook-подписей.

**Готово, когда:** полный путь «записался → оплатил → билет в Telegram» работает; при хаосе FakePay (дубли, задержки, 500) нет двойных списаний и потерянных броней; KEDA поднимает реплики под нагрузкой и гасит их до нуля.

**Вопросы с собеседований:**
- Что такое сага? Чем хореография отличается от оркестрации?
- Как обработать повторный webhook от платёжного провайдера?
- Container Apps vs App Service vs AKS vs Functions — когда что?
- Что такое KEDA и как масштабировать воркер по длине очереди?
- Как безопасно выкатить новую версию сервиса (revisions, traffic split)?
- Outbox через поллинг vs через change feed/CDC — плюсы и минусы.

---

## Урок 8. Сага-оркестрация на Durable Functions

**Бизнес-задача.** Процесс записи и возврата обрастает правилами: таймауты, ручное одобрение возвратов, эскалации. В хореографии эта логика размазана по сервисам, и её трудно понять и отладить.

**Что строим:**

- Оркестратор `BookingSaga`: ReserveSeat → RequestPayment → `WhenAny(WaitForExternalEvent("PaymentResult"), CreateTimer(15 мин))` → Confirm или Release.
- Адаптер: Service Bus trigger на `PaymentSucceeded`/`PaymentFailed` → `RaiseEventAsync` в оркестратор.
- Оркестратор `RefundApproval`: уведомление админу → `WaitForExternalEvent("RefundDecision")` с таймаутом 48 часов → эскалация; `POST /refunds/{id}/decision`.
- **Durable entity** `SeatCounter` как альтернатива ETag; сравнение под нагрузкой.
- **Feature flag** `Booking.SagaMode` в App Configuration переключает хореографию и оркестрацию без деплоя.
- **Retry policies** для activity (`RetryOptions`), **sub-orchestrations**, **eternal orchestration** (обзорно).
- Просмотр истории оркестраций (Durable Functions Monitor или Durable Task Scheduler dashboard).

**Темы Azure:** Durable Functions в глубину (human interaction, durable timers, external events, entities, versioning оркестраций, task hub), **App Configuration feature flags** (`Microsoft.FeatureManagement`, dynamic refresh).

**Готово, когда:** один и тот же сценарий записи проходит в обоих режимах; возврат одобряется кликом в админке; таймаут возврата вызывает эскалацию.

**Вопросы с собеседований:**
- Хореография или оркестрация — как выбрать? Приведи пример из своего проекта.
- Как Durable Functions переживают рестарт? Что такое replay и event sourcing в task hub?
- Чем durable entity отличается от обычной записи в БД с блокировкой?
- Как безопасно менять код оркестратора, когда есть запущенные экземпляры?
- Как включить фичу без деплоя?

---

## Урок 9. Безопасность и API Management

**Бизнес-задача.** Пора пускать реальных людей: ученики регистрируются сами, сотрудники входят под рабочими учётками с разными правами. API надо защитить от злоупотреблений.

**Что строим:**

- **Entra ID (workforce)**: app registrations для SPA, BFF и API; **app roles** `Studio.Admin`, `Studio.Teacher`, `Studio.Door`; MSAL React в SPA; Microsoft.Identity.Web в BFF; **on-behalf-of** из BFF в Catalog; **Microsoft Graph**: профиль и фото сотрудника.
- **Entra External ID**: external tenant, user flow регистрации и входа, кастомный атрибут «уровень».
- Сравнение с **App Service Easy Auth** (включить на staging-слоте).
- **API Management** (Consumption): импорт API (OpenAPI), политики `validate-jwt`, `rate-limit` и `quota` по подписке, `cache-lookup/store` с внешним кэшем, `mock-response`, `set-header`; products и subscription keys (для устройств на входе); versions и revisions; backend для Payments с circuit breaker. В Consumption нет `rate-limit-by-key` и встроенного кэша. Как их показать, решаем перед уроком (варианты A/B в разделе 2.8 архитектуры).
- **Ротация секрета**: Key Vault `SecretNearExpiry` → Event Grid → функция ротации HMAC-ключа FakePay (сценарий E).
- **Deployment slots**: BFF на S1, деплой в `staging`, smoke-тест, **swap**, sticky settings; объяснение, почему на Flex слотов нет.

**Темы Azure:** Microsoft identity platform (OAuth 2.0, OIDC, токены, scopes vs roles, delegated vs application permissions, consent), MSAL, OBO, Graph, Entra External ID, Easy Auth, **API Management** (компоненты, политики и их области, products, subscriptions, versions/revisions, тиры и доступные в них политики), Key Vault rotation, App Service **slots** и autoscale.

**Готово, когда:** без токена API отвечают 401; ученик не может вызвать админские операции (403); устройство на входе работает по subscription key; бот в «час Х» упирается в rate limit; секрет ротируется без даунтайма.

**Вопросы с собеседований:**
- Опиши OAuth 2.0 authorization code flow с PKCE.
- Scopes vs app roles. Delegated vs application permissions.
- Что такое on-behalf-of flow и когда он нужен?
- Зачем нужен API Management? Назови 5 полезных политик.
- Какие политики недоступны в тире Consumption и как обойтись без них?
- Как сделать zero-downtime деплой на App Service? А на Flex Consumption?
- Как ротировать секреты без простоя?

---

## Урок 10. Поток событий на входе и пакетные задачи

**Бизнес-задача.** На вечеринке контролёр сканирует билеты, админ в реальном времени видит, сколько людей пришло. Раз в месяц школе нужен отчёт.

**Что строим:**

- **Event Hubs** (Standard, 4 партиции, consumer groups `stats` и `$Default`), **Capture** в Blob.
- `POST /door/checkin` (Ticketing): point read документа `Ticket` по `activityId` и `ticketId` из QR, переход `Issued → CheckedIn` условным patch (ETag защищает от двойного прохода), скан уходит в **Event Hubs output binding**. Booking узнаёт о проходе из события `TicketCheckedIn`, которое Ticketing публикует из change feed контейнера `attendance`.
- **Event Hubs trigger** (batch): агрегаты посещаемости → Cosmos `attendance` → SignalR → дашборд.
- **Генератор нагрузки**: консольное приложение шлёт тысячи событий кликстрима (`EventHubProducerClient`, batching, partition key).
- **Сканер**: PWA на телефоне (камера + QR). Опционально — Cardputer/ESP32 (HTTP или **MQTT → Event Grid namespace**).
- **Reports**: консольное приложение в контейнере → **ACI**, запускается Timer-функцией через Azure SDK (ARM) с managed identity; **leader election через blob lease**, чтобы отчёт не строился дважды.

**Темы Azure:** **Event Hubs** (партиции, partition key, consumer groups, offsets и **checkpointing**, throughput units, Capture, retention, Kafka-совместимость — обзорно), Event Hubs trigger и batch-обработка, **ACI** (container groups, restart policy, когда ACI, а когда Container Apps jobs), Azure SDK для управления ресурсами, **blob lease** как распределённая блокировка, Event Grid MQTT broker (обзорно).

**Готово, когда:** сканирование билета даёт мгновенный ответ, повторный скан отклоняется; дашборд обновляется в реальном времени под нагрузкой генератора; отчёт за месяц появляется в `reports/`; Event Hubs удалён в конце урока.

**Вопросы с собеседований:**
- Event Hubs vs Service Bus vs Event Grid. Почему для телеметрии — Event Hubs?
- Что такое партиции и consumer groups? Как работает checkpointing?
- Как обеспечить порядок событий в Event Hubs?
- ACI vs Container Apps jobs vs Functions для пакетных задач.
- Как сделать так, чтобы задача по расписанию выполнилась ровно одним экземпляром?

---

## Урок 11. Наблюдаемость и надёжность

**Бизнес-задача.** Система работает, но когда что-то ломается, непонятно где. Нужно видеть путь каждого запроса и узнавать о проблемах раньше пользователей.

**Что строим:**

- **Сквозная трассировка**: `traceparent` в CloudEvents при публикации, восстановление `Activity` (System.Diagnostics) у потребителя; одна транзакция в Application Insights от клика до Telegram.
- Кастомные метрики (`Meter`): брони в минуту, длительность саги, ошибки FakePay.
- **KQL**: набор запросов в `ops/kql/` (p95 саги, DLQ, RU, воронка, ошибки по зависимостям).
- **Alerts**: DLQ > 0, доля 5xx, p95; action group (email/Telegram через Logic App или функцию).
- **Availability test** на афишу.
- **Workbook** «Здоровье саги».
- **Resilience**: `Microsoft.Extensions.Http.Resilience` (retry, timeout, circuit breaker, hedging) в вызовах FakePay; хаос-сценарии FakePay; проверка, что система восстанавливается.
- **Нагрузочное тестирование**: k6 локально или Azure Load Testing; App Service **autoscale** по CPU/HTTP queue.

**Темы Azure:** Azure Monitor (метрики, логи, Log Analytics), Application Insights (requests, dependencies, traces, exceptions, application map, live metrics, sampling), **OpenTelemetry** (traces, metrics, logs; W3C Trace Context), **KQL** (`where`, `summarize`, `bin`, `join`, `percentiles`, `render`), alerts и action groups, autoscale.

**Готово, когда:** при включённом хаосе FakePay по одной трассе понятно, где и почему упал запрос; срабатывает алерт; после выключения хаоса система догоняет очередь сама.

**Вопросы с собеседований:**
- Как отследить запрос через несколько сервисов и очередей?
- Что такое OpenTelemetry и как он связан с Application Insights?
- Напиши KQL-запрос: p95 длительности запросов по операциям за последний час.
- Retry, circuit breaker, timeout, bulkhead — зачем каждый?
- Как вы тестируете event-driven систему?

---

## Урок 12. Бонус AI-200: векторный поиск, RAG, Python, AKS

**Бизнес-задача.** Ученики спрашивают на человеческом языке: «что есть для начинающих по бачате в четверг вечером?», «можно ли прийти без пары?». Нужен ассистент.

**Что строим:**

- Сервис **Assistant** на **Python** (FastAPI) в Container Apps, managed identity, OpenTelemetry.
- **Embeddings** активностей и FAQ (Azure OpenAI / Foundry): при `ActivityPublished` (Event Grid) пересчитываются.
- **Векторный поиск в Cosmos DB for NoSQL**: vector embedding policy, vector index, `VectorDistance` + фильтры по метаданным (стиль, день, уровень).
- **RAG**: найденные активности и куски FAQ → промпт → ответ.
- **PostgreSQL Flexible Server + pgvector**: та же задача для FAQ; HNSW vs IVFFlat индексы; сравнение с Cosmos.
- **Azure Managed Redis**: семантический кэш ответов (векторный индекс в Redis).
- **MCP-сервер** на Azure Functions: инструменты «найти занятие», «мои записи» — подключить к Claude.
- **AKS-лаба**: развернуть Payments в AKS по манифестам (Deployment, Service, ConfigMap, HPA), workload identity, посмотреть логи и события (`kubectl logs`, `describe`), удалить кластер.

**Темы Azure (AI-200):** векторные БД и embeddings, vector similarity search (Cosmos, pgvector, Redis), RAG с фильтрами по метаданным, настройка PostgreSQL (индексы, compute, connection pooling), Python SDK Azure, AKS по манифестам и диагностика.

**Готово, когда:** ассистент отвечает на 10 тестовых вопросов с правильными активностями; Claude через MCP находит занятие; AKS-кластер создан, проверен и удалён.

**Вопросы с собеседований:**
- Что такое embeddings и векторный поиск? Как выбрать метрику расстояния?
- Как реализовать RAG и зачем фильтры по метаданным?
- Cosmos DB vector search vs pgvector vs Redis — когда что?
- Container Apps vs AKS: что даёт AKS и чем за это платишь?

---

## Урок 13. Финал: портфолио и подготовка к интервью

**Что делаем:**

- README с архитектурной диаграммой, скриншотами, ссылками на трассы.
- **ADR** (Architecture Decision Records) по ключевым решениям: брокеры, outbox, сага, хостинг, партиционирование.
- **Шпаргалка «вопрос → мой ответ → где в коде»** по всем урокам.
- Mock-интервью с Claude по всем темам.
- Решение: какие ресурсы оставить работать (для демо), какие удалить: `scripts/infra-destroy.sh` для окружений, затем платформенный стек (`az stack sub delete`).

**Готово, когда:** проект можно показать за 10 минут на собеседовании, и на любой вопрос из уроков есть ответ «я это делал, вот так и вот почему».

---

## Урок 14. Миграция инфраструктуры на Terraform

**Бизнес-задача.** Школа работает, вся инфраструктура описана в Bicep и развёрнута. Компания решает стандартизироваться на Terraform (так бывает: новая платформенная команда, мультиоблачность). Задача — перевести **живую** инфраструктуру на Terraform без пересоздания ресурсов и без простоя.

**Что делаем:**

- **Хранилище state**: отдельная resource group `rg-studiopass-tfstate`, Storage Account без shared key access, versioning и soft delete, контейнер `tfstate`, роль Storage Blob Data Contributor. Создаём через Azure CLI (bootstrap-скрипт `scripts/bootstrap-tfstate.sh`): Terraform не может хранить state в хранилище, которое сам же создаёт.
- Структура `infra-tf/`: `providers.tf` с зафиксированными версиями (`azurerm`, при необходимости `azapi`), backend `azurerm` с `use_azuread_auth = true`, модули по образцу Bicep-модулей.
- **Импорт** существующих ресурсов через `import`-блоки (Terraform 1.5+), начиная с простых (resource group, Log Analytics, Key Vault) и заканчивая сложными (Function app Flex Consumption, Service Bus с подписками и фильтрами, RBAC-назначения). `terraform plan -generate-config-out` как черновик, затем ручная чистка.
- Цель импорта — **пустой план**: `terraform plan` показывает «No changes». Каждое расхождение разбираем: это drift, значение по умолчанию или ошибка в коде.
- Сравнение `terraform plan` и Bicep `what-if` на одном и том же изменении.
- Отдельный workflow: `terraform plan` в PR → `apply` после merge, вместо stack what-if / deploy.
- Bicep-модули остаются в истории git; в `main` остаётся один IaC.

**Темы:** Terraform state и remote backend, блокировка через blob lease, провайдеры `azurerm` и `azapi` (и что поменялось в `azurerm` 5.0: например, resource providers больше не регистрируются автоматически — проверить), `import`, drift, `lifecycle` (`prevent_destroy`, `ignore_changes`), `moved`-блоки, аутентификация провайдера (Azure CLI локально, OIDC в CI).

**Готово, когда:** `terraform plan` против продовой (dev) подписки показывает «No changes»; изменение одного параметра (например, TTL сообщений в очереди) проходит через Terraform и видно в портале; state лежит в Azure Storage, доступ — только через Entra ID.

**Вопросы с собеседований:**
- Что такое Terraform state, что в нём опасного и где его хранить в команде?
- Что будет, если два человека одновременно запустят `terraform apply`?
- Как перевести существующую инфраструктуру под Terraform без пересоздания ресурсов?
- Terraform или Bicep: чем отличается модель (state против ARM как источника истины) и когда что выбрать?
- Что делать, если ресурс изменили руками в портале (drift)?

---

## Эксперимент (после урока 13, отдельная ветка). Деплой через Aspire в Container Apps

**Идея.** Развернуть ту же систему вторым способом: `azd` (только в этом эксперименте) указывает на `AppHost`, генерирует Bicep по модели Aspire (`azd infra synth`) и выкатывает сервисы в Container Apps. Делаем в ветке `experiment/aspire-aca`, в `main` не сливаем.

**Зачем.** Сравнить на своём коде два подхода: явная инфраструктура на Bicep с разным хостингом под каждый сервис против «инфраструктуры из модели приложения». Что генерирует Aspire, что теряется (Flex Consumption, слоты App Service, ACI), сколько это стоит.

**Вопросы с собеседований:**
- Когда деплой через Aspire и `azd` оправдан, а когда нужен отдельный IaC?
- Чем отличается хостинг функций в Container Apps от Flex Consumption?
