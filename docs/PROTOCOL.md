# MTS FogPlay — протокол клиента (результат RE)

Источник: `ClientFogplayTV.apk` (ru.mts.fogplay*, lh.*), jadx 1.5.7.
Дата: 2026-11-25. Все эндпоинты взяты из кода, не из живого трафика.

## 1. Базовые URL

| Что | URL |
|---|---|
| REST API | `https://fogplay.mts.ru` |
| Контент (JSON-каталоги) | `http://api-devices.fogplay.mts.ru/` |
| Сигналинг (STOMP over WS) | `wss://remoteplay.mts.ru/ws/` |
| Логи сервера | `https://remoteplay.mts.ru/log/rds` |
| Оплата | Tinkoff `https://securepay.tinkoff.ru/...` |

## 2. Авторизация (MTS-аккаунт)

Все `application/json`, заголовок `Accept: application/json`.

1. `POST /api/login/mts-phone/`
   Тело: `{ "phone": "79xxxxxxxxx", "appId": <str>, "deviceId": <str>, "agreement": true, "subscribe": true }`
   Ответ: `{ "form": "otp"|"captcha"|null, "invalidCount": int|null, "phone": [str]|null, "image": <captcha img>|null }`
2. `POST /api/login/mts-captcha/` — `{ "code": str, "deviceId": str, "appId": str }` (если сервер прислал капчу)
3. `POST /api/login/mts-otp/`
   Тело: `{ "code": "1234", "deviceId": str, "deviceName": "Manufacturer-DEVICE", "appId": str }`
   Ответ: `{ "success": bool, "token": str, "form": str|null, "image": str|null, "invalidCount": int|null }`
4. `POST /api/login/logout/` — `{ "deviceId": str, "appId": str }` + **auth-заголовок с токеном**
5. `GET /api/login/user-info/`, `GET /api/login/device-list/` — с auth-заголовком

> TODO(верификация): имя auth-заголовка и способ генерации `appId`/`deviceId` — в `Request_extKt.addAuthHeader` и `j3.f.k/f.i`.

## 3. Каталог / контент

| Запрос | Endpoint | Ответ |
|---|---|---|
| Конфиг | `GET /api/config/` | `ClientConfigResponse` (цены, фичи) |
| Игры | `GET /api/content/games/?...` (search, genre, page, gamepad=1 ...) | `List<FogplayGame>` |
| Игра | `GET /api/content/game/?id=` | `GameInfoResponse` |
| Библиотека | `GET /api/content/library/?...` | `List<FogplayGame>` |
| High demand | `GET /api/content/high-demand/` | `List<HighDemandInfo>` |
| Компьютеры | `GET /api/content/computer/?app=&version=&game_id=&turnIp=&page=` | `ComputersResponse` |
| Авто-подбор | `GET /api/content/computer-auto/?app=&version=&game_id=&no_cache=&turnIp=&steamacc=` | `AutoCandidatesResponse` |
| Промокоды | `GET /api/content/promo-codes/` | `List<FogplayPromoCode>` |
| STUN | `GET /api/content/stun-servers/` | `BestServersResponse` |
| Отзывы | `POST /api/order/review/` | — |
| TV-каналы | `GET http://api-devices.fogplay.mts.ru/channels_free.json` | `TvChannelResponse` |
| Популярные игры | `GET .../games_popular.json` | `List<GameResponse>` |
| KION | `GET .../movies_*.json`, `serials_*.json` | `KionContentResponse` |

> **Обязательные query `app` и `version`** (проверено на живом сервере):
> `GET /api/content/computer/`, `/api/content/computer-auto/` и
> `POST /api/order/create/` отвечают `400 {"name":"Bad Request","message":
> "Отсутствуют обязательные параметры: app, version","code":0,"status":400}`,
> если этих параметров нет в query. В Android их шлет
> `FogplayApiEnvironment` (`appId` = `"android:" + packageName`,
> `appVersion` = `PackageInfo.versionName`) — см.
> `ComputersRetrofitService.getComputers` и `CheckoutRetrofitService.createOrder`.
> `GET /api/config/` требует только `app`. Эндпоинты контента на
> `api-devices` (игры, каналы) — без них.
>
> **Значение `app` сверяется по белому списку** (проверено живыми
> запросами к `/api/content/games/`, 2026-11-27): `android:ru.mts.fogplay`
> → 200; `tvos:ru.mts.fogplay`, `tvos:ru.mts.fogplay.tvos` и `ru.mts.fogplay`
> без префикса → `403 {"name":"Forbidden","message":"","code":0,"status":403}`.
> `version` и `device_manufacturer` сервер не проверяет. Порт шлёт
> `android:ru.mts.fogplay` во всех запросах к `fogplay.mts.ru`, включая
> авторизацию (`APIClientIdentity.serverAcceptedApp`).

`FogplayGame`: `{ id:int, min_price:float, saves_online:str, name:str, images:[str], metacritic_score:int?, description:str?, gamepad:str }`

## 4. Создание игровой сессии (order)

`POST /api/order/create/` query-параметры:

```
computerId:int, tariffId:int, app:str, version:str,
device_manufacturer:str, device_brand:str, device_model:str, device_uid:str?,
is_tv:1, gameId:int?, steamacc:int?, is_yandex_tv:int?,
gamepad_type:str?, sber_device_id:str?, auto:int?, auto_attempt:int?,
gamepadModel:str?, network:str?, card_only:int?, second:int?
```

Тело ответа (`CreateOrderBody`):
```json
{
  "orderId": 123, "url": "<session-id / base-url стрима>",
  "status": int, "hasBooked": int?, "thisComputerAlreadyBooked": bool?,
  "paymentUrl": str?, "paymentAmount": str?, "useQr": bool?, "useSubscribeQr": bool?,
  "timeoutMinute": int?, "merchantId": str?, "requestKey": str?, "serviceFee": str?,
  "error": str?, "errorCode": str?, "errorSystem": str?,
  "payError": str?, "payErrorDescription": str?
}
```

Дальнейшее:
- `GET /api/order/status/?id=<orderId>` — `OrderStatusResponse`
- `GET /api/order/get-active-sessions/`
- `GET /api/order/history/`
- `POST /api/order/finish-session/` — `{...}`

## 5. Сигналинг: STOMP 1.2 поверх WebSocket

URL: `wss://remoteplay.mts.ru/ws/` (Android-клиент: NaikSoftware StompClient, пакеты `ai/di/u9/d9/n9`).

**Идентификаторы:**
- `sessionId` — строка из ответа `order/create` (поле `url`), используется как есть в топиках.
- `clientHash = sessionId + random5`, где `random5` — 5 символов из `0123456789qwertyuiopasdfghjklzxcvbnm` (`SecureRandom`).

**Адресация:**
- Подписка клиента: `SUBSCRIBE /topic/{clientHash}/client`
- Отправка клиента: `SEND destination:/topic/{sessionId}/server`, заголовки `content-type: application/json`, `client-hash: {clientHash}`

**Сервер → клиент** (MESSAGE, JSON):
| id | data | Действие клиента |
|---|---|---|
| `init` | JSON-**строка** с массивом ICE: `[{"urls":[...]|"url", "username"?, "credential"?}]` | создать PeerConnection, отправить `init_webrtc` |
| `offer` | **base64** `{"type":"offer","sdp":...}` | setRemoteDescription |
| `candidate` | **base64** `{"sdpMLineIndex":n,"candidate":"..."}` | addIceCandidate |
| `connection_info` | `{"status":"invalid_connections_existed"}` | индикация |

**Клиент → сервер** (JSON):
```json
{"id":"init_webrtc","client_hash":"...","limit_fps":60,"control_only":false,"iceTransportPolicy":"all","gamepad":true,"isPS":false}
{"id":"enabled","client_hash":"..."}
{"id":"answer","data":"<base64 {\"type\":\"answer\",\"sdp\":\"...\"}>"}   // строки SDP "a=extmap:5" вырезаются
{"id":"ice_candidate","data":"<base64 {\"candidate\":\"...\"}>"}          // БЕЗ sdpMLineIndex
```

Жизненный цикл (`lh.d0`): connect → onOpen → подписки → onOpen-событие → `enabled` → сервер шлёт `init` → `init_webrtc` → `offer` → `answer` → ICE. Heartbeat библиотеки: 30s/30s (`ai.b`), ping/pong по data channel: `{"id":"ping","ts":N}` ↔ `{"id":"pong","ts":N}`.

## 6. WebRTC

- Factory: `PeerConnectionFactory` + `JavaAudioDeviceModule` (Android) → на tvOS: `RTCAudioSession`/`RTCPeerConnectionFactory` с `audioDeviceModule` отключённым (только приём).
- RTCConfiguration: `SdpSemantics=UNIFIED_PLAN`, `BundlePolicy=BALANCED`, `RtcpMuxPolicy=REQUIRE`, `TcpCandidatePolicy=DISABLED`, `IceTransportsType=ALL` (или RELAY при `relay_only`), `KeyType=ECDSA`, `iceCandidatePoolSize=0`.
- MediaConstraints: `DtlsSrtpKeyAgreement=true`; legacy `OfferToReceiveAudio/Video=true` (актуальны для offer-стороны; клиент — answerer).
- **Предпочтительный кодек — H.265**: в SDP payload-type'ы `H265` переносятся в начало `m=video`; `ISAC` удаляется из `m=audio`. Field trial: `WebRTC-IntelVP8/Enabled/WebRtcLowLatencyReceive/min_playout_ms:0,max_playout_ms:150,max_decode_queue_size:3,drop_late_frames:0,max_late_ms:100/`.
- Треки: **receive-only** video+audio от сервера (`onAddStream` → `videoTracks[0]` → sinks).
- **DataChannel создаёт сервер** (`onDataChannel`), клиент регистрирует observer; сообщения — текстовые JSON.
- Ответные сообщения data channel: `ping/pong`, `stats` (`{fps, preset, resolutions:[[w,h]], encodefull, gpu_usage}`), `clients` (`{allowed:bool, <id>:{master,input}}`), `keyboard_locale_response` (`currentLocale`), `gamepad_notification` (`index, large_motor, small_motor`).

## 7. Протокол ввода (data channel, JSON)

Обёртка клавиатуры/мыши: `{"id":<event>,"data":{...}}`

| id | data | Комментарий |
|---|---|---|
| `keydown` / `keyup` | `{"code":"KeyA","ctrlKey":false,"shiftKey":false,"altKey":false}` | `code` — KeyboardEvent.code |
| `mousedown` / `mouseup` | `{"button":0\|1\|2}` | 0=left,2=right |
| `mousemove` | `{"width":W,"height":H,"frameWidth":w,"frameHeight":h,"x":X,"y":Y,"controls_type":"default"}` | абсолютные координаты в кадре |
| `mousewheel` | `{"dy":N}` | |
| `unicode_input` | `{"input":"<base64 UTF-16LE>"}` | ввод текста |
| `keyboard_locale_info_request` | `{"id":"keyboard_locale_info_request"}` | запрос раскладки |
| `gamepad` | `{"id":"gamepad","index":N,"isPS":bool,"state":{"buttons":[...],"axes":[...],"rightTrigger":d,"leftTrigger":d}}` | состояние геймпада |

Входящие: `gamepad_notification` → вибрация (`index, large_motor, small_motor`).

## 8. Стейт-машина сессии (`sh.u`)

`Pairing → Connecting → Connected → Disconnect → Finished` (+ `State`, `Ping` события).
- `init(sessionId, controlOnly, maxPower, attempt, gamepad, isPS)`: `iceTransportPolicy = (maxPower>1 && attempt>=maxPower) ? "relay_only" : "all"`.
- Ретраи: до `attempt` попыток с backoff (`retryConnect`), затем ошибка.
- `disconnect(reason)`: закрывает data channel, PC, factory, audio; `finish-session` на бэненде.
- Keep-alive: `enabled` через 5 c, отложенный `checkConnectionsIsClosed` через 7 c.

## 9. Что нужно доснять с живого трафика (TODO)
- [ ] Имя и формат auth-заголовка токена.
- [ ] Значения `appId` (вероятно константа приложения) и алгоритм `deviceId` (UUID в хранилище?).
- [ ] Значения query `app`, `version`, `gamepad_type`, `gamepadModel`, `network` для tvOS-клиента.
- [ ] Точный ответ `/api/order/create/` — является ли `url` полным URL или session id; как формируется STOMP-адрес из него.
- [ ] Формат ICE-серверов из `init` (TURN логины/пароли, срок жизни).
- [ ] Поддерживает ли сервер H.265 в offer и что отвечать на tvOS (вероятно H.264 fallback).
- [ ] Версия STOMP и connect-заголовки (heart-beat, accept-version, host).