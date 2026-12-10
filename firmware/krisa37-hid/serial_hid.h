/*
 * serial_hid.h — приём команд по проводу (UART0, разъём COM), в дополнение к BLE и Wi-Fi.
 *
 * Включается тем же флагом -DKRISA_NET. Нужен, чтобы проверять сигнал «не по Bluetooth»:
 * с компьютера через USB-UART можно слать те же команды, что телефон шлёт по радио.
 *
 * Кадр: 0xA5 <len> <len байт команды> — те же байты, что в пакете BLE/Wi-Fi.
 * Байт-метка 0xA5 позволяет находить кадры в потоке даже вперемешку со строками журнала.
 * Пример (левый клик): A5 03 03 01 01.  Отпустить всё: A5 01 06.
 */
#pragma once

static uint8_t serFrame[64];
static int     serLen = -1;     // -1 ждём метку, -2 ждём длину, >=0 сколько байт осталось набрать
static int     serPos = 0;

void netEnqueue(const uint8_t *data, size_t len);   // та же очередь, что у BLE/Wi-Fi

void serialHidLoop() {
  while (Serial0.available() > 0) {
    int c = Serial0.read();
    if (c < 0) break;
    if (serLen == -1) {                 // ждём метку начала кадра
      if (c == 0xA5) serLen = -2;
    } else if (serLen == -2) {          // длина
      if (c <= 0 || c > (int)sizeof(serFrame)) { serLen = -1; }   // мусор — ждём новую метку
      else { serLen = c; serPos = 0; }
    } else {                            // тело кадра
      serFrame[serPos++] = (uint8_t)c;
      if (serPos >= serLen) { netEnqueue(serFrame, serLen); serLen = -1; }
    }
  }
}
