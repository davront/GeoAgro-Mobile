# API бэка

Кода бэка у мобилки нет — только сам API. Источники правды, по убыванию:

1. **Поведение API** — реальные ответы (`https://api.geoagro.uz`).
2. **`openapi.yaml`** — схема, которую бэк отдаёт сам (drf-spectacular, без авторизации).
   Список эндпоинтов, их описания и сериализаторы. Для части view (например,
   `mobile-update`, `images`) тело запроса не описано — только текст в `description`.
3. **`../backend/`** — инструкции бэка для фронта (GA-32, GA-33 и т. д.).
4. `../API_ENDPOINTS.md` — старое описание (октябрь 2026), может не совпадать.

## Обновить схему

```bash
curl -s https://api.geoagro.uz/schema/ -o docs/api/openapi.yaml
```

Человекочитаемо: `https://api.geoagro.uz/redoc/` или `https://api.geoagro.uz/docs/`.

Снимок от 17.12.2026, `info.version: 2.2.1`.
