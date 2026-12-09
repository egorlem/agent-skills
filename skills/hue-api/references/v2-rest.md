# CLIP v2 REST — ресурсы, поля, проверенные запросы

База: `https://<bridge>/clip/v2/resource/<type>`; авторизация — заголовок
`hue-application-key: <app key>`.

HTTPS обязателен (HTTP официально убирают, v2 всегда только HTTPS; фолбэк на HTTP —
дыра). Сертификат подписан приватным корнем Hue, а Subject CN равен **bridgeid**:

```sh
curl --cacert assets/hue-bridge-roots.pem --resolve "<bridgeid>:443:<ip>" \
     "https://<bridgeid>/clip/v2/resource/light" -H "hue-application-key: $HUE_KEY"
```

`curl -k` — только для отладки. В примерах ниже используется `-sk` для краткости; в
реальном коде тот же вызов должен идти с `--cacert` + `--resolve`, как выше.
Подробности — `references/app-design.md`, раздел HTTPS.

## Список ресурсов

`GET /clip/v2/resource` отдаёт **все** ресурсы одним ответом, у каждого есть `type`.
В спецификации v2 типов около сорока: `bridge`, `bridge_home`, `device`, `device_power`,
`device_software_update`, `light`, `light_level`, `grouped_light`, `grouped_light_level`,
`room`, `zone`, `scene`, `smart_scene`, `entertainment`, `entertainment_configuration`,
`button`, `relative_rotary`, `motion`, `motion_area_candidate`, `motion_area_configuration`,
`temperature`, `contact`, `tamper`, `camera_motion`, `bell_button`, `geolocation`,
`homekit`, `matter`, `matter_fabric`, `zigbee_connectivity`, `zigbee_device_discovery`,
`behavior_script`, `behavior_instance`, `speaker`, `service_group`.

На нашем бридже (BSB002, прошивка 1.78) реально встречались: `bridge`, `bridge_home`,
`device`, `device_software_update`, `light`, `grouped_light`, `room`, `zone`, `scene`,
`entertainment`, `entertainment_configuration`, `motion_area_candidate`, `geolocation`,
`homekit`, `matter`, `matter_fabric`, `zigbee_connectivity`, `zigbee_device_discovery`,
`behavior_instance`, `behavior_script` — плюс тип **`clip`**, которого в спецификации нет.
Остальные типы есть в спеке, но на этом бридже не встречались (нет таких устройств).

Пара замечаний по возможностям: `behavior_*` (автоматизации бриджа) на момент написания
можно только читать/частично обновлять — создание новых поведений закрыто; события
(`/eventstream`) доступны только в локальном API, в Cloud API их нет.

## Устройства и их сервисы

`GET /device` — физические устройства; у каждого есть `services[]` с парами
`rtype`/`rid`. Сервис нужного типа — это и есть адрес ресурса: `rtype: "light"` +
`rid` → `GET /clip/v2/resource/light/<rid>`. На практике:

```json
{"id":"0799ba38-…","product_data":{"product_name":"Hue color lamp"},
 "services":[{"rtype":"light","rid":"5d6daa3a-…"}]}
```

Тот же `rid` виден и в `GET /light`, поэтому для ламп проще сразу запрашивать `/light`.
`/device` полезен, когда нужно понять, из чего состоит устройство (лампа + датчик +
кнопка могут быть одним девайсом) или когда у сервиса нет «своего» списка.

## Свет

`GET /light` → массив; полезные поля:

```json
{"id":"<uuid>","id_v1":"/lights/5","metadata":{"name":"Living room lamp"},
 "on":{"on":true},
 "dimming":{"brightness":60.0,"min_dim_level":0.1},
 "color":{"xy":{"x":0.5062,"y":0.4436},
          "gamut":{"red":{...},"green":{...},"blue":{...}},"gamut_type":"C"},
 "color_temperature":{"mirek":null,"mirek_valid":false,
                      "mirek_schema":{"mirek_minimum":153,"mirek_maximum":500}},
 "effects":{"effect_values":["no_effect","candle",...]},
 "effects_v2":{"action":{"effect_values":[...]}},
 "signaling":{"signal_values":["no_signal","on_off","on_off_color","alternating"]},
 "alert":{"action_values":["breathe"]},
 "mode":"normal"}
```

Основные feature-объекты, которыми управляют: `on`, `dimming`, `color_temperature`,
`color`. Признак цветной лампы — наличие `color` и `color_temperature`; у белых их нет
вообще. `color.xy` — координаты CIE 1931 в диапазоне 0..1 (например, фиолетовый ≈
`x 0.4605, y 0.2255`); у каждой лампы своя `gamut`, за её пределы значения клампятся.
`mode` бывает `normal` и `streaming` (но во время стрима остаётся `normal` — не индикатор).

PUT-поля: `on`, `dimming`, `dimming_delta`, `color`, `color_temperature`,
`color_temperature_delta`, `dynamics`, `alert`, `signaling`, `effects_v2`, `mode`.

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/light/<id>" -H "$H" \
  -H 'Content-Type: application/json' \
  -d '{"on":{"on":true},"dimming":{"brightness":60.0},
       "color":{"xy":{"x":0.70,"y":0.30}},"dynamics":{"duration":400}}'
```

Проверенные наблюдения:

- `dynamics.duration` (мс) — плавный переход; при `duration` ≈ интервалу между командами
  свет идёт «ступеньками», при `duration ≈ 2× интервал` — волной;
- `dynamics.duration` **не сохраняется между запросами** (проверено на v2: после
  `duration: 5000` следующий запрос без `dynamics` идёт быстро, как после `0`) —
  дефолт ~400 мс, передавать явно в каждом запросе;
- если в одном запросе указать и `color.xy`, и `color_temperature.mirek`, применяется
  **xy** (официальное правило, проверено: после такого запроса `mirek` = `null`,
  `mirek_valid: false`); отдельные запросы просто применяются по очереди;
- выключенная лампа сохраняет последние `bri`/`xy`; следующее включение их применит;
- `dimming.brightness`: значения у самого нуля (проверено: 0 и 0.05, 0.15 при
  `min_dim_level 0.1`) сохраняются как **0** — лампа остаётся `on: true`, но не светит;
  readback квантуется (запросили `5` → вернулось `5.14`), так что сравнивать значения
  на равенство нельзя.

## Группы

`PUT /grouped_light/<id>` — комната или зона одной командой. Поддерживает `on`,
`dimming`, `dimming_delta`, `color`, `color_temperature` (+delta), `alert`, `signaling`,
`dynamics`. Связь: `room`/`zone` → `services[].rtype == "grouped_light"` → его `rid`.
Важно: `grouped_light` — **≤1 команда/с**.

Разница между комнатой и зоной:

- `room` группирует **устройства** (`children[]` → `rtype: "device"`); устройство может
  быть только в одной комнате;
- `zone` группирует **сервисы** (например, лампы) и без ограничений: один сервис может
  быть в нескольких зонах.

Поэтому «все лампы в комнате» и «все лампы в зоне» — разные множества, и id у них разные.

## Сцены

`GET /scene` → `actions[]`, `palette.color[]` (до 9 цветов), `speed` (0..1),
`auto_dynamic` (bool), `status.active` (`inactive`/`static`/`dynamic_palette`).

Включить:

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/scene/<id>" -H "$H" \
  -H 'Content-Type: application/json' \
  -d '{"recall":{"action":"dynamic_palette","duration":1000}}'
```

`recall.action`: `active`, `static`, `dynamic_palette`; `duration` — переход в мс.
`dynamic_palette` заставляет бридж сам переливать цвета из палитры сцены (экономит запросы).

## Зоны развлечений

`GET /entertainment_configuration` → `metadata.name`, `configuration_type`
(`music`/`screen`/`monitor`/`3dspace`/`other`), `status` (`active`/`inactive`),
`light_services[]` (id ламп), `channels[]` (`channel_id`, `position.{x,y,z}` в −1..1,
`members[].service.rid` → ресурс `entertainment`), `locations.service_locations[]`
(`equalization_factor`).

Связь «канал → лампа»: у `entertainment`-ресурса есть `renderer_reference.rid` = id лампы.

`PUT /entertainment_configuration/<id>` `{"action":"start"}` / `{"action":"stop"}`.
В GET есть `status` (`active`/`inactive`) и `active_streamer` — кто именно стримит
(application id). Один стрим на зону.

Позиции каналов задаются в системе координат относительно **экрана и положения
пользователя** (их выставляет приложение Hue при создании зоны) — это и есть основа
для пространственных эффектов: «слева», «справа», «за спиной».

Если зона одна, приложение может использовать её по умолчанию; если их несколько —
дать пользователю выбрать по имени; если зон нет — отправить его в приложение Hue
(диплинки есть в `references/streaming.md`).

## Эффекты `effects_v2`

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/light/<id>" -H "$H" \
  -H 'Content-Type: application/json' \
  -d '{"on":{"on":true},"dimming":{"brightness":60.0},
       "effects_v2":{"action":{"effect":"prism","parameters":{"speed":0.5}}}}'
```

Параметры: `color.xy`, `color_temperature.mirek`, `speed` (0..1). Снять — `"effect":"no_effect"`.
Статус читается из `effects_v2.status` (там же бридж показывает подставленные параметры).

Проверено на цветной лампе (gamut C):

| эффект | как выглядит |
|---|---|
| `prism` | градиентные переливы — лучший |
| `cosmos` | глубокие синие переливы — тоже топ |
| `sparkle` | вспышки с затуханием |
| `enchant` | от яркого к тусклому + вспышка в конце |
| `candle` | слабое мерцание, малая глубина; хорош как фон |
| `fire` | при `speed 0.5` почти как `candle`; раскрывается при `speed 1.0` + насыщенный `color` |
| `opal` | градиенты + затухание, без «изюминки» |
| `glisten` | похож на `sparkle`/`opal` |
| `underwater` | лучше в дефолтном синем, зелёный не идёт |
| `sunbeam` | статичный свет, без динамики |

Важно: снятие эффекта (`no_effect`) не гасит лампу; `on` остаётся `true`.

## signaling (анимация силами бриджа)

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/light/<id>" -H "$H" \
  -H 'Content-Type: application/json' \
  -d '{"signaling":{"signal":"alternating",
                    "colors":[{"xy":{"x":0.70,"y":0.30}},{"xy":{"x":0.15,"y":0.06}}],
                    "duration":5000}}'
```

- поле называется **`colors`** (в OpenAPI-спеке ошибочно `color`; с `color` бридж отвечает
  `invalid attribute value (.signaling)`);
- `signal`: `on_off`, `on_off_color`, `alternating`, `no_signal`;
- `duration` обязателен всегда, включая `no_signal`; шаг — 1 секунда;
- белые лампы поддерживают только `on_off`;
- статус: `signaling.status {signal, estimated_end, colors}`;
- signaling **включает** лампу и оставляет её включённой после окончания.

## alert

```sh
curl -sk -X PUT "https://$HUE_BRIDGE/clip/v2/resource/light/<id>" -H "$H" \
  -H 'Content-Type: application/json' -d '{"alert":{"action":"breathe"}}'
```

Короткое «дыхание» (2 вспышки), лампа остаётся в прежнем состоянии.

## Eventstream (SSE)

```sh
curl -skN "https://$HUE_BRIDGE/eventstream/clip/v2" -H "$H" -H 'Accept: text/event-stream'
# id: 1770343753:0
# data: [{"creationtime":"...","data":[{...}],"id":"...","type":"update"}]
```

События `add/delete/error/update` по ресурсам. Бридж отправляет контейнеры не чаще
**1 раза в секунду**: если свойство менялось дважды, придёт только последнее состояние,
а изменения нескольких ресурсов склеиваются в один контейнер. На HTTP/1.1 для SSE нужен
отдельный сокет; предпочтителен HTTP/2 (мультиплексирование в одном соединении). `If-None-Match: <unix>:0` — догнать
пропущенное; буфер живёт минуты, о пропусках бридж не сообщает. Полезно, чтобы замечать
вмешательство других приложений.

## Тонкости адресации

- В официальной документации встречаются пути **без** `/resource` — это опечатки.
  Встречались дважды: `/clip/v2/device/<id>` (смена имени устройства) и
  `/clip/v2/entertainment_configuration/<id>` (старт стрима). Правильно:
  `/clip/v2/resource/device/<id>` и `/clip/v2/resource/entertainment_configuration/<id>`
  — префикс `/resource` обязателен.
- `mirek` ↔ кельвины: `mirek = 1 000 000 / K`. 2000 K = 500 mirek (тёплый),
  6500 K ≈ 153 mirek (холодный). Реальный диапазон — `mirek_schema` лампы.
- `xy` вне `gamut` лампы не ошибка: бридж подставит ближайший достижимый цвет.

## Миграция с v1: что важно помнить

- `username` переименован в **application key** и переехал из пути в заголовок
  `hue-application-key`; тот же ключ из v1 продолжает работать.
- Идентификаторы теперь **UUID**; временно в ресурсах есть `id_v1` (например
  `/lights/21`) для разовой миграции сохранённых id. Поле временное и будет убрано,
  часть ресурсов v1-эквивалента не имеет — код должен переживать отсутствие `id_v1`.
- **Коды ответа**: v1 отдавал `200` даже при ошибке (ошибку искали в теле), v2 отдаёт
  нормальные HTTP-коды (`401` — плохой ключ, `404` — нет ресурса).
- Единицы стали осмысленными: яркость в процентах (было 0..254), температура в °C,
  время в секундах/мс.
- Сцены: вместо `PUT /groups/<id>/action {"scene": ...}` теперь
  `PUT /resource/scene/<id>` с `{"recall":{"action":"active"}}` или `"dynamic_palette"`.
- Группы: `room` группирует **устройства**, `zone` — **сервисы**; у обеих есть
  `children[]` и `services[]`, сервис `grouped_light` управляет группой.
- Rule engine в v2 нет; вместо него `behavior_*`, но создавать свои поведения нельзя.

## Ошибки и лимиты

- Ответы v2: HTTP 200 + `{"errors":[...],"data":[...]}` — проверять тело.
- Коды: `401/403/404/405/406/409/429/500/503/507`.
- **403 на `/clip/v2/...` с HTML-страницей nginx** = неверный/отозванный ключ
  (не «API нет»). JSON-ошибки авторизации бридж не отдаёт.
- `429 TooManyRequests` — троттлинг. Официальные лимиты: **≤10 команд/с** к `/light`
  и **≤1 команды/с** к `/grouped_light`; длительный поток частых обновлений через REST
  не предусмотрен — для этого Entertainment streaming.
- `{"error":{"type":901,"description":"Internal error, 503"}}` — **перегрузка бриджа**:
  буфер ZigBee-очереди переполнен, команда отброшена. Реакция — снизить темп и backoff.
  Задержки и throughput — см. `references/performance.md`.
- RTT до бриджа по HTTPS ~100 мс (проверено: 0.097–0.103 с).
