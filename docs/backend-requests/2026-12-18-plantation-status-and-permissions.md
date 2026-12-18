# Бэк: статус плантации и права в каждом ответе

Статус: не отправлено бэкендеру.

## Проблема

### Статус собирается на клиенте из флагов

Сервер отдаёт `is_checked`, `is_rejected`, `is_deleting`, местами строкой или числом
(`"true"`, `1`). Мобилка сама решает, какой статус показать. До PR #29 это делалось в 6
местах с разным порядком проверок, и одна плантация на разных экранах была разного цвета.

`nearby/` уже отдаёт `status: pending|approved|rejected` — остальные эндпоинты нет.

### Detail отдаёт устаревший `is_checked`

`GET /api/plantations/{id}/` возвращает `is_checked: false`, когда список и
`nearby/map` для той же плантации отдают `true`. Мобилка склеивает два источника через
OR (`plantation_view_page.dart:1149`).

### `is_deleting` есть только в detail

Список и карта его не отдают: плантация с запросом на удаление в списке показывает статус
модерации, а в деталях — «Öçiriş sörovi yuborilgan».

### Права решает клиент

- Карточка: править можно, если `created_by == userId` или совпал `username`, и не подтверждена.
- Экран деталей: проверка отключена (TODO), править можно всегда; удалить — если не подтверждена.
- «Рядом»: чтобы узнать, можно ли открыть плантацию, мобилка запрашивает её целиком и ждёт 403.

Правила разные на разных экранах, а сервер их, возможно, не проверяет вовсе.

### Имена автора и модератора — отдельными запросами

Detail отдаёт `created_by` и `moderated_by` числом. Мобилка делает ещё 2 запроса
`GET /api/users/{id}/` и угадывает поле имени (`full_name ?? display_name ?? name ?? …`).

## Что нужно

Во всех ответах с плантацией (список, detail, `nearby/`, `nearby/map/`, related-map,
плантации фермера):

```json
{
  "status": "pending",              // pending | approved | rejected | deleting
  "status_display": "Körib çiqilmoqda",
  "can_edit": true,
  "can_delete": false,
  "created_by": {"id": 12, "full_name": "..."},
  "moderated_by": {"id": 3, "full_name": "..."}
}
```

- `status` считается на сервере одним правилом: deleting > rejected > approved > pending.
- `can_edit` / `can_delete` — те же правила, которыми сервер проверяет PATCH/DELETE
  (и проверять их там же, если ещё нет).
- Флаги `is_checked` / `is_rejected` / `is_deleting`, если остаются, — настоящие JSON bool.
- Починить устаревший `is_checked` в detail.

## Проверка

Одна плантация в трёх ответах — одинаковый `status`:

```bash
for u in "plantations/<ID>/" "plantations/?search=<ID>" "plantations/nearby/map/?..." ; do
  curl -s -H "Authorization: Bearer $T" "https://api.geoagro.uz/api/$u" | jq '..|.status?' ; done
```

Чужая плантация: `can_edit: false`, и `PATCH mobile-update/` по ней → 403.
