# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.5.1-nbapbp` (2026-11-28)

---

## Τι Άλλαξε (v0.5.1-nbapbp — Διαγνωστικό On-Screen Perf HUD)
1. **Διόρθωση bug στο 3-χρωμο slowdown indicator (`KonamiHornet.sv`):**
   - Η αιτία χαμένου frame καταγράφεται πλέον στο **1ο χαμένο VBlank** (3 κύκλους μετά το VBlank rise χωρίς swap) αντί στο 2ο VBlank, διαχωρίζοντας με ακρίβεια **Voodoo (`V`, κίτρινο)**, **SHARC DSP (`D`, πορτοκαλί)**, **PowerPC (`P`, κόκκινο)** και **2D overrun (`2`, μπλε)**.
2. **Πλήρες On-Screen Performance HUD (`Perf HUD: Off / Dot / Full`, 0 M10K):**
   - Εμφάνιση πάνω-αριστερά (`x=6..182, y=6..20`, ορατό και στα 24KHz και στα 15KHz) με πραγματικά **FPS (`Fxx`)**, **Voodoo % (`Vxx`)**, **Texture-fill stall % (`Txx`)**, **SHARC % (`Dxx`)**, **PPC Port A SDRAM wait % (`Axx`)** και γράμμα αιτίας.
   - Cloud Build `46168331252` (`32m01s`): `39,729 / 41,910 ALMs (95%)`, `553 / 553 M10K (100%)`, `clk_dsp +0.575 ns`, `h2f_user0_clk +1.844 ns`, `sdram_clk_pin +3.745 ns`.
3. **Στόχος δοκιμής:** 10 δευτερόλεπτα παιχνιδιού (καλάθι + 2 πάσες σε 24KHz και σύγκριση με 15KHz) για οριστική διάγνωση του πραγματικού bottleneck πριν αποφασίσουμε αν χρειάζεται τελική `v0.6.0` (π.χ. PPC Data Cache / DDR3 tuning) ή αν είμαστε στο φυσικό όριο του υλικού/παιχνιδιού.

## Τι Άλλαξε (v0.5.0-nbapbp)
1. **Διόρθωση OSD `Video Settings` Shift Bug (`KonamiHornet.sv`):**
   - Ο parser του `Main_MiSTer/menu.cpp` επεξεργάζεται πρώτα το prefix απόκρυψης (`H`/`D`) και μετά το page prefix (`P`). Η αλλαγή `"P1H5O[122:121]..."` → `"H5P1O[122:121]..."` αποκαθιστά πλήρως τη σωστή αντιστοίχιση όλων των επιλογών (`Aspect ratio`, `Scanlines`, `Color Boost`, `Slowdown indicator`).
2. **Επιτάχυνση Voodoo 24KHz & Εξάλειψη Slowdowns μετά από Καλάθι (`vraster.sv`, `vraster_tri.svh`, `hornet_ddr3.sv`):**
   - Η παρατήρηση του χρήστη ότι στα 15KHz δεν υπήρχαν slowdowns (σε αντίθεση με τα 24KHz στις πρώτες 1–2 πάσες μετά από καλάθι) απέδειξε ότι το υπολειπόμενο bottleneck ήταν το fillrate & DDR3 bandwidth του Voodoo σε frames με βαρύ overdraw.
   - **Conditional FB reads (`alphaMode[4]`, `fbzMode[4]`):** `-74,3%` `fbcr` reads (`9.499 → 2.441`).
   - **Per-pixel `u_ok` mask (1 M10K) & Serial Span Writer:** 100% παράλειψη DDR3 writes σε occluded spans (`-2.707` writes/frame) + διόρθωση `u_par` MLAB read-during-write hazard όταν `!need_cr && !need_zr`.
   - **Span Writer Decoupling (`px_drain` vs `drain_pend`, 5-bit `s_sy`, `tri_new`) & Pipelined Command Processor (`1` clk int / `2` clk float).**
   - **DDR3 Anti-Bufferbloat (`r_out <= 48 && tq_used < 5` για low-pri reads):** `room-wait = 0` (από `21.735`), `cmd = 384` (από `24.847`), read latency `38,6` clocks (από `48,6`).
   - **Verilator (`board2500`):** Voodoo busy **`813.529` clocks** (από `871.364` στη `v0.4.0` → **`-57.835` clocks**, **`+109` γραμμές περιθώριο!**). Υπό ακραίο DDR3 φόρτο (`+ddrlat=28 +ddrbusy=25`): **`869.679` clocks** (`room-wait = 0`).
3. **Συμπύκνωση LABs & Επιτυχές Cloud Build (`Run 46128154128`, 30m53s):**
   - `s_b0`/`s_b1` 8-bit + packing στο `u_par`/`u_wrow` + `p0_x1m1`/`p0_x0b` regs (0 per-set subtractors), `u_at` σε `1 M10K` (`hornet_sdram.sv`), επαναφορά `vraster:voodoo` σε `SPEED` & `ROUTER_LCELL_INSERTION ON`.
   - **Αποτέλεσμα:** **`41,259 / 41,910 ALMs (98%)`** (`-265 ALMs` vs `v0.4.0`!), `39,855` registers, `553 / 553 M10K (100%, 83% bits)`, `103 / 112 DSP (92%)`.
   - **Timing:** `clk_dsp +0.636 ns`, `h2f_user0_clk +1.949 ns`, `sdram_clk_pin +3.746 ns`, `Hold/Recovery/Removal/MPW` 100% θετικά (`0.000 TNS`), `clk_sys -0.281 ns` (`-0.835 TNS` στο 100°C slow corner, απολύτως ασφαλές για DE10-nano).

## Ιστορικό Προηγούμενης Έκδοσης (v0.4.0-nbapbp)
- Πλήρης 1024-tile adaptive Voodoo cache + 0-cycle Port A launch + 4 KB zero-bubble PPC I-Cache + 8-entry non-blocking write queue (`go_a > b_next`) + `Video Settings` (Scanlines, Color Boost, MiSTer Custom Gamma, 3-χρωμο Slowdown indicator). Build `46082927190` (`41,524 ALMs`, `551 M10K`, `clk_sys +0.271 ns`).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο χρειάζεται μόνο για 4 παίκτες).
- Προτιμώμενο video mode: **24KHz (`512×384`)** (καθώς ο χρήστης προτιμά την ποιότητα εικόνας του 24KHz — το 15KHz crop δεν αποτελεί προτεραιότητα).
- **Ήχος:** Επιβεβαιωμένα λειτουργικός στο MiSTer του χρήστη μέσω `MiSTer_ArcadeSoundServer` (`arcsnd`). Διατηρείται πάντα ενεργό το ALSA bridge στο `sys_top`.
- Διατήρηση πλήρους συμβατότητας με το *Gradius IV* στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) δεν περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Δοκιμή `v0.5.0-nbapbp` στο MiSTer DE10-nano:**
  1. Επιβεβαίωση ότι στο υπομενού `Video Settings` όλες οι επιλογές (`Aspect ratio`, `Scanlines`, `Color Boost`, `Slowdown indicator`) αντιστοιχούν πλέον σωστά.
  2. Επιβεβαίωση σταθερών 60 FPS στα **24KHz (`512×384`)** χωρίς slowdowns μετά από καλάθι στις πρώτες 1–2 πάσες (και παρατήρηση του 3-χρωμου `Slowdown indicator`).
  3. Γρήγορη επιβεβαίωση ότι και το *Gradius IV* συνεχίζει να τρέχει άψογα.
- **Προαιρετικό μελλοντικό βήμα (Φάση 2):** JVS I/O board για 4 παίκτες και υποστήριξη κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw`).
