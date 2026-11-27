# Αρχείο Αλλαγών (CHANGELOG)

**Δημιουργός / Συγγραφέας τροποποιήσεων:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Βάση:** `ppriest/Arcade-KonamiHornet_MiSTer` (commit `87f9866`)

---

## v0.3.0-nbapbp (2026-11-27)

### Επίλυση Slowdown στη Ροή του Αγώνα — Σταθερά 60 FPS Gameplay
Με cycle-accurate Verilator profiling (πλήρες μοντέλο `hornet_sdram` + `hornet_ddr3`) εντοπίστηκε ότι η αιτία του slowdown στη ροή του αγώνα (ακόμα και με 3 παίκτες στην κάμερα, ενώ στα replays έπαιζε κανονικά) ήταν η συμφόρηση του **PowerPC 403GA** στο SDRAM Port A και στη μικρή 1 KB instruction cache (~11.600 I-Cache misses/frame, >72% όλης της κίνησης του Port A), σε συνδυασμό με αλυσιδωτά άχρηστα texture prefetches στον Voodoo στις περιστραμμένες επιφάνειες του παρκέ.

- **PPC Instruction Cache 1 KB → 4 KB & Zero-Bubble Fills** (`rtl/board/hornet_icache.sv`):
  - Επέκταση από 16 σε **64 sets × 2 ways × 8 words (4 KB)** (`+2 M10K`).
  - Combinational `m_req`/`m_addr` σε `C_LOOK` miss και `C_FILL` `m_ack`, εξαλείφοντας `8` χαμένα clocks (bubbles) σε κάθε I-Cache miss.
- **SDRAM Port A Cache 4 KB → 8 KB, Non-Blocking Write Queue & Προτεραιότητα PPC** (`rtl/mister/hornet_sdram.sv`):
  - Επέκταση Port A cache σε **256 lines (8 KB)** (`+4 M10K` data + `1 M10K` `u_at` tags, `-2 MLABs`).
  - Αύξηση της write queue από 4 σε **8 entries** (στο ίδιο 1 MLAB `u_wq`) με per-line conflict tracking (`a_wconf`) ώστε τα read misses του PPC να μην περιμένουν writes σε άλλα lines.
  - Προτεραιότητα πραγματικών PPC misses (`go_a`) έναντι του speculative read-ahead του SHARC (`b_next`).
- **Voodoo 512-Tile Cache & Προσαρμοστικός Prefetcher** (`rtl/raster/vraster_tri.svh`):
  - Ασύμμετρη 512-tile texture cache (`16×32` — `TSB = 4, TTB = 5`, **`-24 M10K`**).
  - Ανιχνευτής κυρίαρχου άξονα `t` (`t_dom`) στα `q9–q10` (12-bit fixed-point step) + περιορισμός σε 1-row prefetch χωρίς chaining (`!t_dom && !cf_pf`).
  - Αποτέλεσμα: **-27% DDR3 texture bursts** (`48.620 → 35.600`), **-79% αναμονή πίσω από prefetches** (`250.098 → 52.020` clocks) και **ταχύτερο Voodoo rendering από τα 1024 tiles** (`965.558` vs `977.621` clocks)!
- **Επαναφορά High-Performance Timing Settings** (`KonamiHornet.qsf`):
  - Επαναφορά `OPTIMIZATION_MODE "HIGH PERFORMANCE EFFORT"`, `QII_AUTO_PACKED_REGISTERS NORMAL`, `PHYSICAL_SYNTHESIS_REGISTER_DUPLICATION ON`, `ALM_REGISTER_PACKING_EFFORT MEDIUM` και `SPEED` optimization σε `hornet_icache` και `hornet_sdram`.

### Επαλήθευση Verilator (`+sdram +ddr3 +ddrlat=15 +ddrbusy=10`)
- **3D Gameplay (`nbapbp-board2500`, 3 συνεχόμενα frames):**
  - **PPC:** από καθυστέρηση `-102` γραμμών (30 FPS) → τερματισμός στη **γραμμή 352–356** (**+66 έως +70 γραμμές περιθώριο → 60 FPS**).
  - **SHARC / Voodoo:** τερματισμός στη **γραμμή 373–376** (**+46 έως +49 γραμμές περιθώριο**).
  - `0 / 196.608` pixel differences στο frame 1, `0` σφάλματα SDRAM, κανονικό `swapbufferCMD` σε κάθε frame.
- **Title Screen (`nbapbp-board1800`, 2 frames):** `0 / 196.608` pixel differences, `0` σφάλματα SDRAM.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46073302113`, 53m34s)
- **Έτοιμο bitstream:** `KonamiHornet_20261127.rbf` (4.680.592 bytes)
- **Logic utilization (ALMs):** `41,442 / 41,910` (**99%**), **Total registers:** `38,778` (`-2,040` vs `v0.2.0`)
- **Total RAM Blocks (M10K):** `553 / 553` (**100%**, `4,533,750 / 5,662,720` bits = 80%)
- **Total DSP Blocks:** `103 / 112` (**92%**)
- **Timing (TimeQuest STA):**
  - **`clk_sys` (64 MHz):** **`-0.029 ns`** (`TNS -0.379` — τεράστια βελτίωση από `-2.061 ns / TNS -50.900`!)
  - **`clk_dsp` (SHARC 48 MHz):** **`+1.364 ns`** (`0.000 TNS`)
  - **`h2f_user0_clk` / `sdram_clk_pin`:** `+1.951 ns` / `+3.745 ns` (`0.000 TNS`)
  - **`pll_hdmi`:** `-0.674 ns` (βελτίωση από `-0.813 ns`)
  - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS` σε όλα τα ρολόγια).

---

## v0.2.0-nbapbp (2026-11-27)

### Διορθώσεις από την 1η Δοκιμή σε Πραγματικό MiSTer DE10-nano
- **Επίλυση δεξιού cropping σε 15KHz (`600×236`)** (`rtl/board/hornet_video.sv`, `rtl/board/hornet_board.sv`, `rtl/board/hornet_sdpram.sv`):
  - Το `nbapbp` σε `15KHz` ρυθμίζει το Voodoo σε `600×236` (`videoDimensions = 0x00ec0258`), ενώ το core είχε σταθερό `VIS_W = 512` (κόβοντας τα δεξιά 88 pixels).
  - Πλέον το `v_width` διαβάζεται δυναμικά από το `videoDimensions[9:0]` και το `hornet_video` υποστηρίζει έως **640 pixels πλάτος** (`u_vbuf` 320×64, `u_kbuf` 2560×17 σε 5 M10K `hornet_sdpram`), διατηρώντας 100% συμβατότητα με `24KHz` (`512×384`) και *Gradius IV* (`512×192`).
- **Επαναφορά πλήρους 1024-tile 3D texture cache (`TCB = 5`)** (`rtl/raster/vraster_tri.svh`):
  - Επαναφέρθηκε το texture cache του Voodoo από 256 σε **1024 tiles** (4× μεγαλύτερο, ακριβώς όπως στο *Gradius IV*) για την αντιμετώπιση του slowdown στη ροή του αγώνα.
- **Βελτιστοποίηση M10K & LABs χωρίς καμία απώλεια λειτουργικότητας:**
  - `rtl/mister/hornet_sdram.sv`: μετατροπή των 4 `g_al` από `hornet_dpram` σε `hornet_sdpram` (`-4 M10K`), `at`/`ct` tags σε MLAB (`-2 M10K`), πακετάρισμα της write queue σε `sharc2_lutram` (`-2 M10K`, `-11 LABs`).
  - `rtl/board/hornet_icache.sv`: `u_w0`/`u_w1` σε M10K `hornet_sdpram` (`-2 M10K`), ρητά `sharc2_lutram` MLABs για τα tags `tg0`/`tg1` (`-31 LABs`, 0 M10K).
  - `rtl/mister/hornet_sndbridge.sv`: `q[16]` σε MLAB (`-2 M10K`).
  - `rtl/board/hornet_x76f041.sv`: αφαίρεση αχρησιμοποίητου 16-byte password-reprogramming buffer (`-20 LABs`).
  - `KonamiHornet.qsf`: στοχευμένο `AUTO_SHIFT_REGISTER_RECOGNITION OFF` σε `vraster`/`osd`/`shadowmask`/`vga_scaler_out` (κρατώντας ανέπαφο το `ascal`), `BALANCED` mode, `MINIMIZE AREA` register packing και `AREA` σε μη-κρίσιμα modules.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46060286387`, 41m21s)
- **Έτοιμο bitstream:** `KonamiHornet_20261127.rbf` (4.680.592 bytes)
- **Logic utilization (ALMs):** `41,623 / 41,910` (**99%**)
- **Total RAM Blocks (M10K):** **`553 / 553`** (**100%**)
- **Total DSP Blocks:** `103 / 112` (**92%**)
- **Total registers:** `40,818`
- **Timing (TimeQuest STA):**
  - `clk_dsp` (SHARC 48 MHz): `+1.188 ns` (`0.000 TNS`)
  - `h2f_user0_clk` / `sdram_clk_pin`: `+2.572 ns` / `+3.745 ns` (`0.000 TNS`)
  - `clk_sys` (64 MHz): `-2.061 ns` (`TNS -50.900`, worst-case 85°C — προς παρακολούθηση σε πραγματικό hardware)
  - `pll_hdmi`: `-0.813 ns`
  - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS` σε όλα τα ρολόγια).

---

## v0.1.1-nbapbp (2026-11-27)

### Cloud FPGA Build (Quartus Prime Lite 17.0.2 — Cyclone V DE10-nano)
- **Επιτυχές compile & παραγωγή `.rbf`:** Παράχθηκε το bitstream `KonamiHornet_20261127.rbf` (4.633.800 bytes) μέσω GitHub Actions (Run `46035132832`, 37m20s), με `40,375 / 41,910 ALMs (96%)` και `545 / 553 M10K (99%)`.
- **1η δοκιμή σε πραγματικό MiSTer DE10-nano:** Το *NBA Play By Play* μπουτάρει και τρέχει κανονικά, εντοπίστηκαν όμως right-edge cropping σε 15KHz (`600×236` vs `512`) και slowdown στον αγώνα (λόγω 256-tile cache), τα οποία διορθώθηκαν στη `v0.2.0-nbapbp`.

---

## v0.1.0-nbapbp (2026-11-27)

### Νέες Λειτουργίες & Διορθώσεις για NBA Play By Play (`nbapbp`)
- **Security EEPROM `X76F041`** (`rtl/board/hornet_x76f041.sv`): Υλοποίηση τσιπ προστασίας X76F041 (MLAB, 0 M10K) + φόρτωση 548 bytes μέσω `ioctl index 1`. Επαληθεύτηκε 302/302 reads.
- **K037122 SRAM Quarter 3 remap** (`rtl/board/hornet_board.sv`): Δυναμικό remap του 3ου bank βάσει `k037122_reg[13][2]` (0 επιπλέον M10K).
- **SHARC DMA Packing (`DMA_PACK=1`)** & **SHARC Data Memory 24K + Fold (`DM_WORDS=24576`, `DM_FOLD=1`)**.
- **Έτοιμο `.mra`** (`releases/NBA Play By Play (ver UAB).mra`) με `security_eeprom_uab` (index 1) και προ-αρχικοποιημένο M48T58 NVRAM σε 2P JAMMA mode.
- **Επαλήθευση Verilator:** Title screen 0/196.608 λάθος pixels, 3D gameplay 282/196.608 (99,86% πανομοιότυπο με MAME).
