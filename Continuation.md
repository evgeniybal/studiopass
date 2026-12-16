# StudioPass — где мы остановились

Обновлено: 2026-12-16.

## Как продолжить

Открой Claude Code в репозитории и напиши:

> Прочитай Continuation.md и продолжим урок 1 с шага A2.

## Где мы сейчас

- **Урок 0 — готов** (тег `lesson-00`): регион `germanywestcentral`, 21 resource provider зарегистрирован, бюджет `budget-studiopass` 30 €/мес с 4 оповещениями (создан через `az rest`, в уроке 1 станет кодом).
- **Урок 1 — в процессе**: [docs/lessons/lesson-01.html](docs/lessons/lesson-01.html). Урок в двух частях: **A** — платформа и pipeline, **B** — первый сервис.
  - ✅ **A1** — каркас решения: `StudioPass.slnx`, Aspire 17 AppHost (`AddDotnetProject`), ServiceDefaults, Web, `Directory.Build.props`, `.gitignore`.
  - ⏭️ **A2 — следующий**: в портале руками создать Log Analytics + Application Insights, посмотреть настройки и Export template, удалить. Бесплатно.
  - Дальше: **A3** — платформенный стек (`infra/platform/main.bicep`, `az stack sub create`): группы `rg-studiopass-{dev,prod,platform}-gwc-01`, бюджет как код; старую ручную `rg-studiopass-dev` удалить.

## Принятые решения

- **Цель — понять сам Azure** и уметь рассказать о нём на собеседовании. Каждый ресурс: сначала портал руками, потом Bicep, потом код.
- **Подход — максимально корпоративный** — [ADR-0001](docs/adr/0001-infrastructure-delivery.md):
  - **платформа** (подписка: группы, Azure Policy, бюджет, удостоверения CI; деплоишь ты как Owner) и **workload** (deployment stack в группе окружения; деплоит GitHub Actions);
  - **deployment stacks**: `scripts/infra-deploy.sh <env>` создаёт окружение, `scripts/infra-destroy.sh <env>` удаляет его целиком;
  - окружения: **dev** постоянно, **prod** по запросу с approval и deny settings, затем удаляется; роли на данные у людей — только в dev;
  - **CAF-имена** (`<тип>-studiopass-<env>-gwc-01`) и обязательные теги, их проверяет Azure Policy;
  - **CI/CD**: GitHub Actions + OIDC, три managed identity (`plan`, `dev`, `prod`), права только на свою группу, RBAC Administrator с условием;
  - **azd не используем**; свои Bicep-модули (AVM — для сравнения).
- **Репозиторий публичный** (нужно для environments и защиты веток на бесплатном GitHub). История переписана на noreply-адрес. В git — ничего, что нельзя показать; ID подписки и tenant — только в переменных GitHub.
- **Локально** код работает с настоящими dev-ресурсами в Azure (`az login` + `DefaultAzureCredential`). Эмуляторы — для автотестов и офлайна.
- **Aspire** — только для локального запуска.
- **Terraform** — урок 14 по желанию, самый низкий приоритет.
- **Маленькие шаги**: шаг → объяснение → проверка → «дальше».
- **Telegram-бот** — в начале урока 5.

## Что держать в голове

- **MFA**: изменения через ARM требуют входа с MFA. При `AADSTS50076` — повторить `az login` с параметрами из сообщения; после входа при «No subscription found» — `az account set --subscription "Azure subscription 1"`.
- **После шага A7** (ruleset на `main`) прямой push в `main` запрещён: только ветка → pull request → зелёный CI → merge.
- **Политика «Allowed locations» (шаг A4)** заблокирует новые ресурсы вне `germanywestcentral` во всей подписке, в том числе рядом с `rg-eventgrid-demo` (`westus3`). Решить в A4: добавить регион, exemption или оставить.
- **Contributor не умеет deny settings** → удостоверению CI для prod нужна ещё роль Azure Deployment Stack Owner.
- **Aspire 17**: проект регистрируется через `AddDotnetProject(...)`, не `AddProject<Projects.X>`.
- **Node.js** v25 (не LTS) — поставить LTS до появления фронтенда.

## Открытые вопросы (решим по ходу урока 1)

- Точная команда what-if для стеков в текущей версии Azure CLI.
- Минимальные права plan-identity для stack what-if.
- Лимит бесплатных App Configuration на подписку (1 или 3): если prod не создастся — Developer tier.
- `az webapp deploy` при отключённой basic-аутентификации — проверить, что идёт по токену Entra ID.
- Пометки «(проверить)» в уроке: интервал обновления Key Vault references, версии API в Bicep.

## Стоимость сейчас

0 €. Первый платный ресурс — App Service Plan B1 (≈ 12–14 €/мес) в шаге B3. Prod на время проверки удваивает расходы.

## Вне StudioPass в подписке

- `rg-eventgrid-demo` (westus3): Function App на Consumption (Y1), Event Grid topic, App Insights — отдельный эксперимент, почти бесплатно.
- `DefaultResourceGroup-USW3`: Log Analytics, созданный Azure автоматически для того App Insights.
