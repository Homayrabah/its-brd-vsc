# PrimzahlSieb – Sieb des Eratosthenes in ARM-Assembler

GT-Praktikum (HAW Hamburg), Team: Homeyra Bahadori und Zahra
Werkzeug: VSCode mit Keil MDK (armasm), Board: ITS-Board (Cortex-M4)

Ziel: alle Primzahlen von 2 bis 1000 mit dem Sieb des Eratosthenes berechnen
und in einem eigenen Feld (`primzahlen`) abspeichern.

| Aufgabe | Inhalt | Stand |
|---|---|---|
| 4 | Konzept, `main.s` nur als Kommentare | erledigt |
| 5 | Kontrollstrukturen der Teilfunktion **Sieb** in Assembler | erledigt |
| 6 | Teilfunktion **Abspeichern** in Assembler | erledigt |

---

## 1. Analyse der Aufgabenstellung

* Gesucht sind alle Primzahlen im Intervall [2, 1000].
* Das Sieb des Eratosthenes streicht nacheinander die Vielfachen jeder gefundenen
  Primzahl. Was am Ende übrig bleibt, sind die Primzahlen.
* Das Streichen der Vielfachen von `p` darf bei `p*p` anfangen: Jedes kleinere
  Vielfache `k*p` mit `k < p` hat einen kleineren Faktor und wurde schon früher
  gestrichen.
* Die äußere Schleife endet, sobald `p*p > 1000` ist, also nach `p = 31`
  (31² = 961, 32² = 1024).
* Ist `p` bereits gestrichen (zum Beispiel 9), sind auch alle Vielfachen von `p`
  schon gestrichen. Für diese Zahl gibt es nichts zu tun.
* Optimierung: Für ungerade `p` reicht die Schrittweite `2*p` (`11*11, 13*11,
  15*11, …`), weil die geraden Vielfachen schon durch die 2 gestrichen sind.
  Für `p = 2` ist die Schrittweite `2`.

Teilfunktionen (Teile und herrsche):

1. **Initialisierung**: Sieb anlegen und mit Startwerten füllen.
2. **Sieb**: Nicht-Primzahlen streichen.
3. **Abspeichern**: Sieb auswerten und die Primzahlen in das Feld `primzahlen` schreiben.

## 2. Speicherbereiche (Datenbereich `MyData`)

| Name | Direktive | Größe | Elementtyp | Inhalt |
|---|---|---|---|---|
| `DEFAULT_BRIGHTNESS` | `DCW 800` | 2 Byte | Halbwort | Helligkeit für `GUI_init` (Vorlage) |
| `text` | `DCB "...",0` | 36 Byte | Zeichen | Begrüßungstext fürs LCD (Vorlage) |
| `anzahl` | `DCD 0` | 4 Byte | Wort (32 Bit) | Anzahl der gefundenen Primzahlen, am Ende 168 |
| `primzahlen` | `SPACE ANZ_PRIM * 2` | 336 Byte | Halbwort (16 Bit) | die Primzahlen 2, 3, 5, … 997 |
| `sieb` | `SPACE MAX + 1` | 1001 Byte | Byte | Wahrheitswert je Zahl 0 … 1000 |

**Sieb:** Index = Zahl, Element = Wahrheitswert (`PRIM` = 1, `GESTR` = 0).
Adresse von `sieb[n]` = `sieb + n`.

```
Adresse   sieb+0 sieb+1 sieb+2 sieb+3 sieb+4 sieb+5 sieb+6 sieb+7 ... sieb+997 ... sieb+1000
Zahl n      0      1      2      3      4      5      6      7   ...   997    ...   1000
Inhalt     00     00     01     01     00     01     00     01   ...    01    ...    00
```

**primzahlen:** 16-Bit-Elemente, weil 997 nicht in ein Byte passt (max. 255).
Adresse von `primzahlen[k]` = `primzahlen + 2·k`.

```
Adresse   prim+0 prim+2 prim+4 prim+6 prim+8 ... prim+334
Index k     0      1      2      3      4    ...   167
Inhalt      2      3      5      7     11    ...   997
```

**Ausrichtung:** `DCD` richtet automatisch auf 4 Byte aus. Direkt dahinter liegt
`primzahlen` und ist damit auch auf 2 Byte ausgerichtet (wichtig für `STRH`).
`sieb` enthält nur Bytes und braucht keine Ausrichtung.

## 3. Programmaufbau (Java-Entwurf)

```java
byte[]  sieb       = new byte[MAX + 1];
short[] primzahlen = new short[ANZ_PRIM];
int     anzahl     = 0;

// Teil 1: Initialisierung
sieb[0] = 0;
sieb[1] = 0;
for (int i = 2; i <= MAX; i++) sieb[i] = 1;                 // for_01

// Teil 2: Sieb
for (int p = 2; p * p <= MAX; p++) {                         // while_02
    if (sieb[p] == 1) {                                      // if_03
        int schritt = (p == 2) ? p : 2 * p;                  // if_04
        for (int k = p * p; k <= MAX; k += schritt) {        // for_05
            sieb[k] = 0;
        }
    }
}

// Teil 3: Abspeichern
for (int i = 2; i <= MAX; i++) {                             // for_06
    if (sieb[i] == 1) {                                      // if_07
        primzahlen[anzahl] = (short) i;
        anzahl++;
    }
}
```

---

## 4. Kontrollstrukturen in Assembler

### 4.1 Registerbelegung

| Register | Teil 1 / 2 | Teil 3 |
|---|---|---|
| `r0` | Startadresse `sieb` | Startadresse `sieb` |
| `r1` | `MAX` = 1000 (per `LDR r1, =MAX`, da 1000 kein kleines Immediate ist) | `MAX` |
| `r2` | `p` | `anzahl` |
| `r3` | `i` bzw. `k` | `i` |
| `r4` | `p*p` | Adresse von `anzahl` (am Ende) |
| `r5` | Schrittweite (`p` oder `2*p`) | – |
| `r6` | zu schreibender Wert (`PRIM`/`GESTR`) | Schreibzeiger in `primzahlen` |
| `r7` | `sieb[p]` | `sieb[i]` |

### 4.2 Vergleichs- und Sprungbefehle

`CMP a, b` berechnet `a - b`, verwirft das Ergebnis und setzt nur die Flags N, Z, C, V.
Der folgende bedingte Sprung wertet die Flags aus.

| Befehl | springt, wenn | Flags | Einsatz |
|---|---|---|---|
| `B`   | immer | – | Rücksprung zum Schleifenkopf, Sprung zu `endwhile`/`endif`/`else` |
| `BHI` | a > b (unsigned) | C = 1 und Z = 0 | Abbruch der for-Schleifen: `i > MAX` bzw. `k > MAX` |
| `BLS` | a ≤ b (unsigned) | C = 0 oder Z = 1 | while-Bedingung `p*p ≤ MAX` erfüllt → `do_02` |
| `BEQ` | a = b | Z = 1 | if-Bedingung erfüllt → `then_…` |

Alle Werte sind nicht negativ (Zahlen und Indizes), deshalb die **unsigned**-
Bedingungen `BHI`/`BLS` statt `BGT`/`BLE`.

### 4.3 Aufbau der Kontrollstrukturen (Labelschema wie in der Vorlesung)

**for-Schleife** (`for_nn`, `until_nn`, `do_nn`, `step_nn`, `enddo_nn`):

```
for_nn      Initialisierung der Laufvariablen
until_nn    CMP ...      / BHI enddo_nn     ; Abbruchbedingung pruefen
do_nn       Rumpf
step_nn     Laufvariable erhoehen / B until_nn
enddo_nn
```

**while-Schleife** (`while_nn`, `do_nn`, `endwhile_nn`):

```
while_nn    CMP ...      / BLS do_nn        ; Bedingung erfuellt -> Rumpf
            B endwhile_nn                   ; sonst Ende
do_nn       Rumpf
            B while_nn
endwhile_nn
```

**if-then(-else)** (`if_nn`, `then_nn`, `else_nn`, `endif_nn`):

```
if_nn       CMP ...      / BEQ then_nn      ; Bedingung erfuellt -> then
            B else_nn  (bzw. B endif_nn ohne else)
then_nn     then-Teil / B endif_nn
else_nn     else-Teil
endif_nn
```

Die Nummer `nn` ist für jede Kontrollstruktur eindeutig, so ist sofort zu sehen,
welche Labels zusammengehören.

### 4.4 Sprunglabel im Programm

| Nr. | Struktur | Labels | Wesentlicher Sprung |
|---|---|---|---|
| 01 | for: Sieb initialisieren | `for_01`, `until_01`, `do_01`, `step_01`, `enddo_01` | `CMP r3, r1` / `BHI enddo_01`: Ende, wenn `i > MAX` |
| 02 | while: äußere Siebschleife | `while_02`, `do_02`, `endwhile_02` | `MUL r4, r2, r2`, `CMP r4, r1` / `BLS do_02`, sonst `B endwhile_02` |
| 03 | if: `sieb[p] == 1`? | `if_03`, `then_03`, `endif_03` | `LDRB r7, [r0, r2]`, `CMP r7, #PRIM` / `BEQ then_03`, sonst `B endif_03` |
| 04 | if-else: Schrittweite | `if_04`, `then_04`, `else_04`, `endif_04` | `CMP r2, #2` / `BEQ then_04` (`r5 = p`), sonst `else_04` (`r5 = 2*p` per `LSLS`) |
| 05 | for: Vielfache streichen | `for_05`, `until_05`, `do_05`, `step_05`, `enddo_05` | `CMP r3, r1` / `BHI enddo_05`: Ende, wenn `k > MAX` |
| 06 | for: Sieb auswerten | `for_06`, `until_06`, `do_06`, `step_06`, `enddo_06` | `CMP r3, r1` / `BHI enddo_06`: Ende, wenn `i > MAX` |
| 07 | if: `sieb[i] == 1`? | `if_07`, `then_07`, `endif_07` | `LDRB r7, [r0, r3]`, `CMP r7, #PRIM` / `BEQ then_07`, sonst `B endif_07` |
| – | Programmende | `forever` | `B forever` (Endlosschleife) |

### 4.5 Abspeichern (Aufgabe 6) im Detail

* `LDR r6, =primzahlen` lädt die Startadresse des Ergebnisfelds als Schreibzeiger.
* `STRH r3, [r6], #2` (Post-Index): schreibt `i` als 16-Bit-Wert an die Adresse
  in `r6` und erhöht `r6` **danach** um 2 Byte. So zeigt `r6` immer auf den
  nächsten freien Platz. Ein Offset `anzahl·2` muss nicht berechnet werden.
* `STRH` statt `STRB`/`STR`, weil ein Element von `primzahlen` genau 2 Byte groß ist.
* `r2` zählt mit (`anzahl`). Nach der Schleife wird der Wert mit `STR r2, [r4]`
  in die Variable `anzahl` geschrieben.

## 5. Test

* Logik vorab per Simulation geprüft: 168 Primzahlen, 2 … 997, identisch mit einer
  Referenzberechnung.
* Auf dem Board: Breakpoint auf `forever` setzen, dann prüfen:
  * **Watch-Fenster:** `anzahl` → 168,
    `*((uint16_t *)&primzahlen)@168` → `2, 3, 5, 7, 11, …, 997`
    (mit `@200` sieht man hinter Index 167 schon die Bytes von `sieb`).
  * **Memory-Browser:** Adresse `&primzahlen`, Darstellung *Little Endian, 2 Byte*:
    `0002 0003 0005 0007 000B …`, letzter Eintrag `03E5` (= 997).
  * **Sieb:** Adresse `&sieb`, ab Offset 2: `01 01 00 01 00 01 00 00 00 01 …`.

## 6. Nicht gelöste Aufgaben

* Keine bekannt.
* *(Hier eintragen, falls beim Test auf dem Board etwas nicht funktioniert hat,
  mit Einschätzung der Gründe.)*
