# Αρχείο Αλλαγών (CHANGELOG)

**Δημιουργός / Συγγραφέας τροποποιήσεων:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Βάση:** `ppriest/Arcade-KonamiHornet_MiSTer` (commit `87f9866`)

---

## v0.1.1-nbapbp (2026-11-27)

### Cloud FPGA Build (Quartus Prime Lite 17.0.2 — Cyclone V DE10-nano)
- **Επιτυχές compile & παραγωγή `.rbf`:** Παράχθηκε το έτοιμο bitstream `KonamiHornet_20261127.rbf` (4.633.800 bytes) μέσω GitHub Actions (Run `46035132832`, 37m20s).
- **Διόρθωση CI workflow** (`.github/workflows/build-rbf.yml`): Εκτέλεση του Quartus 17.0.2 container μέσω `docker run` σε `ubuntu-latest` ώστε να μην υπάρχει ασυμβατότητα glibc με το Node 24 των GitHub Actions.
- **Συμβατότητα Quartus 17.0.2 SystemVerilog:**
  - `rtl/board/hornet_sdpram.sv` & `rtl/raster/vraster_tri.svh`: Αφαίρεση του `parameter string`, προσθήκη παραμέτρου `WORD(1)` και `power_up_uninitialized("TRUE")` για καθαρό MLAB synthesis.
  - `rtl/board/hornet_x76f041.sv`: Μεταφορά τοπικών δηλώσεων στην κορυφή του `always_ff` και `ALTERA_RESERVED_QIS` guard στο `initial` loop του `data_mem`.

### Πραγματικοί Πόροι & Χρονισμός (DE10-nano `5CSEBA6U23I7`)
- **Logic utilization (ALMs):** `40,375 / 41,910` (96%)
- **Total RAM Blocks (M10K):** `545 / 553` (99% — 8 ελεύθερα blocks έναντι 553/553 του baseline!)
- **Total DSP Blocks:** `103 / 112` (92%)
- **Total registers:** `38,152`
- **Timing (TimeQuest STA):**
  - `clk_dsp` (SHARC 48 MHz): `+1.657 ns` (0.000 TNS)
  - `clk_sys` (64 MHz): `-0.001 ns` (1 ps)
  - `h2f_user0_clk`: `+2.856 ns` (0.000 TNS)
  - `sdram_clk_pin`: `+3.745 ns` (0.000 TNS)
  - `pll_hdmi`: `-0.442 ns` (ίδια τάξη μεγέθους με το upstream MiSTer HDMI scaler `sys/`)
  - **Hold / Recovery / Removal / Minimum Pulse Width:** 100% θετικά (`0.000 TNS` σε όλα τα ρολόγια).

---

## v0.1.0-nbapbp (2026-11-27)

### Νέες Λειτουργίες & Διορθώσεις για NBA Play By Play (`nbapbp`)
- **Security EEPROM `X76F041`** (`rtl/board/hornet_x76f041.sv`): Υλοποιήθηκε το τσιπ προστασίας X76F041 με βάση το MAME (`x76f041.cpp`), με single-port MLAB array (0 M10K blocks), σύνδεση στα `sysreg_w[3]/[4]` & `sysreg_r[3]` (`hornet_board.sv`) και φόρτωση 548 bytes μέσω `ioctl index 1` (`KonamiHornet.sv`). Επαληθεύτηκε bit-exact σε 302/302 αναγνώσεις έναντι MAME bootlog.
- **K037122 SRAM Quarter 3 remap** (`rtl/board/hornet_board.sv`): Το 3ο SRAM bank εξυπηρετεί πλέον δυναμικά το Quarter 3 (`0x6000–0x7FFF`) όταν το bit 2 του καταχωρητή `0x34` είναι 1 (NBA Play By Play) και το Quarter 2 όταν είναι 0 (Gradius IV), με **0 επιπλέον M10K blocks**.
- **SHARC DMA Packing** (`rtl/board/hornet_board.sv`): Ενεργοποιήθηκε το `.DMA_PACK(1)` για τις 16-to-32 packed DMA μεταφορές (`DMAC6 = 0x341`) του NBA Play By Play.
- **SHARC Data Memory 24K + Fold** (`rtl/cpu/sharc2/sharc2_core.sv`, `rtl/board/hornet_dpram.sv`): Αυξήθηκε η εσωτερική μνήμη δεδομένων SHARC από 16K σε 24K words (`+28 M10K`) με address fold των σελίδων `0x2E000–0x2EFFF` στην αχρησιμοποίητη περιοχή `0x28800–0x297FF`, υποστηρίζοντας τόσο το NBA Play By Play όσο και το Gradius IV.
- **Εξισορρόπηση M10K για DE10-nano** (`rtl/raster/vraster_tri.svh`, `rtl/raster/vraster.sv`, `rtl/board/hornet_sdpram.sv`): Μείωση του texture cache από 1024 σε 256 tiles (`TCB = 4`, `-28..-32 M10K`), μεταφορά των span tables `u_par`/`u_wrow` σε MLAB (`-8 M10K`) και μείωση on-chip command FIFO σε 256 entries (`FIFO_AW = 8`, `-1..-2 M10K`).
- **Έτοιμο `.mra`** (`releases/NBA Play By Play (ver UAB).mra`): Προστέθηκε το `<rom index="1">` για το `security_eeprom_uab` και προ-αρχικοποιημένο M48T58 NVRAM ώστε να μπαίνει απευθείας στο παιχνίδι χωρίς σφάλμα RTC.
- **Cloud Build Workflow** (`.github/workflows/build-rbf.yml`): Προστέθηκε GitHub Actions workflow με Quartus Prime Lite 17.0.2 (Cyclone V) για αυτόματο cloud compile του `.rbf`.

### Επαλήθευση (Verilator Simulation)
- `X76F041` bootlog replay: **302 / 302 reads, 0 mismatches**.
- `nbapbp` Title Screen (frame 1800): **0 / 196.608 pixels διαφορά** από το MAME (από 55.596 λάθος pixels στο baseline).
- `nbapbp` 3D Gameplay (frame 2500): **282 / 196.608 pixels διαφορά** (99,86% πανομοιότυπο με το MAME, ίδια fixed-point ακρίβεια με το Gradius IV).
- `.mra` byte-for-byte έλεγχος ROM image: **100% πανομοιότυπο**.
