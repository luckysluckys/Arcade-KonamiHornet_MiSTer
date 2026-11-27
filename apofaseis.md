# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.2.0-nbapbp` (2026-11-27)

---

## Τι Άλλαξε (v0.2.0-nbapbp)
1. **Επίλυση δεξιού cropping σε 15KHz (`600×236`):** Δυναμικό `v_width` από `videoDimensions[9:0]` έως 640 pixels σε `hornet_board.sv` και `hornet_video.sv` (`u_vbuf` 320×64, `u_kbuf` 2560×17 σε `hornet_sdpram`). Πλέον δεν κόβονται τα δεξιά 88 pixels σε 15KHz, ενώ παραμένει 100% συμβατό με `24KHz` (`512×384`) και *Gradius IV* (`512×192`).
2. **Επαναφορά πλήρους 1024-tile texture cache (`TCB = 5`):** 4× μεγαλύτερο texture cache στο `vraster_tri.svh` (ακριβώς όπως στο *Gradius IV*) για την αντιμετώπιση του slowdown στη ροή του αγώνα.
3. **Εξοικονόμηση M10K & LABs χωρίς απώλεια λειτουργικότητας:** `hornet_sdpram` σε `g_al`, `u_w0/u_w1`, `u_kbuf`, ρητά `sharc2_lutram` MLABs σε `hornet_icache` tags και `hornet_sdram` write queue, `MLAB` σε `sndbridge`/`at`/`ct`, trim αχρησιμοποίητου password-reprogramming buffer στο `hornet_x76f041`, και στοχευμένο `AUTO_SHIFT_REGISTER_RECOGNITION OFF` + `BALANCED`/`MINIMIZE AREA` στο `KonamiHornet.qsf`.
4. **Επιτυχές Cloud Build (Run `46060286387`, 41m21s):** `41,623 / 41,910 ALMs (99%)`, `553 / 553 M10K (100%)`, `103 / 112 DSP (92%)`. Hold/Recovery/Removal 100% θετικά (`0.000 TNS`). Setup `clk_dsp +1.188 ns`, `clk_sys -2.061 ns` (worst-case 85°C — προς δοκιμή σταθερότητας στο hardware).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο χρειάζεται μόνο για 4 παίκτες).
- Ήχος μέσω του ήδη συμβατού `MiSTer_ArcadeSoundServer` (`arcsnd` στον ARM του MiSTer — υποστηρίζει ήδη `nbapbp` με 16 MB samples, τα sound ROM offsets `0x1C02000`/`0x1C82000` στο `.mra` επιβεβαιώθηκαν 100%).
- Διατήρηση πλήρους συμβατότητας με το *Gradius IV* στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) δεν περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Δοκιμή `v0.2.0-nbapbp` στο MiSTer DE10-nano:**
  1. Επιβεβαίωση εξάλειψης του δεξιού cropping σε `15KHz (600×236)` (ολόκληρο «ORLANDO»).
  2. Έλεγχος ταχύτητας/FPS στον αγώνα (με `Slowdown indicator: On` στο OSD) με τα 1024 tiles.
  3. Έλεγχος σταθερότητας (λόγω `clk_sys -2.061 ns` worst-case setup slack). Αν υπάρξει αστάθεια ή αν παραμείνει slowdown (π.χ. από PowerPC/SDRAM), δοκιμάζουμε 512 tiles (για +0.0 ns `clk_sys` slack) ή/και βελτιστοποίηση PPC/SDRAM!
  4. Επιβεβαίωση εγκατάστασης/λειτουργίας του `arcsnd` (`MiSTer_ArcadeSoundServer`) για τον ήχο.
- **Προαιρετικό μελλοντικό βήμα:** JVS I/O board για 4 παίκτες και υποστήριξη κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw`).
