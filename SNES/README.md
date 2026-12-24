# SUPER FAMICOM / SNES Emulator for ESP32 (TTGO VGA32)

A Super Famicom / Super Nintendo (SNES) emulator for the LILYGO TTGO VGA32 (ESP32 + FabGL).
Technical notes (how it runs, the controller format, build switches) are in `TECHNICAL.md`.

> ⚠️ **Notice Regarding Development & Licenses**
>
> Most of the main source code is built and modified based on AI-generated code. Therefore, the developer does not completely grasp all internal logic and cannot answer detailed questions regarding source code specifications. Thank you for your understanding.
> Please refer to the header comments at the beginning of the source code for license details and agree to them before use.

## Credits & License

- **Emulation core**: snescore (`snes*.c`, `snes*.h`, `snes*.S`), written for this collection from the public documentation of the machine (MIT License, Copyright Kure Ichiro; `LICENSE_snescore.txt`). Its results were compared with SNESticle by Icer Addis (MIT License, https://github.com/iaddis/SNESticle).
- **DSP-1**: the steps of its calculations are known thanks to Overload, The Dumper, neviksti and Andreas Naive, who worked out the program in the chip. The code is new and part of snescore; its results were compared with bsnes (https://github.com/bsnes-emu/bsnes).
- **Graphics/audio engine**: FabGL by Fabrizio Di Vittorio (GPLv3).

This sketch as a whole is distributed under the GPLv3 (`LICENSE`), with its full source. snescore keeps its MIT license notice.

## Build

- **Board Manager**: ESP32 by Espressif Systems (**v2.0.5 Recommended**). **Board**: `ESP32 Dev Module`.
- **Library**: FabGL v1.0.9, **with two files replaced** (required; otherwise the link fails with "iram0_0_seg overflowed"): copy `fabgl_patch/displaycontroller.cpp` over `FabGL/src/displaycontroller.cpp` and `fabgl_patch/vgacontroller.cpp` over `FabGL/src/dispdrivers/vgacontroller.cpp`. Other FabGL sketches keep working. Keep `build_opt.h` in the sketch folder.
- **PSRAM** (ON = `"Enabled"`, OFF = `"Disabled"`): With PSRAM ON, a software workaround for the chip errata is built in, and the speed drops by about 10%. With PSRAM OFF, the sketch enables PSRAM by itself without the workaround; this needs an ESP32 of chip revision 3 or later, so on other revisions a PSRAM OFF build does not start. Revision 3 or later with PSRAM OFF is recommended.
- **SD card pins**: choose MISO / MOSI with the boot menu item `SD` (MISO 2 / MOSI 12 = TTGO VGA32 and similar boards, MISO 35 / MOSI 12 = ORANGE ESPer and similar, MISO 35 / MOSI 2 = Switch Science FabGL board and similar; SCLK 14 and CS 13 on all). The choice is kept in the ESP32 (NVS, shared by all machines) and used from the next reset. If the SD card cannot be read, a pin selection screen appears (keyboard: Left/Right, Enter = save and restart). Until pins are chosen, the pins near the top of the `.ino` are used (TTGO VGA32). On the FabGL board, add jumpers 16 → 35 and 17 → 2.
- **EmuLauncher** (optional): switches between the machines of this collection from the boot menu. A ready-built EmuLauncher is on the [Releases](https://github.com/KureIchiro/ESP32-FabGL-EmuLauncher/releases) page (see the EmuLauncher README). To build it yourself, copy `emu_switch.h` and `partitions.csv` from the `EmuLauncher` folder into this sketch folder (see `EmuLauncher/README.md`).

## SD Card

```text
/SNES/       .sfc / .smc / .fig / .swc  (sub-folders are fine; up to 3.8 MB)
/SNES/SAVE/  states and battery backup RAM (made automatically)
```

## Controls

| | Keyboard | Controller (Serial1) |
|---|---|---|
| D-pad | Arrow keys | D-pad |
| A / B / X / Y | X / Z / S / A | Button 1 / 2 / 3 / 4 |
| L / R | Q / W | SL / SR |
| START / SELECT | Enter / Space | START / SELECT |

- The controllers of both players come through one adapter on GPIO39, in the two-byte format described in `TECHNICAL.md`.
- Controllers connected to a PC (USB / Bluetooth) also work: use PadToSerial, the PC app of this collection, in its SNES mode, and connect the TX of a 3.3 V USB-serial adapter to GPIO39.
- Bluetooth controllers also work without a PC: write PadToSerialESP32, also part of this collection, to a separate ESP32 board, use its SNES mode, and connect its GPIO25 to GPIO39 and GND to GND.
- **F12**: pause / resume. **Shift + F12**: reset (back to the boot menu).
- **F9 / F10 / F11**: load state slot 2 / 1 / 0. **Shift + F9 / F10 / F11**: save.
- **Boot menu**: ROM (opens the ROM list), Dither (ON = in-between colours are shown as fine patterns, OFF = the nearest colour), SD (SD card pins), Next (machine to start next, EmuLauncher only: Left/Right = choose, Enter = decide), Run. Up/Down = select, Enter = change / run (controller: up/down, left/right, button 1 or START = Enter).
- **ROM list**: Up/Down, PageUp/PageDown, Enter = choose / open folder, BackSpace = folder up, ESC = folder up (in the top folder: back to the menu) (controller: left/right = page, button 1 or START = Enter, button 2 = ESC).

## Limitations

- Of the cartridges with extra chips, only those with the DSP-1 are supported (no Super FX, SA-1, DSP-2 to 4 etc.). No ROMs over 3.8 MB. Two standard controllers only (no mouse, no multi-tap).
- The high-resolution modes are shown at 256 dots, and interlaced pictures as one field. PAL games run at 60 Hz.
- Some games do not run correctly.

---

# スーパーファミコン / SNES エミュレータ for ESP32(TTGO VGA32)

LILYGO TTGO VGA32(ESP32 + FabGL)用のスーパーファミコン / SNES のエミュレータです。
技術的な説明(動き方、コントローラの信号の形、ビルドスイッチ)は `TECHNICAL.md` にあります。

> ⚠️ **開発・ライセンスに関するご注意**
>
> メインソースコードの大部分は AI 生成コードをベースに構築・改変しているため、開発者もすべてのロジックを完全に把握しているわけではありません。そのため、ソースコードの詳細な仕様や内部ロジックに関する質問にはお答えできかねます。あらかじめご了承ください。
> ライセンスの詳細な条件はソースコード冒頭のヘッダコメントを参照し、同意の上でご利用ください。

## クレジットとライセンス

- **エミュレーションのコア**: snescore(`snes*.c`・`snes*.h`・`snes*.S`)。このシリーズのために、公開されている本体の資料から書いたものです(MIT ライセンス、Copyright Kure Ichiro。`LICENSE_snescore.txt`)。結果は Icer Addis さんの SNESticle(MIT ライセンス、https://github.com/iaddis/SNESticle)と比べて確かめました。
- **DSP-1**: 計算の手順は、チップのプログラムを解き明かした Overload、The Dumper、neviksti、Andreas Naive の各氏の成果によります。コードは snescore の一部として新しく書いたもので、結果は bsnes(https://github.com/bsnes-emu/bsnes)と比べて確かめました。
- **グラフィック/オーディオエンジン**: Fabrizio Di Vittorio さんの FabGL(GPLv3)。

このスケッチ全体を GPLv3 で、ソースごと配ります(`LICENSE`)。snescore には MIT ライセンスの表示をそのまま残しています。

## ビルド

- **ボードマネージャ**: ESP32 by Espressif Systems(**v2.0.5 推奨**)。**ボード**: `ESP32 Dev Module`。
- **ライブラリ**: FabGL v1.0.9。**ファイルを 2 つ差し替えてください**(必須。そのままではリンクで「iram0_0_seg overflowed」になります): `FabGL/src/displaycontroller.cpp` を `fabgl_patch/displaycontroller.cpp` で、`FabGL/src/dispdrivers/vgacontroller.cpp` を `fabgl_patch/vgacontroller.cpp` で上書きします。ほかの FabGL のスケッチもそのまま動きます。`build_opt.h` はスケッチのフォルダから消さないでください。
- **PSRAM**（ON = `"Enabled"`、OFF = `"Disabled"`）: PSRAMをONにするとソフトでのエラッタ対策が入り、10%程度速度が低下します。PSRAMをOFFにするとソフトでPSRAMを有効にし、エラッタ対策は入りません。但し、ESP32のリビジョンが3以降でないと不具合が発生するため、それ以外のリビジョンでは起動しなくしてあります。リビジョン3以降のESP32でPSRAMをOFFにすることをお勧めします。
- **SD カードのピン**: 起動メニューの「SD」で MISO / MOSI のピン番号を選びます（MISO 2・MOSI 12 = TTGO VGA32 など、MISO 35・MOSI 12 = ORANGE ESPer など、MISO 35・MOSI 2 = スイッチサイエンスの FabGL 開発ボードなど。SCLK 14・CS 13 は共通）。ESP32 の中（NVS。全機種共通）に保存し、次のリセットから使います。SD カードが読めないときはピンを選ぶ画面が出ます（キーボードの ←→、Enter = 保存して再起動）。選ぶまでは `.ino` の先頭近くのピン（TTGO VGA32）を使います。FabGL 開発ボードでは 16 → 35、17 → 2 にジャンパしてください。
- **EmuLauncher**（使うときだけ）: このシリーズの機種を起動メニューから切り替えられます。ビルド済みの EmuLauncher が[リリース](https://github.com/KureIchiro/ESP32-FabGL-EmuLauncher/releases)にあります（手順は EmuLauncher の README）。自分でビルドするときは、`EmuLauncher` のフォルダの `emu_switch.h` と `partitions.csv` を、このスケッチのフォルダにコピーします(`EmuLauncher/README.md`)。

## SD カード

```text
/SNES/       .sfc / .smc / .fig / .swc(フォルダに分けてもよい。3.8MB まで)
/SNES/SAVE/  ステートとバッテリーバックアップ RAM(自動で作ります)
```

## 操作

| | キーボード | コントローラ(Serial1) |
|---|---|---|
| 方向 | 矢印キー | 方向 |
| A / B / X / Y | X / Z / S / A | ボタン 1 / 2 / 3 / 4 |
| L / R | Q / W | SL / SR |
| START / SELECT | Enter / スペース | START / SELECT |

- コントローラは 1P・2P とも、GPIO39 につないだ 1 つのアダプタから受けます。信号の形(1 人 2 バイト)は `TECHNICAL.md` にあります。
- PC につないだコントローラ(USB・Bluetooth)も使えます。このシリーズの PC 用アプリ PadToSerial を「SNES(2 人)」で使い、3.3V の USB シリアル変換の TX を GPIO39 につなぎます。
- PC がなくても、Bluetooth のコントローラを使えます。このシリーズの PadToSerialESP32 を別の ESP32 ボードに書き込んで「SNES」で使い、その GPIO25 を GPIO39 に、GND を GND につなぎます。
- **F12**: 一時停止 / 再開。**Shift + F12**: リセット(起動メニューに戻る)。
- **F9 / F10 / F11**: ステートのスロット 2 / 1 / 0 を読み込む。**Shift + F9 / F10 / F11**: 保存。
- **起動メニュー**: ROM（ROM の一覧を開く）、Dither（ON = 出せない中間の色を細かい模様で表す、OFF = いちばん近い色にする）、SD（SD カードのピン）、Next（次に起動する機種。EmuLauncher を使うときだけ。←→ で選び Enter で決める）、Run。↑↓ = 選択、Enter = 変更 / 実行(コントローラは上下・左右、ボタン 1 か START = Enter)。
- **ROM の一覧**: ↑↓、PageUp / PageDown、Enter = 選ぶ / フォルダに入る、BackSpace = 上のフォルダ、ESC = 上のフォルダ(いちばん上のフォルダではメニューに戻る)(コントローラは左右 = ページ、ボタン 1 か START = Enter、ボタン 2 = ESC)。

## できないこと

- 追加のチップが入ったカートリッジは、DSP-1 のものだけに対応しています(スーパー FX、SA-1、DSP-2〜4 などは不可)。3.8MB を超える ROM には対応していません。コントローラは標準のもの 2 つだけです(マウスとマルチタップは不可)。
- 高解像度のモードは横 256 ドットで、インターレースは 1 フィールド分で表示します。PAL のソフトも 60Hz で動きます。
- 正しく動かないソフトもあります。
