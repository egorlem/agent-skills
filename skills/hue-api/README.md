# hue-api — Agent Skill для локального API Philips Hue

Практическое руководство + CLI для работы с бриджем Hue **локально**, без облака:
REST CLIP v2 и низколатентный стриминг (Entertainment API) по DTLS.

Пакет следует [Agent Skills](https://agentskills.io/specification): каталог со
`SKILL.md`, справочниками и скриптами. Его можно положить в любой агент, который
понимает этот формат (Pi, Claude Code и др.), или использовать скрипты вручную.

## Что внутри

| Файл | Назначение |
|---|---|
| `SKILL.md` | точка входа: конфигурация, пейринг, REST, стриминг, проверки, безопасность |
| `references/v2-rest.md` | ресурсы и поля CLIP v2, проверенные запросы, поведение эффектов, ошибки |
| `references/streaming.md` | Entertainment streaming: start/stop, DTLS+PSK, формат кадра `HueStream` v2 |
| `references/app-design.md` | рекомендации по написанию интеграции: имя, пейринг-поллинг, ключи, транспорт, ошибки |
| `references/performance.md` | задержки, стоимость параметров в ZigBee-сообщениях, throughput, перегрузка |
| `references/effects-design.md` | устройство эффектов (EDK): области, каналы, виртуальный источник, анимации, mixing |
| `references/effects-experience.md` | что хорошо смотрится и что опасно: строб 5–70 Гц, яркость <5 Гц, взрывы/выстрелы/искры |
| `references/color-conversion.md` | RGB/HSV ↔ xy, gamut-треугольники, клампинг |
| `references/endpoint-map.md` | карта всех эндпоинтов CLIP v2 (по ресурсам, с полями тела) |
| `references/endpoints.json` | та же карта машиночитаемо (для `jq`) |
| `scripts/hue` | CLI: `discover`, `info`, `appid`, `pair`, `get`, `put`, `color`, `areas`, `stream` |
| `scripts/hue_stream.py` | генератор кадров `HueStream` v2 (stdout, для `openssl s_client`) |
| `scripts/hue_stream.c` | DTLS-клиент на libssl: шлёт кадры по одному, без склейки в MTU |
| `scripts/color.py` | конверсия RGB/HSV ↔ xy и клампинг в gamut |
| `scripts/gen_endpoint_map.py` | генератор карты эндпоинтов из OpenAPI-спеки |
| `assets/hue-bridge-roots.pem` | корневые CA Hue для проверки TLS-сертификата бриджа |

## Установка

Скопировать или слинковать каталог в место, где агент ищет скиллы:

```sh
git clone https://github.com/<you>/hue-api.git ~/.agents/skills/hue-api
# или
ln -s "$PWD" ~/.pi/agent/skills/hue-api
```

Для Pi: скилл появится в списке после перезапуска или `/reload`;
принудительно — `/skill:hue-api`.

## Требования

- `curl`, `jq`
- `python3` (генератор кадров)
- `openssl` 1.1+/3.x с поддержкой DTLS 1.2 и PSK-шифров (`PSK-AES128-GCM-SHA256`)
- `cc` + `libssl-dev` — чтобы собрать `scripts/hue_stream` (рекомендуемый транспорт):
  `cc -O2 -o scripts/hue_stream scripts/hue_stream.c -lssl -lcrypto -lm`
- опционально `avahi-utils` для поиска бриджа по mDNS

## Быстрый старт

```sh
export HUE_BRIDGE=192.168.0.10
export HUE_BRIDGE_ID=001788fffe123456   # опционально: включает проверку TLS с первого запроса

# 1) создать ключ: нажать кнопку на бридже, затем
scripts/hue pair
# → {"username":"...","clientkey":"..."}

# 2) сохранить ключи (секреты, файл 600)
cat > ~/.config/hue/env <<'EOF'
export HUE_BRIDGE=192.168.0.10
export HUE_KEY=<app key>
export HUE_CLIENTKEY=<clientkey>
export HUE_AREA=<zone id>      # опционально
EOF
chmod 600 ~/.config/hue/env

# 3) пользоваться
set -a; . ~/.config/hue/env; set +a
scripts/hue appid                # application id (public, нужен как PSK identity)
scripts/hue color 255 64 0 --light <id>   # RGB → xy и применить
scripts/hue get light
scripts/hue put light <id> '{"on":{"on":true},"dimming":{"brightness":40}}'
scripts/hue stream 10 25 0.55
```

## Что документировано из грабель

Собрано на практике, чтобы не повторять:

- неавторизованный или отозванный ключ на v2 даёт **HTML-страницу 403**, а не JSON;
- публичный `GET /api/config` **не** показывает `linkbutton` — проверять нажатие кнопки
  можно только поллингом `POST /api` (`error type 101`);
- отзыв ключей через локальный API недоступен (whitelist выключен, в v2 ресурса нет);
- `signaling` принимает поле **`colors`**, хотя в OpenAPI-спеке написано `color`;
- кадр стрима без 9-байтовой магии `HueStream` молча отбрасывается;
- порт 2100 открыт только пока зона `active` (сразу после `action: start`);
- после стрима лампы остаются включёнными в последнем цвете — состояние надо возвращать;
- перегрузка REST-канала видна как `type 901 "Internal error, 503"` — это backoff, а не
  «повторить сейчас же»;
- стрим иногда не применяет кадры при полностью «здоровом» состоянии зоны — причина не
  выяснена, см. `references/streaming.md` («Известная проблема»).

## Обновление карты эндпоинтов

Карта собрана из OpenAPI-спеки проекта
[openhue/openhue-api](https://github.com/openhue/openhue-api). Если спека обновилась:

```sh
git clone https://github.com/openhue/openhue-api.git /tmp/openhue-api
python3 scripts/gen_endpoint_map.py --spec /tmp/openhue-api
```

Нужен только `PyYAML` (`pip install pyyaml` или `apt install python3-yaml`), и лишь
для пересборки — для повседневной работы пакета хватает `curl`, `jq`, `python3`,
`openssl`.

## Совместимость

Проверено на бридже `BSB002`, прошивка `1978753000`, API v2.

- V2 стал production с прошивки `1955082050` (early access — `1948086000`). Проверить
  свою: `scripts/hue info` → `swversion`.
- Регистрация приложения (ключ) остаётся на V1 (`POST /api`) — это единственное, чего
  нет в V2 (вместе с rule engine). Поэтому `pair` работает через V1, всё остальное — v2.
- Новые возможности (`dynamics`, `effects`, `gradient`, события) есть только в V2;
  V1 со временем уберут.

При публикации приложения учитывайте условия Signify: «Hue»/«Philips» можно упоминать
текстом, но нельзя использовать их брендинг в логотипах; спецификация API принадлежит
Signify. Карта эндпоинтов собрана из OpenAPI-спеки OpenHue (Apache-2.0).

## Официальные источники

- `developers.meethue.com` — документация Hue API и раздел **Application Design
  Guidance**: best practices, performance и hardware characteristics, гайды по
  tap-toggle кнопкам и IP-сенсорам, SDK. Часть материалов доступна после регистрации.
- [openhue/openhue-api](https://github.com/openhue/openhue-api) — OpenAPI-спека CLIP v2,
  из которой собрана карта эндпоинтов (Apache-2.0).

## Лицензия

MIT — см. `LICENSE`. Факты об API принадлежат Philips/Signify; пакет не аффилирован
с Philips Hue.
