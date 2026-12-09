# Отчёт: мигание лампами Hue цветами темы guezwhoz

- **Модель:** deepseek-flash (`PI_PROVIDER=deepseek`)
- **Версия скилла:** 0.0.0 (`version` во frontmatter `SKILL.md`)
- **Дата:** 2026-12-09
- **Сессия:** `01a25b56-b841-74f4-9b7c-e531968c4813`
- **Скилл:** `~/oss/ai-sources/agent-skills/skills/hue-api`

## Задача

Помигать лампами минуту цветами темы `guezwhoz`.

## Шаги

### 1. Палитра
`scripts/hue` и SKILL.md прочитаны, hex-значения взяты из
`~/project/guezwhoz-scheme/color-scheme/guezwhoz-scheme.yaml` (74 строки, секции
`special`, `base`, `dim`).

### 2. Конфигурация отсутствовала
`~/.config/hue/env` не было, `HUE_*` в окружении и в `~/.zshrc`/`~/.zshenv` — пусто.

### 3. Поиск бриджа (самостоятельно)
- `scripts/hue discover` → `бридж не найден` (mDNS без результата, `discovery.meethue.com` вернул пусто).
- `avahi-browse` в macOS отсутствует → `dns-sd -B _hue._tcp local.` в фоне на 6 с:
  `Add _hue._tcp. Hue Bridge - 1EA574`.
- Параллельный скан `192.168.1.0/24` по 443 (`curl -sk https://IP/api/0/config`) → `192.168.1.53`.
- `GET /api/0/config`: `modelid BSB002`, `swversion 1978753000` (1.78.0), `bridgeid ECB5FAFFFE1EA574`.

### 4. Пейринг: блокер в TLS-бэкенде curl
`scripts/hue pair` → `бридж 192.168.1.53 не ответил`. Причина:

```
SSL certificate problem: format error in certificate's notBefore field
```

`openssl s_client` сертификат парсит нормально (`notBefore=Jan  1 00:00:00 2017 GMT`,
issuer `root-bridge`), а curl 8.7.1 на macOS использует SecureTransport/LibreSSL и на нём падает.

Обход — собственный клиент на `ssl` + `socket` (`~/.config/hue/api.py`):
CA из `assets/hue-bridge-roots.pem` проверяется по-настоящему, CN сверяется через
`server_hostname` = bridgeid. Подтверждение корректности проверки:

- `server_hostname` = IP → `IP address mismatch`
- `server_hostname` = bridgeid → `200 OK`

Пейринг поллингом `POST /api` (раз в секунду, до 120 с): кнопка нажата на 20-й секунде,
получены `username` и `clientkey`.

### 5. Мигание
`~/.config/hue/blink.py`: sRGB → linear → XYZ → xy, клампинг в треугольник
`color.gamut` каждой лампы; 7 цветов (`base` + `seagreen`), шаг 1.2 с,
`dynamics.duration=720` мс, яркость 70.

Результат минуты:

| Лампа | `color.xy` | Итог |
|---|---|---|
| Ирис | ✅ | мигала цветами, ошибок нет |
| Торшер Hue | ✅ | `communication_error` (лампа не на связи) |
| Люстра | ❌ | `attribute (.color.xy) is not supported` |
| Торшер | ❌ | то же |
| Кухня | ❌ | то же |

### 6. Выключение Ирис
`PUT /clip/v2/resource/light/55218150-...` с `{"on":{"on":false},"dynamics":{"duration":400}}`
→ `HTTP 200`, `errors: []`.

## Созданные файлы

| Путь | Назначение |
|---|---|
| `~/.config/hue/env` (600) | `HUE_BRIDGE`, `HUE_BRIDGE_ID`, `HUE_KEY`, `HUE_CLIENTKEY` |
| `~/.config/hue/api.py` | HTTPS-клиент Hue v2: CA Hue + CN == bridgeid, без curl |
| `~/.config/hue/blink.py` | мигание палитрой темы, `blink.py [секунды] [шаг]` |

## Что было понятно сразу

- Палитра и её hex.
- Схема скилла: конфиг в env, REST v2, `hue-application-key`.
- Как найти подсеть (`ifconfig`) и как искать бридж по 443.

## Что было непонятно / потребовало разбора

1. `scripts/hue` неработоспособен на macOS: curl/SecureTransport не парсит `notBefore`
   сертификата Hue. Симптом маскируется под «бридж не ответил» — в скилле не описано.
2. `avahi-browse` недоступен на macOS; `dns-sd` в скилле не упомянут.
3. `CN` сертификата в нижнем регистре (`ecb5fafffe1ea574`), `bridgeid` — в верхнем;
   сравнение должно быть регистронезависимым.
4. Поддержка цвета определяется моделью лампы, а не бриджем; `207` + `client_error`
   в теле — штатный ответ для white-only ламп.
5. Отсутствие `version` во frontmatter `SKILL.md` — версия `0.0.0` добавлена по итогам работы.

## Предложения по скиллу

- В `scripts/hue`: фолбэк на Python-клиент при `format error in certificate's notBefore field`.
- В `discover`: `dns-sd` при отсутствии `avahi-browse`.
- В `SKILL.md`: явно указать, что v2 отвечает `HTTP 207` с частичными ошибками, и что
  `color.xy` нужно проверять по `color.gamut` до отправки.
