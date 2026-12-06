;******************** (C) COPYRIGHT HAW-Hamburg ********************************
;* File Name          : main.s
;* Author             : Silke Behn (Vorlage), Homeyra Bahadori und Zahra (Bearbeitung)
;* Version            : V3.0
;* Date               : 06.12.2026
;* Description        : GTP Praktikum Woche 4/5/6 - PrimzahlSieb
;*                    : Primzahlen von 2 bis 1000 mit dem Sieb des Eratosthenes.
;*                    : Woche 5: Kontrollstrukturen und Feld "sieb".
;*                    : Woche 6: Abspeichern der Primzahlen im Feld "primzahlen".
;*******************************************************************************

    EXTERN initITSboard
    EXTERN lcdPrintS
    EXTERN GUI_init
;   EXTERN TP_Init

;********************************************
; Konstanten
;********************************************
MAX         EQU     1000
ANZ_PRIM    EQU     168
PRIM        EQU     1
GESTR       EQU     0

;********************************************
; Datenbereich
;********************************************
    AREA MyData, DATA, ALIGN = 2

    GLOBAL text
DEFAULT_BRIGHTNESS DCW 800
text DCB "Hallo liebes TI-Labor (asm-project)",0

; Anzahl der gefundenen Primzahlen (32 Bit). DCD richtet automatisch
; auf 4 Byte aus. Erwarteter Wert am Ende: 168.
    GLOBAL anzahl
anzahl DCD 0

; Ergebnisfeld: 168 Halbwoerter (je 2 Byte), da 997 nicht in ein Byte passt.
; primzahlen[k] liegt an Adresse primzahlen + 2*k.
; Watch-Fenster: *((uint16_t *)&primzahlen)@168
    GLOBAL primzahlen
primzahlen SPACE ANZ_PRIM * 2

; Das Sieb hat einen Eintrag fuer jede Zahl von 0 bis 1000.
; Jedes Element belegt genau ein Byte: 1 = moegliche Primzahl, 0 = gestrichen.
    GLOBAL sieb
sieb SPACE MAX + 1

;********************************************
; Entwurf in Java (als Orientierung)
;********************************************
; byte[]  sieb       = new byte[MAX + 1];
; short[] primzahlen = new short[ANZ_PRIM];
; int     anzahl     = 0;
;
; sieb[0] = 0;
; sieb[1] = 0;
; for (int i = 2; i <= MAX; i++) sieb[i] = 1;
;
; for (int p = 2; p * p <= MAX; p++) {
;     if (sieb[p] == 1) {
;         int schritt = (p == 2) ? p : 2 * p;
;         for (int k = p * p; k <= MAX; k += schritt) {
;             sieb[k] = 0;
;         }
;     }
; }
;
; for (int i = 2; i <= MAX; i++) {
;     if (sieb[i] == 1) {
;         primzahlen[anzahl] = (short) i;
;         anzahl++;
;     }
; }

;********************************************
; Codebereich
;********************************************
    AREA |.text|, CODE, READONLY, ALIGN = 3
    EXPORT main

main PROC
        BL      initITSboard
        LDR     r1, =DEFAULT_BRIGHTNESS
        LDRH    r0, [r1]
        BL      GUI_init
        MOV     r0, #0x00
;       BL      TP_Init
        LDR     r0, =text
        BL      lcdPrintS

; Register:
; r0 = Startadresse sieb, r1 = MAX, r2 = p (Teil 2) / anzahl (Teil 3),
; r3 = i/k, r4 = p*p, r5 = Schrittweite, r6 = Wert (0/1) (Teil 1/2) /
; Schreibzeiger primzahlen (Teil 3), r7 = sieb[p] bzw. sieb[i]

; === Teil 1: Sieb initialisieren =====================================
; sieb[0] und sieb[1] werden 0, alle anderen Eintraege werden 1.
        LDR     r0, =sieb
        LDR     r1, =MAX

        MOVS    r6, #GESTR
        STRB    r6, [r0, #0]
        STRB    r6, [r0, #1]

        MOVS    r6, #PRIM
for_01
        MOVS    r3, #2              ; i = 2
until_01
        CMP     r3, r1
        BHI     enddo_01            ; Ende, wenn i > 1000
do_01
        STRB    r6, [r0, r3]        ; sieb[i] = 1
step_01
        ADDS    r3, r3, #1
        B       until_01
enddo_01

; === Teil 2: Vielfache streichen =====================================
        MOVS    r2, #2              ; p = 2

; Aeussere Schleife: solange p*p <= MAX
while_02
        MUL     r4, r2, r2
        CMP     r4, r1
        BLS     do_02               ; Bedingung erfuellt
        B       endwhile_02
do_02

; Nur weiter, wenn sieb[p] noch 1 ist
if_03
        LDRB    r7, [r0, r2]
        CMP     r7, #PRIM
        BEQ     then_03
        B       endif_03            ; p wurde schon gestrichen
then_03

; Fuer p=2 um 2 erhoehen, bei ungeraden Primzahlen um 2*p.
; Die geraden Vielfachen sind bereits gestrichen.
if_04
        CMP     r2, #2
        BEQ     then_04
        B       else_04
then_04
        MOV     r5, r2
        B       endif_04
else_04
        LSLS    r5, r2, #1
endif_04

; Innere Schleife: bei p*p beginnen und bis MAX streichen
        MOVS    r6, #GESTR
for_05
        MOV     r3, r4              ; k = p*p
until_05
        CMP     r3, r1
        BHI     enddo_05            ; k > MAX
do_05
        STRB    r6, [r0, r3]        ; sieb[k] = 0
step_05
        ADD     r3, r3, r5          ; k = k + schritt
        B       until_05
enddo_05

endif_03
        ADDS    r2, r2, #1          ; naechstes p
        B       while_02
endwhile_02

; === Teil 3: Abspeichern =============================================
; sieb[2..MAX] durchlaufen und jede Zahl i mit sieb[i] == 1 als
; Halbwort in das Feld primzahlen schreiben. anzahl zaehlt mit.
        LDR     r6, =primzahlen     ; Schreibzeiger auf primzahlen[0]
        MOVS    r2, #0              ; anzahl = 0
for_06
        MOVS    r3, #2              ; i = 2
until_06
        CMP     r3, r1
        BHI     enddo_06            ; Ende, wenn i > 1000
do_06

; Nur speichern, wenn sieb[i] == 1 (i ist eine Primzahl)
if_07
        LDRB    r7, [r0, r3]
        CMP     r7, #PRIM
        BEQ     then_07
        B       endif_07            ; keine Primzahl -> nicht speichern
then_07
        STRH    r3, [r6], #2        ; primzahlen[anzahl] = i, danach
                                    ; Zeiger um 2 Byte weiter (Post-Index)
        ADDS    r2, r2, #1          ; anzahl++
endif_07

step_06
        ADDS    r3, r3, #1          ; i++
        B       until_06
enddo_06

        LDR     r4, =anzahl
        STR     r2, [r4]            ; anzahl im Speicher ablegen (soll: 168)

; === Programmende =====================================================
; Im Debugger pruefen:
;   anzahl = 168
;   Watch-Fenster: *((uint16_t *)&primzahlen)@168  -> 2, 3, 5, 7, ... 997
forever B forever

    ENDP
    ALIGN
    END
