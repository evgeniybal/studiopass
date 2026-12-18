# StudioPass — где мы остановились

Обновлено: 2026-12-17.

## Как продолжить

Открой Claude Code в репозитории и напиши:

> Прочитай Continuation.md и продолжим урок 1 с части B, шаг B1.

## Где мы сейчас

- **Урок 0 — готов** (тег `lesson-00`): регион `germanywestcentral`, 21 resource provider зарегистрирован, бюджет `budget-studiopass` 30 €/мес с 4 оповещениями (создан через `az rest`, в уроке 1 станет кодом).
- **Урок 1 — в процессе**: [docs/lessons/lesson-01.html](docs/lessons/lesson-01.html). Урок в двух частях: **A** — платформа и pipeline, **B** — первый сервис.
  - ✅ **A1** — каркас решения: `StudioPass.slnx`, Aspire 17 AppHost (`AddDotnetProject`), ServiceDefaults, Web, `Directory.Build.props`, `.gitignore`.
  - ✅ **A2** — Log Analytics + Application Insights руками в портале, удалены.
  - ✅ **A3** — платформенный стек `studiopass-platform` (`scripts/platform-deploy.sh whatif|deploy`, нужен `BUDGET_CONTACT_EMAIL`): группы `rg-studiopass-{dev,prod,platform}-gwc-01`, бюджет взят под управление; старая `rg-studiopass-dev` удалена.
  - ✅ **A4** — Azure Policy (`infra/platform/policy.bicep`, тот же стек): 5 тегов на группах (Deny), allowed locations для ресурсов и групп — только `germanywestcentral` (Deny), Key Vault RBAC и Storage shared key (Audit). Проверено: `az group create` без тегов и в `westus3` падает.
  - ✅ **A5** — workload-стек `studiopass-workload` в `rg-studiopass-dev-gwc-01`: `infra/modules/monitoring.bicep` (`log-` + `appi-studiopass-dev-gwc-01`), `infra/workload/env/{dev,prod}.bicepparam`, `scripts/infra-{whatif,deploy,destroy}.sh`. Цикл deploy → destroy → deploy проверен (workspace восстанавливается из soft-delete).
  - ✅ **A6** — удостоверения CI в `rg-studiopass-platform-gwc-01`: `id-studiopass-github-{plan,dev,prod}` с federated credentials (immutable subject `repo:evgeniybal@13434915/studiopass@1491695776:...`), custom role «StudioPass What-If Reader» для plan, Contributor + RBAC Administrator с ABAC-условием (список ролей по окружению, prod — только ServicePrincipal, запрет на себя) для dev/prod, prod — ещё Deployment Stack Owner. Client ID — в выходах стека: `az stack sub show -n studiopass-platform --query outputs`.
  - ✅ **A7** — GitHub настроен скриптом `scripts/github-setup.sh` (идемпотентный, ID берёт из Azure): environments `dev` и `prod` (только из `main`; prod — required reviewer), секреты `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` (ради маскирования в публичных логах), переменные `AZURE_CLIENT_ID_PLAN` + `AZURE_CLIENT_ID` в каждом environment, ruleset `main` (только PR, squash, без force push и bypass). Первый PR — этот шаг.
  - ✅ **A8** — `.github/workflows/ci.yml`: `build`, `bicep`, `what-if (dev)` (комментарий в PR, `--validation-level ProviderNoRbac`) — обязательные проверки ruleset.
  - ✅ **A9** — `.github/workflows/cd.yml`: merge → dev; Run workflow → `dev|prod` × `deploy|destroy`, prod с approval и deny settings (исключение — prod-identity, `AZURE_PRINCIPAL_ID`). Проверено: dev после merge, prod после Approve. Находка: удаление группы целиком обходит deny assignments (ограничение stacks); платформа восстановлена повторным деплоем.
  - ✅ **Часть A закончена** — тег `lesson-01a`.
  - ✅ **B1** — `id-studiopass-web-dev-gwc-01` + `kv-sp-dev-gwc-nsy6ed` (RBAC, 7 дней soft delete, без purge protection), роли на хранилище: Secrets User для id-web, Secrets Officer для разработчика (только dev; secret `DEVELOPER_PRINCIPAL_ID`). `demo-secret` положен руками.
  - ✅ **B2** — `appcs-sp-dev-gwc-nsy6ed` (Free, без ключей доступа), роли Data Reader для id-web и Data Owner для разработчика; ключи `Web:Greeting` и `Web:DemoSecret` пишет `scripts/appconfig-sync.sh` из `infra-deploy.sh`.
  - ⏭️ **B3–B6 — PR в процессе** (ветка `lesson-01/b3-web-app`): `web.bicep` (B1 Linux, уникальный хост, basic auth off, diag settings, телеметрия через Entra ID), код Web (`AzureCredentials`, App Configuration + Key Vault, `/api/status`, тесты), `app-package.sh` / `app-deploy.sh`, job `build` в `cd.yml`. **Блокер: квота App Service = 0 в gwc** — заявка на B1 = 2 в портале (Quotas → App Service).
  - Не проверено: ветка `destroy` в `cd.yml` через pipeline (по желанию: Run workflow → `dev` + `destroy`, следующий merge вернёт dev).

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
- **Размер шага**: с 2026-12-17 — большие шаги, один PR на шаг урока, остановки только где нужен человек (merge, деплой платформы, портал).
- **Прямой push в `main` запрещён** (ruleset с шага A7, без исключений): ветка → `gh pr create` → merge (squash). Ветки: `lesson-NN/<что>`.
- **Allowed locations**: во всей подписке можно создавать только в `germanywestcentral`. Новый регион — строка в `allowedLocations` (`infra/platform/main.bicep`) и `scripts/platform-deploy.sh deploy`.
- **Contributor не умеет deny settings** → удостоверению CI для prod нужна ещё роль Azure Deployment Stack Owner.
- **Key Vault после destroy**: локальный `infra-destroy.sh` делает purge; через pipeline — нет (нет прав уровня подписки), имя занято 7 дней → `az keyvault purge` руками.
- **Удаление группы обходит deny settings.** Prod-группу не удалять руками; если удалили — `scripts/platform-deploy.sh deploy` вернёт группу и роли CI.
- **Bicep CLI 0.50.24+** (`az bicep upgrade`): в 0.49 нет типов budgets `2026-06-01`, а линтер (`bicepconfig.json`) не пропускает версии API старше 730 дней.
- **Aspire 17**: проект регистрируется через `AddDotnetProject(...)`, не `AddProject<Projects.X>`.
- **Node.js** v25 (не LTS) — поставить LTS до появления фронтенда.

## Открытые вопросы (решим по ходу урока 1)

- What-if для deployment stacks вышел в GA (az CLI 2.93 на runner'е о нём сообщает; локально 2.89 — `az upgrade`). Перейти на него в `infra-whatif.sh`: он показывает и удаления.

- Лимит бесплатных App Configuration на подписку (1 или 3): если prod не создастся — Developer tier.
- `az webapp deploy` при отключённой basic-аутентификации — проверить, что идёт по токену Entra ID.
- Пометки «(проверить)» в уроке: интервал обновления Key Vault references, версии API в Bicep.

## Стоимость сейчас

0 € (Log Analytics + App Insights в dev — в пределах бесплатных 5 ГБ/мес, лимит приёма 1 ГБ/день). Первый платный ресурс — App Service Plan B1 (≈ 12–14 €/мес) в шаге B3. Prod на время проверки удваивает расходы.

## Вне StudioPass в подписке

Ничего: `rg-eventgrid-demo` и `DefaultResourceGroup-USW3` удалены 2026-12-17.
