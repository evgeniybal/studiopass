# StudioPass — инструкции для Claude Code

## Что это за проект

Учебный проект для глубокого изучения Azure (темы AZ-204 и AI-200) на реальном приложении: платформа танцевальной школы с записью на активности, оплатой, QR-билетами, медиатекой и входом по билетам. Главная цель — **подготовка к собеседованиям**: каждая технология должна применяться в реальном сценарии, и владелец проекта должен уметь объяснить каждое решение. Польза для реальной школы — вторична.

Владелец — senior .NET full-stack разработчик (C#, ASP.NET Core, React). Объяснять базовый C# не нужно. Объяснять Azure нужно подробно.

## Обязательно прочитать перед работой

- `docs/00-review.md` — ревью концепции и почему архитектура именно такая.
- `docs/01-architecture.md` — спецификация и архитектура (источник правды по сервисам, данным, сообщениям, безопасности).
- `docs/02-tutorial-plan.md` — план уроков. Работа идёт строго урок за уроком.
- `docs/03-prompts.md` — шаблоны промптов для генерации уроков и кода.
- `docs/lessons/` — сгенерированные HTML-уроки и `progress.md` (какой урок пройден).
- `docs/archive/` — устаревшие версии (концепция v1, HTML-сборка спецификации v2.0). Не источник правды.

## Стек и соглашения

- **.NET 10**, C# latest, nullable enabled, file-scoped namespaces.
- **Azure Functions**: isolated worker model, **Flex Consumption**. Никакого in-process.
- **.NET Aspire** для локальной оркестрации; эмуляторы: Azurite, Cosmos DB, Service Bus, Event Hubs, Redis, SQL Server.
- **Terraform + azd** для инфраструктуры (`infra.provider: terraform` в `azure.yaml`; поддержка Terraform в azd пока beta). Провайдер `azurerm` 4.x, `azapi` — только там, где `azurerm` ещё не поддерживает ресурс или свойство. Каждый новый ресурс — сначала объяснение, потом модуль в `infra/modules/<name>/`, подключение в `infra/main.tf`. Дорогие ресурсы — за переменными-флагами `enable_xxx` (`count`/`for_each`).
- **Terraform state** — remote backend `azurerm` в отдельной resource group `rg-studiopass-tfstate` (создаётся один раз в уроке 0, `azd down` её не трогает), доступ через Entra ID (`use_azuread_auth = true`), без access keys. State в git не коммитим.
- **Bicep** — только для сравнения: в уроке 1 один модуль дублируется на Bicep и компилируется в ARM JSON (`bicep build`), чтобы закрыть темы AZ-204. Основной IaC — Terraform.
- **Аутентификация к Azure — только Managed Identity / `DefaultAzureCredential`**. Никаких ключей и connection strings с секретами в коде, `appsettings*.json`, `local.settings.json` в git или в Terraform outputs (секретные значения — только `sensitive = true`, а лучше не выводить совсем).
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
4. **Деплой в конце каждого урока** (`terraform plan` → `azd up` / `azd deploy`) и проверка в Azure. Урок не закончен, пока не работает в облаке.
5. **Стоимость.** Перед созданием платного ресурса предупреди о примерной цене и напомни про уборку в конце урока.
6. **Ничего необратимого в dev.** Не включать purge protection в Key Vault, не делать lock immutability policy и других настроек, которые нельзя отменить или которые блокируют `azd down --purge` / `terraform destroy`. В провайдере `azurerm` для dev: `key_vault { purge_soft_delete_on_destroy = true }`. Если урок про такую настройку — объяснить и разобрать команду, но не выполнять.
7. **Проверяй актуальность.** Azure быстро меняется. Если не уверен в версии пакета, ограничении плана или имени роли RBAC — проверь в документации Microsoft Learn, а не по памяти.
8. **Язык.** Общение и документация уроков — на русском. Код, имена, комментарии в коде и коммиты — на английском.
9. **Коммиты**: небольшие, осмысленные; в конце урока — тег `lesson-NN`.

## Команды

```bash
dotnet build
dotnet test
dotnet run --project src/StudioPass.AppHost   # локально всё через Aspire
terraform -chdir=infra fmt -recursive && terraform -chdir=infra validate
azd provision --preview                       # terraform plan через azd
azd up                                        # provision (terraform apply) + deploy
azd deploy <service>                          # деплой одного сервиса
azd down --purge                              # удалить всё (terraform destroy), кроме state
```
