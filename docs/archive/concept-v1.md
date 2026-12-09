> **Архив.** Исходная концепция v1. Её заменили документы `docs/00–03`; файл оставлен для истории.

# StudioPass — концепция учебного проекта по Azure

*Черновик v1 · 7 декабря 2026 · сначала концепция, документация к проекту потом*

---

## 1. Зачем всё это

**Главная цель — собеседования.** Проект нужен, чтобы уверенно и по опыту отвечать на типовые вопросы по Azure для бэкенд-разработчика: Functions (триггеры, input/output bindings, hosting plans), Blob Storage (типы блобов, тиры, SAS, lifecycle), Cosmos DB, обмен сообщениями, безопасность, мониторинг, контейнеры. Плюс уметь рассказать про архитектуру: микросервисы, event-driven, outbox/inbox, saga.

**Вторичная цель — польза.** Хорошо, если приложение можно отдать друзьям (танцевальной школе) или запустить «для своих». Но если польза мешает покрытию тем, выигрывает покрытие.

**Критерии успеха:**

1. Каждая тема из списка приоритетов (раздел 2) встречается в проекте **в реальном сценарии**, а не в отдельной лабе.
2. Для каждой темы есть готовый рассказ: «у меня была задача X, я выбрал Y, потому что Z, вот грабли».
3. Всё задеплоено в Azure через IaC, есть CI/CD, трассировка и KQL-запросы.
4. Проект можно остановить после любого этапа, и он остаётся рабочим и полезным.

**Контекст рынка.** Экзамен AZ-204 закрыли 31 июля 2026, его заменил AI-200 (Azure AI Cloud Developer Associate). В AI-200 осталось ядро AZ-204 (Functions, Service Bus, Event Grid, Cosmos DB, Key Vault, App Configuration, контейнеры), но добавились Container Apps с KEDA, AKS, векторный поиск (Cosmos DB, PostgreSQL с pgvector, Redis), OpenTelemetry и KQL. На собеседованиях пока спрашивают классику AZ-204, поэтому база — она, а темы AI-200 идут отдельным треком.

---

## 2. Приоритеты обучения

### P1 — спрашивают почти всегда (ядро, обязательно)

| Тема | Что нужно уметь рассказать и показать |
|---|---|
| **Azure Functions** | Все основные триггеры; input/output bindings, несколько outputs из одной функции; isolated worker; планы (Consumption, Flex Consumption, Premium, Dedicated, Container Apps) и их отличия; масштабирование, cold start; `host.json`; retry, poison-сообщения; идемпотентность |
| **Durable Functions** | Orchestrator / activity / entity; паттерны: chaining, fan-out/fan-in, async HTTP API, monitor, human interaction; детерминизм оркестратора; таймеры |
| **Blob Storage** | Типы аккаунтов и избыточность (LRS/ZRS/GRS/RA-GRS…); типы блобов (block, append, page); тиры (Hot/Cool/Cold/Archive) и rehydration; lifecycle policies; metadata vs properties vs index tags; SAS (account, service, user delegation) и stored access policy; leases; snapshots, versioning, soft delete; immutable storage; change feed; static website |
| **Cosmos DB** | Partition key и RU; 5 уровней консистентности; indexing policy; change feed (Functions trigger и change feed processor); TTL; ETag и оптимистичная конкурентность; transactional batch; patch |
| **Обмен сообщениями** | Service Bus (очереди, топики, фильтры подписок, sessions, DLQ, scheduled messages, duplicate detection, peek-lock); Storage Queues; Event Grid (system/custom topics, фильтры, retry, dead-letter, CloudEvents); Event Hubs (partitions, consumer groups, checkpointing, Capture). **И главное — когда что выбирать** |
| **App Service** | Планы, deployment slots и swap, autoscale, app settings и Key Vault references, логирование, Easy Auth |
| **Безопасность** | Managed Identity (system/user-assigned); Entra ID (app registration, scopes, app roles, MSAL, OBO); Microsoft Graph; Key Vault (ротация секретов); App Configuration (feature flags, refresh) |

### P2 — часто спрашивают на senior-уровне

| Тема | Что нужно |
|---|---|
| **Архитектурные паттерны** | Outbox, inbox (idempotent consumer), saga (хореография vs оркестрация, компенсации), CQRS / materialized view, claim check, async request-reply, competing consumers, load leveling, leader election |
| **Микросервисы** | Границы контекстов, database-per-service, контракты сообщений, версионирование, eventual consistency |
| **Контейнеры** | ACR и ACR Tasks; Container Apps (revisions, traffic split, KEDA-скейлинг по очереди); ACI для разовых задач; контейнер в App Service |
| **API Management** | Политики (validate-jwt, rate-limit, rewrite, mock, set-header), products/subscriptions, версии и ревизии |
| **Наблюдаемость** | Application Insights, OpenTelemetry и сквозная трассировка через очереди, KQL, availability tests, алерты |

### P3 — тренды и AI-200 (бонусный трек)

Векторный поиск (Cosmos DB, PostgreSQL + pgvector, Redis), RAG, Azure OpenAI / Foundry, Azure Managed Redis (кэш и инвалидация), AKS по манифестам, SignalR / Web PubSub, MCP-сервер на Functions.

---

## 3. Итерация 1 — широкий поиск идей

Требования к домену, чтобы темы появлялись естественно, а не притягивались:

- **Файлы разного рода и «возраста»** → блобы, тиры, lifecycle, archive.
- **Многошаговый процесс с деньгами или резервом** → saga и компенсации.
- **Поток мелких событий** → Event Hubs.
- **Время и расписание** → Timer, scheduled messages, durable timers.
- **Ручное подтверждение человеком** → Durable human interaction.
- **Несколько независимых контекстов** → микросервисы.
- **Поиск по смыслу** → векторы, AI.
- **Реальные пользователи** → польза.

Кандидаты (оценка 1–5):

| # | Идея | Functions | Blob | Saga / messaging | Event Hubs | AI | Польза | Простота домена |
|---|---|---|---|---|---|---|---|---|
| A | **Платформа танцевальной школы**: записи, оплата, билеты, фото и видео занятий | 5 | 5 | 5 | 3 | 4 | **5** | 3 |
| B | Продажа билетов на концерты | 5 | 3 | 5 | 4 | 3 | 2 | 3 |
| C | Домашняя телеметрия с ESP32 (датчики, теплица) | 4 | 3 | 2 | **5** | 3 | 4 | 4 |
| D | Расходы и чеки с согласованием | 4 | 3 | 3 | 1 | 4 | 3 | 4 |
| E | Семейный фото- и видеоархив | 4 | **5** | 2 | 1 | 4 | 4 | 4 |
| F | Заказ еды / интернет-магазин (как eShop) | 5 | 2 | 5 | 2 | 3 | 1 | 3 |

**Вывод итерации 1:** A — лидер. B и F дают сагу, но бесполезны и одинаковы с каждым курсом (на собеседовании «ещё один магазин» никого не впечатлит). C идеален для Event Hubs, E — для блобов, D — для human interaction, но каждый слаб в остальном.

---

## 4. Итерация 2 — стресс-тест трёх лидеров

**Вопрос:** может ли один домен вобрать сильные стороны C, D и E?

| Проверка | A: школа танцев | B: концерты | E: фотоархив |
|---|---|---|---|
| Есть ли **деньги и компенсации** для саги? | Да: бронь → оплата → билет; таймаут оплаты → снять бронь; возврат | Да | Нет |
| Есть ли **стареющие файлы** для тиров и Archive? | Да, если добавить **медиатеку**: видео разборов связок и фото с вечеринок. Свежие — Hot, через месяц — Cool, старые записи — Archive с восстановлением по запросу | Слабо (афиши) | Да, идеально |
| Есть ли **поток событий** для Event Hubs? | Средне: сканы билетов на входе (сканер — **Cardputer/ESP32**!) + кликстрим сайта + генератор нагрузки | Да | Нет |
| Есть ли **ручное согласование**? | Да: возврат денег одобряет админ; преподаватель подтверждает часы за месяц | Возврат | Нет |
| Есть ли **поиск по смыслу**? | Да: «найди бачату для начинающих во вторник вечером», FAQ школы через RAG | Слабо | Да (поиск по фото) |
| **Польза**? | Друзья реально ведут школу; задел для портала школ | Нет | Для семьи |

**Вывод итерации 2:** A с медиатекой и устройством на входе закрывает почти всё. Слабое место — объём для Event Hubs; честно закрываем генератором нагрузки (это нормальная практика и хорошая тема для разговора).

---

## 5. Итерация 3 — выбранная концепция

### StudioPass — платформа танцевальной школы

**Что делает:**

- Публичная афиша: мастер-классы, уроки, вечеринки, фильтры по стилю и уровню.
- Запись с оплатой (оплата фейковая, через «платёжный провайдер»-заглушку с webhook) и билет с QR-кодом.
- Вход по билету: сканер на Cardputer/ESP32 или в браузере телефона.
- Медиатека: видео разборов и фото вечеринок, загрузка большими файлами, альбомы со ссылкой для друзей, автоархивация.
- Уведомления в Telegram (тебе привычно и бесплатно).
- AI-ассистент: поиск занятий по смыслу и ответы по правилам школы; доступен в Telegram и как MCP-сервер для Claude.
- Админка: активности, возвраты, отчёты, посещаемость.

Доменная сущность называется **`Activity`** (а не `Event`), чтобы не путаться с Event Grid / Event Hubs.

### Сервисы (bounded contexts)

Хостинг **намеренно разный**, чтобы потрогать все варианты.

| Сервис | Ответственность | Хостинг | Хранилище |
|---|---|---|---|
| **Web / BFF** | React SPA + API для фронта, вход пользователей | **App Service** (slots, autoscale, Easy Auth или MSAL) | — |
| **Catalog** | Активности, расписание, векторный поиск | **Functions (Flex)** HTTP | **Cosmos DB** + vector index |
| **Booking** | Брони, места, outbox, saga | **Functions (Flex)** + **Durable** | **Cosmos DB** (бронь и outbox в одной партиции) |
| **Payments** | Платежи, webhook провайдера, возвраты | **Container Apps** (KEDA по очереди, revisions) | **Azure SQL** (outbox-таблица, SQL trigger) |
| **Ticketing & Door** | QR-билеты, чек-ин, посещаемость, live-счётчик | **Functions** | **Blob**, **Event Hubs**, **SignalR** |
| **Media** | Загрузка, превью, альбомы, тиры, архив | **Functions** + **Durable** | **Blob** (все фичи) + Cosmos (метаданные) |
| **Notifications** | Telegram и email | **Functions** | **Storage Queue** + **Table** (inbox) |
| **Assistant (P3)** | Поиск по смыслу, RAG по FAQ, MCP | **Container Apps** или Functions | **PostgreSQL + pgvector**, Azure OpenAI, Redis |
| **Reports** | Месячные выгрузки | **ACI** (разовый контейнер), образ собран **ACR Tasks** | Blob |

Общая шина: **Service Bus** (команды — очереди, доменные события — топик), **Event Grid** (реакции и системные события), **Event Hubs** (телеметрия). Перед всем — **API Management**. Секреты — **Key Vault**, конфиг — **App Configuration**, всё — через **Managed Identity**. Трассировка — **OpenTelemetry → Application Insights**.

---

## 6. Покрытие тем: где что живёт

### 6.1 Azure Functions — триггеры

| Триггер | Сценарий в проекте |
|---|---|
| **HTTP** | API каталога; webhook платёжного провайдера; чек-ин со сканера; SignalR negotiate |
| **Timer** | Напоминания за день; ночной отчёт; страховочный «подметальщик» outbox |
| **Blob** (через Event Grid) | Новое фото или видео → превью. Отдельно разобрать классический polling-триггер и почему на Flex только Event Grid-вариант |
| **Queue Storage** | Отправка уведомлений в Telegram; poison-очередь |
| **Service Bus** | Команды саги (ReserveSeat, ChargePayment), подписки топика, **sessions** по activityId, обработчик **DLQ** |
| **Event Grid** | Кастомные события (ActivityPublished → пересчитать embeddings); системные: **Key Vault SecretNearExpiry → функция ротации** |
| **Event Hubs** | Поток сканов и кликстрима → агрегаты посещаемости |
| **Cosmos DB** (change feed) | Outbox-диспетчер; проекции read-моделей; обновление векторов |
| **Azure SQL** | Outbox сервиса Payments через change tracking |
| **Durable** (orchestration / activity / entity) | Сага бронирования; обработка альбома (fan-out/fan-in); восстановление из Archive (monitor); одобрение возврата (human interaction); счётчик мест как entity (сравнить с ETag) |
| **MCP tool trigger** (P3) | Инструменты «найди занятие», «мои брони» для Claude |

### 6.2 Azure Functions — bindings

| Binding | Input | Output | Где |
|---|---|---|---|
| Blob | Шаблон билета | QR-билет, превью | Ticketing, Media |
| Cosmos DB | Активность по id и partition key, SQL-запрос | Проекции, read-модели | Catalog, Booking |
| Table Storage | Проверка inbox | Запись inbox | Notifications |
| Queue Storage | — | Уведомление | Многие |
| Service Bus | — | Команды и события, **несколько outputs из одной функции** | Booking, Payments |
| Event Grid | — | Кастомные события | Catalog, Media |
| Event Hubs | — | Скан с двери | Door |
| SignalR | Connection info | Live-счётчик мест | Ticketing |
| Azure SQL | Платёж | Запись (сравнить с EF Core) | Payments |

### 6.3 Blob Storage

| Фича | Сценарий |
|---|---|
| **Block blob** + загрузка блоками (Put Block / Put Block List) прямо из браузера | Видео разборов по 500 МБ+ |
| **Append blob** | Аудит-лог за день; сырой лог сканов |
| **Page blob** | Честно: естественного места нет (это диски VM). Маленькая демонстрация через SDK + теория |
| **Тиры Hot / Cool / Cold / Archive** | Новые медиа — Hot; через 30 дней — Cool; через 90 — Cold; записи старше 180 дней — Archive |
| **Rehydration** (Standard / High priority) | «Хочу посмотреть старый разбор» → Durable monitor ждёт восстановления → уведомление |
| **Lifecycle policy** | Правила по префиксу и по index tags; удаление старых билетов |
| **Metadata, properties, index tags** | Поиск всех файлов активности по тегу `activityId` |
| **User delegation SAS** | Загрузка из браузера напрямую в Blob |
| **Service SAS + stored access policy** | Ссылка на альбом для друзей, которую можно **отозвать** |
| **Account SAS** | Только для теста и разговора, почему так в проде не делают |
| **Lease** | Блокировка-лидер для ночного отчёта (только один экземпляр работает) |
| **Versioning, snapshots, soft delete** | Админ заменил афишу → откат на прошлую версию; восстановление удалённого фото |
| **Immutable storage (WORM)** | Квитанции об оплате нельзя изменить и удалить N лет |
| **Blob change feed vs Event Grid** | Сравнить на одном сценарии |
| **Object replication** | Асинхронная копия опубликованных афиш и фото во второй аккаунт / регион |
| **Front Door / CDN** | Раздача превью и афиш с кэшированием |
| **Static website** | Альтернативный хостинг SPA; сравнить с App Service |
| **Избыточность** | dev на LRS; в доке — когда ZRS, GRS, RA-GZRS |

### 6.4 Cosmos DB

Partition key `/activityId` (бронь и активность в одной партиции → transactional batch); read-модель «мои брони» с ключом `/userId` через change feed; разные уровни консистентности (Session по умолчанию, Strong для сравнения); своя indexing policy и замер RU; TTL для outbox и прошедших активностей; ETag и patch с условием, чтобы не продать лишнее место; change feed processor на SDK **и** через Functions trigger — сравнить; векторный индекс (P3).

### 6.5 Обмен сообщениями — «когда что»

| Сервис | Роль в проекте | Почему он |
|---|---|---|
| **Service Bus queue** | Команды саги | Надёжность, транзакции, DLQ, sessions, порядок |
| **Service Bus topic** | Доменные события (BookingConfirmed…) | Несколько подписчиков с SQL- и correlation-фильтрами |
| **Storage Queue** | Уведомления | Дёшево и просто, порядок не важен |
| **Event Grid** | Реакции на факты: файл загружен, активность опубликована, секрет истекает | Push, фильтры, fan-out, системные события Azure |
| **Event Hubs** | Сканы и кликстрим | Поток, partitions, replay, Capture в Blob |

Отдельно потрогать: scheduled messages (таймаут оплаты), duplicate detection, auto-forward, транзакцию «получить + отправить» в Service Bus, retry и dead-letter у Event Grid, CloudEvents-схему.

### 6.6 Контейнеры, App Service, безопасность, API Management, наблюдаемость

- **App Service:** slots staging → prod со swap и sticky settings; autoscale; Key Vault references; Easy Auth vs MSAL; логи.
- **Контейнеры:** ACR + **ACR Tasks** (сборка в облаке); Container Apps с **revisions и traffic split** (новая версия Payments на 20%), **KEDA** по длине очереди; ACI для отчёта; P3 — AKS по манифестам (развернуть и удалить).
- **Безопасность:** Managed Identity везде; Entra ID с app roles (`Studio.Admin`, `Studio.Door`, `Teacher`); MSAL в SPA; **OBO** из BFF в Catalog; Graph (профиль, фото); Key Vault с **ротацией** через Event Grid; App Configuration с **feature flags** (например, «новая страница записи»).
- **APIM:** validate-jwt, rate-limit-by-key, rewrite-uri, mock-response для ещё не готового API, версии `v1`/`v2`, product «партнёры» с ключом подписки.
- **Наблюдаемость:** OpenTelemetry во всех сервисах; **одна трасса от клика «Записаться» через Service Bus, функции и контейнер до Telegram**; KQL-запросы; availability test; алерт на сообщения в DLQ.

---

## 7. Архитектурные паттерны

| Паттерн | Где и как | Что рассказать на собеседовании |
|---|---|---|
| **Outbox — вариант 1** | Booking: бронь и outbox-документ пишутся одним transactional batch в Cosmos → change feed → публикация в Service Bus | Azure-нативный outbox без поллинга |
| **Outbox — вариант 2** | Payments: платёж и outbox-строка в одной SQL-транзакции → **SQL trigger** → Service Bus | Классика с реляционной БД |
| **Outbox — вариант 3** | Service Bus transaction: получить сообщение и отправить следующее атомарно | Когда хватает брокера |
| **Inbox** | Notifications: Table Storage с ключом MessageId; Payments: уникальный индекс в SQL; сравнить с duplicate detection в Service Bus | Брокер даёт at-least-once, дедупликация — на потребителе |
| **Saga: хореография** | Booking → SeatReserved → Payments → PaymentSucceeded/Failed → Ticketing или компенсация | Плюсы и минусы, сложно отлаживать |
| **Saga: оркестрация** | Тот же процесс на **Durable Functions**: таймер оплаты 15 минут, компенсации, ручной возврат | Сравнить с хореографией **на одном и том же процессе** — сильная история |
| **CQRS / materialized view** | Каталог для чтения и «мои брони» через change feed | Eventual consistency |
| **Claim check** | Видео в Blob, по шине идёт только ссылка | Лимиты размера сообщений |
| **Async request-reply** | Запись → `202 Accepted` + статус; Durable HTTP API | Длинные операции |
| **Competing consumers, load leveling** | Очередь бронирования в «час Х», когда открылась запись на популярную вечеринку | Пики нагрузки |
| **Leader election** | Blob lease для ночного отчёта | Singleton без отдельного сервиса |
| **Resilience** | Retry-политики Functions, Polly / .NET resilience в HTTP-вызовах, circuit breaker к «платёжному провайдеру», который иногда специально падает | Fault injection |

---

## 8. Ключевые сквозные сценарии

1. **Запись на вечеринку (сага).** SPA → APIM → BFF → команда в Service Bus (session = activityId) → Booking резервирует место (ETag/batch + outbox) → событие → Payments создаёт платёж → пользователь «платит» → webhook провайдера → inbox → outbox → PaymentSucceeded → Ticketing рисует QR в Blob → Notifications в Telegram. Таймаут или отказ → компенсация: снять бронь. Live-счётчик мест через SignalR.
2. **Загрузка видео разбора.** Браузер получает user delegation SAS → грузит блоками в Blob → Event Grid → Durable: превью, длительность, метаданные, теги → событие «медиа готово». Через 180 дней lifecycle переводит в Archive.
3. **«Хочу старое видео».** Запрос → rehydration → Durable monitor проверяет статус → Telegram «готово, ссылка действует 24 часа».
4. **Вход на вечеринку.** Cardputer сканирует QR → HTTP-функция проверяет билет (вариант: устройство шлёт по MQTT в Event Grid namespace) → Event Hubs → агрегаты посещаемости → дашборд; Capture складывает сырые данные в Blob.
5. **Ротация секрета.** Key Vault → SecretNearExpiry → Event Grid → функция генерирует новый ключ «провайдера» → приложения подхватывают без рестарта.
6. **Ассистент (P3).** «Что есть для начинающих по бачате в четверг?» → embeddings → векторный поиск в Cosmos → ответ в Telegram или через MCP в Claude.

---

## 9. Честные компромиссы

- **Page blobs** — только демо и теория, естественного сценария нет.
- **Event Hubs** — реальный поток маленький, объём даёт генератор нагрузки.
- **AKS** — избыточен для проекта; делаем короткую лабу и удаляем (дорого держать).
- **Оплата фейковая.** Можно позже подключить тестовый режим Stripe — это не тема Azure.
- **Две реализации саги и три outbox** — избыточно для продакшена, но это и есть цель: сравнение.
- **Объём.** Это месяцы по вечерам. Поэтому — треки с точками остановки (ниже).

---

## 10. Треки и точки остановки

| Трек | Что входит | После него уже есть |
|---|---|---|
| **0. Фундамент** | Репозиторий, Bicep + `azd`, GitHub Actions с OIDC, App Insights, Managed Identity, локальные эмуляторы | Каркас и деплой |
| **1. Ядро P1** | Catalog (Cosmos), BFF на App Service, Media (Blob почти всё), уведомления (Storage Queue), Timer, Blob/Event Grid-триггеры | **Полезное приложение для школы** и ответы на ~60% вопросов |
| **2. Сообщения и саги** | Service Bus (всё), Booking + Payments, outbox ×3, inbox, хореография, затем Durable-оркестрация, SignalR | Ответы на вопросы про event-driven и микросервисы |
| **3. Безопасность и шлюз** | Entra ID, роли, OBO, Graph, Key Vault + ротация, App Configuration, APIM | Senior-уровень по безопасности |
| **4. Контейнеры и поток** | ACR Tasks, Container Apps + KEDA + revisions, ACI, Event Hubs + Capture, Cardputer-сканер | Полная картина compute |
| **5. Наблюдаемость** | Сквозная трассировка, KQL, алерты, availability, fault injection | Истории про отладку в проде |
| **6. AI-200 бонус** | Векторы в Cosmos, PostgreSQL + pgvector, RAG, Redis, MCP, AKS-лаба | Актуальные темы 2026 |

Можно остановиться после трека 1 — уже есть польза для друзей. После трека 2 — уже сильная история для собеседований.

---

## 11. Бюджет и риски

- Одно окружение `dev`, budget alert с первого дня.
- Бесплатное или почти бесплатное: Functions Flex, Cosmos DB free tier, App Configuration Free, Event Grid (первые операции), APIM Consumption, Container Apps (бесплатный объём), Storage.
- Платное постоянно: Service Bus **Standard** (нужен для топиков), App Service B1. Платное, но включаем только на время лабы: Event Hubs, S1 для slots, Redis, PostgreSQL, AKS, Azure OpenAI.
- Перед использованием проверять в Pricing Calculator и документации — цены и лимиты меняются.

---

## 12. Решения, которые нужно принять тебе

1. **Домен:** школа танцев с медиатекой (рекомендую) или другой вариант из итерации 1?
2. **Фронт:** React (твой стек) или минимальный Razor/Blazor, чтобы не тратить время на UI?
3. **Payments на Azure SQL** (даёт SQL trigger) — ок? PostgreSQL тогда только в треке AI.
4. **Брокер «руками» или библиотека** (например, свои обёртки над Azure SDK vs фреймворк для саг)? Для учёбы рекомендую руками — так лучше видно механику.
5. **Делать ли сканер на Cardputer** — весело и демонстративно, но опционально.
6. **Отдавать ли школе по-настоящему** после трека 1 — тогда нужен прод-контур и чуть больше внимания к UX.

---

## 13. Вопросы с собеседований → где ответ в проекте

| Вопрос | Где в проекте |
|---|---|
| Какие триггеры и bindings есть у Functions, чем input отличается от output? | Раздел 6.1–6.2, почти каждый сервис |
| Consumption vs Flex vs Premium vs Dedicated? | Functions на Flex, BFF на App Service, Payments в Container Apps — сравнение на живом |
| Как гарантировать обработку ровно один раз? | Никак; at-least-once + inbox + идемпотентность |
| Как атомарно сохранить данные и отправить сообщение? | Outbox ×3 |
| Saga: оркестрация или хореография? | Одна и та же сага сделана обоими способами |
| Service Bus vs Event Grid vs Event Hubs vs Storage Queue? | Раздел 6.5 |
| Типы блобов, тиры, rehydration, lifecycle? | Media |
| Виды SAS, как отозвать ссылку? | Upload и альбомы для друзей |
| Как не продать лишнее место? | Sessions + ETag/batch + сравнение с durable entity |
| Partition key и консистентность в Cosmos? | Booking и read-модели |
| Как хранить секреты и ротировать их? | Key Vault + Event Grid + Managed Identity |
| Как отследить запрос через очереди? | OpenTelemetry, одна трасса через все сервисы |
| Deployment slots, swap, sticky settings? | BFF |
| Как масштабировать воркер по очереди? | KEDA в Container Apps |

---

*Следующий шаг: обсудить раздел 12, потом развернуть выбранный вариант в документацию проекта (архитектура, данные, API, функции, инфраструктура, roadmap, `CLAUDE.md` для Claude Code).*
