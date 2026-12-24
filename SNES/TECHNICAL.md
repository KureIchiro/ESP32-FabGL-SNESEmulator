# SUPER FAMICOM Emulator for ESP32: technical notes

## Picture

- 256×224 dots, centred in FabGL's 320×240 mode (double-scanned to 640×480, 60.1 Hz). Each line is written straight into the VGA line buffer; there is no second frame buffer. Each frame starts at the VGA vertical blank, so the picture does not tear. A frame that starts late is not drawn (at most two frames in a row).
- The TTGO VGA32 has 2 bits per colour (64 colours), the machine has 5. With Dither ON, a fixed 2×2 pattern shows the colours in between; the pattern also goes through the screen brightness, windows and colour math, which are all done with 5 bits.
- The lines are drawn on the other CPU core (the one that runs `loop()`, with the sound). For each line the emulation puts a copy of the picture registers into a queue (32 lines) and goes on. When the queue is full, or when the game is about to change picture memory that waiting lines still need, the emulation core draws lines too instead of waiting. The result is the same as drawing every line at its time.
- All background modes (0 to 7, with Mode 7), sprites with their limits per line, windows, colour math, mosaic, HDMA. The registers of a line are those at its start; changes in the middle of a line show from the next line.

## CPUs, sound and memory

- 65C816 (`snes_cpux.S`): written in the ESP32's machine language by a generator (`tools/`; 517 handlers for the native mode with 8/16-bit registers; the most used ones are in IRAM, the others in flash). Its program counter, clock count, registers and flags stay in ESP32 registers. The rare cases (emulation mode, decimal arithmetic, code in I/O areas) are done by the portable core in `snes_cpu.c`. Loops that only wait are fast-forwarded with the same result.
- SPC700 (`snes_spcx.S`): made the same way. It runs when something looks at it (the ports, the end of a group of lines), with its three timers.
- S-DSP (`snes_dsp.c`, `snes_dspx.S`): 8 voices with BRR, Gaussian interpolation, ADSR/GAIN, noise, pitch modulation and echo, at 32000 Hz. The output goes to the 8-bit DAC with noise shaping. The sound is made with the emulated time; the small difference to the clock of the DAC is evened out by leaving out or repeating single samples with a crossfade.
- DSP-1 (`snes_dsp1.c`): the calculator chip in some cartridges (Mode 7 in perspective, rotations, distances). Its commands are calculated directly, in the same 16-bit steps as the program in the chip, so the results are the same to the last bit. They are ready at once (the chip takes 3 to 120 µs). It answers as a DSP-1B; the first DSP-1, which has a fault in the distance command, is used for the one game whose demonstration was recorded with it. Reading out the data ROM of the chip gives 0. Registers: LoROM up to 1 MB at 20-3F:8000-FFFF, larger LoROM at 60-6F:0000-7FFF, HiROM at 00-1F:6000-7FFF (and the same banks + 80h).
- Timing: master clock counts for every access (6/8/12 clocks, FastROM), DMA/HDMA, the refresh pause, NMI, H/V interrupts, automatic joypad reading. NTSC only.
- Internal RAM: VRAM (64 KB), picture (56 KB), the first 8 KB of the work RAM (direct page and stack), tables and buffers. PSRAM: the other 120 KB of the work RAM, the sound RAM, the backup RAM and the ROM. ROMs up to 2 MB are placed in the upper half of the PSRAM, which goes through the cache of the other core.
- FabGL patch: the stock FabGL keeps its drawing routines in IRAM, and with them this sketch does not fit. The patched `displaycontroller.cpp` keeps them in flash; the patched `vgacontroller.cpp` does so only when a sketch defines `FABGL_VGA_DRAW_ATTR` empty (this sketch does, in `build_opt.h`). Both files stay under FabGL's GPLv3 (`fabgl_patch/LICENSE`).

## Controller

Serial1 (RX = GPIO39, 115200 bps, 8N1). The adapter sends two bytes for each controller about every 12 ms; a button that is pressed is 0.

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|
| Set 0 | player (0 = 1P, 1 = 2P) | 0 | SELECT | START | Right | Left | Down | Up |
| Set 1 | player (0 = 1P, 1 = 2P) | 1 | SR | SL | Button 4 | Button 3 | Button 2 | Button 1 |

Buttons 1 to 4 are A, B, X, Y; SL and SR are L and R. A controller that sends nothing counts as released, so the second controller may be left out.

## Saves

- States: `/SNES/SAVE/<ROM name>_<slot>.sta` (about 270 KB; only for the same ROM).
- Battery backup RAM: `/SNES/SAVE/<ROM name>.srm` (the usual format), saved 2 seconds after the game writes it, and at least every 30 seconds while the game keeps writing.

## Build switches

`SNES.ino`: SNES_MAX_SKIP (frames in a row that may be left out). `snes_host.h`: SN_RENDER_SHARE (the emulation core draws instead of waiting), SN_RENDER_RING, SN_GAIN (loudness; it goes down by itself when a game is louder). `snes.h`: SN_CPU_PLAIN (only the portable 65C816). `snes_spc.c`: SN_SPC_ASM. `snes_dsp.c`: SN_DSP_ASM, SN_DSP_ATTR. `snes_draw.c`: SN_DRAW_ASM. The defaults are recommended.

---

# スーパーファミコン エミュレータ for ESP32: 技術的な説明

## 画面

- 256×224 ドットを、FabGL の 320×240 のモード(縦横 2 倍で 640×480・60.1Hz)の中央に出します。各ラインを VGA の行バッファへ直接書き、もう 1 枚のバッファはありません。フレームは VGA の垂直帰線で始めるので絵が裂けません。遅れて始まったフレームは描きません(続けて 2 フレームまで)。
- TTGO VGA32 は 1 色 2 ビット(64 色)、本体は 5 ビットです。Dither を ON にすると、間の色を 2×2 の決まった模様で表します。明るさ・ウィンドウ・色の演算は 5 ビットで計算してから模様にします。
- ラインはもう一方の CPU コア(`loop()` のコア。音と同じ)で描きます。エミュレーションはラインごとに画面のレジスタを写して(32 ライン分までためる)先へ進みます。ためる場所がいっぱいのときと、まだ描いていないラインが使う画面メモリをゲームが書き換えるときは、待つ代わりにエミュレーションのコアもラインを描きます。結果は、各ラインをその時刻に描いたときと同じです。
- 背景の全モード(0〜7。モード 7 を含む)、1 ラインの枚数制限のあるスプライト、ウィンドウ、色の演算、モザイク、HDMA に対応しています。1 ラインはその始まりのレジスタで描きます。ラインの途中の変更は次のラインから出ます。

## CPU・音・メモリ

- 65C816(`snes_cpux.S`): ESP32 の機械語で、生成プログラム(`tools/`)で作っています(ネイティブモードの 8 / 16 ビットのレジスタ用に 517 個の処理。よく使うものは IRAM、残りはフラッシュ)。プログラムカウンタ・クロック数・レジスタ・フラグを ESP32 のレジスタに置いたまま実行します。まれな場合(エミュレーションモード、10 進の計算、I/O の領域での実行)は `snes_cpu.c` の移植用のコアが受け持ちます。待つだけのループは、結果が変わらない範囲で早送りします。
- SPC700(`snes_spcx.S`): 同じ作り方です。だれかが見るとき(ポート、何ラインかごとの区切り)にまとめて実行します。タイマー 3 つも扱います。
- S-DSP(`snes_dsp.c`・`snes_dspx.S`): 8 音(BRR、ガウス補間、ADSR / GAIN、ノイズ、ピッチモジュレーション、エコー)を 32000Hz で作ります。8 ビットの DAC にはノイズシェーピングをかけて出します。音はエミュレーションの時刻で作り、DAC の時計とのわずかなずれは、1 サンプルを抜くか重ねて(つなぎ目はなめらかに)吸収します。
- DSP-1(`snes_dsp1.c`): 一部のカートリッジに入っている計算用のチップです(モード 7 の遠近、回転、距離)。チップの中のプログラムと同じ 16 ビットの手順で直接計算するので、結果は最後の 1 ビットまで同じです。答えはすぐに出ます(本物は 3〜120µs)。DSP-1B として動き、距離の計算に不具合がある最初の DSP-1 は、デモがそれで記録された 1 本のソフトでだけ使います。チップのデータ ROM の読み出しには 0 を返します。レジスタの場所は、1MB までの LoROM が 20〜3F:8000〜FFFF、それより大きい LoROM が 60〜6F:0000〜7FFF、HiROM が 00〜1F:6000〜7FFF です(+80h のバンクも同じ)。
- タイミング: アクセスごとのクロック(6 / 8 / 12、FastROM)、DMA / HDMA、リフレッシュの停止、NMI、H / V 割り込み、パッドの自動読み取りを、マスタークロックで数えます。NTSC だけです。
- 内部 RAM: VRAM(64KB)、画面(56KB)、ワーク RAM の先頭 8KB(ダイレクトページとスタック)、表とバッファ。PSRAM: ワーク RAM の残り 120KB、音の RAM、バックアップ RAM、ROM。2MB までの ROM は PSRAM の後ろ半分に置きます(もう一方のコアのキャッシュを通る場所)。
- FabGL の差し替え: 元の FabGL は描画の処理を IRAM に置くため、そのままではこのスケッチが入りません。差し替えた `displaycontroller.cpp` はその処理をフラッシュに置き、`vgacontroller.cpp` はスケッチが `FABGL_VGA_DRAW_ATTR` を空に定義したとき(このスケッチは `build_opt.h` で定義)だけフラッシュに置きます。どちらも FabGL と同じ GPLv3 です(`fabgl_patch/LICENSE`)。

## コントローラ

Serial1(RX = GPIO39、115200bps、8N1)。アダプタはコントローラ 1 つにつき 2 バイトを、約 12ms ごとに送ります。押しているボタンが 0 です。

| ビット | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|
| 組 0 | プレイヤー(0 = 1P、1 = 2P) | 0 | SELECT | START | 右 | 左 | 下 | 上 |
| 組 1 | プレイヤー(0 = 1P、1 = 2P) | 1 | SR | SL | ボタン 4 | ボタン 3 | ボタン 2 | ボタン 1 |

ボタン 1〜4 は A・B・X・Y、SL・SR は L・R です。何も送ってこないコントローラは「押していない」になるので、2P は無くてもかまいません。

## セーブ

- ステート: `/SNES/SAVE/<ROM の名前>_<スロット>.sta`(約 270KB。同じ ROM でだけ使えます)。
- バッテリーバックアップ RAM: `/SNES/SAVE/<ROM の名前>.srm`(一般的な形式)。ゲームが書き換えてから 2 秒後に、書き続けるゲームでも 30 秒に 1 回は保存します。

## ビルドスイッチ

`SNES.ino`: SNES_MAX_SKIP(続けて間引くフレームの数)。`snes_host.h`: SN_RENDER_SHARE(エミュレーションのコアが、待つ代わりに描く)、SN_RENDER_RING、SN_GAIN(音の大きさ。大きいゲームでは自動で下がる)。`snes.h`: SN_CPU_PLAIN(移植用の 65C816 だけを使う)。`snes_spc.c`: SN_SPC_ASM。`snes_dsp.c`: SN_DSP_ASM・SN_DSP_ATTR。`snes_draw.c`: SN_DRAW_ASM。既定のままをお勧めします。
