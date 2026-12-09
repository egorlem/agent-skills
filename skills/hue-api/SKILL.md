---
name: hue-api
version: 0.0.0
description: Work with Philips Hue bridges locally — find the bridge, create and rotate app keys, read and control lights, rooms, zones and scenes over the CLIP v2 REST API, and push low-latency entertainment frames over DTLS for music or screen sync. Use when controlling Hue lamps, writing or debugging Hue API calls, or building music-reactive lighting.
---

# Philips Hue: локальный API и стриминг

Всё ниже — про локальный API бриджа (интернет нужен только для discovery).
Факты проверены на бридже `BSB002` (прошивка 1.78); на других моделях/прошивках
часть возможностей может отсутствовать — это отмечено отдельно.

## Конфигурация

Обязательные — `HUE_BRIDGE` и `HUE_KEY` (плюс `HUE_CLIENTKEY` для стрима);
ключи — секреты, в git не попадают:

```sh
export HUE_BRIDGE=192.168.0.10      # IP бриджа
export HUE_KEY=...                   # app key (v2: заголовок hue-application-key)
export HUE_CLIENTKEY=...             # clientkey (только для streaming)
export HUE_AREA=...                  # опционально: id зоны развлечений
export HUE_BRIDGE_ID=...             # bridgeid: включает проверку сертификата сразу
export HUE_INSECURE=1                # только для отладки: отключить проверку TLS
```

Удобно хранить в отдельном файле с правами `600` и подключать:

```sh
# ~/.config/hue/env
export HUE_BRIDGE=...
export HUE_KEY=...
export HUE_CLIENTKEY=...
```

```sh
set -a; . ~/.config/hue/env; set +a
```

Хелпер из этого скилла (пути — относительно каталога скилла):

```sh
scripts/hue discover              # mDNS + проверка через /api/0/config
scripts/hue info                  # модель, прошивка, версия API (ключ не нужен)
scripts/hue appid                 # application id (public; PSK identity для стрима)
scripts/hue pair                  # создать ключ (нужно нажать кнопку на бридже)
scripts/hue get light             # список ламп
scripts/hue get light <id>
scripts/hue put light <id> '{"on":{"on":true},"dimming":{"brightness":40}}'
scripts/hue color 255 64 0        # RGB → xy (json)
scripts/hue color 255 64 0 --light <id>   # посчитать и сразу применить
scripts/hue areas                 # зоны развлечений
scripts/hue stream                # стрим в зону из HUE_AREA
```

## Найти бридж

```sh
avahi-browse -rt _hue._tcp              # mDNS: address, modelid, bridgeid — надёжный способ
curl -s https://discovery.meethue.com   # облачный discovery; может вернуть [] — это нормально
```

Ещё два способа: приложение Hue (Settings → Hue Bridges) и DHCP-таблица на роутере.

Правила discovery (официальные):

- автоматический поиск — только в той же подсети и не из браузера (для веба/удалёнки
  есть Remote API с OAuth2);
- искать при первой установке или когда сохранённый IP перестал отвечать; адрес хранить,
  при старте проверять доступность;
- mDNS (`_hue._tcp`, TXT `bridgeid`/`modelid`) — без лимитов; discovery-эндпоинт —
  **не чаще 1 раза в 15 минут**, `[]` = не найден; SSDP/UPnP устарел;
- найденный адрес проверять через `GET https://<ip>/api/0/config` (без ключа) — в ответе
  должен быть `bridgeid`. На этом шаге сертификат ещё не проверить: bridgeid как раз
  оттуда и берётся, а проверка требует его для сверки CN;
- HTTPS обязателен, фолбэк на HTTP недопустим. Сертификат валидируется по корневым CA
  Hue (`assets/hue-bridge-roots.pem`) **и** Subject CN должен равняться `bridgeid`:
  ```sh
  curl --cacert assets/hue-bridge-roots.pem --resolve "<bridgeid>:443:<ip>" \
       "https://<bridgeid>/clip/v2/..." -H "hue-application-key: $HUE_KEY"
  ```
  `scripts/hue` делает это по умолчанию (при `HUE_BRIDGE_ID` — с первого запроса, иначе
  bridgeid читается из `/api/0/config`); `HUE_INSECURE=1` — только для отладки.

`discovery.meethue.com` нестабилен и иногда отдаёт пустой массив: если mDNS находит
бридж, а облако нет — это не проблема.

## Ключ (app key)

`username` (он же app key) — обычный заголовок `hue-application-key` для v2.
Создание требует **физического нажатия кнопки** на бридже: окно ~30 секунд.

```sh
# HTTPS с проверкой сертификата (bridgeid — из discovery/mDNS)
curl -s --cacert assets/hue-bridge-roots.pem --resolve "<bridgeid>:443:$HUE_BRIDGE" \
  -X POST "https://<bridgeid>/api" -H 'Content-Type: application/json' \
  -d '{"devicetype":"app#instance","generateclientkey":true}'
# → [{"success":{"username":"<app key>","clientkey":"<clientkey>"}}]
# → [{"error":{"type":101,"description":"link button not pressed"}}]
```

HTTP-фолбэка нет: API только по HTTPS.

`devicetype` = `<domain>#<app-name>`:

- `<domain>` — имя интеграции; именно оно видно в аккаунте Hue:
  `https://account.philips-hue.com/local-integration/<domain>` (подтверждено на
  реальном аккаунте — показывается ровно то, что отправлено до `#`);
- `<app-name>` — уточнение экземпляра (`desktop`, `cli`, …). Один `<domain>` с разными
  `<app-name>` — это одна интеграция в аккаунте и несколько отдельных ключей в ней
  (например, две независимые установки приложения).

Имя интеграции постоянное: переименовать нельзя, только выпустить новый ключ.

**Пейринг — это поллинг.** Публичное поле `linkbutton` недоступно, поэтому приложение
опрашивает `POST /api` раз в секунду, пока не нажмут кнопку: 60–120 попыток, на ошибке
`type 101` — продолжаем, на любой другой — выходим с текстом, по исчерпании — ошибка
«кнопка не нажата». Подробные рекомендации — `references/app-design.md`.
`clientkey` (32 hex = 16 байт) нужен **только** для Entertainment streaming.

Ловушки:

- `GET /api/config` публичный и **не содержит** `linkbutton`. Проверить нажатие без
  валидного ключа можно только поллингом `POST /api` (ошибка `type 101`).
- `GET /api/<key>/config` тоже публичен и отвечает 200 с любым ключом — для проверки
  валидности ключа не годится.
- Отзыв ключей через локальный API недоступен: `GET /api/<key>/config/whitelist` →
  `type 3 "not available"`, `DELETE .../whitelist/<id>` → `type 1 "unauthorized user"`,
  в v2 ресурса ключей нет. Отзыв — только через приложение/облако Hue.
- Неверный/отозванный ключ на v2 выглядит как **HTML-страница с кодом 403**, а не JSON.

## REST (CLIP v2)

База: `https://<bridge>/clip/v2/resource/...`. Сертификат бриджа **не** самоподписанный:
он подписан приватным корнем Hue, а Subject CN равен `bridgeid` — проверять нужно оба
(CA-bundle в `assets/hue-bridge-roots.pem` + обращение по URL с bridgeid). `curl -k` —
только для отладки.

```sh
H="hue-application-key: $HUE_KEY"
curl -sk "https://$HUE_BRIDGE/clip/v2/resource"                            -H "$H"
curl -sk "https://$HUE_BRIDGE/clip/v2/resource/light"                      -H "$H"
curl -sk "https://$HUE_BRIDGE/clip/v2/resource/entertainment_configuration" -H "$H"
```

Запись:

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/light/<id>" -H "$H" \
  -H 'Content-Type: application/json' \
  -d '{"on":{"on":true},"dimming":{"brightness":60.0},
       "color":{"xy":{"x":0.70,"y":0.30}},"dynamics":{"duration":400}}'
```

- `dynamics.duration` — плавный переход в **мс** (в v1 было `transitiontime` ×100 мс);
  **не сохраняется** (проверено на v2): не передали — сработает дефолт ~400 мс, поэтому
  для мгновенной реакции `0` шлют в каждом запросе.
- `color_temperature.mirek`: 2000 K = `500`, 6500 K = `153`; рабочий диапазон — в
  `mirek_schema` конкретной лампы.
- Цвет из RGB/HSV надо переводить в `xy`; gamut у каждой лампы свой
  (`color.gamut` в API) — см. `references/color-conversion.md`.
- Если в одном запросе задать и `color.xy`, и `color_temperature.mirek`, побеждает **xy**
  (официальное правило; проверено на бридже).
- Ответ — HTTP 200 с `{"errors":[...],"data":[...]}`; **ошибки всегда смотреть в теле**.
- Группой (комната/зона) можно управлять одной командой: `grouped_light`.
- Сцена с автопереливом: `{"recall":{"action":"dynamic_palette","duration":1000}}`.
- События: `GET /eventstream/clip/v2` с `Accept: text/event-stream` (SSE).

**Карта всех запросов** (сгенерирована из OpenAPI-спеки OpenHue, 133 операции):

- `references/endpoint-map.md` — таблицы по ресурсам: метод, путь, operationId, поля тела;
- `references/endpoints.json` — то же машиночитаемо, удобно грепать через `jq`.

```sh
# что вообще есть по лампам
jq -r '.operations[] | select(.path|test("/light")) | [.method,.path,.operationId] | @tsv' \
  references/endpoints.json

# какие поля принимает PUT лампы
jq -r '.operations[] | select(.path=="/clip/v2/resource/light/{lightId}" and .method=="PUT") | .body[]' \
  references/endpoints.json
```

Ресурсы, поля и проверенные примеры — `references/v2-rest.md`.

## Entertainment streaming

1. `PUT /clip/v2/resource/entertainment_configuration/<area>` `{"action":"start"}`
   → `status: active`; **только после этого** открывается UDP 2100.
2. DTLS 1.2 с PSK: identity = **application id** (`GET /auth/v1` → заголовок
   `hue-application-id`), PSK = clientkey, cipher `PSK-AES128-GCM-SHA256`, порт 2100.
   На прошивке 1.78 бридж не проверяет identity на хендшейке — успешный handshake
   ничего не доказывает.
   Кадры уходят unicast на автоматически выбранный proxy node, который рассылает их
   ближним лампам MAC-broadcast-ом. **Ретраев нет**: потерянные кадры не повторяются,
   доставку проверить нельзя — поток должен быть непрерывным.
   Частота: **отправлять 50–60 кадров/с** (можно повторять значения), но **менять**
   состояние не чаще **~12.5 Гц** — ZigBee отдаёт максимум 25 сообщений/с.
   Нет активности **10 секунд** → бридж закрывает сессию, зона уходит в `inactive`.
3. Кадры `HueStream` v2: 52-байтовый заголовок (магия `HueStream` обязательна) +
   7 байт на канал.
4. `{"action":"stop"}` в конце.

```sh
scripts/hue stream "$HUE_AREA" 10 50 0.55
```

Разбор кадра, PSK и примеры — `references/streaming.md`.

## Обязательные проверки

- `status` зоны перед стримом: если `inactive`, порт 2100 ответит `ECONNREFUSED`;
  зона закрывается сама, если клиент не подключился сразу после `start`.
- Кадры без магии `HueStream` уходят «в никуда»: DTLS есть, ошибок нет, лампы молчат.
- После стрима цвет ламп **не восстанавливается** — сохраняй состояние до старта
  (`GET light/<id>`) и возвращай его сам.
- `mode` лампы (`normal`/`streaming`) — **ненадёжный индикатор**: во время стрима часто
  остаётся `normal`. Надёжнее смотреть `status` и `active_streamer` у
  `entertainment_configuration`.
- Проверять эффект надо **во время** стрима (сравнивать `dimming`/`color` до и после),
  а не после. Короткие прогоны (2–3 с) могут не успеть проявиться.
- Если зона `active` и `mode: streaming`, а цвета не меняются — известная
  **нерешённая** проблема (причина не выяснена). Что пробовать — в
  `references/streaming.md` («Известная проблема»).

## Безопасность

- Ключ и clientkey — секреты: не печатать, не коммитить, файл `600`.
- `openssl s_client` печатает `PSK identity` (это application id, но всё равно лишнее)
  в вывод — фильтруй
  (`| grep -vi "psk identity"`), иначе ключ осядет в логах.
- Для отладки заводи одноразовый ключ (`app#test`) и отзывай его через приложение.

## Ссылки

- `references/v2-rest.md` — ресурсы, поля, проверенные запросы, поведение эффектов.
- `references/streaming.md` — DTLS, формат кадра, тайминги, типовые ошибки.
- `references/app-design.md` — как писать интеграцию: имя, пейринг-поллинг, ключи,
  выбор транспорта, обработка ошибок.
- `references/performance.md` — задержки, перевод параметров в ZigBee-сообщения,
  throughput и перегрузка (`901`).
- `references/effects-design.md` — как устроены эффекты (EDK): области, каналы,
  виртуальный источник, итератор, анимации, mixing, lightscript.
- `references/effects-experience.md` — что смотрится хорошо и что опасно: строб
  5–70 Гц, изменения яркости <5 Гц, периферийное зрение, советы по взрывам/выстрелам/искрам.
- `references/color-conversion.md` — RGB/HSV ↔ xy, gamut-треугольники и клампинг.
- `references/endpoint-map.md` — карта запросов v2 (все эндпоинты и поля тела).
- `references/endpoints.json` — та же карта машиночитаемо.
- `scripts/hue` — CLI-хелпер.
- `scripts/hue_stream.py` — генератор кадров HueStream v2 (python, для `s_client`).
- `scripts/hue_stream.c` — минимальный DTLS-клиент на libssl (надёжнее `s_client`:
  каждый кадр отдельным `SSL_write`); собирается `cc -O2 -o scripts/hue_stream ...`.
- `scripts/color.py` — конверсия цветов и клампинг в gamut.
- `scripts/gen_endpoint_map.py` — пересборка карты из свежей OpenAPI-спеки.

## Официальная документация

- `developers.meethue.com` — справочник API и раздел **Application Design Guidance**
  (best practices, performance, hardware characteristics, гайды по кнопкам/IP-сенсорам,
  SDK). Часть материалов — после регистрации.
- Спецификация OpenAPI (v2), из которой собрана карта эндпоинтов:
  `openhue/openhue-api` (Apache-2.0).
