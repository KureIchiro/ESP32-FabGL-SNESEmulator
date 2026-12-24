/* ============================================================================
 *  SUPER FAMICOM / SNES Emulator for ESP32
 *  --- TTGO VGA32 / FabGL。画面は 256x224(VGA 640x480 と同じタイミングで縦横 2 倍)、64 色 ---
 * ============================================================================
 *
 * 【クレジットと謝辞】
 *  - エミュレーションのコア: snescore(このシリーズのために、公開されているスーパーファミコンの資料から新しく書いたもの。
 *    MIT ライセンス。snes*.c・snes*.h・snes*.S。LICENSE_snescore.txt)。CPU(65816・SPC700)と音の結果は SNESticle
 *    (Icer Addis 氏。MIT ライセンス。出元: https://github.com/iaddis/SNESticle)と比べて確かめた
 *  - DSP-1 の計算の手順: チップのプログラムを解き明かした Overload、The Dumper、neviksti、Andreas Naive の各氏の成果による
 *    (コードは snescore の一部として新しく書いたもの。結果は bsnes(https://github.com/bsnes-emu/bsnes)と比べて確かめた)
 *  - グラフィック/オーディオエンジン: Fabrizio Di Vittorio 氏による FabGL(GPLv3)
 *
 * 【ライセンス】GPLv3(LICENSE)。FabGL と同じく、このスケッチ全体を GPLv3 で配る
 *  (snescore は MIT ライセンスの表示をそのまま残す)。
 *
 * 【変更】2026-12-23 初版。
 *  2026-12-24 DSP-1 の入ったカートリッジに対応。起動メニューなどの文字を 8x8 にした(ほかの機種と同じ。6x8 だった)
 *
 * 【必要なファイル（SDカード）】
 *  /SNES の .sfc / .smc / .fig / .swc : ROM(フォルダに分けてもよい)。起動メニューの ROM で選ぶ
 *  /SNES/SAVE : ステートと、カートリッジのバックアップ RAM(自動で作る)
 *
 * 【操作】
 *  キーボード: ↑↓←→ = 方向、X = A、Z = B、S = X、A = Y、Q = L、W = R、Enter = START、スペース = SELECT
 *    (キーの並びが本体のボタンの並びと同じ: A S = Y X、Z X = B A)
 *  コントローラ(Serial1 = GPIO39。1P・2P とも): 方向、ボタン1〜4 = A B X Y、SL / SR = L / R、START、SELECT
 *  F12: 一時停止 / 再開。Shift+F12: リセット(ESP32 ごと。起動メニューに戻る)
 *  F9 / F10 / F11: ステートのスロット 2 / 1 / 0 を読み込む。Shift+F9 / F10 / F11: 保存
 *  起動メニュー: ROM / Dither(色のディザ) / SD(SD のピン) / Next(次に起動する機種。EmuLauncher を使うときだけ) / Run
 * ============================================================================
 */

#pragma GCC optimize("O3")

#include <ctype.h>
#include <string.h>
#include <stdlib.h>
#include <SPI.h>
#include <SD.h>
#if __has_include("emu_switch.h")
#include "emu_switch.h"
#define EMU_SWITCH 1
#else
#define EMU_SWITCH 0
#endif
#include <fabgl.h>
#include "emu_settings.h"
#include <vector>
#include <algorithm>
#include "soc/rtc_wdt.h"
#include "esp_task_wdt.h"
#include "esp32/spiram.h"
#include "esp_heap_caps.h"
#ifndef BOARD_HAS_PSRAM
#define ps_malloc(n) heap_caps_malloc((n), MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT)
#endif
#if defined(BOARD_HAS_PSRAM) && !defined(EMU_PSRAM_NO_ERRATA_FIX)
#define psramFixMissing() false
#else
#define psramFixMissing() (ESP.getChipRevision() < 3)
#endif

#include "snes_host.h"

//#define USE_SERIAL_DEBUG

#define SNES_DIR "/SNES"
#define SNES_SAVE_DIR SNES_DIR "/SAVE"

// TTGO VGA32
#define SD_SCLK 14
#define SD_MISO 2
#define SD_MOSI 12
#define SD_CS   13

// ORANGE ESPer
// #define SD_SCLK 14
// #define SD_MISO 35
// #define SD_MOSI 12
// #define SD_CS   13

// Switch Science FabGL
// #define SD_SCLK 14
// #define SD_MISO 35
// #define SD_MOSI 2
// #define SD_CS   13

#define SCREEN_W 256
#define SCREEN_H SN_ROWS

fabgl::VGAController DisplayController;
fabgl::SoundGenerator soundGenerator(32000);
fabgl::PS2Controller PS2Controller;

class SnesWave : public fabgl::WaveformGenerator {
public:
  int IRAM_ATTR getSample() override { return sn_host_sample(); }
  void setFrequency(int value) override { (void)value; }
};
static SnesWave snesWave;

static uint8_t *vpRows[SCREEN_H];
static volatile bool frameReady = false;

#define TEXT_COLS (SCREEN_W / 8)
static uint8_t cBlack, cBlue, cWhite, cGray, cYellow, cCyan, cRed;

static uint8_t rawColor(int r, int g, int b) {
  return DisplayController.createRawPixel(fabgl::RGB222((uint8_t)r, (uint8_t)g, (uint8_t)b));
}
static void colorsInit() {
  cBlack = rawColor(0, 0, 0); cBlue = rawColor(0, 0, 2); cWhite = rawColor(3, 3, 3); cGray = rawColor(2, 2, 2);
  cYellow = rawColor(3, 3, 0); cCyan = rawColor(0, 3, 3); cRed = rawColor(3, 0, 0);
}
static void boxAt(int x0, int y0, int x1, int y1, uint8_t c) {
  for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) vpRows[y][x ^ 2] = c;
}
static void textAt(int x, int y, const char *s, uint8_t fg, uint8_t bg) {
  for (; *s && x + 8 <= SCREEN_W; s++, x += 8) {
    const uint8_t *g = fabgl::FONT_8x8.data + (uint8_t)*s * 8;
    for (int r = 0; r < 8; r++)
      for (int k = 0; k < 8; k++) vpRows[y + r][(x + k) ^ 2] = (g[r] & (0x80 >> k)) ? fg : bg;
  }
}
static void textWrap(int x, int y, const char *s, uint8_t fg, uint8_t bg) {
  const int cols = (SCREEN_W - x) / 8;
  char line[TEXT_COLS + 1];
  for (; *s; y += 10) {
    int n = (int)strlen(s);
    if (n > cols) {
      for (n = cols; n > 0 && s[n] != ' '; n--) ;
      if (n == 0) n = cols;
    }
    memcpy(line, s, n);
    line[n] = 0;
    textAt(x, y, line, fg, bg);
    for (s += n; *s == ' '; s++) ;
  }
}

#define PAD_B      0x8000
#define PAD_Y      0x4000
#define PAD_SELECT 0x2000
#define PAD_START  0x1000
#define PAD_UP     0x0800
#define PAD_DOWN   0x0400
#define PAD_LEFT   0x0200
#define PAD_RIGHT  0x0100
#define PAD_A      0x0080
#define PAD_X      0x0040
#define PAD_L      0x0020
#define PAD_R      0x0010
static uint8_t joyRaw[2][2] = { { 0x3F, 0x3F }, { 0x3F, 0x3F } };

static uint16_t joyToPad(const uint8_t raw[2]) {
  static const uint16_t bits[2][6] = { { PAD_UP, PAD_DOWN, PAD_LEFT, PAD_RIGHT, PAD_START, PAD_SELECT },
                                       { PAD_A, PAD_B, PAD_X, PAD_Y, PAD_L, PAD_R } };
  uint16_t p = 0;
  for (int s = 0; s < 2; s++) for (int i = 0; i < 6; i++) if (!(raw[s] >> i & 1)) p |= bits[s][i];
  return p;
}
static void updateJoystick(bool hold) {
  bool got[2][2] = { { false, false }, { false, false } };
  while (Serial1.available() > 0) {
    const uint8_t b = (uint8_t)Serial1.read();
    joyRaw[b >> 7][b >> 6 & 1] = b & 0x3F;
    got[b >> 7][b >> 6 & 1] = true;
  }
  if (hold) return;
  for (int p = 0; p < 2; p++) for (int s = 0; s < 2; s++) if (!got[p][s]) joyRaw[p][s] = 0x3F;
}

static int joyMenuPoll() {
  static uint8_t cur[2] = { 0x3F, 0x3F }, cand[2] = { 0x3F, 0x3F };
  static uint16_t last = 0;
  static uint32_t lastRx = 0, repeatAt = 0, lrAt = 0;
  static uint16_t lrHeld = 0;
  const uint32_t now = millis();
  while (Serial1.available() > 0) {
    const uint8_t b = (uint8_t)Serial1.read();
    if (b & 0x80) continue;
    const int s = b >> 6 & 1;
    if ((b & 0x3F) == cand[s]) cur[s] = b & 0x3F;
    cand[s] = b & 0x3F;
    lastRx = now;
  }
  if (now - lastRx > 500) cur[0] = cur[1] = cand[0] = cand[1] = 0x3F;
  const uint16_t pressed = joyToPad(cur), edge = pressed & (uint16_t)~last;
  last = pressed;
  if (edge & (PAD_A | PAD_START)) return 'A';
  if (edge & PAD_B) return 'B';
  for (int i = 0; i < 2; i++) {
    const uint16_t m = i ? PAD_DOWN : PAD_UP;
    if (!(pressed & m)) continue;
    if (edge & m) { repeatAt = now + 400; return i ? 'D' : 'U'; }
    if ((int32_t)(now - repeatAt) >= 0) { repeatAt = now + 120; return i ? 'D' : 'U'; }
  }
  const uint16_t lr = (pressed & (PAD_UP | PAD_DOWN)) ? 0 : (uint16_t)(pressed & (PAD_LEFT | PAD_RIGHT));
  if (lr != lrHeld) { lrHeld = lr; lrAt = now + 150; }
  if ((lr == PAD_LEFT || lr == PAD_RIGHT) && (int32_t)(now - lrAt) >= 0) { lrAt = now + 400; return lr == PAD_LEFT ? 'L' : 'R'; }
  return 0;
}
static int joyMenuScancode(bool *e0) {
  *e0 = true;
  switch (joyMenuPoll()) {
    case 'U': return 0x75;
    case 'D': return 0x72;
    case 'L': return 0x7D;
    case 'R': return 0x7A;
    case 'A': *e0 = false; return 0x5A;
    case 'B': *e0 = false; return 0x76;
    default: return 0;
  }
}

static volatile bool parkReq = false;
static volatile bool parked = false;
static bool isPaused = false;

static void parkCpu() {
  parkReq = true;
  while (!parked) sn_host_service();
}
static void resumeCpu() {
  parkReq = false;
  while (parked) delayMicroseconds(100);
}

#define STATUS_H 10
static uint32_t statusUntil = 0;

static void showStatus(const char *msg) {
  sn_rows_shown = SCREEN_H - STATUS_H;
  delayMicroseconds(300);
  boxAt(0, SCREEN_H - STATUS_H, SCREEN_W - 1, SCREEN_H - 1, cBlack);
  textAt(2, SCREEN_H - STATUS_H + 1, msg, cWhite, cBlack);
}
static void flashStatus(const char *msg, uint32_t ms) {
  showStatus(msg);
  statusUntil = millis() + ms;
  if (!statusUntil) statusUntil = 1;
}
static void statusTick() {
  if (!statusUntil || isPaused || (int32_t)(millis() - statusUntil) < 0) return;
  statusUntil = 0;
  sn_rows_shown = SCREEN_H;
}

extern "C" uint32_t sn_sram_writes;
static String romPath;
static int stateReq = 0;
static File stateFile;
static uint32_t sramSaved = 0;

static String saveBase() {
  String name = romPath.substring(romPath.lastIndexOf('/') + 1);
  const int dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  return String(SNES_SAVE_DIR "/") + name;
}
static File openSave(const String &path) {
  if (!SD.exists(SNES_SAVE_DIR)) SD.mkdir(SNES_SAVE_DIR);
  return SD.open(path, FILE_WRITE);
}

static int stateWrite(void *p, uint32_t n) { return stateFile.write((const uint8_t *)p, n) == n; }
static int stateRead(void *p, uint32_t n) { return stateFile.read((uint8_t *)p, n) == n; }

static void doStateRequest(int req) {
  const int slot = req & 0x0F;
  const bool save = (req & 0x80) != 0;
  const String path = saveBase() + "_" + String(slot) + ".sta";
  char msg[40];
  parkCpu();
  stateFile = save ? openSave(path) : SD.open(path, FILE_READ);
  if (!stateFile) snprintf(msg, sizeof(msg), save ? "STATE %d SAVE ERROR" : "NO STATE %d", slot);
  else {
    const int r = sn_state(save, save ? stateWrite : stateRead);
    stateFile.close();
    if (!save && r == 2) sn_reset();
    snprintf(msg, sizeof(msg), save ? (r ? "STATE %d SAVE ERROR" : "STATE %d SAVED") : (r ? "STATE %d LOAD ERROR" : "STATE %d LOADED"), slot);
  }
  Serial.println(msg);
  flashStatus(msg, 1000);
  if (!isPaused) resumeCpu();
}

static uint32_t sramHash() {
  uint32_t h = 2166136261u;
  for (uint32_t i = 0; i < sn_cart.sram_size; i += 4) h = (h ^ *(const uint32_t *)(sn_mem.sram + i)) * 16777619u;
  return h;
}
static void sramLoad() {
  const uint32_t n = sn_cart.sram_size;
  File f = SD.open(saveBase() + ".srm", FILE_READ);
  if (f) {
    const size_t got = f.read(sn_mem.sram, n);
    f.close();
    Serial.printf("backup RAM loaded: %u bytes\n", (unsigned)got);
    for (uint32_t k = n; k < 0x2000; k++) sn_mem.sram[k] = sn_mem.sram[k & (n - 1)];
  }
  sramSaved = sramHash();
}
static void sramSave() {
  const uint32_t h = sramHash();
  if (h == sramSaved) return;
  File f = openSave(saveBase() + ".srm");
  const bool ok = f && f.write(sn_mem.sram, sn_cart.sram_size) == sn_cart.sram_size;
  if (f) f.close();
  if (ok) sramSaved = h; else flashStatus("BACKUP RAM SAVE ERROR", 1000);
}
static bool sramPending = false;
static void sramTick() {
  static uint32_t seen = 0, firstAt = 0, lastAt = 0;
  const uint32_t n = sn_sram_writes, now = millis();
  if (n != seen) {
    seen = n; lastAt = now;
    if (!sramPending) { sramPending = true; firstAt = now; }
  }
  if (sramPending && (now - lastAt >= 2000 || now - firstAt >= 30000)) { sramPending = false; sramSave(); }
}

static volatile uint16_t kbdPad = 0;
static bool shiftDown = false;

static void updateKeyboard() {
  static bool isBreak = false, isE0 = false;
  auto kb = PS2Controller.keyboard();
  if (!kb) return;
  while (kb->scancodeAvailable() > 0) {
    const int sc = kb->getNextScancode(0);
    if (sc == 0xF0) { isBreak = true; continue; }
    if (sc == 0xE0) { isE0 = true; continue; }
    const bool down = !isBreak, e0 = isE0;
    isBreak = false; isE0 = false;
    uint16_t bit = 0;
    if (e0) {
      switch (sc) {
        case 0x75: bit = PAD_UP; break;
        case 0x72: bit = PAD_DOWN; break;
        case 0x6B: bit = PAD_LEFT; break;
        case 0x74: bit = PAD_RIGHT; break;
        case 0x5A: bit = PAD_START; break;
      }
    } else {
      switch (sc) {
        case 0x12: case 0x59: shiftDown = down; break;
        case 0x22: bit = PAD_A; break;
        case 0x1A: bit = PAD_B; break;
        case 0x1B: bit = PAD_X; break;
        case 0x1C: bit = PAD_Y; break;
        case 0x15: bit = PAD_L; break;
        case 0x1D: bit = PAD_R; break;
        case 0x5A: bit = PAD_START; break;
        case 0x29: bit = PAD_SELECT; break;
        case 0x01: case 0x09: case 0x78:
          if (down) stateReq = 0x10 | (sc == 0x01 ? 2 : sc == 0x09 ? 1 : 0) | (shiftDown ? 0x80 : 0);
          break;
        case 0x07:
          if (!down) break;
          if (shiftDown) {
            parkCpu();
            if (sramPending) sramSave();
            ESP.restart();
          }
          isPaused = !isPaused;
          if (isPaused) { parkCpu(); showStatus("PAUSED F12:RUN SHIFT+F12:RESET"); }
          else { statusUntil = 0; sn_rows_shown = SCREEN_H; resumeCpu(); }
          break;
      }
    }
    if (bit) kbdPad = down ? (uint16_t)(kbdPad | bit) : (uint16_t)(kbdPad & ~bit);
  }
}

static void updatePad() {
  uint16_t p = (uint16_t)(kbdPad | joyToPad(joyRaw[0]));
  if ((p & (PAD_UP | PAD_DOWN)) == (PAD_UP | PAD_DOWN)) p &= (uint16_t)~(PAD_UP | PAD_DOWN);
  if ((p & (PAD_LEFT | PAD_RIGHT)) == (PAD_LEFT | PAD_RIGHT)) p &= (uint16_t)~(PAD_LEFT | PAD_RIGHT);
  sn_bus.pad[0] = p;
  sn_bus.pad[1] = joyToPad(joyRaw[1]);
}

struct RomItem { String name; int kind; };
static std::vector<RomItem> romItems;

static bool isRomName(const String &name) {
  String u = name; u.toUpperCase();
  return u.endsWith(".SFC") || u.endsWith(".SMC") || u.endsWith(".FIG") || u.endsWith(".SWC");
}

static void listRoms(const String &path, bool canGoUp) {
  romItems.clear();
  File dir = SD.open(path.c_str());
  if (!dir) return;
  std::vector<RomItem> dirs, files;
  File e;
  while ((e = dir.openNextFile())) {
    String name = e.name();
    int s = name.lastIndexOf('/');
    if (s >= 0) name = name.substring(s + 1);
    if (name.length() && name[0] != '.') {
      if (e.isDirectory()) { if (canGoUp || strcasecmp(name.c_str(), "SAVE") != 0) dirs.push_back({ name, 1 }); }
      else if (isRomName(name)) files.push_back({ name, 2 });
    }
    e.close();
  }
  dir.close();
  auto byName = [](const RomItem &a, const RomItem &b) { return strcasecmp(a.name.c_str(), b.name.c_str()) < 0; };
  std::sort(dirs.begin(), dirs.end(), byName);
  std::sort(files.begin(), files.end(), byName);
  if (canGoUp) romItems.push_back({ "..", 0 });
  romItems.insert(romItems.end(), dirs.begin(), dirs.end());
  romItems.insert(romItems.end(), files.begin(), files.end());
}

static String selectRom(const String &current) {
  String sub = "", want = "";
  if (current.startsWith(SNES_DIR "/")) {
    String rel = current.substring(strlen(SNES_DIR) + 1);
    int p = rel.lastIndexOf('/');
    sub = p >= 0 ? rel.substring(0, p) : "";
    want = rel.substring(p + 1);
  }
  auto kb = PS2Controller.keyboard();
  const int visible = 23, NAME_COLS = TEXT_COLS - 1;

  for (;;) {
    String path = String(SNES_DIR) + (sub == "" ? "" : "/" + sub);
    listRoms(path, sub != "");
    if (romItems.empty() && sub != "") { sub = ""; want = ""; continue; }
    const bool noRom = romItems.empty();
    int cursor = 0;
    for (int i = 0; i < (int)romItems.size(); i++)
      if (romItems[i].name == want) { cursor = i; break; }
    bool isBreak = false, isE0 = false, changeDir = false;
    int shownTop = -1, shownCursor = -1, listTop = 0;

    auto drawItem = [&](int idx, int top) {
      const int y = 34 + (idx - top) * 8;
      boxAt(0, y, SCREEN_W - 1, y + 7, cBlue);
      if (idx < 0 || idx >= (int)romItems.size()) return;
      const RomItem &it = romItems[idx];
      String label = it.kind == 2 ? it.name : it.name + "/";
      if ((int)label.length() > NAME_COLS) label = label.substring(0, NAME_COLS - 1) + "~";
      textAt(4, y, label.c_str(), idx == cursor ? cYellow : it.kind == 2 ? cWhite : cCyan, cBlue);
    };
    auto draw = [&]() {
      if (cursor < listTop) listTop = cursor;
      if (cursor >= listTop + visible) listTop = cursor - visible + 1;
      const int top = listTop;
      if (shownTop < 0) {
        boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlue);
        textAt(4, 4, "SUPER FAMICOM  SELECT A ROM", cGray, cBlue);
        textAt(4, 13, "ENTER/A:OK  ESC/B:BACK", cGray, cBlue);
        String shown = path + "/";
        if ((int)shown.length() > NAME_COLS) shown = "..." + shown.substring(shown.length() - (NAME_COLS - 3));
        textAt(4, 22, shown.c_str(), cCyan, cBlue);
        if (noRom) {
          textAt(4, 42, "NO ROM IN " SNES_DIR, cRed, cBlue);
          textAt(4, 52, "(.SFC .SMC .FIG .SWC)", cRed, cBlue);
        }
      }
      if (!noRom) {
        if (shownTop < 0 || top != shownTop) {
          for (int i = 0; i < visible; i++) drawItem(top + i, top);
        } else if (cursor != shownCursor) {
          drawItem(shownCursor, top);
          drawItem(cursor, top);
        }
      }
      shownTop = top;
      shownCursor = cursor;
    };
    draw();

    while (!changeDir) {
      int jsc = 0;
      if (!kb->scancodeAvailable() && (jsc = joyMenuScancode(&isE0)) != 0) isBreak = false;
      if (jsc || kb->scancodeAvailable()) {
        int sc = jsc ? jsc : kb->getNextScancode(0);
        if (sc == 0xF0) { isBreak = true; continue; }
        if (sc == 0xE0) { isE0 = true; continue; }
        if (!isBreak) {
          const int n = (int)romItems.size();
          if (sc == 0x75 && isE0) { if (cursor > 0) cursor--; draw(); }
          else if (sc == 0x72 && isE0) { if (cursor < n - 1) cursor++; draw(); }
          else if (sc == 0x7D && isE0) { cursor = cursor - visible < 0 ? 0 : cursor - visible; draw(); }
          else if (sc == 0x7A && isE0) { cursor = cursor + visible >= n ? n - 1 : cursor + visible; if (cursor < 0) cursor = 0; draw(); }
          else if ((sc == 0x66 || sc == 0x76) && sub != "") {
            int p = sub.lastIndexOf('/');
            want = p >= 0 ? sub.substring(p + 1) : sub;
            sub = p >= 0 ? sub.substring(0, p) : "";
            changeDir = true;
          } else if (sc == 0x76) {
            return "";
          } else if (n > 0 && sc == 0x5A && romItems[cursor].kind == 0) {
            int p = sub.lastIndexOf('/');
            want = p >= 0 ? sub.substring(p + 1) : sub;
            sub = p >= 0 ? sub.substring(0, p) : "";
            changeDir = true;
          } else if (n > 0 && sc == 0x5A && romItems[cursor].kind == 1) {
            sub = sub == "" ? romItems[cursor].name : sub + "/" + romItems[cursor].name;
            want = "";
            changeDir = true;
          } else if (n > 0 && sc == 0x5A) {
            return path + "/" + romItems[cursor].name;
          }
        }
        isBreak = false; isE0 = false;
      }
      vTaskDelay(1);
    }
  }
}

enum { MENU_ROM, MENU_DITHER, MENU_SD,
#if EMU_SWITCH
  MENU_NEXT,
#endif
  MENU_RUN, MENU_ITEMS };
#define DITHER_KEY "snesdith"

static void bootMenu(String &rom, const char *msg) {
  auto kb = PS2Controller.keyboard();
  const int X0 = 8, Y0 = 36, DY = 14;
#if EMU_SWITCH
  int emuNext = emuNextInit("SNES");
#endif
  int pos = rom == "" ? MENU_ROM : MENU_RUN;
  bool isBreak = false, isE0 = false, full = true;
  char shown[MENU_ITEMS + 2][52];
  for (;;) {
    if (full) {
      boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlue);
      textAt(X0, 12, "SUPER FAMICOM  BOOT MENU", cWhite, cBlue);
      memset(shown, 0, sizeof(shown));
      full = false;
    }
    for (int i = 0; i < MENU_ITEMS; i++) {
      char line[48], m[32];
      if (i == MENU_ROM) {
        String name = rom.substring(rom.lastIndexOf('/') + 1);
        if (name.length() > 22) name = name.substring(0, 21) + "~";
        snprintf(line, sizeof(line), "ROM   : %s", name.c_str());
      } else if (i == MENU_DITHER) {
        snprintf(line, sizeof(line), "Dither: %s", sn_dither ? "ON" : "OFF");
      } else if (i == MENU_SD) {
        emuSdLabel(m, 24);
        snprintf(line, sizeof(line), "SD    : %s", m);
#if EMU_SWITCH
      } else if (i == MENU_NEXT) {
        emuNextLabel(emuNext, "SNES", m, 28);
        if (char *p = strstr(m, "(NEXT AFTER RESET)")) strcpy(p, "(NEXT RESET)");
        else emuNextLabel(emuNext, "SNES", m, 24);
        snprintf(line, sizeof(line), "Next  : %s", m);
#endif
      } else {
        snprintf(line, sizeof(line), "Run");
      }
      char s[52];
      snprintf(s, sizeof(s), "%c%s", i == pos ? 'S' : 'N', line);
      if (strcmp(s, shown[i]) == 0) continue;
      strcpy(shown[i], s);
      const int y = Y0 + i * DY;
      const uint8_t bg = i == pos ? cWhite : cBlue;
      boxAt(X0 - 4, y - 3, SCREEN_W - 1, y + 9, bg);
      textAt(X0, y, line, i == pos ? cBlue : cWhite, bg);
    }
    const char *help =
      pos == MENU_DITHER ? "LEFT/RIGHT:CHANGE" :
      pos == MENU_SD ? "LEFT/RIGHT:CHANGE (AFTER RESET)" :
#if EMU_SWITCH
      pos == MENU_NEXT ? "LEFT/RIGHT:SELECT ENTER:DECIDE" :
#endif
      "UP/DOWN:SELECT ENTER:CHANGE/RUN";
    const char *texts[2] = { help, msg ? msg : "" };
    for (int k = 0; k < 2; k++) {
      if (strcmp(texts[k], shown[MENU_ITEMS + k]) == 0) continue;
      snprintf(shown[MENU_ITEMS + k], sizeof(shown[0]), "%s", texts[k]);
      const int y = k ? SCREEN_H - 20 : SCREEN_H - 34;
      boxAt(0, y - 1, SCREEN_W - 1, y + 8, cBlue);
      textAt(X0 - 4, y, texts[k], k ? cRed : cCyan, cBlue);
    }

    bool redraw = false;
    while (!redraw) {
      int jsc = 0;
      if (!kb->scancodeAvailable() && (jsc = joyMenuScancode(&isE0)) != 0) isBreak = false;
      if (jsc || kb->scancodeAvailable()) {
        int sc = jsc ? jsc : kb->getNextScancode(0);
        if (sc == 0xF0) { isBreak = true; continue; }
        if (sc == 0xE0) { isE0 = true; continue; }
        if (!isBreak) {
          const bool left = sc == 0x6B || sc == 0x7D, right = sc == 0x74 || sc == 0x7A, enter = sc == 0x5A;
          if (sc == 0x75) { pos = (pos + MENU_ITEMS - 1) % MENU_ITEMS; redraw = true; }
          else if (sc == 0x72) { pos = (pos + 1) % MENU_ITEMS; redraw = true; }
          else if (pos == MENU_DITHER && (left || right || enter)) { sn_dither ^= 1; emuSettingPut(DITHER_KEY, sn_dither); redraw = true; }
          else if (pos == MENU_SD && left) { emuSdStep(-1); redraw = true; }
          else if (pos == MENU_SD && (right || enter)) { emuSdStep(1); redraw = true; }
#if EMU_SWITCH
          else if (pos == MENU_NEXT && left) { emuNext = emuNextStep(emuNext, -1, "SNES"); redraw = true; }
          else if (pos == MENU_NEXT && right) { emuNext = emuNextStep(emuNext, 1, "SNES"); redraw = true; }
          else if (pos == MENU_NEXT && enter) { msg = emuNextCommit(emuNext) ? nullptr : "NEXT.TXT WRITE ERROR"; redraw = true; }
#endif
          else if (pos == MENU_ROM && enter) {
            String sel = selectRom(rom);
            if (sel != "") { rom = sel; pos = MENU_RUN; }
            msg = nullptr;
            redraw = full = true;
          } else if (pos == MENU_RUN && enter) {
            if (rom != "") return;
            msg = "SELECT A ROM FIRST";
            redraw = true;
          }
        }
        isBreak = false; isE0 = false;
      }
      vTaskDelay(1);
    }
  }
}

static bool screenUp = false;
static void haltMessage(const char *l1, const char *l2) {
  Serial.printf("%s %s\n", l1, l2 ? l2 : "");
  if (screenUp) {
    boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlack);
    textAt(4, 16, l1, cRed, cBlack);
    if (l2) textWrap(4, 32, l2, cRed, cBlack);
  }
  while (1) delay(1000);
}
static void *allocInternal(size_t n, const char *what) {
  void *p = heap_caps_malloc(n, MALLOC_CAP_8BIT | MALLOC_CAP_INTERNAL);
  if (!p) { Serial.printf("%s: %u bytes\n", what, (unsigned)n); haltMessage("NOT ENOUGH INTERNAL RAM", what); }
  return p;
}
static uint8_t *align32(void *p) { return (uint8_t *)(((uintptr_t)p + 31) & ~(uintptr_t)31); }
static uint8_t *allocPsram(size_t n) {
  void *p = ps_malloc(n + 32);
  if (!p) haltMessage("NOT ENOUGH PSRAM", nullptr);
  return align32(p);
}
static void *hostGet(size_t n, const char *what) { void *p = allocInternal(n, what); memset(p, 0, n); return p; }

static uint8_t *loadRom(const String &path, uint32_t *size, const char **err) {
  File f = SD.open(path.c_str(), FILE_READ);
  *err = "ROM READ ERROR";
  if (!f) return nullptr;
  const uint32_t sz = f.size();
  const uint32_t half = SOC_EXTRAM_DATA_LOW + 2u * 1024 * 1024;
  void *gap = nullptr, *buf;
  if (sz + 64 < 2u * 1024 * 1024 - 1024) {
    void *probe = ps_malloc(64);
    const uint32_t at = (uint32_t)probe;
    free(probe);
    if (probe && at < half) gap = ps_malloc(half - at);
  }
  buf = ps_malloc(sz + 32);
  if (gap) free(gap);
  if (!buf) buf = ps_malloc(sz + 32);
  if (!buf) { f.close(); *err = "ROM TOO BIG FOR THE PSRAM"; return nullptr; }
  uint8_t *rom = align32(buf);
  uint32_t done = 0;
  int shown = -1;
  while (done < sz) {
    const size_t n = f.read(rom + done, std::min((uint32_t)16384, sz - done));
    if (n == 0) break;
    done += n;
    const int pct = (int)((uint64_t)done * 100 / sz);
    if (pct / 5 != shown / 5) { char m[24]; snprintf(m, sizeof(m), "LOADING... %d%% ", pct); textAt(8, 16, m, cGray, cBlue); shown = pct; }
  }
  f.close();
  if (done != sz) { free(buf); return nullptr; }
  switch (sn_cart_load(rom, sz)) {
    case 0: *size = sz; return rom;
    case 2: *err = "SPECIAL CHIP: NOT SUPPORTED"; break;
    default: *err = "NOT A SNES ROM"; break;
  }
  free(buf);
  return nullptr;
}

#include "soc/i2s_struct.h"
static lldesc_t volatile *vgaDesc = nullptr;
static int vgaDescCount = 0;
static uint8_t *vgaDescRow = nullptr;

static inline int vgaRowNow() {
  uint32_t a = I2S1.out_link_dscr;
  uint32_t i = (a - (uint32_t)vgaDesc) / sizeof(lldesc_t);
  return i < (uint32_t)vgaDescCount ? vgaDescRow[i] : SCREEN_H;
}

static void vgaSyncSetup() {
  lldesc_t volatile *start = (lldesc_t volatile *)I2S1.out_link_dscr;
  if (!start) { Serial.println("VGA sync: off (no DMA descriptor)"); return; }
  lldesc_t volatile *best = nullptr;
  int bestLen = 0, n = 0;
  lldesc_t volatile *d = start;
  do {
    if ((uint32_t)d < 0x3FF80000u || (uint32_t)d >= 0x40000000u) { Serial.println("VGA sync: off (bad descriptor)"); return; }
    lldesc_t volatile *next = (lldesc_t volatile *)d->qe.stqe_next;
    lldesc_t volatile *prevCont = d - 1;
    bool head = true;
    if ((uint32_t)prevCont >= 0x3FF80000u && (lldesc_t volatile *)prevCont->qe.stqe_next == d) head = false;
    if (head) {
      int len = 1;
      lldesc_t volatile *e = d;
      while ((lldesc_t volatile *)e->qe.stqe_next == e + 1 && len < 4096) { e++; len++; }
      if (len > bestLen) { bestLen = len; best = d; }
    }
    d = next;
    n++;
  } while (d && d != start && n < 4096);
  if (d != start || !best) { Serial.println("VGA sync: off (not a ring)"); return; }
  vgaDescRow = (uint8_t *)heap_caps_malloc(bestLen, MALLOC_CAP_8BIT | MALLOC_CAP_INTERNAL);
  if (!vgaDescRow) { Serial.println("VGA sync: off (no memory)"); return; }
  int lastVis = -1, row = 0, views = 0;
  for (int i = 0; i < bestLen; i++) {
    const volatile uint8_t *b = (const volatile uint8_t *)best[i].buf;
    for (int y = 0; y < SCREEN_H; y++) if (b == vpRows[y]) { row = y; lastVis = i; views++; break; }
    vgaDescRow[i] = (uint8_t)row;
  }
  for (int i = lastVis + 2; i < bestLen; i++) vgaDescRow[i] = SCREEN_H;
  if (views < SCREEN_H) {
    Serial.printf("VGA sync: off (%d of %d descriptors are rows)\n", views, bestLen);
    heap_caps_free(vgaDescRow); vgaDescRow = nullptr;
    return;
  }
  vgaDesc = best;
  vgaDescCount = bestLen;
  int seenVis = 0, seenBlank = 0;
  for (int64_t t0 = esp_timer_get_time(); esp_timer_get_time() - t0 < 20000; ) {
    if (vgaRowNow() < SCREEN_H) seenVis++; else seenBlank++;
    ets_delay_us(50);
  }
  if (!seenVis || !seenBlank) {
    Serial.printf("VGA sync: off (position test failed: visible %d, blank %d)\n", seenVis, seenBlank);
    vgaDesc = nullptr;
    return;
  }
  Serial.printf("VGA sync: on (%d desc, %d rows, test visible %d / blank %d)\n", bestLen, views, seenVis, seenBlank);
}

static void vgaWaitVblank(int64_t frameStart) {
  for (;;) {
    int64_t el = esp_timer_get_time() - frameStart;
    if (el >= 17500) return;
    if (el < 8000) { vTaskDelay(pdMS_TO_TICKS((8000 - el) / 1000 + 1)); continue; }
    int r = vgaRowNow();
    if (r >= SCREEN_H) return;
    int us = (SCREEN_H - r) * 63;
    if (us > 2500) vTaskDelay(pdMS_TO_TICKS(us / 1000 - 1));
  }
}

#define SNES_FRAME_US 16635
#define SNES_MAX_SKIP 2

void cpuTask(void *pvParameters) {
  (void)pvParameters;
  int64_t nextFrameTime = esp_timer_get_time();
  int skipRun = 0;
  bool gaveUp = false;
  bool noWait = false, prevNoWait = false;
#ifdef USE_SERIAL_DEBUG
  int64_t dbgMax = 0, dbgSum = 0, dbgWinStart = 0, dbgIdle = 0;
  int dbgOver = 0, dbgCnt = 0, dbgSkipped = 0;
#endif

  while (1) {
    if (parkReq) {
      sn_host_finish();
      parked = true;
      while (parkReq) vTaskDelay(pdMS_TO_TICKS(2));
      parked = false;
      nextFrameTime = esp_timer_get_time();
      skipRun = 0; gaveUp = false;
      continue;
    }
#ifdef USE_SERIAL_DEBUG
    const int64_t frameStart = esp_timer_get_time();
    if (dbgCnt == 0) dbgWinStart = frameStart;
#endif
    sn_host_tick();
    updateJoystick(prevNoWait);
    prevNoWait = noWait;
    updatePad();

    const bool late = skipRun < SNES_MAX_SKIP && (gaveUp || esp_timer_get_time() > nextFrameTime + 1000);
    gaveUp = false;
    skipRun = late ? skipRun + 1 : 0;
    nextFrameTime += SNES_FRAME_US;
    sn_run_frame(!late);
    frameReady = true;

    const int64_t now = esp_timer_get_time(), waitTime = nextFrameTime - now;
#ifdef USE_SERIAL_DEBUG
    const int64_t elapsed = now - frameStart;
    if (elapsed > dbgMax) dbgMax = elapsed;
    dbgSum += elapsed;
    if (elapsed > SNES_FRAME_US) dbgOver++;
    if (late) dbgSkipped++;
#endif
    noWait = waitTime <= 0;
    if (waitTime > 0) {
      if (vgaDesc) {
        vgaWaitVblank(nextFrameTime - SNES_FRAME_US);
        nextFrameTime = esp_timer_get_time();
      } else {
        if (waitTime >= 1000) vTaskDelay(pdMS_TO_TICKS(waitTime / 1000));
        while (esp_timer_get_time() < nextFrameTime) asm volatile("nop");
      }
    } else if (waitTime < -2 * SNES_FRAME_US) {
      nextFrameTime = now;
      gaveUp = true;
    }
#ifdef USE_SERIAL_DEBUG
    dbgIdle += esp_timer_get_time() - now;
    if (++dbgCnt >= 300) {
      const int64_t wall = esp_timer_get_time() - dbgWinStart;
      Serial.printf("SPEED: %d%% of real | frame us max=%d avg=%d over=%d/%d (budget %d) | idle avg=%dus | skipped %d | sound %d\n",
                    (int)((int64_t)dbgCnt * SNES_FRAME_US * 100 / (wall > 0 ? wall : 1)), (int)dbgMax, (int)(dbgSum / dbgCnt),
                    dbgOver, dbgCnt, SNES_FRAME_US, (int)(dbgIdle / dbgCnt), dbgSkipped, sn_host_level());
      dbgMax = dbgSum = dbgIdle = 0;
      dbgOver = dbgCnt = dbgSkipped = 0;
    }
#endif
  }
}

#ifndef BOARD_HAS_PSRAM
bool psramEnable() {
  if (esp_spiram_init() != ESP_OK) return false;
  esp_spiram_init_cache();
  if (!esp_spiram_test()) return false;
  if (esp_spiram_add_to_heapalloc() != ESP_OK) return false;
  heap_caps_malloc_extmem_enable(CONFIG_SPIRAM_MALLOC_ALWAYSINTERNAL);
  return true;
}
#endif

static void showHeap(const char *when) {
  Serial.printf("%s: internal RAM free %u (largest %u), PSRAM free %u\n", when,
                (unsigned)heap_caps_get_free_size(MALLOC_CAP_8BIT | MALLOC_CAP_INTERNAL),
                (unsigned)heap_caps_get_largest_free_block(MALLOC_CAP_8BIT | MALLOC_CAP_INTERNAL),
                (unsigned)heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
}

void setup() {
  Serial.begin(115200);
#ifndef BOARD_HAS_PSRAM
  Serial.printf("PSRAM: %s\n", psramEnable() ? "enabled by the sketch" : "init FAILED");
#endif
  setCpuFrequencyMhz(240);
  disableCore0WDT();
  disableCore1WDT();
  rtc_wdt_protect_off();
  rtc_wdt_disable();
  esp_task_wdt_delete(NULL);
  showHeap("start");

  sn_mem.vram = align32(allocInternal(0x10000 + 96, "VRAM"));
  fabgl::BitmappedDisplayController::queueSize = 8;
  DisplayController.begin();
  DisplayController.setResolution(QVGA_320x240_60Hz, SCREEN_W, SCREEN_H);
  if (DisplayController.getViewPortWidth() != SCREEN_W || DisplayController.getViewPortHeight() != SCREEN_H) haltMessage("NOT ENOUGH INTERNAL RAM", "SCREEN");
  for (int y = 0; y < SCREEN_H; y++) {
    vpRows[y] = DisplayController.getScanline(y);
    if (!vpRows[y] || ((uintptr_t)vpRows[y] & 3)) haltMessage("SCREEN ROW ERROR", nullptr);
  }
  colorsInit();
  boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlack);
  screenUp = true;

  if (psramFixMissing()) {
    char msg[48];
    snprintf(msg, sizeof(msg), "ESP32 REV.%d NEEDS PSRAM BUG FIX", ESP.getChipRevision());
    haltMessage(msg, "TOOLS > PSRAM > \"Enabled\", BUILD AGAIN");
  }

  PS2Controller.begin(PS2Preset::KeyboardPort0_MousePort1, fabgl::KbdMode::NoVirtualKeys);
  PS2Controller.keyboard()->begin(GPIO_NUM_33, GPIO_NUM_32, false, false);
  PS2Controller.keyboard()->setLEDs(false, false, false);
  Serial1.begin(115200, SERIAL_8N1, 39, -1);

  sn_mem.wram_lo = align32(allocInternal(0x2000 + 256 + 32, "WORK RAM"));
  sn_mem.wram = allocPsram(0x1E000) - 0x2000;
  sn_mem.aram = allocPsram(0x10000 + 64);
  if (sn_host_init(hostGet, vpRows, xPortGetCoreID() != 0)) haltMessage("CORE INIT ERROR", nullptr);
  showHeap("core ready");

  fabgl::CoreUsage::setBusiestCore(0);
  soundGenerator.attach(&snesWave);
  snesWave.enable(true);
  soundGenerator.setVolume(127);
  soundGenerator.play(true);

  sn_dither = emuSettingGet(DITHER_KEY, 1) != 0;
  emuSdLoad(SD_SCLK, SD_MISO, SD_MOSI, SD_CS);
  SPI.begin(emuSd.sclk, emuSd.miso, emuSd.mosi, emuSd.cs);
  if (!SD.begin(emuSd.cs, SPI)) {
    boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlue);
    emuSdFailPick(PS2Controller.keyboard(), [](int row, const char *text, bool sel) {
      const int y = 40 + row * 16;
      const uint8_t bg = sel ? cWhite : cBlue;
      boxAt(0, y - 3, SCREEN_W - 1, y + 9, bg);
      textWrap(8, y, text, sel ? cBlue : row == 0 ? cRed : cWhite, bg);
    });
  }
#if EMU_SWITCH
  emuSwitchCheck("SNES");
#endif
  uint32_t romSize = 0;
  uint8_t *rom = nullptr;
  const char *romMsg = nullptr;
  while (!rom) {
    bootMenu(romPath, romMsg);
    std::vector<RomItem>().swap(romItems);
    boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlue);
    textAt(8, 16, "LOADING...", cGray, cBlue);
    rom = loadRom(romPath, &romSize, &romMsg);
  }
  Serial.printf("ROM %s: \"%s\" %u KB, %s, %s, backup RAM %u bytes, at %p\n", romPath.c_str(), sn_cart.title, (unsigned)(sn_cart.size >> 10),
                sn_cart.map == SN_LOROM ? "LoROM" : sn_cart.map == SN_HIROM ? "HiROM" : "ExHiROM", sn_cart.pal ? "PAL" : "NTSC", (unsigned)sn_cart.sram_size, rom);
  const size_t sramBytes = std::max((uint32_t)0x2000, sn_cart.sram_size);
  sn_mem.sram = allocPsram(sramBytes);
  memset(sn_mem.sram, 0xFF, sramBytes);
  if (sn_cart.sram_size) sramLoad();
  memset(sn_mem.wram_lo, 0x55, 0x2000);
  memset(sn_mem.wram + 0x2000, 0x55, 0x1E000);

  boxAt(0, 0, SCREEN_W - 1, SCREEN_H - 1, cBlack);
  vgaSyncSetup();
  sn_reset();
  showHeap("run");
  Serial.printf("drawing on core %d\n", xPortGetCoreID());
#ifndef USE_SERIAL_DEBUG
  Serial.end();
#endif
  while (Serial1.available() > 0) Serial1.read();
  xTaskCreatePinnedToCore(cpuTask, "cpuTask", 4096, NULL, 24, NULL, 0);
}

void loop() {
  for (int i = 0; i < 256; i++) if (!sn_host_service() && (frameReady || isPaused)) break;
  if (!frameReady && !isPaused) return;
  frameReady = false;
  updateKeyboard();
  if (stateReq) { const int r = stateReq; stateReq = 0; doStateRequest(r); }
  statusTick();
  if (sn_cart.sram_size) sramTick();
  if (isPaused) vTaskDelay(pdMS_TO_TICKS(5));
}
