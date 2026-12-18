# Бэк: учёт активности пользователей (17.12.2026)

Источник: документы бэка `docs/user-activity-monitoring.md`, `user-activity-guide.md`,
`user-activity-api.md` (репо бэка). Здесь — то, что касается мобилки.

## Что должна делать мобилка

В **каждом** запросе к API (включая логин и refresh):

| Заголовок | Значение |
|---|---|
| `X-Client-Platform` | `android` \| `ios` (строчными) |
| `X-App-Version` | версия из pubspec, например `4.3.0` (до 20 символов) |
| `X-App-Build` | номер сборки из pubspec, например `430` (бэк пока не читает — см. `docs/backend-requests/2026-12-18-activity-versions.md`) |

В мобилке: `lib/src/core/server/interceptors/client_info_interceptor.dart`, подключён к
`ApiService`, `ApiServiceV2` и `refreshDio` в `TokenInterceptor`.

Отдельного запроса «приложение открыто» не нужно: заход бэк считает по обычным запросам
(новый заход — первый авторизованный запрос после 30 минут тишины).

Без заголовков (старые версии) бэк видит клиента как `mobile` без версии — по User-Agent
`Dart/…`. Доля `mobile` падает по мере обновления.

## Что считает бэк

- `CustomUser.last_seen_at` — последний запрос; `UserSession` — заходы по платформам;
- `PlantationHistoryLog.source` — с какой платформы пришла правка плантации;
- отчёты `GET /api/activity/{summary,users,users/<id>,app-versions,moderators}/` —
  только роль `1` (или `is_superuser`), для веб-админки.

## Проверка

Сделать пару запросов из сборки → админ открывает
`GET /api/activity/users/?search=<логин>` — `last_platform: android`,
`last_app_version` — наша версия.

## Ограничения

- Заход без единого запроса (офлайн) не виден.
- Истории заходов до выкладки нет; создания/обновления плантаций видны, источник `untracked`.
