# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.6.0-nbapbp` (2026-11-28)

---

## Τι Άλλαξε (v0.6.0-nbapbp — PPC Turbo & Προεπιλογή 24KHz)
1. **Οριστική διάγνωση μέσω Perf HUD (`v0.5.1`) στο πραγματικό MiSTer:**
   - 24KHz κανονική ροή: `F59 V97 T60 D99 A60 P/V`
   - 24KHz μετά από καλάθι (στιγμή slowdown): **`F28-30 V67 T30 D90 A60 P`** (15KHz σύγκριση: `F58 V70 T30 D96 A65 P`).
   - Αποδείχθηκε ότι το bottleneck ήταν ο **PowerPC (`P`)** με `60–65%` αναμονή στο SDRAM Port A (`A60–A65`), όχι ο Voodoo (`V67`).
2. **1-Cycle Pipelined `256 B` MLAB L1 Data Cache (`rtl/board/hornet_board.sv`):**
   - 64-word direct-mapped L1-D σε 1 data MLAB (`AW=6, DW=32`) + 1 tag MLAB (`AW=6, DW=17`) + `dc_v[63:0]` (**0 M10K**).
   - Registered hit path (`dc_hit_q`, `dc_rdata_q`) + read-miss staging στο `ad_pend`, που έριξε το `clk_sys` TNS **`5,3×`** (`-89.131 → -16.815 TNS`) κρατώντας όλη την επιτάχυνση.
   - Verilator `board2500`: `a_req: 64,1% → 52,1%` (`-131.705` clocks), data Port A wait **`-33,9%`**, `fill_clks -35.948`, `ppc_done_line: 370 → 356 / 422`, `0 / 196.608` pixel diffs.
3. **Προτεραιότητα Port A έναντι Port B (`rtl/mister/hornet_sdram.sv`):** `go_c > go_a > go_b` (0 LABs).
4. **Compact Perf HUD (`KonamiHornet.sv`):** `F V D A [badge]` (`-8` LABs).
5. **MRA (`releases/NBA Play By Play (ver UAB).mra`):** Προεπιλογή `Monitor Type = 24KHz` (`default="7B"`).
6. **Cloud Build `46187510261` (`33m19s`):** `41,466 / 41,910 ALMs (99%)`, `39,966` regs, `553 / 553 M10K (100%)`, `clk_dsp +0.952 ns`, `h2f_user0_clk +2.518 ns`, `sdram_clk_pin +3.746 ns`, Hold/Recovery/Removal/MPW 100% θετικά (`0.000 TNS`). Επιβεβαιώθηκε ήδη στο πραγματικό MiSTer (δοκιμή Run `46183079898`) ότι **εξαλείφθηκαν τα slowdowns μετά από καλάθι**!

## Ιστορικό Προηγούμενων Εκδόσεων
- **`v0.5.1-nbapbp` (Build `46168331252`, `39,729 ALMs`):** Διόρθωση 3-χρωμου indicator (1ο χαμένο VBlank) + On-Screen `Perf HUD: Off / Dot / Full` (0 M10K).
- **`v0.5.0-nbapbp` (Build `46128154128`, `41,259 ALMs`):** Διόρθωση OSD `Video Settings` shift bug (`H5P1O`), Conditional FB reads (`-74,3% fbcr`), `u_ok` per-pixel mask & skip occluded writes (`-2.707`/frame), Span Writer decoupling (`px_drain`), Pipelined Command Processor, DDR3 Anti-Bufferbloat (`room-wait = 0`), Port A tags σε 1 M10K (`553 / 553`).
- **`v0.4.0-nbapbp` (Build `46082927190`, `41,524 ALMs`):** Πλήρης 1024-tile adaptive Voodoo cache + 0-cycle Port A launch + 4 KB zero-bubble PPC I-Cache + 8-entry non-blocking write queue + `Video Settings` (Scanlines, Color Boost, Custom Gamma, Slowdown indicator).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο χρειάζεται μόνο για 4 παίκτες).
- Προτιμώμενο video mode: **24KHz (`512×384`)**, πλέον προεπιλεγμένο στο `.mra` (`default="7B"`).
- **Ρυθμίσεις εντός παιχνιδιού (διάρκεια περιόδων, δυσκολία, Free Play, ήχος):** Γίνονται από το αυθεντικό **Test / Service Menu** του *NBA Play By Play* (κουμπί `Test`: `L` στο gamepad / `F2` στο πληκτρολόγιο) και σώζονται αυτόματα στην NVRAM (`nbapbp.nvm`, auto-save σε 1s μετά από `SAVE AND EXIT`).
- **Ήχος:** Επιβεβαιωμένα λειτουργικός στο MiSTer του χρήστη μέσω `MiSTer_ArcadeSoundServer` (`arcsnd`). Διατηρείται πάντα ενεργό το ALSA bridge στο `sys_top`.
- Διατήρηση πλήρους συμβατότητας με το *Gradius IV* στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) δεν περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Τελική δοκιμή `v0.6.0-nbapbp` (Run `46187510261`) στο MiSTer DE10-nano:**
  1. Επιβεβαίωση πολύωρης σταθερότητας και ομαλών 60 FPS στα **24KHz** (και έλεγχος της πτώσης του `A%` στο `Perf HUD → Full`).
  2. Δοκιμή του ενσωματωμένου **Test Menu** (`L` / `F2`) για διάρκεια περιόδων, Free Play κ.λπ. και επιβεβαίωση ότι μένουν αποθηκευμένα μετά από επανεκκίνηση.
  3. Γρήγορη επιβεβαίωση ότι και το *Gradius IV* συνεχίζει να τρέχει άψογα.
- **Προαιρετικές μελλοντικές προσθήκες (αν ζητηθούν):**
  - Κουμπί συντόμευσης `Open Test Menu` μέσα στο MiSTer OSD κάτω από τα DIP switches (για arcade sticks χωρίς `L`).
  - Φάση 2: JVS I/O board για 4 παίκτες και υποστήριξη κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw`).
