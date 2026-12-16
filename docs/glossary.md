# Глоссарий StudioPass

Сокращения и термины, которые встречаются в проекте. Дополняется по ходу уроков: новое сокращение в уроке → строка здесь.

## Доступ и безопасность

| Сокращение | Расшифровка | Что это у нас |
|---|---|---|
| **RBAC** | Role-Based Access Control | Права через роли: «кому, какая роль, на какой scope». Отвечает на вопрос **кто** может |
| **ABAC** | Attribute-Based Access Control | Условия поверх ролей. У нас: RBAC Administrator может выдавать только роли из списка |
| **MI** | Managed Identity | Удостоверение ресурса в Entra ID без пароля (system-assigned или user-assigned) |
| **UAMI** | User-Assigned Managed Identity | MI как отдельный ресурс: `id-web`, `id-studiopass-github-dev` |
| **OIDC** | OpenID Connect | Протокол, по которому GitHub выдаёт токен, а Entra ID меняет его на токен Azure. Так работает CI без секретов |
| **FIC** | Federated Identity Credential | Правило доверия на удостоверении: «принимать токены GitHub с таким subject» |
| **MFA** | Multi-Factor Authentication | Вход с подтверждением (Authenticator, SMS). Обязательна для людей при изменениях через ARM |
| **PIM** | Privileged Identity Management | Временное повышение прав по заявке, с аудитом (Entra ID P2) |
| **SAS** | Shared Access Signature | Ссылка на Storage с ограниченными правами и сроком действия (урок 3) |
| **KV** | Key Vault | Хранилище секретов, ключей и сертификатов |
| **TLS** | Transport Layer Security | Шифрование HTTPS |

## Управление Azure

| Сокращение | Расшифровка | Что это у нас |
|---|---|---|
| **ARM** | Azure Resource Manager | Единая «входная дверь» Azure: портал, CLI, Bicep и SDK идут через него. Также формат шаблонов (ARM JSON) |
| **RG** | Resource Group | Контейнер ресурсов с общим жизненным циклом |
| **MG** | Management Group | Папка для подписок: политики и роли на много подписок сразу |
| **CAF** | Cloud Adoption Framework | Методология Microsoft: именование, теги, Landing Zones |
| **ALZ** | Azure Landing Zones | Эталонная архитектура «платформа + workload» из CAF |
| **AVM** | Azure Verified Modules | Официальная библиотека готовых Bicep- и Terraform-модулей |
| **IaC** | Infrastructure as Code | Инфраструктура описана кодом (у нас Bicep) |
| **API** | Application Programming Interface | Здесь в основном REST API Azure (`api-version=...`) |
| **SKU** | Stock Keeping Unit | Тариф ресурса: `B1`, `Standard`, `free` |
| **SLA** | Service Level Agreement | Гарантированная доступность (например, 99,95%) |

## Сервисы Azure

| Сокращение | Расшифровка |
|---|---|
| **ASP** | App Service Plan (`asp-` в CAF): «железо» под Web App |
| **ACA** | Azure Container Apps |
| **ACR** | Azure Container Registry |
| **ACI** | Azure Container Instances |
| **AKS** | Azure Kubernetes Service |
| **APIM** | API Management |
| **ACS** | Azure Communication Services (e-mail и SMS; запасной вариант вместо Telegram) |
| **KQL** | Kusto Query Language: язык запросов к логам |
| **RU** | Request Unit: «валюта» производительности Cosmos DB |
| **DLQ** | Dead-Letter Queue: очередь для сообщений, которые не удалось обработать (Service Bus) |
| **KEDA** | Kubernetes Event-Driven Autoscaling: масштабирование по событиям (Container Apps) |
| **Kudu / SCM** | Служебный сайт App Service (Source Control Manager): деплой, консоль, логи |

## Процесс и разработка

| Сокращение | Расшифровка | Что это у нас |
|---|---|---|
| **CI / CD** | Continuous Integration / Continuous Delivery | Проверки на каждый PR / автоматический деплой |
| **PR** | Pull Request | Запрос на слияние изменений в `main` |
| **ADR** | Architecture Decision Record | Документ «решение + контекст + альтернативы» (`docs/adr/`) |
| **NFR** | Non-Functional Requirement | Требование к качеству, а не к функции («нельзя продать больше мест») |
| **BFF** | Backend for Frontend | Бэкенд под конкретный фронтенд (наш `Web`) |
| **SPA** | Single Page Application | Фронтенд на React |
| **APM** | Application Performance Monitoring | Мониторинг приложения: Application Insights |
| **OTel / OTLP** | OpenTelemetry / OpenTelemetry Protocol | Стандарт телеметрии и протокол её отправки |
| **JWT** | JSON Web Token | Формат токена (OIDC-токен GitHub, токены Entra ID) |
| **CDN** | Content Delivery Network | Отдача статики с ближайших серверов (Mermaid в уроках) |
| **SRI** | Subresource Integrity | Проверка хэша скрипта с CDN |
| **LTS** | Long-Term Support | Версия с длинной поддержкой (.NET 10, Node 24) |

## Экзамены

| Сокращение | Что это |
|---|---|
| **AZ-204** | Developing Solutions for Microsoft Azure: экзамен для разработчиков |
| **AI-200** | Новый экзамен Microsoft по AI-разработке в Azure (урок 12) |

## Частые путаницы

- **RBAC и Azure Policy.** RBAC — **кто** может действовать, Policy — **каким** может быть результат. Owner (RBAC разрешает всё) всё равно не создаст ресурс в запрещённом регионе.
- **ARM — сервис и формат.** Azure Resource Manager (сервис) исполняет ARM templates (формат). Bicep компилируется в ARM JSON, исполняет его всегда ARM.
- **Control plane и data plane.** Управлять ресурсом (Owner, Contributor) ≠ работать с его данными (Key Vault Secrets User, Storage Blob Data Reader и т.п.).
- **Client ID и principal ID (object ID).** Client ID — «логин» удостоверения (`AZURE_CLIENT_ID`); principal ID — кому выдаются роли (`roleAssignments.principalId`).
