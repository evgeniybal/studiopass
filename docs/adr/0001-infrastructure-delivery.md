# ADR-0001. Доставка инфраструктуры и кода: Bicep + deployment stacks + GitHub Actions

- **Статус:** принято
- **Дата:** 2026-12-16
- **Заменяет:** «Bicep + azd» из спецификации v2.1

## Контекст

StudioPass — учебный проект для подготовки к собеседованиям, поэтому процессы должны быть **максимально корпоративными**, даже там, где для одного разработчика это избыточно. Владелец часто удаляет все ресурсы, и окружение должно полностью восстанавливаться из кода. Бюджет — около 30 € в месяц.

`azd` удобен для одного разработчика, но в компаниях его в pipeline почти не используют. Там обычно разделяют платформу и workload и деплоят через `az` / ARM из CI.

## Решение

### 1. Платформа и workload — разные слои

Так устроены Azure Landing Zones: платформенная команда выдаёт продуктовой команде resource group с правами и правилами, а продуктовая команда управляет только содержимым.

| Слой | Что в нём | Кто и как деплоит | Scope |
|---|---|---|---|
| **Platform** (`infra/platform/`) | Resource groups `dev` и `prod`; Azure Policy; бюджет; удостоверения CI с federated credentials и ролями | Человек с правами Owner, вручную, редко: `az stack sub create` | Подписка |
| **Workload** (`infra/workload/`) | Все ресурсы StudioPass: Log Analytics, Key Vault, App Service, Cosmos DB… | GitHub Actions (OIDC); локально — те же скрипты | Resource group |

### 2. Deployment stacks вместо обычных деплоев

- Workload разворачивается как **deployment stack** на уровне resource group: `az stack group create --action-on-unmanage deleteAll`.
- Ресурс, удалённый из Bicep, удаляется и из Azure (как в Terraform, но без отдельного state).
- **Удалить всё окружение** — `az stack group delete --action-on-unmanage deleteAll` плюс purge удалённых Key Vault. Resource group остаётся: она принадлежит платформе.
- **Предпросмотр** — `az stack-whatif` в pull request.
- **Prod**: deny settings `denyWriteAndDelete` — ручные изменения в портале запрещены, менять можно только через pipeline (удостоверение CI в исключениях). **Dev**: без deny settings, чтобы можно было исследовать ресурсы руками.

### 3. Окружения

- **dev** — живёт постоянно, деплоится автоматически после merge в `main`.
- **prod** — те же шаблоны, другой `.bicepparam`. Поднимается из pipeline по ручному запуску с подтверждением, проверяется и удаляется.
- Параметры: `infra/workload/env/dev.bicepparam`, `infra/workload/env/prod.bicepparam`.
- Права людей на данные (роли data plane для `az login`) — **только в dev**. В prod у людей нет доступа к данным.

### 4. Именование (CAF) и теги

- Шаблон: `<тип>-<workload>-<env>-<регион>-<номер>`, регион `gwc` (Germany West Central). Пример: `rg-studiopass-dev-gwc-01`, `app-studiopass-web-dev-gwc-01`, `log-studiopass-dev-gwc-01`.
- Для ресурсов с ограничением длины — код workload `sp`: `kv-sp-dev-gwc-…`.
- Для глобально уникальных имён (Key Vault, Storage, App Configuration, Web App) вместо номера — 4 символа `uniqueString(subscription().id, env)`.
- Обязательные теги: `workload=studiopass`, `environment`, `owner`, `costCenter=learning`, `managedBy=bicep`, `repo`. Наличие тегов на resource groups проверяет Azure Policy.

### 5. Azure Policy (встроенные, бесплатные)

Назначаются платформой на подписку:

- разрешённые регионы: `germanywestcentral` (+ регион для AI-ресурсов в уроке 12);
- обязательные теги на resource groups;
- Key Vault — только модель доступа RBAC;
- Storage — без shared key access.

Режим `Deny` для регионов и тегов, `Audit` для остальных на старте. Точные ID встроенных политик сверяем при реализации.

### 6. CI/CD (GitHub Actions + OIDC)

- **`ci.yml`** (pull request): сборка, тесты, `bicep lint`, stack what-if — результат публикуется комментарием в PR.
- **`cd.yml`** (push в `main`): инфраструктура dev → деплой приложений → smoke-тест. Prod — `workflow_dispatch` + environment `prod` с обязательным подтверждением.
- Удостоверения CI — **user-assigned managed identities** с federated credentials (без app registrations и без секретов): `id-studiopass-github-dev`, `id-studiopass-github-prod`. Subject привязан к GitHub environment.
- Права CI — только на свою resource group: **Contributor** + **Role Based Access Control Administrator** с условием (можно выдавать только роли из списка, нужного workload).
- Защита ветки `main`: только через pull request, обязательные проверки.
- Деплой приложений: `az webapp deploy` / `az functionapp deploy` (zip), позже образы в ACR. Сборка один раз, артефакт переиспользуется.

### 7. Локальная работа

- Те же команды, что в CI, в скриптах `scripts/` (`infra-whatif.sh`, `infra-deploy.sh`, `infra-destroy.sh`, `app-deploy.sh`), параметр — окружение.
- Bicep-модули свои (`infra/modules/`), как внутренняя библиотека платформенной команды. Azure Verified Modules — для сравнения в одном месте.
- `bicepconfig.json`: правила линтера как ошибки.
- Aspire — только для локального запуска, как и раньше.

## Последствия

**Плюсы**

- Процесс такой же, как в компании: PR → what-if → review → merge → dev → approval → prod.
- Окружение полностью создаётся и удаляется кодом; ручные изменения в prod невозможны.
- Темы для собеседований: landing zones, policy, deployment stacks, OIDC без секретов, least privilege, разделение платформы и workload.

**Минусы**

- Больше кода, чем с azd: скрипты и YAML пишем сами.
- Платформенный слой деплоит человек с правами Owner.
- Prod на время проверки удваивает расходы.
- **Требование GitHub:** environments с подтверждением и защита веток в приватном репозитории недоступны на бесплатном плане. Нужен **публичный репозиторий** (секретов в нём нет по правилам проекта) или платный план.

## Альтернативы

- **azd везде** — проще, но нереалистично для CI в компании.
- **Terraform** — урок 14 по желанию.
- **Azure Verified Modules** — быстрее, но скрывают свойства ресурсов; для изучения Azure хуже.
