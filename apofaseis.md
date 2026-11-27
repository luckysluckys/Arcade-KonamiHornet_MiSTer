# Αποφάσεις & Κατάσταση Έργου (`apofaseis.md`)

**Έργο:** Konami Hornet MiSTer Core — Υποστήριξη NBA Play By Play (`nbapbp`)  
**Δημιουργός / Συγγραφέας:** ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ  
**Τρέχουσα Έκδοση:** `v0.1.1-nbapbp` (2026-11-27)

---

## Τι Άλλαξε (v0.1.1-nbapbp)
1. Ολοκληρώθηκε επιτυχώς το **Cloud FPGA Build** (Quartus Prime Lite 17.0.2) στο GitHub Actions (Run `46035132832`) και παρήχθη το έτοιμο **`KonamiHornet_20261127.rbf`** (4,63 MB).
2. Διορθώθηκε το `.github/workflows/build-rbf.yml` ώστε το Quartus container να καλείται μέσω `docker run` σε `ubuntu-latest` (επίλυση ασυμβατότητας glibc/Node 24).
3. Έγιναν διορθώσεις συμβατότητας Quartus 17.0.2 στα `hornet_sdpram.sv`, `vraster_tri.svh` και `hornet_x76f041.sv`.
4. **Επιβεβαιωμένοι πόροι DE10-nano:** `40,375 / 41,910 ALMs (96%)`, **`545 / 553 M10K (99%)`**, `103 / 112 DSP (92%)`. Χρονισμός: `clk_dsp +1.657 ns`, `clk_sys -0.001 ns`, `h2f_user0_clk +2.856 ns`, `sdram_clk_pin +3.745 ns`, **Hold/Recovery/Removal 100% θετικά (`0.000 TNS`)**.

## Τι Άλλαξε Προηγουμένως (v0.1.0-nbapbp)
1. Security EEPROM **X76F041** (`rtl/board/hornet_x76f041.sv`, 0 M10K) + φόρτωση 548 bytes μέσω `ioctl index 1`.
2. **K037122 SRAM Quarter 3 remap** στο `hornet_board.sv` (0 επιπλέον M10K) βάσει του `k037122_reg[13][2]`.
3. **SHARC `DMA_PACK(1)`** για τα `DMAC6 = 0x341`.
4. **SHARC DM 24K + Fold** (`DM_WORDS = 24576`, `DM_FOLD = 1`, `+28 M10K`).
5. Εξισορρόπηση M10K στο `vraster` (`TCB = 4`, `u_par`/`u_wrow` σε MLAB, `FIFO_AW = 8`).
6. Έτοιμο `releases/NBA Play By Play (ver UAB).mra` με `security_eeprom_uab` (index 1) και προ-αρχικοποιημένο M48T58 NVRAM.

## Συμφωνημένα
- Στόχος πρώτης φάσης: **2 παίκτες σε JAMMA mode** (χωρίς JVS, το οποίο επιβεβαιώθηκε ότι δεν απαιτείται για 2P).
- Ήχος μέσω του ήδη συμβατού `MiSTer_ArcadeSoundServer` (`arcsnd`, υποστηρίζει ήδη `nbapbp` με 16 MB samples).
- Διατήρηση συμβατότητας με το `Gradius IV` στο ίδιο core.
- Τα copyrighted ROMs (`nbapbp.zip`) χρησιμοποιήθηκαν **μόνο τοπικά** για διάγνωση/Verilator και **δεν** περιλαμβάνονται ποτέ σε git, GitHub Releases ή `.zip` παράδοσης.

## Ανοιχτά / Επόμενα Βήματα
- **Δοκιμή σε πραγματικό MiSTer DE10-nano:** Αντιγραφή του `KonamiHornet_20261127.rbf` στο `/media/fat/_Arcade/cores/`, του `NBA Play By Play (ver UAB).mra` στο `/media/fat/_Arcade/` και του `nbapbp.zip` του χρήστη στο `/media/fat/games/mame/` (και εκκίνηση `arcsnd` για ήχο).
- **Έλεγχος απόδοσης (FPS) & σταθερότητας:** Επιβεβαίωση gameplay/ήχου/ελέγχων 2P στο πραγματικό DE10-nano και έλεγχος αν χρειάζεται άλλος fitter seed (π.χ. αν υπάρξει οποιοδήποτε glitch σε HDMI).
- **Προαιρετικό μελλοντικό βήμα:** Προσθήκη PPC403 SPU + JVS I/O board για υποστήριξη 4 παικτών (`Cabinet Type = 4 Player`).
- **Προαιρετικό:** Υποστήριξη και των κλώνων (`nbapbpa`, `nbapbpj`, `nbaatw` κ.λπ.) με αντίστοιχα `.mra`.
