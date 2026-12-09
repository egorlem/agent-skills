# Карта эндпоинтов Hue CLIP API

Источник: Hue CLIP API v2 (OpenHue OpenAPI spec).
Операций: 133. Сгенерировано скриптом `scripts/gen_endpoint_map.py`;
машиночитаемая версия — `references/endpoints.json`.

Все пути v2 требуют заголовок `hue-application-key` и `https://<bridge>`.
Протокол стриминга (DTLS) в REST-спеке отсутствует — см. `references/streaming.md`.


## (all resources)

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource` | `getResources` | List resources | — |

## auth

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| POST | `/api` | `authenticate` | Authenticate | devicetype, generateclientkey |

## behavior_instance

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/behavior_instance` | `getBehaviorInstances` | List behavior instance. | — |
| GET | `/clip/v2/resource/behavior_instance/{behaviorInstanceId}` | `getBehaviorInstance` | Get behavior instance. | — |
| PUT | `/clip/v2/resource/behavior_instance/{behaviorInstanceId}` | `updateBehaviorInstance` | Update behavior instance. | type, enabled, configuration, metadata |

## behavior_script

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/behavior_script` | `getBehaviorScripts` | List behavior script. | — |
| GET | `/clip/v2/resource/behavior_script/{behaviorScriptId}` | `getBehaviorScript` | Get behavior script. | — |
| PUT | `/clip/v2/resource/behavior_script/{behaviorScriptId}` | `updateBehaviorScript` | Update behavior script. | type |

## bell_button

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/bell_button` | `getBellButtons` | List bell buttons. | — |
| GET | `/clip/v2/resource/bell_button/{bellButtonId}` | `getBellButton` | Get bell button. | — |
| PUT | `/clip/v2/resource/bell_button/{bellButtonId}` | `updateBellButton` | Update bell button. | type |

## bridge

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/bridge` | `getBridges` | List bridges | — |
| GET | `/clip/v2/resource/bridge/{bridgeId}` | `getBridge` | Get bridge | — |
| PUT | `/clip/v2/resource/bridge/{bridgeId}` | `updateBridge` | Update bridge | type |

## bridge_home

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/bridge_home` | `getBridgeHomes` | List bridge homes. | — |
| GET | `/clip/v2/resource/bridge_home/{bridgeHomeId}` | `getBridgeHome` | Get bridge home. | — |

## button

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/button` | `getButtons` | List buttons. | — |
| GET | `/clip/v2/resource/button/{buttonId}` | `getButton` | Get button. | — |
| PUT | `/clip/v2/resource/button/{buttonId}` | `updateButton` | Update button. | type, metadata, button |

## camera_motion

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/camera_motion` | `getCameraMotions` | List camera motion sensors. | — |
| GET | `/clip/v2/resource/camera_motion/{cameraMotionId}` | `getCameraMotion` | Get camera motion. | — |
| PUT | `/clip/v2/resource/camera_motion/{cameraMotionId}` | `updateCameraMotion` | Update camera motion. | type, enabled |

## contact

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/contact` | `getContacts` | List contact sensors. | — |
| GET | `/clip/v2/resource/contact/{contactId}` | `getContact` | Get contact sensor. | — |
| PUT | `/clip/v2/resource/contact/{contactId}` | `updateContact` | Update contact sensor. | type, enabled |

## convenience_area_motion

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/convenience_area_motion` | `getConvenienceAreaMotions` | List convenience area motion sensors. | — |
| GET | `/clip/v2/resource/convenience_area_motion/{convenienceAreaMotionId}` | `getConvenienceAreaMotion` | Get convenience area motion. | — |
| PUT | `/clip/v2/resource/convenience_area_motion/{convenienceAreaMotionId}` | `updateConvenienceAreaMotion` | Update convenience area motion. | type, enabled |

## device

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/device` | `getDevices` | List devices | — |
| DELETE | `/clip/v2/resource/device/{deviceId}` | `deleteDevice` | Delete Device | — |
| GET | `/clip/v2/resource/device/{deviceId}` | `getDevice` | Get device | — |
| PUT | `/clip/v2/resource/device/{deviceId}` | `updateDevice` | Update device | type, metadata, identify, usertest |

## device_power

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/device_power` | `getDevicePowers` | List device powers | — |
| GET | `/clip/v2/resource/device_power/{deviceId}` | `getDevicePower` | Get device power | — |

## device_software_update

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/device_software_update` | `getDeviceSoftwareUpdates` | List device software update. | — |
| GET | `/clip/v2/resource/device_software_update/{deviceSoftwareUpdateId}` | `getDeviceSoftwareUpdate` | Get device software update. | — |
| PUT | `/clip/v2/resource/device_software_update/{deviceSoftwareUpdateId}` | `updateDeviceSoftwareUpdate` | Update device software update. | type, install |

## entertainment

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/entertainment` | `getEntertainments` | List entertainment. | — |
| GET | `/clip/v2/resource/entertainment/{entertainmentId}` | `getEntertainment` | Get entertainment. | — |
| PUT | `/clip/v2/resource/entertainment/{entertainmentId}` | `updateEntertainment` | Update entertainment. | type |

## entertainment_configuration

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/entertainment_configuration` | `getEntertainmentConfigurations` | List entertainment configuration. | — |
| GET | `/clip/v2/resource/entertainment_configuration/{entertainmentConfigurationId}` | `getEntertainmentConfiguration` | Get entertainment configuration. | — |
| PUT | `/clip/v2/resource/entertainment_configuration/{entertainmentConfigurationId}` | `updateEntertainmentConfiguration` | Update entertainment configuration. | type, metadata, configuration_type, action |

## eventstream

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/eventstream/clip/v2` | `getEventStream` | Get Events. | — |

## geofence_client

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/geofence_client` | `getGeofenceClients` | List geofence client. | — |
| GET | `/clip/v2/resource/geofence_client/{geofenceClientId}` | `getGeofenceClient` | Get geofence client. | — |
| PUT | `/clip/v2/resource/geofence_client/{geofenceClientId}` | `updateGeofenceClient` | Update geofence client. | type, name, is_at_home |

## geolocation

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/geolocation` | `getGeolocations` | List geolocation. | — |
| GET | `/clip/v2/resource/geolocation/{geolocationId}` | `getGeolocation` | Get geolocation. | — |
| PUT | `/clip/v2/resource/geolocation/{geolocationId}` | `updateGeolocation` | Update geolocation. | type |

## grouped_light

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/grouped_light` | `getGroupedLights` | List grouped lights | — |
| GET | `/clip/v2/resource/grouped_light/{groupedLightId}` | `getGroupedLight` | Get grouped light | — |
| PUT | `/clip/v2/resource/grouped_light/{groupedLightId}` | `updateGroupedLight` | Update grouped light | type, on, dimming, dimming_delta, color_temperature, color_temperature_delta, color, alert, signaling, dynamics |

## grouped_light_level

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/grouped_light_level` | `getGroupedLightLevels` | List grouped light level sensors. | — |
| GET | `/clip/v2/resource/grouped_light_level/{groupedLightLevelId}` | `getGroupedLightLevel` | Get grouped light level. | — |
| PUT | `/clip/v2/resource/grouped_light_level/{groupedLightLevelId}` | `updateGroupedLightLevel` | Update grouped light level. | type |

## grouped_motion

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/grouped_motion` | `getGroupedMotions` | List grouped motion sensors. | — |
| GET | `/clip/v2/resource/grouped_motion/{groupedMotionId}` | `getGroupedMotion` | Get grouped motion. | — |
| PUT | `/clip/v2/resource/grouped_motion/{groupedMotionId}` | `updateGroupedMotion` | Update grouped motion. | type |

## homekit

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/homekit` | `getHomekits` | List HomeKit. | — |
| GET | `/clip/v2/resource/homekit/{homekitId}` | `getHomekit` | Get homekit. | — |
| PUT | `/clip/v2/resource/homekit/{homekitId}` | `updateHomekit` | Update homekit. | type, action |

## light

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/light` | `getLights` | List lights. | — |
| GET | `/clip/v2/resource/light/{lightId}` | `getLight` | Get light | — |
| PUT | `/clip/v2/resource/light/{lightId}` | `updateLight` | Update light | type, on, dimming, dimming_delta, color_temperature, color_temperature_delta, color, dynamics, alert, signaling, mode, gradient, effects, effects_v2, timed_effects, powerup |

## light_level

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/light_level` | `getLightLevels` | List light levels. | — |
| GET | `/clip/v2/resource/light_level/{lightId}` | `getLightLevel` | Get light | — |
| PUT | `/clip/v2/resource/light_level/{lightId}` | `updateLightLevel` | Update light | type, enabled |

## matter

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/matter` | `getMatters` | List Matter. | — |
| GET | `/clip/v2/resource/matter/{matterId}` | `getMatter` | Get matter. | — |
| PUT | `/clip/v2/resource/matter/{matterId}` | `updateMatter` | Update matter. | type, action |

## matter_fabric

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/matter_fabric` | `getMatterFabrics` | List Matter fabric. | — |
| GET | `/clip/v2/resource/matter_fabric/{matterFabricId}` | `getMatterFabric` | Get matter fabric. | — |
| PUT | `/clip/v2/resource/matter_fabric/{matterFabricId}` | `updateMatterFabric` | Update matter fabric. | type |

## motion

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/motion` | `getMotionSensors` | List motion sensors. | — |
| GET | `/clip/v2/resource/motion/{motionId}` | `getMotionSensor` | Get motion sensor. | — |
| PUT | `/clip/v2/resource/motion/{motionId}` | `updateMotionSensor` | Update Motion Sensor | type, enabled, sensitivity |

## motion_area_candidate

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/motion_area_candidate` | `getMotionAreaCandidates` | List motion area candidates. | — |
| GET | `/clip/v2/resource/motion_area_candidate/{motionAreaCandidateId}` | `getMotionAreaCandidate` | Get motion area candidate. | — |
| PUT | `/clip/v2/resource/motion_area_candidate/{motionAreaCandidateId}` | `updateMotionAreaCandidate` | Update motion area candidate. | type |

## motion_area_configuration

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/motion_area_configuration` | `getMotionAreaConfigurations` | List motion area configurations. | — |
| GET | `/clip/v2/resource/motion_area_configuration/{motionAreaConfigurationId}` | `getMotionAreaConfiguration` | Get motion area configuration. | — |
| PUT | `/clip/v2/resource/motion_area_configuration/{motionAreaConfigurationId}` | `updateMotionAreaConfiguration` | Update motion area configuration. | type, enabled |

## relative_rotary

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/relative_rotary` | `getRelativeRotaries` | List relative rotary controls. | — |
| GET | `/clip/v2/resource/relative_rotary/{relativeRotaryId}` | `getRelativeRotary` | Get relative rotary. | — |
| PUT | `/clip/v2/resource/relative_rotary/{relativeRotaryId}` | `updateRelativeRotary` | Update relative rotary. | type |

## room

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/room` | `getRooms` | List rooms | — |
| POST | `/clip/v2/resource/room` | `createRoom` | Create room | type, children, metadata |
| DELETE | `/clip/v2/resource/room/{roomId}` | `deleteRoom` | Delete room | — |
| GET | `/clip/v2/resource/room/{roomId}` | `getRoom` | Get room. | — |
| PUT | `/clip/v2/resource/room/{roomId}` | `updateRoom` | Update room | type, children, metadata |

## scene

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/scene` | `getScenes` | List scenes | — |
| POST | `/clip/v2/resource/scene` | `createScene` | Create a new scene | type, actions, metadata, group, palette, speed, auto_dynamic |
| DELETE | `/clip/v2/resource/scene/{sceneId}` | `deleteScene` | Delete a scene | — |
| GET | `/clip/v2/resource/scene/{sceneId}` | `getScene` | Get a scene | — |
| PUT | `/clip/v2/resource/scene/{sceneId}` | `updateScene` | Update a scene | type, actions, recall, metadata, palette, speed, auto_dynamic |

## security_area_motion

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/security_area_motion` | `getSecurityAreaMotions` | List security area motion sensors. | — |
| GET | `/clip/v2/resource/security_area_motion/{securityAreaMotionId}` | `getSecurityAreaMotion` | Get security area motion. | — |
| PUT | `/clip/v2/resource/security_area_motion/{securityAreaMotionId}` | `updateSecurityAreaMotion` | Update security area motion. | type, enabled |

## service_group

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/service_group` | `getServiceGroups` | List service group. | — |
| GET | `/clip/v2/resource/service_group/{serviceGroupId}` | `getServiceGroup` | Get service group. | — |
| PUT | `/clip/v2/resource/service_group/{serviceGroupId}` | `updateServiceGroup` | Update service group. | type, services |

## smart_scene

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/smart_scene` | `getSmartScenes` | List smart scenes | — |
| POST | `/clip/v2/resource/smart_scene` | `createSmartScene` | Create a new smart scene | type, metadata, group, week_timeslots, transition_duration, recall |
| DELETE | `/clip/v2/resource/smart_scene/{sceneId}` | `deleteSmartScene` | Delete a smart scene | — |
| GET | `/clip/v2/resource/smart_scene/{sceneId}` | `getSmartScene` | Get a smart scene | — |
| PUT | `/clip/v2/resource/smart_scene/{sceneId}` | `updateSmartScene` | Update a smart scene | type, metadata, week_timeslots, transition_duration, recall |

## speaker

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/speaker` | `getSpeakers` | List speaker. | — |
| GET | `/clip/v2/resource/speaker/{speakerId}` | `getSpeaker` | Get speaker. | — |
| PUT | `/clip/v2/resource/speaker/{speakerId}` | `updateSpeaker` | Update speaker. | type |

## tamper

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/tamper` | `getTampers` | List tamper sensors. | — |
| GET | `/clip/v2/resource/tamper/{tamperId}` | `getTamper` | Get tamper sensor. | — |
| PUT | `/clip/v2/resource/tamper/{tamperId}` | `updateTamper` | Update tamper sensor. | type |

## temperature

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/temperature` | `getTemperatures` | List temperatures | — |
| GET | `/clip/v2/resource/temperature/{temperatureId}` | `getTemperature` | Get temperature sensor information | — |
| PUT | `/clip/v2/resource/temperature/{temperatureId}` | `updateTemperature` | Update temperature sensor | type, enabled |

## wifi_connectivity

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/wifi_connectivity` | `getWifiConnectivities` | List WiFi connectivity. | — |
| GET | `/clip/v2/resource/wifi_connectivity/{wifiConnectivityId}` | `getWifiConnectivity` | Get WiFi connectivity. | — |
| PUT | `/clip/v2/resource/wifi_connectivity/{wifiConnectivityId}` | `updateWifiConnectivity` | Update WiFi connectivity. | type |

## zgp_connectivity

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/zgp_connectivity` | `getZgpConnectivities` | List ZGP connectivity. | — |
| GET | `/clip/v2/resource/zgp_connectivity/{zgpConnectivityId}` | `getZgpConnectivity` | Get ZGP connectivity. | — |
| PUT | `/clip/v2/resource/zgp_connectivity/{zgpConnectivityId}` | `updateZgpConnectivity` | Update ZGP connectivity. | type |

## zigbee_connectivity

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/zigbee_connectivity` | `getZigbeeConnectivities` | List zigbee connectivity. | — |
| GET | `/clip/v2/resource/zigbee_connectivity/{zigbeeConnectivityId}` | `getZigbeeConnectivity` | Get zigbee connectivity. | — |
| PUT | `/clip/v2/resource/zigbee_connectivity/{zigbeeConnectivityId}` | `updateZigbeeConnectivity` | Update zigbee connectivity. | type, channel |

## zigbee_device_discovery

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/zigbee_device_discovery` | `getZigbeeDeviceDiscoveries` | List zigbee device discovery. | — |
| GET | `/clip/v2/resource/zigbee_device_discovery/{zigbeeDeviceDiscoveryId}` | `getZigbeeDeviceDiscovery` | Get zigbee device discovery. | — |
| PUT | `/clip/v2/resource/zigbee_device_discovery/{zigbeeDeviceDiscoveryId}` | `updateZigbeeDeviceDiscovery` | Update zigbee device discovery. | type, action |

## zone

| Метод | Путь | operationId | Что делает | Тело запроса |
|---|---|---|---|---|
| GET | `/clip/v2/resource/zone` | `getZones` | List zones | — |
| POST | `/clip/v2/resource/zone` | `createZone` | Create zone | type, children, metadata |
| DELETE | `/clip/v2/resource/zone/{zoneId}` | `deleteZone` | Delete Zone | — |
| GET | `/clip/v2/resource/zone/{zoneId}` | `getZone` | Get Zone. | — |
| PUT | `/clip/v2/resource/zone/{zoneId}` | `updateZone` | Update Zone | type, children, metadata |
