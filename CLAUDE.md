# StudioPass — инструкции для Claude Code

## Что это за проект

Учебный проект для глубокого изучения Azure (темы AZ-204 и AI-200) на реальном приложении: платформа танцевальной школы с записью на активности, оплатой, QR-билетами, медиатекой и входом по билетам. Главная цель — **подготовка к собеседованиям**: каждая технология должна применяться в реальном сценарии, и владелец проекта должен уметь объяснить каждое решение. Польза для реальной школы — вторична.

Владелец — senior .NET full-stack разработчик (C#, ASP.NET Core, React). Объяснять базовый C# не нужно. Объяснять Azure нужно подробно.

## Обязательно прочитать перед работой

- `docs/00-review.md` — ревью концепции и почему архитектура именно такая.
- `docs/01-architecture.md` — спецификация и архитектура (источник правды по сервисам, данным, сообщениям, безопасности).
- `docs/02-tutorial-plan.md` — план уроков. Работа идёт строго урок за уроком.
- `docs/03-prompts.md` — шаблоны промптов для генерации уроков и кода.
- `docs/glossary.md` — сокращения и термины. Новое сокращение в уроке → строка в глоссарии.
- `docs/adr/` — архитектурные решения (ADR). ADR-0001 — как доставляем инфраструктуру и код.
- `docs/lessons/` — сгенерированные HTML-уроки и `progress.md` (какой урок пройден).
- `Continuation.md` — где остановились и что делать дальше.
- `docs/archive/` — устаревшие версии (концепция v1, HTML-сборка спецификации v2.0). Не источник правды.

## Стек и соглашения

- **.NET 10**, C# latest, nullable enabled, file-scoped namespaces.
- **Azure Functions**: isolated worker model, **Flex Consumption**. Никакого in-process.
- **.NET Aspire** для локальной оркестрации. **Локально по умолчанию — настоящие dev-ресурсы в Azure** (всё видно в портале), аутентификация через `az login` + `DefaultAzureCredential`, роли разработчику выдаёт Bicep. Эмуляторы (Azurite, Cosmos DB, Service Bus, Event Hubs, Redis, SQL Server) — для интеграционных тестов и офлайн-работы.
- **Подход — максимально корпоративный** (ADR-0001), даже если для одного разработчика это избыточно. Дорогие корпоративные функции (private endpoints, Premium) — только за флагами и на время урока, бюджет ~30 €/мес.
- **Инфраструктура — Bicep, свои модули** в `infra/modules/` (Azure Verified Modules — только для сравнения). **azd не используем.**
  - **Platform** (`infra/platform/`, scope — подписка): resource groups окружений, Azure Policy, бюджет, удостоверения CI. Деплоит человек с правами Owner, редко: `az stack sub create`.
  - **Workload** (`infra/workload/`, scope — resource group): все ресурсы StudioPass. Деплоится как **deployment stack** (`az stack group create --action-on-unmanage deleteAll`); удалить окружение — `az stack group delete`. Параметры окружений — `infra/workload/env/<env>.bicepparam`.
  - Каждый новый ресурс — сначала портал руками, затем объяснение и модуль, подключение в `infra/workload/main.bicep`. Дорогие ресурсы — за флагами `enableXxx`.
  - `bicepconfig.json`: правила линтера — ошибки.
- **Окружения**: `dev` — постоянно, деплой после merge в `main`; `prod` — по запросу из pipeline с approval, deny settings в стеке (руками не менять), затем удаляется. Роли разработчику на данные — **только в dev**.
- **Именование по CAF**: `<тип>-<workload>-<env>-<регион>-<номер>`, регион `gwc` (`rg-studiopass-dev-gwc-01`, `app-studiopass-web-dev-gwc-01`). Короткий код `sp` для имён с ограничением длины (`kv-sp-dev-gwc-…`). Глобально уникальные имена — суффикс из `uniqueString(subscription().id, env)` вместо номера.
- **Теги** обязательны: `workload`, `environment`, `owner`, `costCenter`, `managedBy=bicep`, `repo`.
- **CI/CD — GitHub Actions + OIDC**: user-assigned managed identities с federated credentials (`id-studiopass-github-<env>`), права только на свою resource group (Contributor + RBAC Administrator с условием). PR: сборка, тесты, `bicep lint`, stack what-if комментарием. После merge: dev. Prod: `workflow_dispatch` + environment с approval. Ветка `main` защищена, изменения только через PR.
- **Локально — те же команды, что в CI**, в `scripts/` (параметр — окружение). Деплой приложений: zip (`az webapp deploy`, `az functionapp deploy`), позже образы в ACR. Собираем один раз, артефакт переиспользуем.
- **Аутентификация к Azure — только Managed Identity / `DefaultAzureCredential`**. Никаких ключей и connection strings с секретами в коде, `appsettings*.json`, `local.settings.json` в git или в выходах Bicep (они видны в истории деплоя). Репозиторий **публичный**: в git ничего, что нельзя показать (ID подписки и tenant — в секретах GitHub ради маскирования в публичных логах, не в коде).
- **Сообщения**: CloudEvents 1.0, версия в `type` (`studiopass.booking.confirmed.v1`), `id` = `MessageId`, `traceparent` в каждом сообщении. Схемы в `contracts/`. В Service Bus — binary content mode: атрибуты в application properties `cloudEvents_*`, фильтры подписок по `cloudEvents_type`.
- **Публикация событий — только через outbox или change feed.** Никакого dual write («записал в БД, потом отправил»). Кто как публикует — `docs/01-architecture.md`, раздел 2.6.
- **Cosmos DB**: один free-tier аккаунт, shared throughput 1000 RU/s на database `studiopass`; у контейнеров своего throughput нет.
- **Телеметрия**: OpenTelemetry (Azure Monitor Distro) через `ServiceDefaults`.
- **Resilience**: `Microsoft.Extensions.Http.Resilience`.
- **Фронтенд**: React + TypeScript + Vite в `src/StudioPass.Web/ClientApp`. UI простой и аккуратный, не тратить на него много времени.
- **Тесты**: xUnit; интеграционные — против эмуляторов через Aspire testing или Testcontainers.
- Доменная сущность называется **`Activity`** (не `Event`), чтобы не путать с Event Grid / Event Hubs.

## Правила работы

1. **Один урок за раз.** Не забегать вперёд и не добавлять технологии из будущих уроков.
2. **Сначала объясни, потом пиши код.** Перед каждым новым ресурсом Azure коротко скажи: что это, зачем он здесь, какие альтернативы и почему выбран он.
3. **Отмечай учебную избыточность.** Если решение сложнее, чем нужно в проде, — напиши комментарий `// LEARNING:` с объяснением, как сделали бы в реальном проекте.
4. **Деплой в конце каждого урока** — через pipeline (PR → what-if → merge → dev) и проверка в Azure. Урок не закончен, пока не работает в облаке.
5. **Стоимость.** Перед созданием платного ресурса предупреди о примерной цене и напомни про уборку в конце урока.
6. **Ничего необратимого в dev.** Не включать purge protection в Key Vault, не делать lock immutability policy и других настроек, которые нельзя отменить или которые блокируют удаление окружения (`scripts/infra-destroy.sh`: удаление стека + purge Key Vault). Если урок про такую настройку — объяснить и разобрать команду, но не выполнять.
7. **Проверяй актуальность.** Azure быстро меняется. Если не уверен в версии пакета, ограничении плана или имени роли RBAC — проверь в документации Microsoft Learn, а не по памяти.
8. **Язык.** Общение и документация уроков — на русском. Код, имена, комментарии в коде и коммиты — на английском.
9. **Коммиты**: небольшие, осмысленные; в конце урока — тег `lesson-NN`.

## Команды

```bash
dotnet build
dotnet test
dotnet run --project src/StudioPass.AppHost   # локально всё через Aspire
az bicep lint --file infra/workload/main.bicep

# scripts/ are created in lesson 1
scripts/platform-deploy.sh                    # platform layer (Owner, rarely): RGs, policy, budget, CI identities
scripts/infra-whatif.sh dev                   # what-if for the workload stack
scripts/infra-deploy.sh dev                   # deploy/update the workload stack
scripts/app-deploy.sh web dev                 # build once + zip deploy one service
scripts/infra-destroy.sh dev                  # delete the stack (resources) + purge Key Vault; RG stays
```
