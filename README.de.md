# DastaExcelInspector

[English](README.md) · [Anleitung mit Beispiel](https://www.dasta-gmbh.de/wissen/excel-inspector/#powershell)

Eine ausgeblendete Einkaufsspalte bleibt in der versandten Preisliste enthalten. Prüfen Sie vor der Übergabe einen lokalen Ordner auf ausgeblendete Blätter, Spaltenbereiche, Zeilen und Zellnotizen. Excel muss dazu nicht installiert sein. Die Ausgabe enthält Dateipfade und Anzahlen. Die Pfade selbst können vertraulich sein.

## Erster Test

Öffnen Sie nach dem Entpacken PowerShell ab 7.4 im Stammordner des ZIP. Das Beispiel benötigt Python ab 3.10. Es richtet eine eigene Umgebung ein und lädt zwei Pakete von PyPI. Beachten Sie die Vorgaben Ihrer Organisation für heruntergeladene Programme.

```powershell
if ($IsWindows) {
    python -m venv .venv
    $py = (Resolve-Path ./.venv/Scripts/python.exe).Path
} else {
    python3 -m venv .venv
    $py = (Resolve-Path ./.venv/bin/python).Path
}
& $py -m pip install --require-hashes -r ./requirements.txt
Import-Module ./DastaExcelInspector/DastaExcelInspector.psd1
Test-DastaExcelExport -Path ./examples -PythonPath $py
```

Bei einer Installation aus der Gallery lautet der Import stattdessen `Import-Module DastaExcelInspector -RequiredVersion 0.1.0`. Auch dann benötigen Sie das Python-Paket. Die Beispieldateien und requirements.txt liegen im GitHub-ZIP.

In example.xlsx gibt es vier Fundstellen, in values.xlsx keine. Legen Sie in einer Arbeitskopie zusätzlich eine Textdatei namens broken.xlsx an. Bei dieser unvollständigen Prüfung bleibt die Anzahl leer. Auch null Treffer sind keine Versandfreigabe. Die Prüfung deckt nur die vier genannten Merkmale ab. Sie verändert und bereinigt keine Arbeitsmappen.

## Ordner prüfen

```powershell
$rows = @(Test-DastaExcelExport -Path ./exports -Recurse -PythonPath $py)
$rows | Where-Object Status -ne 'NoFindings'
```

Ohne -Recurse zählt nur die oberste Ebene. Versteckte XLSX-Dateien werden einbezogen. Für einen einzelnen Dateipfad ist die Endung .xlsx erforderlich. Verwenden Sie ruhende, vertrauenswürdige lokale Daten. Ein eingebundenes Netzlaufwerk kann Daten übertragen. Je Datei startet ein eigener Python-Prozess im isolierten Modus. Pakete aus dem persönlichen Benutzerverzeichnis stehen ihm nicht zur Verfügung.

Bei Incomplete gibt Reason einen Hinweis. Path steht für einen fehlenden oder unlesbaren Pfad, Empty für eine leere Auswahl, Link für eine übersprungene Verknüpfung und Extension für eine unpassende Endung. Inspector weist auf Python oder das Prüfprogramm hin. Timeout bedeutet über 30 Sekunden Laufzeit. Workbook umfasst beschädigte oder nicht unterstützte Dateien und Dateien über 10 MiB. Auch ein Ordner selbst kann eine Fehlermeldung erzeugen.

[Fehler melden](https://github.com/DASTA-GmbH/excel-inspector-powershell/issues) mit Versionsangaben und einem erfundenen Beispiel. Lassen Sie Kundendaten und echte Dateipfade weg. [Apache-2.0](LICENSE).
