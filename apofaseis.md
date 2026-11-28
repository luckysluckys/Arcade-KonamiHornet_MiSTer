# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.4.0-nbapbp` (2026-11-28)

---

## Τι Άλλαξε (v0.4.0-nbapbp)
1. **Οριστική εξάλειψη του frame-skipping / «σκαλοπατιών» υπό βαρύ DDR3 φόρτο (`arcsnd` + HDMI scaler):**
   - Στη `v0.3.0-nbapbp` το παιχνίδι έπιασε τη σωστή ταχύτητα, αλλά με 512 tiles ο Voodoo βρισκόταν στο 92,5% του frame υπό βαρύ DDR3 φόρτο, προκαλώντας περιστασιακές εναλλαγές `58,4 ↔ 29,2 FPS` και σχεδόν μόνιμο κίτρινο slowdown indicator.
   - Στη `v0.4.0-nbapbp` επαναφέρθηκε η **πλήρης 1024-tile texture cache** (`vraster_tri.svh`) διατηρώντας παράλληλα τον προσαρμοστικό 1-row prefetcher (`!t_dom && !cf_pf`), τη **4 KB zero-bubble PPC I-Cache**, την 8-entry non-blocking write queue + προτεραιότητα `go_a > b_next`, και προστέθηκε **0-cycle Port A fast-launch** (`hornet_board.sv`).
   - Αποτέλεσμα στον Verilator υπό βαρύ DDR3 φόρτο (`+ddrlat=20 +ddrbusy=15`): ο **Voodoo/SHARC** τερματίζει στη **γραμμή 336–339 (+83 έως +86 γραμμές περιθώριο)** και ο **PPC** στη **γραμμή 369–373 (+49 έως +53 γραμμές περιθώριο)** — με `0 / 196.608` pixel diffs!
2. **Πλήρεις Ρυθμίσεις Εικόνας στο OSD (`KonamiHornet.sv` — `Video Settings`):**
   - **CRT Scanlines (`Off / 25% / 50% / 75%`)** σε HDMI & `VGA_SL`.
   - **Color Boost (`Off / On`)** (+12,5% saturating arcade vivid enhancement).
   - **MiSTer Custom Gamma Correction (`sys/gamma_corr.sv`, `gamma_bus`)** — ξεκλειδώνει το εγγενές μενού Gamma του MiSTer (`Video Processing`).
   - **3-Χρωμο Διαγνωστικό `Slowdown indicator`:** Κίτρινο (Voodoo/SHARC), Κόκκινο (PPC), Μπλε (2D tilemap overrun).
3. **Εξοικονόμηση M10K/ALMs ώστε να χωρέσουν ΟΛΑ μαζί:**
   - Επαναφορά του `hornet_video` σε `512px` (`-3 M10K`, `-60 ALMs`), βέλτιστο για το `24KHz` (`512×384`) mode που προτιμά ο χρήστης.
   - `4 KB` Port A cache + `64`-line Port C cache (`-2 M10K`) → συνολικά `551 / 553 M10K` (με 2 ελεύθερα blocks!).
4. **Επιτυχές Cloud Build με 100% ΘΕΤΙΚΟ Timing Closure στα Core Clocks (`Run 46082927190`, 56m29s):**
   - `41,524 / 41,910 ALMs (99%)`, `39,857` registers, `551 / 553 M10K (100%, 82% bits)`, `103 / 112 DSP (92%)`.
   - **`clk_sys` (64 MHz):** **`+0.271 ns`** (**`0.000 TNS`** — πλήρως θετικό slack!).
   - **`clk_dsp` (48 MHz):** **`+0.986 ns`** (**`0.000 TNS`**).
   - **`h2f_user0_clk` / `sdram_clk_pin`:** **`+1.573 ns`** / **`+3.745 ns`** (**`0.000 TNS`**).
   - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS`).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο χρειάζεται μόνο για 4 παίκτες).
- Προτιμώμενο video mode: **24KHz (`512×384`)** (καθώς ο χρήστης προτιμά την ποιότητα εικόνας του 24KHz — το 15KHz crop δεν αποτελεί προτεραιότητα).
- **Ήχος:** Επιβεβαιωμένα λειτουργικός στο MiSTer του χρήστη μέσω `MiSTer_ArcadeSoundServer` (`arcsnd`). Διατηρείται πάντα ενεργό το ALSA bridge στο `sys_top`.
- Διατήρηση πλήρους συμβατότητας με το *Gradius IV* στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) δεν περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Δοκιμή `v0.4.0-nbapbp` στο MiSTer DE10-nano:**
  1. Επιβεβαίωση ομαλής, «κλειδωμένης» ροής **60 FPS (58,41 Hz)** χωρίς «σκαλοπάτια» / frame-skipping και σβηστό `Slowdown indicator` σε όλη τη διάρκεια του αγώνα.
  2. Δοκιμή των νέων επιλογών εικόνας (*Video Settings*: Scanlines 25%/50%/75%, Color Boost, MiSTer Custom Gamma).
  3. Γρήγορη επιβεβαίωση ότι και το *Gradius IV* συνεχίζει να τρέχει άψογα.
- **Προαιρετικό μελλοντικό βήμα (Φάση 2):** JVS I/O board για 4 παίκτες και υποστήριξη κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw`).
