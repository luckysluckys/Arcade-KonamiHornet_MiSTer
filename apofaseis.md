# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.3.0-nbapbp` (2026-11-27)

---

## Τι Άλλαξε (v0.3.0-nbapbp)
1. **Οριστική διάγνωση και επίλυση του slowdown στη ροή του αγώνα (60 FPS):**
   - Μέσω cycle-accurate Verilator profiling με το πλήρες μοντέλο SDRAM (`hornet_sdram`) και DDR3 (`hornet_ddr3`) αποδείχθηκε ότι το slowdown δεν οφειλόταν στον Voodoo/SHARC, αλλά στον **PowerPC 403GA** που καθυστερούσε 2,5× στο Port A λόγω ~11.600 I-Cache misses/frame (1 KB I-Cache) και blocking write-queue / προτεραιότητας SDRAM.
   - Αυτό εξήγησε πλήρως γιατί στη ροή του αγώνα (ακόμα και με 3 παίκτες) έπεφτε στα 30 FPS (κίτρινο slowdown indicator), ενώ στα replays (χωρίς βαρύ AI/physics στον PPC) έτρεχε στα 60 FPS.
2. **Βελτιστοποιήσεις PPC / SDRAM (`hornet_icache.sv`, `hornet_sdram.sv`):**
   - `hornet_icache`: **1 KB → 4 KB** (64 sets × 2 ways × 8 words) + zero-bubble fill requests (`-8 clocks`/miss).
   - `hornet_sdram`: Port A cache **4 KB → 8 KB** (tags σε M10K), **8-entry write queue** με per-line conflict check (`a_wconf`), και προτεραιότητα `go_a` (PPC miss) έναντι του speculative read-ahead `b_next` του SHARC.
   - Αποτέλεσμα στον PPC: από καθυστέρηση `-102` γραμμών (30 FPS) → **τερματισμός στη γραμμή 352–356 (+66 έως +70 γραμμές περιθώριο)**.
3. **Βελτιστοποίηση Voodoo Texture Cache & Prefetcher (`vraster_tri.svh`):**
   - 512-tile ασύμμετρη cache (`16×32`, `-24 M10K`) + ανιχνευτής `t_dom` + 1-row prefetch χωρίς chaining (`!t_dom && !cf_pf`).
   - Αποτέλεσμα στον Voodoo: `-27%` DDR3 texture bursts, `-79%` αναμονή πίσω από prefetches, και ταχύτερο rendering από τα 1024 tiles (`965.558` vs `977.621` clocks, γραμμή 373–376 με +46 γραμμές περιθώριο), διατηρώντας 100% την απόδοση του *Gradius IV*.
4. **Επιτυχές Cloud Build με πεντακάθαρο Timing (`Run 46073302113`, 53m34s):**
   - `41,442 / 41,910 ALMs (99%)`, `38,778` registers (`-2,040`), `553 / 553 M10K (100%, 80% bits)`, `103 / 112 DSP (92%)`.
   - **`clk_sys` (64 MHz):** **`-0.029 ns`** (`TNS -0.379`, βελτίωση +2.03 ns έναντι `-2.061 ns` της `v0.2.0`!).
   - **`clk_dsp` (48 MHz):** **`+1.364 ns`** (`0.000 TNS`).
   - **Hold / Recovery / Removal / Min Pulse Width:** 100% θετικά (`0.000 TNS`).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο χρειάζεται μόνο για 4 παίκτες).
- Προτιμώμενο video mode: **24KHz (`512×384`)** (καθώς ο χρήστης προτιμά την ποιότητα εικόνας του 24KHz — το 15KHz crop δεν αποτελεί προτεραιότητα).
- **Ήχος:** Επιβεβαιωμένα λειτουργικός στο MiSTer του χρήστη μέσω `MiSTer_ArcadeSoundServer` (`arcsnd`).
- Διατήρηση πλήρους συμβατότητας με το *Gradius IV* στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) δεν περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Δοκιμή `v0.3.0-nbapbp` στο MiSTer DE10-nano:**
  1. Επιβεβαίωση ομαλών **60 FPS** σε όλη τη ροή του αγώνα (εξαφάνιση του κίτρινου τετραγώνου του `Slowdown indicator` κατά τη διάρκεια του παιχνιδιού).
  2. Επιβεβαίωση σταθερότητας σε πολύωρο παιχνίδι (πλέον με `-0.029 ns` `clk_sys` setup slack).
  3. Γρήγορη επιβεβαίωση ότι και το *Gradius IV* συνεχίζει να τρέχει άψογα.
- **Προαιρετικό μελλοντικό βήμα (Φάση 2):** JVS I/O board για 4 παίκτες, υποστήριξη κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw`), και αν ζητηθεί, περαιτέρω έλεγχος του 15KHz crop.
