/*
 * net_hid.h — Wi-Fi транспорт для krisa37 HID (в дополнение к BLE).
 *
 * Включается флагом сборки -DKRISA_NET. BLE-путь при этом не меняется: Wi-Fi — ещё один
 * источник, который кладёт тот же Packet в ту же очередь (netEnqueue) и проходит ту же
 * привязку по токену (0x10). Поэтому Android, iOS и krisa touch работают как прежде.
 *
 * Два режима, переключаются из приложения командой 0x40 (см. handle в .ino):
 *   0x40 0x00                         — Wi-Fi выключить
 *   0x40 0x01 [ssilen ssid palen pass]— своя точка (AP); без имени — «krisa37-hid»/«krisa3737»
 *   0x40 0x02 ssilen ssid palen pass  — присоединиться к домашней сети (STA)
 * Режим и сеть сохраняются в памяти платы и восстанавливаются при включении.
 *
 * Донгл сам отдаёт страницу тачпада по http://<ip>/ (порт 80) и принимает команды
 * по WebSocket ws://<ip>:81/ (бинарные кадры = те же пакеты, что по BLE). Благодаря
 * этому тачпад работает в Safari на iPhone без сторонних браузеров.
 *
 * Удобство и надёжность:
 *   • mDNS — страница доступна по http://krisa37.local, не нужно знать IP (в AP и STA);
 *   • модем Wi-Fi не засыпает (setSleep(false)) — ниже задержка курсора;
 *   • STA: имя узла «krisa37», авто-переподключение;
 *   • если домашняя сеть не поднялась за ~20 с (неверный пароль и т.п.) — донгл сам
 *     поднимает запасную точку «krisa37-hid», чтобы не остаться без доступа; STA при
 *     этом продолжает попытки и, подключившись, добавляет домашний адрес.
 *
 * Безопасность: страница получает текущий токен привязки платы и авторизуется им,
 * поэтому в режиме AP доступ закрыт паролем сети. В режиме STA (домашний Wi-Fi) любой
 * в этой сети, открыв страницу, получит управление — для недоверенных сетей берите AP.
 */
#pragma once
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>
#include <ESPmDNS.h>

// Реализованы в .ino — объявления, чтобы заголовок можно было включить до их определения.
void netEnqueue(const uint8_t *data, size_t len);   // положить пакет в общую очередь
String netTokenHex();                                // текущий токен привязки hex (или "" если не привязан)
void publishInfo();                                  // обновить строку статуса (INFO) по BLE

static WebServer   netHttp(80);
static WebSocketsServer netWs(81);
static uint8_t     netMode = 0;          // 0 выкл, 1 AP, 2 STA
static bool        netUp = false;        // серверы запущены
static bool        netStaOk = false;     // STA подключилась
static bool        netRescue = false;    // поднята запасная точка (AP) при неудачной STA
static uint32_t    netStaStart = 0;      // millis начала попытки STA
static bool        netMdnsUp = false;
static String      netIp = "";
static String      netSsid = "krisa37-hid", netPass = "krisa3737";

/* Страница тачпада krisa touch — автогенерация из irbis/touch/index.html (tools/gen_net_page.js). */
#include "net_page.h"

static void netHandleRoot() {
  String html = FPSTR(NET_PAGE);
  html.replace("%TOKEN%", netTokenHex());
  netHttp.send(200, "text/html; charset=utf-8", html);
}

static void netWsEvent(uint8_t num, WStype_t type, uint8_t *payload, size_t length) {
  if (type == WStype_BIN && length > 0) netEnqueue(payload, length);
}

static void netStartServers() {
  if (netUp) return;
  netHttp.on("/", netHandleRoot);
  netHttp.onNotFound(netHandleRoot);         // любой адрес → страница тачпада
  netHttp.begin();
  netWs.begin();
  netWs.onEvent(netWsEvent);
  netUp = true;
}

static void netStopServers() {
  if (!netUp) return;
  netWs.disconnect();
  netHttp.close();
  netUp = false;
}

/* mDNS: страница доступна по http://krisa37.local — не нужно знать IP. */
static void netMdnsStart() {
  if (netMdnsUp) MDNS.end();
  netMdnsUp = MDNS.begin("krisa37");
  if (netMdnsUp) { MDNS.addService("http", "tcp", 80); MDNS.addService("ws", "tcp", 81); }
}

/* Применить режим Wi-Fi (0 выкл, 1 AP, 2 STA). Пустые ssid/pass в AP → значения по умолчанию. */
void netApply(uint8_t mode, const String &ssid, const String &pass) {
  netMode = mode; netStaOk = false; netIp = ""; netRescue = false; netStaStart = 0;
  if (ssid.length()) netSsid = ssid;
  if (mode == 2) netPass = pass; else if (pass.length()) netPass = pass;   // для STA пароль как есть
  netStopServers();
  if (netMdnsUp) { MDNS.end(); netMdnsUp = false; }
  WiFi.persistent(false);                    // креды храним сами — не изнашиваем flash
  if (mode == 0) { WiFi.disconnect(true, true); WiFi.mode(WIFI_OFF); return; }
  if (mode == 1) {
    WiFi.mode(WIFI_AP);
    WiFi.softAP(netSsid.c_str(), netPass.length() >= 8 ? netPass.c_str() : "krisa3737");
    WiFi.setSleep(false);                     // без сна модема — ниже задержка курсора
    netIp = WiFi.softAPIP().toString();
    netMdnsStart();
    netStartServers();
  } else if (mode == 2) {
    WiFi.mode(WIFI_STA);
    WiFi.setHostname("krisa37");
    WiFi.setAutoReconnect(true);
    WiFi.begin(netSsid.c_str(), netPass.c_str());   // IP появится после подключения (в netLoop)
    WiFi.setSleep(false);
    netStaStart = millis();
  }
}

/* Восстановить сохранённый режим при включении. prefs уже открыт в setup(). */
void netBoot(Preferences &prefs) {
  uint8_t m = prefs.getUChar("wifimode", 0);
  if (m == 0) return;
  String s = prefs.getString("wifissid", "");
  String p = prefs.getString("wifipass", "");
  netApply(m, s, p);
}

void netSave(Preferences &prefs, uint8_t mode, const String &ssid, const String &pass) {
  prefs.putUChar("wifimode", mode);
  prefs.putString("wifissid", ssid);
  prefs.putString("wifipass", pass);
}

void netLoop() {
  if (netMode == 0) return;
  if (netMode == 2) {                 // домашняя сеть: следим за подключением
    bool ok = WiFi.status() == WL_CONNECTED;
    if (ok && !netStaOk) {            // подключились
      netStaOk = true; netIp = WiFi.localIP().toString(); netMdnsStart(); netStartServers(); publishInfo();
    } else if (!ok && netStaOk) {     // отвалились — ждём авто-переподключения
      netStaOk = false; netIp = netRescue ? WiFi.softAPIP().toString() : ""; netStaStart = millis();
      if (!netRescue) netStopServers();
      publishInfo();
    } else if (!ok && !netStaOk && !netRescue && millis() - netStaStart > 20000) {
      // STA долго не поднимается (неверный пароль и т.п.) — поднимаем запасную точку,
      // чтобы не остаться без доступа; STA продолжает попытки в фоне (WIFI_AP_STA).
      WiFi.mode(WIFI_AP_STA);
      WiFi.softAP("krisa37-hid", "krisa3737");
      WiFi.setSleep(false);
      netIp = WiFi.softAPIP().toString();
      netMdnsStart(); netStartServers();
      netRescue = true; publishInfo();
    }
  }
  if (netUp) { netWs.loop(); netHttp.handleClient(); }
}

/* Кусок для INFO: как сейчас доступен Wi-Fi. */
String netInfoStr() {
  if (netMode == 0) return " wifi=off";
  if (netMode == 1) return String(" wifi=ap ip=") + netIp + " host=krisa37.local ssid=" + netSsid;
  // STA (возможно с запасной точкой)
  String s = netStaOk ? (String(" wifi=sta ip=") + netIp + " host=krisa37.local")
                      : String(" wifi=sta ip=…");
  if (netRescue) s += String(" ap=") + WiFi.softAPIP().toString();
  return s;
}
