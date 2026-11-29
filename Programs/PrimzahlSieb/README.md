# PrimzahlSieb – GTP Praktikum Woche 4 und 5

Wir wollen die Primzahlen von 2 bis 1000 mit dem Sieb des Eratosthenes bestimmen. In Woche 4 haben wir den Ablauf geplant. In Woche 5 setzen wir die Initialisierung und das eigentliche Sieben mit Assembler um. Das Abspeichern der Primzahlen kommt erst spaeter.

## 1. Idee

Eine Primzahl ist eine Zahl groesser als 1, die nur durch 1 und sich selbst teilbar ist.

Am Anfang markieren wir die Zahlen von 2 bis 1000 mit 1. Dann streichen wir die Vielfachen von 2, 3, 5 usw. durch den Wert 0. Bereits gestrichene Zahlen werden uebersprungen. Am Schluss stehen noch 168 Einsen im Feld. Sie gehoeren zu den Primzahlen bis 1000, die letzte ist 997.

Das Streichen faengt bei `p * p` an. Kleinere Vielfache sind schon bei kleineren Primzahlen gestrichen worden. Die aeussere Schleife ist fertig, sobald `p * p > 1000` ist.

## 2. Aufbau

Das Programm besteht aus drei Teilen:

1. **Initialisieren:** 0 und 1 bekommen den Wert 0, alle Zahlen ab 2 bekommen 1.
2. **Sieben:** Vielfache der noch markierten Primzahlen auf 0 setzen.
3. **Abspeichern:** Die gefundenen Zahlen in ein zweites Feld uebernehmen. Dieser Teil wird in Woche 5 noch nicht programmiert.

### Pseudocode

```text
sieb[0] = 0
sieb[1] = 0
fuer i = 2 bis 1000:
    sieb[i] = 1

p = 2
solange p*p <= 1000:
    wenn sieb[p] == 1:
        wenn p == 2: schritt = p
        sonst:       schritt = 2*p
        k = p*p
        solange k <= 1000:
            sieb[k] = 0
            k = k + schritt
    p = p + 1
```

Die Schrittweite `2*p` bei ungeraden Primzahlen spart Schritte: Gerade Vielfache wurden schon durch die 2 gestrichen. Bei 11 werden z.B. 121, 143, 165, ... gestrichen.

## 3. Felder und Speicher

| Feld | Elemente | Groesse | Bedeutung |
|---|---:|---:|---|
| `sieb` | 1001 | 1001 Byte | Index ist die Zahl, Inhalt ist 0 oder 1 |
| `primzahlen` (spaeter) | 168 | 336 Byte | Gefundene Primzahlen, jeweils als Halbwort |

Fuer das Sieb reicht ein Byte pro Zahl, weil nur 0 oder 1 gespeichert wird. Die Zahl 997 passt dagegen nicht in ein Byte; fuer `primzahlen` planen wir darum Halbwoerter (2 Byte).

In `main.s` ist das Sieb so reserviert:

```asm
MAX  EQU   1000
PRIM EQU   1
GESTR EQU  0
sieb SPACE MAX + 1
```

Adresse eines Feldwerts: **Startadresse + Index * Elementgroesse**. Beim Sieb ist die Elementgroesse ein Byte. Mit `LDRB` wird ein Byte gelesen, mit `STRB` wird eines geschrieben.

Wenn spaeter `primzahlen` direkt nach dem Sieb angelegt wird, muss auf gerades Alignment geachtet werden, weil das Sieb 1001 Byte lang ist.

## 4. Registerbelegung

| Register | Verwendung |
|---|---|
| `r0` | Startadresse vom Sieb |
| `r1` | Obergrenze 1000 |
| `r2` | aktuelle Zahl p |
| `r3` | Laufvariable i bzw. k |
| `r4` | p * p |
| `r5` | Schrittweite p bzw. 2*p |
| `r6` | Wert, der geschrieben wird (0/1) |
| `r7` | gelesener Wert von sieb[p] |

## 5. Woche 5: Kontrollstrukturen in Assembler

### 5.1 Initialisierung – `for_01`

Wir setzen `sieb[0]` und `sieb[1]` auf 0. Danach laeuft `i` von 2 bis 1000. Mit `CMP r3, r1` vergleichen wir i mit MAX. `BHI enddo_01` beendet die Schleife bei i > 1000. Sonst schreibt `STRB` eine 1 und `ADDS` erhoeht i.

Labels: `for_01`, `until_01`, `do_01`, `step_01`, `enddo_01`.

### 5.2 Aeussere Schleife – `while_02`

`p` startet bei 2. `MUL r4, r2, r2` berechnet p*p. Mit `CMP` und `BLS do_02` bleibt das Programm in der Schleife, solange p*p <= 1000 ist. Wenn das nicht mehr stimmt, geht es zu `endwhile_02`.

Labels: `while_02`, `do_02`, `endwhile_02`.

### 5.3 Pruefen – `if_03`

Mit `LDRB r7, [r0, r2]` lesen wir `sieb[p]`. Ist der Inhalt 1, springt `BEQ then_03` zum Streichen der Vielfachen. Bei 0 springen wir zu `endif_03` und erhoehen p.

Labels: `if_03`, `then_03`, `endif_03`.

### 5.4 Schrittweite – `if_04`

Bei `p == 2` benutzen wir die Schrittweite p. Sonst ist p eine ungerade Primzahl und wir benutzen `2*p`. Den zweiten Fall berechnen wir mit `LSLS r5, r2, #1`.

Labels: `if_04`, `then_04`, `else_04`, `endif_04`.

### 5.5 Innere Schleife – `for_05`

Die Laufvariable k beginnt bei p*p. Solange k <= 1000, schreiben wir `sieb[k] = 0`. Wenn k groesser als 1000 ist, springt `BHI enddo_05` ans Ende. Sonst wird k um die Schrittweite erhoeht und wieder verglichen.

Labels: `for_05`, `until_05`, `do_05`, `step_05`, `enddo_05`.

### 5.6 Vergleichs- und Sprungbefehle

| Befehl | Bedeutung | Verwendung |
|---|---|---|
| `CMP` | Vergleicht Werte und setzt die Flags | Schleifenbedingungen und if |
| `BEQ` | Springt bei Gleichheit | Ist sieb[p] 1? Ist p gleich 2? |
| `BHI` | Springt bei groesser (unsigned) | Ende der for-Schleifen |
| `BLS` | Springt bei kleiner oder gleich (unsigned) | Aeussere while-Schleife |
| `B` | Springt immer | Ruecksprung und Ueberspringen von Bloecken |

Wir benutzen unsigned-Vergleiche, weil die Zahlen und Indizes hier nicht negativ sind. Bei den for-Schleifen wird die Grenze 1000 noch mit bearbeitet, deshalb endet die Schleife erst bei **i > 1000** bzw. **k > 1000**.

## 6. Kontrolle im Debugger

Zum Testen kann ein Breakpoint bei `forever` gesetzt werden. Im Memory-Fenster sollte das Feld `sieb` angesehen werden. Erwartet sind zum Beispiel:

- `sieb[2] = 1`, `sieb[3] = 1`, `sieb[5] = 1`, `sieb[997] = 1`
- `sieb[0] = 0`, `sieb[1] = 0`, `sieb[4] = 0`, `sieb[9] = 0`, `sieb[1000] = 0`
- Insgesamt 168 Eintraege mit Wert 1.

**Teststatus:** Der Lauf auf dem ITSboard und das Ergebnis im Debugger muessen noch praktisch geprueft werden.

## 7. Noch offen

Das Abspeichern in `primzahlen` gehoert noch nicht zu Woche 5. Falls beim Testen Fehler auftreten, halten wir die Fehlermeldung und den Grund hier fest.
