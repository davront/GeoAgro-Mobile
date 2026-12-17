# Бэк: итоги статистики по фильтрам и доступ к статистике

Статус: не отправлено бэкендеру.

## 1. Итоги по тем же фильтрам, что у списка фермеров

### Проблема

Экран «Statistika» в мобилке показывает плитки: «Jami plantatsiyalar», «Tasdiqlangan»,
«Rad etilgan», «Mevazorlar», «Uzumzorlar», «Umumiy maydon», «Ekilgan maydon»,
«Tasdiqlangan maydon». Это суммы по всем фермерам выборки.

`GET /api/statistics/farmers/?district_id=&region_id=&status=&planted_month=` отдаёт
список постранично (20, максимум 100) и `count` фермеров, но **итогов по выборке не
отдаёт**. Мобилка суммировала загруженную страницу — цифры занижены (сейчас со знаком «≥»).

Обход в мобилке (17.12.2026): точные итоги берутся из `GET /api/statistics/`, но он
понимает только `?status=` и считает по району пользователя. Для фильтра по области и
по месяцу посадки точных итогов нет ни у одного эндпоинта.

### Что нужно

`GET /api/statistics/farmers/` рядом с `count` отдаёт блок `totals`, посчитанный по
**тем же фильтрам** (`district_id`, `region_id`, `status`, `planted_month`), без пагинации:

```json
{
  "count": 312,
  "next": "...",
  "results": [ ... ],
  "totals": {
    "total_plantations": 1840,
    "approved_plantations": 1500,
    "rejected_plantations": 40,
    "fruit_garden_count": 1600,
    "vineyard_count": 240,
    "total_area": 5230.4,
    "planted_area": 4100.2,
    "approved_area": 4300.9
  }
}
```

Тогда мобилке хватит одного запроса, обход через `/api/statistics/` и пометка «≥» уйдут.

## 2. Статистика доступна без авторизации — проверить срочно

В схеме (`/schema/`) у эндпоинтов статистики `security: - {}` — доступ без токена.

Проверено 17.12.2026: `GET /api/statistics/regions/` без токена — **200** (агрегаты по
областям). Для сравнения `GET /api/statistics/` без токена — 401.

Так же помечены, но не проверялись (чтобы не выкачивать персональные данные):

- `GET /api/statistics/farmers/` — строки фермеров (название, ИНН);
- `GET /api/statistics/districts/{district_id}/farmers/` — «одна строка на ИНН фермера»;
- `GET /api/statistics/districts/`, `/districts/{id}/`, `/regions/{id}/`.

Если списки фермеров открыты — названия хозяйств и ИНН доступны любому. Нужно закрыть
авторизацией (как `/api/statistics/`) или явно решить, что эти данные публичные.
