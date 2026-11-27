# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.1.0-nbapbp` (2026-11-27)

---

## Τι Άλλαξε (v0.1.0-nbapbp)
1. Προστέθηκε το Security EEPROM **X76F041** (`rtl/board/hornet_x76f041.sv`, 0 M10K) με φόρτωση 548 bytes μέσω `ioctl index 1` στο `KonamiHornet.sv` και `.mra`.
2. Υλοποιήθηκε **K037122 SRAM Quarter 3 remap** στο `hornet_board.sv` (0 επιπλέον M10K) βάσει του `k037122_reg[13][2]` ώστε να δουλεύει τόσο το NBA Play By Play (Quarters 0, 1, 3) όσο και το Gradius IV (Quarters 0, 1, 2).
3. Ενεργοποιήθηκε το **SHARC `DMA_PACK(1)`** για τα `DMAC6 = 0x341` του NBA Play By Play.
4. Αυξήθηκε η **SHARC DM** σε 24K words (`DM_WORDS = 24576`, `DM_FOLD = 1`, `+28 M10K`) με folding των `0x2E000–0x2EFFF` στο `0x28800–0x297FF`.
5. Εξοικονομήθηκαν ~38–42 M10K στο `vraster` (`TCB = 4`, `u_par`/`u_wrow` σε MLAB, `FIFO_AW = 8`) ώστε το σύνολο να χωράει άνετα στα 553 M10K του DE10-nano.
6. Ενημερώθηκε το `releases/NBA Play By Play (ver UAB).mra` με `security_eeprom_uab` (index 1) και προ-αρχικοποιημένο M48T58 NVRAM.
7. Προστέθηκε GitHub Actions workflow (`.github/workflows/build-rbf.yml`) για cloud compile του `.rbf` με Quartus Prime Lite 17.0.2 (κατάλληλο για χρήστη με Zenbook ARM).

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο επιβεβαιώθηκε ότι δεν απαιτείται για 2P).
- Ήχος μέσω του ήδη συμβατού `MiSTer_ArcadeSoundServer` (`arcsnd`, υποστηρίζει ήδη `nbapbp` με 16 MB samples).
- Διατήρηση συμβατότητας με το `Gradius IV` στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) χρησιμοποιήθηκαν **μόνο τοπικά** για διάγνωση/Verilator και **δεν** περιλαμβάνονται ποτέ σε git ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Cloud Quartus Build & Hardware Test στο DE10-nano:** Εκτέλεση του `.github/workflows/build-rbf.yml` στο fork του GitHub για παραγωγή του `.rbf`, επιβεβαίωση fit (ALMs / M10K / timing slack > 0) και δοκιμή σε πραγματικό MiSTer!
- **Βελτιστοποίηση ταχύτητας (αν χρειαστεί):** Έλεγχος FPS στο DE10-nano με `TCB = 4` (256 texture cache tiles) — δοκιμή σε 15 kHz και 24 kHz.
- **Προαιρετικό μελλοντικό βήμα:** Προσθήκη PPC403 SPU + JVS I/O board για υποστήριξη 4 παικτών (`Cabinet Type = 4 Player`).
- **Προαιρετικό:** Υποστήριξη και των κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw` κ.λπ.) με αντίστοιχα `.mra`.
