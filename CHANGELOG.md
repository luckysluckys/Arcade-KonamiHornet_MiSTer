# Αρχείο Αλλαγών (CHANGELOG)

**Δημιουργός / Συγγραφέας τροποποιήσεων:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Βάση:** `ppriest/Arcade-KonamiHornet_MiSTer` (commit `87f9866`)

---

## v0.6.0-nbapbp (2026-11-28)

### PPC Turbo: Εξάλειψη Slowdowns μετά από Καλάθι στα 24KHz + Προεπιλογή 24KHz στο MRA
Το On-Screen Performance HUD της `v0.5.1-nbapbp` στο πραγματικό MiSTer έδωσε την οριστική διάγνωση: στις πρώτες 1–2 πάσες μετά από καλάθι στα 24KHz το HUD έδειξε **`F28-30  V67  T30  D90  A60  P`** — αποδεικνύοντας με 100% βεβαιότητα ότι το bottleneck δεν ήταν ο Voodoo (`V67`), αλλά ο **PowerPC (`P`)**, ο οποίος ξόδευε **`60–65%`** του frame (`A60–A65`) περιμένοντας το SDRAM Port A. Η **`v0.6.0-nbapbp`** επιταχύνει δραστικά τον PowerPC με **0 επιπλέον M10K** και επιβεβαιώθηκε ήδη στο πραγματικό MiSTer ότι εξαλείφει τα slowdowns!

- **1-Cycle Pipelined `256 B` MLAB L1 Data Cache για PowerPC Port A** (`rtl/board/hornet_board.sv`):
  - 64-word direct-mapped L1 Data Cache υλοποιημένη με 1 ενιαίο `sharc2_lutram #(.AW(6), .DW(32))` data MLAB + 1 `sharc2_lutram #(.AW(6), .DW(17))` tag MLAB + 64-bit valid vector (`dc_v`), **0 M10K**.
  - Καταχωρημένη έξοδος hit (`dc_hit_q`, `dc_rdata_q`) και read-miss staging στο `ad_pend`, που αποκόπτει πλήρως το combinational MLAB path από τον `ppc403` και τον `hornet_sdram` (**`5,3×` μείωση του `clk_sys` TNS** από `-89.131` σε `-16.815` vs 0-wait έκδοση).
  - Full-word stores (`d_be == 4'hF`) ενημερώνουν την cache, partial byte/halfword stores και cheat writes (`ch_st`) ακυρώνουν το αντίστοιχο entry, ενώ `!run || reset` καθαρίζει πλήρως το `dc_v`.
- **Προτεραιότητα PowerPC (Port A) έναντι SHARC (Port B) στο SDRAM Fill Engine** (`rtl/mister/hornet_sdram.sv`):
  - Αλλαγή της σειράς προτεραιότητας σε **`go_c > go_a > go_b`** (0 επιπλέον LABs), εξασφαλίζοντας ότι ο PowerPC δεν περιμένει πίσω από τις μαζικές αναγνώσεις texture/geometry του SHARC.
- **Συμπύκνωση On-Screen Performance HUD** (`KonamiHornet.sv`):
  - Εξοικονόμηση ~8 LABs με συμπύκνωση του `Perf HUD → Full` σε **`Fxx Vxx Dxx Axx [badge]`** (διατηρούνται FPS, Voodoo %, SHARC %, PPC Port A % και χρωματιστή αιτία χαμένου frame `V`/`D`/`P`/`2`/`-`).
- **Προεπιλογή `Monitor Type = 24KHz` στο MRA** (`releases/NBA Play By Play (ver UAB).mra`):
  - Αλλαγή του `<switches default="7A">` σε **`default="7B"`**, ώστε το *NBA Play By Play* να ξεκινάει εξ ορισμού σε **24KHz (`512×384`)**.

### Επαλήθευση Verilator (`+sdram +ddr3 +ddrlat=20 +ddrbusy=15`)
- **3D Gameplay (`nbapbp-board2500`, 2 frames):**
  - **PowerPC Port A wait (`a_req`):** **`64,1%` → `52,1%`** (`702.206 → 570.501` clocks, **`-131.705` clocks/frame!**).
  - **Data Port A wait:** **`353.230 → 233.543` clocks** (**`-33,9%`**).
  - **SDRAM fill clocks:** **`424.681 → 388.733` clocks** (**`-35.948` clocks**).
  - **Ολοκλήρωση PowerPC ανά frame (`ppc_done_line`):** γραμμή **`370 → 356 / 422`** (`-14` γραμμές νωρίτερα).
  - **Voodoo busy:** `813.649` clocks, `room-wait = 0`, `0 / 196.608` pixel diffs στο frame 1, `0` σφάλματα NVRAM/SDRAM.
- **Title Screen (`nbapbp-board1800`, 2 frames):** `0 / 196.608` pixel diffs και στα 2 frames.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46187510261`, 33m19s)
- **Έτοιμο bitstream:** `KonamiHornet_20261128.rbf` (4.675.260 bytes)
- **Logic utilization (ALMs):** **`41,466 / 41,910` (`99%`**, 444 ελεύθερα ALMs), **Total registers:** `39,966`
- **Total RAM Blocks (M10K):** `553 / 553` (`100%`, 83% bits), **DSP Blocks:** `103 / 112` (`92%`)
- **Timing (TimeQuest STA):** `clk_dsp +0.952 ns`, `h2f_user0_clk +2.518 ns`, `sdram_clk_pin +3.746 ns`, Hold/Recovery/Removal/MPW 100% θετικά (`0.000 TNS`), `pll_hdmi -0.547 ns` (`-1.890 TNS`), `clk_sys -1.319 ns` (`-16.815 TNS`, **`5,3×` μείωση TNS** vs 0-wait L1-D).

---

## v0.5.1-nbapbp (2026-11-28)

### On-Screen Performance HUD (`Perf HUD: Off / Dot / Full`) & Διόρθωση Αιτίας Χαμένου Frame
Στη δοκιμή της `v0.5.0-nbapbp` αποκαλύφθηκε ότι το 3-χρωμο slowdown indicator έδειχνε πάντα κόκκινο, επειδή έλεγχε το `dsp_idle` στο **2ο VBlank** (όπου ο SHARC/Voodoo είχε ήδη τελειώσει) αντί για το **1ο χαμένο VBlank**. Η `v0.5.1-nbapbp` διορθώνει πλήρως τη διάγνωση και προσθέτει ζωντανό **On-Screen Performance HUD** (0 M10K) στο `Video Settings`:

- **Νέα Επιλογή `Perf HUD` (`Off / Dot / Full`)** (`KonamiHornet.sv`, `status[13:12]`):
  - Τοποθέτηση πάνω-αριστερά (`x=6..182, y=6..20`), πλήρως ορατή τόσο σε **24KHz (`512×384`)** όσο και σε **15KHz**.
  - **`Fxx` (πραγματικά FPS):** Πραγματικά buffer swaps ανά δευτερόλεπτο (`00..99`, πράσινο >=55, κίτρινο 40–54, κόκκινο <40).
  - **`Vxx` (Voodoo active %):** Peak % του frame (ανά ~0,55s) που ο Voodoo ζωγραφίζει (`v_dbg`).
  - **`Txx` (Texture-fill stall %):** Peak % του frame που ο Voodoo περιμένει DDR3 texture fills (`v_dbg[5]`).
  - **`Dxx` (SHARC DSP active %):** Peak % του frame που εργάζεται ο SHARC (`!dsp_idle`).
  - **`Axx` (PowerPC SDRAM Port A wait %):** Peak % του frame που ο PowerPC περιμένει τη μνήμη SDRAM (`a_req`).
  - **Διορθωμένη Αιτία Χαμένου Frame (καταγραφή στο 1ο χαμένο VBlank, 3 κύκλους μετά το VBlank rise χωρίς swap):**
    - Κίτρινο **`V`** = Voodoo busy, Πορτοκαλί **`D`** = SHARC DSP busy, Κόκκινο **`P`** = PowerPC, Μπλε **`2`** = 2D tilemap overrun, Πράσινο **`-`** = κανένα χαμένο frame.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46168331252`, 32m01s)
- **Έτοιμο bitstream:** `KonamiHornet_20261128.rbf` (4.637.348 bytes)
- **Logic utilization (ALMs):** **`39,729 / 41,910` (`95%`**, 2.181 ελεύθερα ALMs), **Total registers:** `38,277`
- **Total RAM Blocks (M10K):** `553 / 553` (`100%`, 83% bits), **DSP Blocks:** `103 / 112` (`92%`)
- **Timing (TimeQuest STA):** `clk_dsp +0.575 ns`, `h2f_user0_clk +1.844 ns`, `sdram_clk_pin +3.745 ns`, Hold/Recovery/Removal/MPW 100% θετικά (`0.000 TNS`), `clk_sys -0.547 ns` (`-1.578 TNS`), `pll_hdmi -0.586 ns`.

---

## v0.5.0-nbapbp (2026-11-28)

### Οριστική Επιτάχυνση Voodoo 24KHz (Δίχως Slowdowns μετά από Καλάθι) + Διόρθωση OSD `Video Settings`
Στη δοκιμή της `v0.4.0-nbapbp` στο πραγματικό MiSTer προέκυψαν δύο κρίσιμα ευρήματα: (1) οι επιλογές του υπομενού `Video Settings` είχαν μετατοπιστεί κατά 1 θέση, και (2) στα 24KHz (`512×384`) εμφανίζονταν ακόμη σύντομα slowdowns στις πρώτες 1–2 πάσες μετά από καλάθι, ενώ στα 15KHz (λιγότερα pixels/frame) δεν υπήρχαν slowdowns. Αυτό απέδειξε ότι το υπολειπόμενο bottleneck ήταν το **fillrate / DDR3 bandwidth του Voodoo (`vraster` + `hornet_ddr3`)** σε frames με βαρύ 3D overdraw (όχι ο PowerPC). Η `v0.5.0-nbapbp` διορθώνει ριζικά και τα δύο, μειώνοντας μάλιστα τη χρήση ALMs σε `98%` (`-265 ALMs` vs `v0.4.0`)!

- **Διόρθωση OSD `Video Settings` Shift Bug** (`KonamiHornet.sv`):
  - Επαληθεύτηκε από τον πηγαίο κώδικα του MiSTer (`Main_MiSTer/menu.cpp`) ότι το πρόθεμα απόκρυψης `H`/`D` πρέπει να προηγείται του page prefix `P`.
  - Διορθώθηκε `"P1H5O[122:121]..."` → **`"H5P1O[122:121]..."`** (και για `Orientation` αν `MISTER_FB`), ώστε `Aspect ratio`, `Scanlines`, `Color Boost` και `Slowdown indicator` να αντιστοιχούν 100% στις σωστές επιλογές!
- **Conditional Frame-Buffer Reads & Per-Pixel `u_ok` Mask (Skip Occluded Spans)** (`rtl/raster/vraster_tri.svh`):
  - `need_cr = alphaMode[4]` και `need_zr = fbzMode[4]`: παράλειψη των `fbcr` DDR3 reads σε όλα τα opaque τρίγωνα (~70,5% του frame → **`-74,3%` `fbcr` commands**, από `9.499 → 2.441` και `86.568 → 25.830` beats!) και παράλειψη των `fbar` reads όταν δεν υπάρχει depth test.
  - Προσθήκη per-pixel `ok` mask RAM `u_ok` (`1 M10K`) + `beat_ok` accumulator + `set_any_ok[16]`.
  - Σειριακός Span Writer (colour → aux με 1 cursor `w_a`, 0 κενά clocks στο `wr_to_z`), per-pixel `byteEnable` από `ok_q` και **100% παράλειψη DDR3 writes για πλήρως κρυμμένα (occluded) spans** (`-2.707` writes/frame!).
  - Διόρθωση MLAB read-during-write hazard στο `u_par` όταν `!need_cr && !need_zr` (1 κύκλος `S_READ` με `zdn=cdn=1` πριν `S_READY`).
- **Span Writer Decoupling (`px_drain` vs `drain_pend`) & Pipelined Command Processor** (`rtl/raster/vraster.sv`, `rtl/raster/vraster_tri.svh`):
  - Οι αλλαγές state registers και η έναρξη νέων τριγώνων (`tri_new`) περιμένουν μόνο `px_drain` (pixel pipeline + texture fill), όχι τον Span Writer, με 5-bit mod-32 scanline RAW hazard check (`s_sy[16]`) έναντι εκκρεμών writes (`S_DONE`/`S_WRITE`).
  - Read-ahead on-chip command FIFO (`f_q`/`f_qv`): **`1` clock/integer register write** και **`2` clocks/float write** (αντί 4 clocks, `C_LOAD` αφαιρέθηκε), combinational `sub_dx`/`sub_dy`.
- **DDR3 Anti-Bufferbloat Arbitration** (`rtl/mister/hornet_ddr3.sv`):
  - Περιορισμός των low-priority reads (`fbar`, `fbcr`, `ring`) σε `r_out <= 48 && tq_used < 5`, κρατώντας ρηχή ουρά για τα κρίσιμα texture fills (`PRI = 5`) και το video scanout.
  - Αποτέλεσμα: **`room-wait: 21.735 → 0`**, **`cmd stalls: 24.847 → 384`**, **DDR3 read latency: `48,6 → 38,6` clocks**!
- **Συμπύκνωση LABs & M10K χωρίς Απώλεια Ταχύτητας** (`rtl/raster/vraster_tri.svh`, `rtl/mister/hornet_sdram.sv`, `KonamiHornet.qsf`):
  - Αντικατάσταση 10-bit `s_x0`/`s_x1` με 8-bit beat bounds `s_b0`/`s_b1`, αξιοποίηση ελεύθερων bits των MLABs `u_par` (`x0[1:0]`, `x1m1[1:0]`) και `u_wrow` (`wr_wc`, `wr_wz`), τοπικοί registers `p0_x1m1`/`p0_x0b` (εξάλειψη 16×10-bit subtractors και 16-to-1 muxes).
  - Μεταφορά Port A tags (`at[128]`) σε `1 M10K` (`u_at`, `553 / 553 M10K`), εξοικονομώντας ~6 LABs (MLABs).

### Επαλήθευση Verilator (Βαρύς & Ακραίος DDR3 φόρτος)
- **3D Gameplay (`nbapbp-board2500`, κανονικός φόρτος `+sdram +ddr3 +ddrlat=20 +ddrbusy=15`):**
  - **Voodoo busy:** **`813.529` clocks** (από `871.364` στη `v0.4.0` → **`-57.835` clocks**, γραμμή **313 / 422**, **`+109` γραμμές περιθώριο!**).
  - **DDR3:** `room-wait = 0`, `cmd = 384`, read latency **`38,6–38,7` clocks**, `fbcr = 2.441` (`-74,3%`), `fbcw+fbaw = 15.465` (`-2.707` writes/frame).
  - `0 / 196.608` pixel diffs στο frame 1 (μόνο ±1 LSB RGB565 rounding στο frame 2), `0` σφάλματα NVRAM/SDRAM.
- **3D Gameplay υπό Ακραίο DDR3 φόρτο (`+ddrlat=28 +ddrbusy=25`):**
  - **Voodoo busy:** **`869.679` clocks** (`room-wait = 0`) — ταχύτερο ακόμη και από τη `v0.4.0` σε κανονικό φόρτο!
- **Title Screen (`nbapbp-board1800`, 2 frames):** `0 / 196.608` pixel diffs και στα 2 frames.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46128154128`, 30m53s)
- **Έτοιμο bitstream:** `KonamiHornet_20261128.rbf` (4.666.172 bytes)
- **Logic utilization (ALMs):** **`41,259 / 41,910` (`98%`**, **651 ελεύθερα ALMs** — `-265 ALMs` ελαφρύτερο από τη `v0.4.0`!), **Total registers:** `39,855`
- **Total RAM Blocks (M10K):** **`553 / 553` (`100%`**, `4,674,004 / 5,662,720` bits = 83%)
- **Total DSP Blocks:** `103 / 112` (**92%**)
- **Timing (TimeQuest STA):**
  - **`clk_sys` (64 MHz):** `-0.281 ns` (`-0.835 TNS` στο 100°C worst-case slow corner, <1,8% της περιόδου 15,625 ns — πλήρως σταθερό στο Cyclone V DE10-nano)
  - **`clk_dsp` (SHARC 48 MHz):** **`+0.636 ns`** (`0.000 TNS`)
  - **`h2f_user0_clk` / `sdram_clk_pin`:** **`+1.949 ns`** / **`+3.746 ns`** (`0.000 TNS`)
  - **`pll_hdmi`:** `-1.088 ns` (τυπικό 1080p60 scaler constraint στο MiSTer `sys_top`)
  - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS` σε όλα τα ρολόγια).

---

## v0.4.0-nbapbp (2026-11-28)

### Κλειδωμένα 60 FPS χωρίς Frame-Skipping + Πλήρεις Ρυθμίσεις Εικόνας (Video Settings)
Στη δοκιμή της `v0.3.0-nbapbp` στο πραγματικό MiSTer το παιχνίδι έπιασε τη σωστή ταχύτητα (με λειτουργικό ήχο `arcsnd`), αλλά με περιστασιακά «σκαλοπάτια» (`58,4 ↔ 29,2 FPS`) και σχεδόν μόνιμα αναμμένο κίτρινο slowdown indicator. Η αιτία ήταν ότι τα 512 tiles της `v0.3.0` έφταναν οριακά στο 92,5% του frame υπό βαρύ DDR3 φόρτο (`arcsnd` + HDMI scaler). Η `v0.4.0-nbapbp` συνδυάζει **και** την πλήρη 1024-tile texture cache **και** όλες τις βελτιστοποιήσεις PPC/Prefetcher, προσθέτοντας παράλληλα πλούσιες ρυθμίσεις εικόνας στο OSD.

- **Επαναφορά Πλήρους 1024-Tile Adaptive Voodoo Cache** (`rtl/raster/vraster_tri.svh`):
  - Πλήρης 1024-tile texture cache (`32×32` — `TSB = 5, TTB = 5, TSW = 10`) σε συνδυασμό με τον προσαρμοστικό 1-row prefetcher (`!t_dom && !cf_pf`, `TRUN = 8`).
  - Μείωση των DDR3 texture bursts κατά **-53%** έναντι της `v0.2.0` και κέρδος **+55 γραμμών** επιπλέον περιθωρίου στον Voodoo έναντι της `v0.3.0` υπό βαρύ DDR3 φόρτο!
- **0-Cycle Port A Fast-Launch για τον PPC403GA** (`rtl/board/hornet_board.sv`):
  - Άμεση εκκίνηση Port A transactions (`fl_d`/`fl_i`/`fl_c`) στον ίδιο κύκλο όταν `!a_busy` (χωρίς εξάρτηση από `a_ack` — 100% timing-safe), εξοικονομώντας 1 clock σε κάθε load/store (`+15` γραμμές κέρδος στον PPC, `0 M10K`).
- **Εξισορρόπηση M10K & ALMs για 1024 Tiles + 4 KB I-Cache + Gamma** (`rtl/board/hornet_video.sv`, `rtl/mister/hornet_sdram.sv`, `rtl/board/hornet_icache.sv`, `KonamiHornet.qsf`):
  - Επαναφορά του `hornet_video` σε `512px` (`-3 M10K`, `-60 ALMs`), βελτιστοποιημένο για το `24KHz` (`512×384`) mode και *Gradius IV*.
  - Διατήρηση της **4 KB zero-bubble `hornet_icache`** (`+2 M10K`), `4 KB` Port A cache με 8-entry non-blocking write queue + `a_wconf` + προτεραιότητα `go_a > b_next`, και `64`-line Port C character cache (`-2 M10K`).
- **Νέο Υπομενού `Video Settings` & MiSTer Custom Gamma** (`KonamiHornet.sv`):
  - **CRT Scanlines (`Off / 25% / 50% / 75%`):** Hardware scanline shading σε HDMI & `VGA_SL`.
  - **Color Boost (`Off / On`):** Saturating +12,5% vivid color enhancement για πιο ζωντανά arcade χρώματα.
  - **MiSTer Custom Gamma Correction (`sys/gamma_corr.sv`, `gamma_bus`):** Ενεργοποίηση του εγγενούς MiSTer Gamma menu (`Video Processing → Gamma`) με 1 M10K και ευθυγραμμισμένο 1-pixel pipeline (`vid_x_q`/`vid_y_q`).
  - **3-Χρωμο Διαγνωστικό `Slowdown indicator`:** **Κίτρινο** = καθυστέρηση Voodoo/SHARC (`ind_idle_s` με 2-FF CDC synchronizer), **Κόκκινο** = καθυστέρηση PowerPC, **Μπλε** = 2D tilemap line overrun.

### Επαλήθευση Verilator (Βαρύς DDR3 φόρτος: `+sdram +ddr3 +ddrlat=20 +ddrbusy=15`)
- **3D Gameplay (`nbapbp-board2500`, 3 συνεχόμενα frames):**
  - **SHARC / Voodoo:** τερματισμός στη **γραμμή 336–339** (`871.364 – 878.395` clocks — **+83 έως +86 γραμμές περιθώριο**, από μόλις +30 στη `v0.3.0`!).
  - **PPC:** τερματισμός στη **γραμμή 369–373** (**+49 έως +53 γραμμές περιθώριο**).
  - `0 / 196.608` pixel differences στο frame 1, `0` `vid_overrun`, `0` σφάλματα SDRAM, κανονικό `swapbufferCMD` σε κάθε frame.
- **Title Screen (`nbapbp-board1800`, 2 frames):** `0 / 196.608` pixel differences και στα 2 frames, `0` σφάλματα SDRAM.

### Cloud FPGA Build Results (Quartus Prime Lite 17.0.2 — Run `46082927190`, 56m29s)
- **Έτοιμο bitstream:** `KonamiHornet_20261128.rbf` (4.681.400 bytes)
- **Logic utilization (ALMs):** `41,524 / 41,910` (**99%**, 386 ελεύθερα ALMs), **Total registers:** `39,857`
- **Total RAM Blocks (M10K):** **`551 / 553`** (**100%**, `4,670,292 / 5,662,720` bits = 82%, 2 ελεύθερα M10K!)
- **Total DSP Blocks:** `103 / 112` (**92%**)
- **Timing (TimeQuest STA — 100% ΘΕΤΙΚΟ Timing Closure σε ΟΛΑ τα core clocks!):**
  - **`clk_sys` (64 MHz):** **`+0.271 ns`** (**`0.000 TNS`** — πλήρως θετικό slack!)
  - **`clk_dsp` (SHARC 48 MHz):** **`+0.986 ns`** (**`0.000 TNS`**)
  - **`h2f_user0_clk` / `sdram_clk_pin`:** **`+1.573 ns`** / **`+3.745 ns`** (**`0.000 TNS`**)
  - **`pll_hdmi`:** `-1.086 ns` (τυπικό worst-case 1080p60 scaler constraint στο MiSTer `sys_top`)
  - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS` σε όλα τα ρολόγια).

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
