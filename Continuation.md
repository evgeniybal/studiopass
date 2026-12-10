# StudioPass — где мы остановились

Обновлено: 2026-12-10, вечер.

## Как продолжить

Открой Claude Code в репозитории и напиши:

> Прочитай Continuation.md и продолжим урок 1 с шага 2.

## Где мы сейчас

- **Урок 0 — готов** (тег `lesson-00`): регион `germanywestcentral`, группа `rg-studiopass-dev` (пустая), 21 resource provider зарегистрирован, бюджет `budget-studiopass` 30 €/мес с 4 оповещениями, приватный репозиторий `evgeniybal/studiopass`.
- **Урок 1 — в процессе**, урок: [docs/lessons/lesson-01.html](docs/lessons/lesson-01.html).
  - ✅ Шаг 1 — каркас решения: `StudioPass.slnx`, `src/StudioPass.AppHost` (Aspire 17), `src/StudioPass.ServiceDefaults`, `src/StudioPass.Web`, `Directory.Build.props`, `.gitignore`. Сборка без предупреждений, дашборд Aspire показывает `web`.
  - ⏭️ **Шаг 2 — следующий**: в портале руками создать Log Analytics workspace и Application Insights в `rg-studiopass-dev`, посмотреть настройки (Usage and estimated costs, Data retention, Connection String, Properties, Export template), затем удалить оба. Бесплатно.
  - Дальше: шаг 3 — первый Bicep (`infra/main.bicep`, модуль мониторинга, `azure.yaml`, `azd env new dev`, `azd provision`).

## Принятые решения (кратко)

- **Цель — понять сам Azure.** Деплой второстепенен. Каждый ресурс: сначала портал руками, потом Bicep, потом код.
- **IaC: Bicep + azd.** Terraform — только урок 14 «миграция», по желанию, самый низкий приоритет.
- **Локально код работает с настоящими dev-ресурсами в Azure** (всё видно в портале), вход через `az login` + `DefaultAzureCredential`. Эмуляторы — только для автотестов.
- **Aspire — только для локального запуска.** В `azure.yaml` сервисы перечислены по отдельности, не AppHost. Деплой через Aspire в Container Apps — эксперимент после урока 13 в отдельной ветке.
- **Работаем маленькими шагами**: один шаг → объяснение → проверка → «дальше».
- **Telegram-бот** перенесён в начало урока 5.

## Что держать в голове

- **MFA**: изменения через Azure Resource Manager требуют входа с MFA. Если `az ... create` пишет про `AADSTS50076`, повтори `az login` с параметрами из сообщения. Если после входа «No subscription found» — `az account set --subscription "Azure subscription 1"`.
- **`export LOCATION=germanywestcentral`** — переменная живёт только в текущем терминале.
- **Aspire 17**: проект регистрируется через `AddDotnetProject("web", "../StudioPass.Web/StudioPass.Web.csproj")`, не через `AddProject<Projects.X>` (это старые версии).
- **Node.js** всё ещё v25 (не LTS). Поставить LTS до того, как появится фронтенд: `nvm install --lts && nvm alias default 'lts/*'`.

## Открытые вопросы (решим по ходу урока 1)

- Пометки «(проверить)» в уроке 1: интервал обновления Key Vault references в App Service, ID ролей RBAC, версии API в Bicep, какие права выдаёт `azd pipeline config`.
- Нужен ли отдельный CLI `aspire` или хватает `dotnet run`.

## Стоимость сейчас

0 €. Первый платный ресурс урока 1 — App Service Plan B1 (≈ 12–14 €/мес) в шаге 6.
