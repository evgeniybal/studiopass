# StudioPass — прогресс по урокам

Статусы: **не начат** · **в процессе** · **готов**. Урок считается готовым, только когда всё задеплоено и проверено в Azure, а коммит помечен тегом `lesson-NN`.

| № | Урок | Статус | Дата | HTML |
|---|---|---|---|---|
| 0 | Подготовка окружения | готов | 2026-12-10 | [lesson-00.html](lesson-00.html) |
| 1 | Фундамент: платформа, процесс доставки, первый сервис | в процессе | 2026-12-10 | [lesson-01.html](lesson-01.html) |
| 2 | Каталог: Azure Functions и Cosmos DB | не начат | | — |
| 3 | Медиа I: Blob Storage и SAS | не начат | | — |
| 4 | Медиа II: Durable Functions и тиры хранения | не начат | | — |
| 5 | События и кэш: Event Grid, Redis, Queue Storage | не начат | | — |
| 6 | Бронирование: Service Bus и outbox | не начат | | — |
| 7 | Платежи: контейнеры и сага | не начат | | — |
| 8 | Оркестрация: Durable-сага | не начат | | — |
| 9 | Безопасность: Entra ID и APIM | не начат | | — |
| 10 | Поток: Event Hubs и ACI | не начат | | — |
| 11 | Наблюдаемость и надёжность | не начат | | — |
| 12 | Бонус AI-200 | не начат | | — |
| 13 | Финал: портфолио и подготовка к интервью | не начат | | — |
| 14 | Миграция на Terraform (по желанию) | не начат | | — |

## Заметки

- 2026-12-10 — спецификация v2.1 сверена и исправлена (коммит `2135e44`). Окружение: не хватает `azd`, Node.js v25 (не LTS), у репозитория нет GitHub remote. IaC: Bicep + azd; Terraform — урок 14 по желанию.
- 2026-12-10 — урок 0 готов: регион `germanywestcentral`, `rg-studiopass-dev`, providers зарегистрированы, бюджет `budget-studiopass` 30 €/мес (4 оповещения, создан через `az rest`), репозиторий evgeniybal/studiopass (private). Telegram-бот перенесён в урок 5. Осталось по желанию: Node.js LTS вместо v25 (до урока 1).
- 2026-12-17 — урок 1, часть A готова (тег `lesson-01a`): платформенный стек (группы, бюджет, Azure Policy, CI-identities с OIDC и ABAC-условием), workload-стек с мониторингом, `ci.yml` (build, bicep, what-if в PR — обязательные проверки), `cd.yml` (dev после merge, prod по approval с deny settings). Репозиторий публичный, `main` защищён ruleset'ом. Находки: immutable subject в GitHub OIDC, what-if нужен `--validation-level ProviderNoRbac`, удаление группы обходит deny settings.
