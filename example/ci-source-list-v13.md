# CO2OL ISLANDS – Datenquellen Berlin

**UrbanTwin Toolbox (UTT) · Quelleninventar · Version 13**

Grundlage: `ci-source-list-v12.csv`. Die Reihenfolge und Inhalte der 63 Einträge bleiben erhalten; räumliche und zeitliche Auflösung sind nicht dargestellt. Fehlende Angaben sind mit „—“ gekennzeichnet.

## Übersicht

| Klasse | Anzahl |
|---|---:|
| A – WFS-Dienste | 41 |
| B – WMS / Raster | 3 |
| C – Downloads / APIs | 2 |
| D – Quellenklärung / Zugang | 11 |
| E – Abgeleitete Daten / Curation | 1 |
| F – Unabhängige Datendienste / zurückgestellt | 5 |
| **Gesamt** | **63** |

## A – WFS-Dienste (41)

Lokaler WFS-Einlesetest (Docker `uttdb`, abgeschlossen): 239/239 Layer akzeptiert; 16086480 Zeilen. Nur vollständige, auf nicht-NULL/eindeutige Schlüssel geprüfte Snapshots werden hier als gespeichert gezählt. Bestätigte Schlüssel und Aufrufe stehen in `cool-islands.sql`; keine technischen OGR-FID-Schlüssel. Die geprüfte Eindeutigkeit eines Snapshots garantiert keine unveränderten Kennungen bei künftigen Quellupdates. Dies ändert keine Daten der Live-Instanz.

Live-Registrierungsstand am 2026-11-30: Alle 41 WFS-Einträge sind durch 38 registrierte Dienste mit insgesamt 239 Layern abgedeckt. Nr. 3 und 9 sind in Nr. 1 enthalten; Nr. 12 und 13 teilen einen Dienst. Registrierung erstellt Adapter und Metadaten, noch keine akzeptierten Datenbestände. Die bisherigen 64 Registrierungen und 20 Importdatensätze blieben bei dieser Registrierung unverändert. Registrierungsschritte und notwendige Ausnahmen stehen in `cool-islands.sql`.

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL | Status |
|---:|---|---|---|---|---|---| --- |
| 1 | ALKIS Berlin - Gesamtdatensatz | Gebäude | Amtliche Gebäudedaten | Geoportal Berlin - ALKIS Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/alkis?request=GetCapabilities&service=WFS) | Erledigt – alle 17 Layer eingelesen; lokal gespeichert: 17/17 Layer (2765089 Zeilen) |
| 2 | ALKIS Berlin Gebäude | Gebäude | Gebäudegrundrisse, Gebäudefunktion und Geschosszahl | Geoportal Berlin – ALKIS | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/alkis_gebaeude?request=GetCapabilities&service=WFS) | Erledigt – Layer eingelesen; lokal gespeichert: 1/1 Layer (784263 Zeilen) |
| 3 | ALKIS Berlin Flurstücke | Geobasisdaten | Flurstücksgeometrien und Katasterbezug | Geoportal Berlin – ALKIS | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/alkis_flurstuecke?request=GetCapabilities&service=WFS) | In Nr. 1 enthalten; lokal gespeichert: 1/1 Layer (403586 Zeilen) |
| 4 | Statistische Einheiten im INSPIRE-Datenmodell (RBS-Blöcke) | Geobasisdaten | Räumlicher Bezug auf Blockebene | Amt für Statistik Berlin-Brandenburg | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/su_blk?request=GetCapabilities&service=WFS) | Registriert – 1 Layer (live geprüft); lokal gespeichert: 1/1 Layer (15973 Zeilen) |
| 5 | Adressen Regionales Bezugssystem (RBS) | Geobasisdaten | Adressbezug für Gebäude | Geoportal Berlin – RBS | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/adressen_rbs?request=GetCapabilities&service=WFS) | Registriert – 1 Layer (live geprüft); lokal gespeichert: 1/1 Layer (404355 Zeilen) |
| 6 | Gebäudehöhen (Umweltatlas) | Gebäude | Firsthöhe, Dachform und Geschosszahl | Umweltatlas Berlin – LoD2 | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_gebaeudehoehen?request=GetCapabilities&service=WFS) | Registriert – 1 Layer (live geprüft am 2026-11-30); veröffentlichtes gml_id bleibt erhalten, zusätzliches XML-Feature-ID-Feld durch EXPOSE_GML_ID=NO ausgelassen; lokal gespeichert: 1/1 Layer (954230 Zeilen); Schlüssel (gml_id, gisid): mehrere Gebäudeteile teilen dieselbe GML-Gebäude-ID, GISID unterscheidet die Teile |
| 7 | Stadtstruktur (Umweltatlas) – ab 2021 | Stadtstruktur | Baustrukturtypen und Freiraumstruktur | Umweltatlas Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_stadtstruktur?request=GetCapabilities&service=WFS) | Registriert – 8 Layer (live geprüft am 2026-11-30); lokal gespeichert: 8/8 Layer (211726 Zeilen) |
| 8 | Städtebauliche Dichte – GFZ/GRZ 2019 | Stadtstruktur | Grundflächenzahl und Geschossflächenzahl | Umweltatlas Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_staedtebauliche_dichte2019?request=GetCapabilities&service=WFS) | Registriert – 3 Layer (live geprüft); lokal gespeichert: 3/3 Layer (51152 Zeilen) |
| 9 | Verkehrsflächen (Straßenbreite) | Infrastruktur | Platz für Trassen, Breite je Abschnitt | ALKIS Berlin, Layer alkis:tatsaechlichenutzungflaechen | WFS 2.0 | [GetCapabilities](https://gdi.berlin.de/services/wfs/alkis?SERVICE=WFS&REQUEST=GetCapabilities) | In Nr. 1 enthalten; lokal gespeichert: 1/1 Layer (106979 Zeilen) |
| 10 | Straßenabschnitte (Geometrie, Länge, Hauptnetz ja/nein) | Infrastruktur | Trassen für Kältenetz-Bilanz | Detailnetz Berlin, Layer detailnetz:c_strassenabschnitte | WFS 2.0 (GeoJSON/GML), EPSG:25833 | [GetCapabilities](https://gdi.berlin.de/services/wfs/detailnetz?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 3 Layer (live geprüft); lokal gespeichert: 3/3 Layer (75678 Zeilen) |
| 11 | Wasserschutzgebiete | Grundwasser | Restriktionsbehaftete Flächen | Geoportal Berlin | Shape | [GetCapabilities](https://gdi.berlin.de/services/wfs/wsg?request=GetCapabilities&service=WFS) | Registriert – 1 Layer (live geprüft); lokal gespeichert: 1/1 Layer (46 Zeilen) |
| 12 | Wärmeplan | Infrastruktur / Regulierung | Konkurrenz / Integration | Geoportal Berlin | shape | [GetCapabilities](https://gdi.berlin.de/services/wfs/waermeplanung?request=GetCapabilities&service=WFS) | Registriert – 33 Layer (live geprüft am 2026-11-30); gemeinsamer Dienst mit Nr. 13, source_fid-Mapping für drei Layer; lokal gespeichert: 33/33 Layer (495966 Zeilen) |
| 13 | Nahwärmenetze | Infrastruktur | Konkurrenz / Integration | Geoportal Berlin | Shape | [GetCapabilities](https://gdi.berlin.de/services/wfs/waermeplanung?request=GetCapabilities&service=WFS) | Registriert – 33 Layer (live geprüft am 2026-11-30); gemeinsamer Dienst mit Nr. 12; lokal gespeichert: 33/33 Layer (495966 Zeilen) |
| 14 | Gebäudealter der Wohnbebauung (Blockalterskarte) | Gebäude | Gebäudealterbestimmung | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_gebaeudealter?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (13091 Zeilen) |
| 15 | Landeseigentum (Bezirk, Hauptverwaltung, andere Bereiche) | Eigentum | öffentliche Hand als Ansprechpartner | Berliner Landesgrundvermögen, 3 Layer | WFS 2.0 | [GetCapabilities](https://gdi.berlin.de/services/wfs/landesgrundvermoegen?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 3 Layer; lokal gespeichert: 3/3 Layer (74763 Zeilen) |
| 16 | Eigentümerstruktur (Einzelpersonen, juristische Personen, städtische WBG, Genossenschaften, Gemeinwohl) | Eigentum | Anteile je Gebiet | Eigentumskonzentration Berlin, 6 Layer | WFS 2.0 | [GetCapabilities](https://gdi.berlin.de/services/wfs/eigentumstruktur?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 6 Layer (live geprüft am 2026-11-30); lokal gespeichert: 6/6 Layer (3252 Zeilen) |
| 17 | PV-Potenzial Dach (kWp, kWh/a) | Erzeugung | Erzeugung, Eigenverbrauch | Solarpotenzial Solarrechner, Layer d_photovoltaik_potenzial (mit ALKIS-ID) | WFS 2.0 | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_solarpotenzial_solarrechner?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 2 Layer (live geprüft am 2026-11-30); lokal gespeichert: 2/2 Layer (2012572 Zeilen); Dachflächen-Schlüssel (uid_gebaeude, gml_id), Gebäude-Layer gml_id (keine separate UUID-Spalte im Adapter) |
| 18 | PV-Bestand (kWp) | Erzeugung | installierte Leistung | Solaranlagen PV, 3 Layer (> 30 kWp, öffentliche Hand, ≤ 30 kWp je PLZ) | WFS 2.0 | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_solaranlagen_pv?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 12 Layer (live geprüft am 2026-11-30); lokal gespeichert: 12/12 Layer (4291 Zeilen) |
| 19 | Altlasteninformationen | Grundwasser | Eignung geothermischer Nutzung, Restriktionen | Geoportal Berlin | shape | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_bodengesellschaften_2020?request=GetCapabilities&service=WFS) | Registriert – 1 Layer (live geprüft am 2026-11-30); lokal gespeichert: 1/1 Layer (25649 Zeilen) |
| 20 | spezifische Wärmeleitfähigkeit, spezifische Entzugsleistung, Restriktionen (Wasserschutzgebiete, Bereiche mit artesisch gespanntem Grundwasser, Grundwasserleiter 2, 3und 4), Bohrpunkte | Geothermisches Potenzial | standortspezifische Auskünfte zum geothermischen Potenzial | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_geothermisches_potenzial?request=GetCapabilities&service=WFS) | Registriert – 24 Layer (live geprüft am 2026-11-30); lokal gespeichert: 24/24 Layer (118557 Zeilen) |
| 21 | Oberflächentemperatur (2022) | Oberfläche/Klima | urbane Wärmeinsel | Umweltatlas Berlin – Klimaanalysekarten 2022 | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_klimaanalyse_2022?request=GetCapabilities&service=WFS) | Registriert – 45 Layer (live geprüft am 2026-11-30); expliziter Alias für einen Roh-Layernamen über 63 Byte; lokal gespeichert: 45/45 Layer (6128266 Zeilen) |
| 22 | Versiegelung (2021) | Oberfläche/Klima | urbane Wärmeinsel, Infiltration und Oberflächenbilanz | Umweltatlas Berlin – Versiegelung 2021 | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_versiegelung_2021?SERVICE=WFS&REQUEST=GetCapabilities) | Registriert – 3 Layer; lokal gespeichert: 3/3 Layer (84909 Zeilen) |
| 23 | Denkmalkarte Berlin | Regulierung | Denkmalschutz, bauliche Restriktionen | Landesdenkmalamt Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/denkmale?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (9578 Zeilen) |
| 24 | Grundwasserflurabstand 2020 | Grundwasser | Grundwasserflurabstand, ergänzende Vektordaten | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_flurabstand_2020?request=GetCapabilities&service=WFS) | Registriert – 2 Layer (live geprüft am 2026-11-30); lokal gespeichert: 2/2 Layer (708 Zeilen) |
| 25 | Grundwassergleichen 2020 | Grundwasser | Grundwasserstand und hydraulische Randbedingungen | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_grundwassergl_2020?request=GetCapabilities&service=WFS) | Registriert – 6 Layer; lokal gespeichert: 6/6 Layer (4249 Zeilen) |
| 26 | Grundwassermessstellen | Grundwasser | Lage von Grundwassermessstellen | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/gwm?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (5528 Zeilen) |
| 27 | Grundwassergüte 2000 | Grundwasser | Grundwasserqualität | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_grundwasserguete_2000?request=GetCapabilities&service=WFS) | Registriert – 10 Layer (live geprüft am 2026-11-30); lokal gespeichert: 10/10 Layer (3040 Zeilen) |
| 28 | Grundwassertemperatur 2024 | Grundwasser | Wärmequellenpotenzial | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_grundwassertemperatur_2024?request=GetCapabilities&service=WFS) | Registriert – 12 Layer (live geprüft am 2026-11-30); lokal gespeichert: 12/12 Layer (1327 Zeilen) |
| 29 | Grundwasserneubildung 2022 | Grundwasser | Grundwasserneubildung | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_grundwasserneubildung_2022?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (57802 Zeilen) |
| 30 | Geologische Bohrdaten | Geologie | Bohrdaten und Verweise auf Bohrprofile | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/bohrdaten?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (162171 Zeilen) |
| 31 | Geologische Schnitte | Geologie | Schichtenaufbau und Untergrundmodell | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/geol_schnitte?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (67 Zeilen) |
| 32 | Wasserdurchlässigkeit des Untergrundes | Geologie | Hydraulische Eigenschaften des Untergrundes | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_wasserdurchlaessigkeit?request=GetCapabilities&service=WFS) | Registriert – 3 Layer (live geprüft am 2026-11-30); lokal gespeichert: 3/3 Layer (154360 Zeilen) |
| 33 | Bohrtiefen der oberflächennahen Geothermie | Geologie | Bohrtiefen und wasserrechtliche Restriktionen | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/geologie_rupelton?request=GetCapabilities&service=WFS) | Registriert – 2 Layer; lokal gespeichert: 2/2 Layer (2193 Zeilen) |
| 34 | Flächennutzung – ab 2021 | Oberfläche/Klima | Landnutzung und Oberflächenbilanz | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_flaechennutzung?request=GetCapabilities&service=WFS) | Registriert – 16 Layer (live geprüft am 2026-11-30); explizite physische Namen erhalten die unterschiedlichen Jahrgänge; lokal gespeichert: 16/16 Layer (423452 Zeilen) |
| 35 | Baumbestand Berlin | Oberfläche/Klima | Lage bestehender Bäume | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/baumbestand?request=GetCapabilities&service=WFS) | Registriert – 2 Layer; lokal gespeichert: 2/2 Layer (962545 Zeilen) |
| 36 | Energienetze | Infrastruktur | Räumliche Abdeckung von Fernwärme- und Gasnetzen | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ea_energienetze?request=GetCapabilities&service=WFS) | Registriert – 2 Layer; lokal gespeichert: 2/2 Layer (4 Zeilen) |
| 37 | Energieverbrauch – Fernwärme | Verbrauch | Räumlich aggregierter Fernwärmeverbrauch | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_fernwaerme?request=GetCapabilities&service=WFS) | Registriert – 3 Layer; lokal gespeichert: 3/3 Layer (16593 Zeilen) |
| 38 | Energieverbrauch – Strom | Verbrauch | Räumlich aggregierter Stromverbrauch | Energieatlas Berlin / Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_stromverbrauch?request=GetCapabilities&service=WFS) | Registriert – 5 Layer; lokal gespeichert: 5/5 Layer (16794 Zeilen) |
| 39 | Energieverbrauch – Gas | Verbrauch | Räumlich aggregierter Gasverbrauch | Energieatlas Berlin / Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_gas?request=GetCapabilities&service=WFS) | Registriert – 3 Layer; lokal gespeichert: 3/3 Layer (16591 Zeilen) |
| 40 | Geothermie – Summe der Anlagen | Geothermisches Potenzial | Bestand geothermischer Anlagen | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ea_geothermie?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (1 Zeilen) |
| 41 | Filtervermögen der Böden 2020 | Geologie | Wasserdurchlässigkeit der Böden (kf-Wert) | Geoportal Berlin | WFS | [GetCapabilities](https://gdi.berlin.de/services/wfs/ua_boden_filter_2020?request=GetCapabilities&service=WFS) | Registriert – 1 Layer; lokal gespeichert: 1/1 Layer (25649 Zeilen) |

## B – WMS / Raster (3)

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL |
|---:|---|---|---|---|---|---|
| 42 | Gebäudealter (1992/93) | Gebäude | Gebäudealterbestimmung | Geoportal Berlin | WMS | [GetCapabilities](https://gdi.berlin.de/services/wms/staedtebauliche_entwicklung?SERVICE=WMS&REQUEST=GetCapabilities) |
| 43 | Oberflächentemperatur (2022, Raster) | Oberfläche/Klima | urbane Wärmeinsel | Umweltatlas Berlin – Klimaanalysekarten 2022 | — | — |
| 44 | Versiegelung (2021, unkorrigiertes Raster) | Oberfläche/Klima | urbane Wärmeinsel, Infiltration und Oberflächenbilanz | Umweltatlas Berlin – Versiegelung 2021 | Raster / ATOM | [Quelle](https://gdi.berlin.de/data/ua_versiegelung_2021/atom/) |

## C – Downloads / APIs (2)

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL |
|---:|---|---|---|---|---|---|
| 45 | Zensus 2022 – Gebäude-, Wohnungs- und Bevölkerungsstatistik | Gebäude | Statistische Grundlage für Gebäude, Wohnen, Bevölkerung, Heizungsarten und weitere verfügbare Gitterthemen | Statistisches Bundesamt – Zensus 2022 | — | — |
| 46 | LUP Gebäudealterskarte | Gebäude | Gebäudealterbestimmung | Datenbestand aus anderem Projekt (LUP) | — | — |

## D – Quellenklärung / Zugang (11)

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL |
|---:|---|---|---|---|---|---|
| 47 | Grundwasserstand | Grundwasser | hydraulische Randbedingungen für Simulation | Geoportal Berlin | CSV, Shape | — |
| 48 | Grundwasserfließrichtung | Grundwasser | thermische Fahnenausbreitung, Brunnenanordnung | Geoportal Berlin | Shape, Raster | — |
| 49 | Grundwasserfließgeschwindigkeit | Grundwasser | Transportmodellierung | Geoportal Berlin / Landesmessnetz | Shape, CSV | — |
| 50 | Schichtenaufbau | Geologie | Bohrsimulation / Untergrundmodell | Geoportal Berlin / Geologischer Dienst | Shape, Bohrprofile | — |
| 51 | Wärmeleitfähigkeit λ | Geologie | Untergrundsimulation | Geologischer Dienst / Literatur | Tabelle, GIS | — |
| 52 | hydraulische Leitfähigkeit (kf-Wert) | Geologie | Brunnenleistung | Geoportal / Bohrprofile | Tabelle | — |
| 53 | Lage bestehender Brunnen / geothermische Anlagen | Infrastruktur | Nutzungskonflikte | Landesdaten / Bohrdaten | Shape | — |
| 54 | Ver- und Entsorgungsleitungen | Infrastruktur | Konfliktprüfung | Netzbetreiber / infreSt Leitungsauskunftsportal | — | [Quelle](https://www.infrest.de/) |
| 55 | Abwärmepotenzial (Menge, Temperatur) | Energie | Abwärmenutzung, auch Rechenzentren | Plattform für Abwärme nach Energieeffizienzgesetz | prüfen | [Quelle](https://www.bfee-online.de/BfEE/DE/Effizienzpolitik/Plattform_fuer_Abwaerme/plattform_fuer_abwaerme_node.html) |
| 56 | Rechenzentren (Anschlussleistung, Energieverbrauch) | Energie | Kältelast genauer als nur Lage | Rechenzentrumsregister nach Energieeffizienzgesetz (prüfen, was öffentlich ist) | prüfen | — |
| 57 | Altlasteninformationen | Grundwasser | Eignung geothermischer Nutzung, Restriktionen | interne Projektdaten | CSV? | — |

## E – Abgeleitete Daten / Curation (1)

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL |
|---:|---|---|---|---|---|---|
| 58 | Straßengraph und Hausanschluss je Gebäude (Länge) | Infrastruktur | Netzlast je Abschnitt, Anschlusslängen | abgeleitet aus Detailnetz + Gebäuden (bei mir lokal: 406.375 Gebäude, Mittel 24 m) | PostGIS-Tabellen | — |

## F – Unabhängige Datendienste / zurückgestellt (5)

| Nr. | Parameterbezeichnung | Kategorie | Nutzung / Zweck | Mögliche Datenquelle | Datenformat | URL |
|---:|---|---|---|---|---|---|
| 59 | Rechenzentren (Lage, Betreiber) | Energie | Kältelast, Abwärme | PeeringDB + OpenStreetMap (bei mir 23 Gebäude) | JSON-API | [Quelle](https://www.peeringdb.com/api/fac?country=DE&city__contains=Berlin) |
| 60 | Meteorologische Randbedingungen (HOSTRADA, 11 Variablen) | Oberfläche/Klima | Randbedingung Gebäudesimulation | DWD HOSTRADA / lokales QNAP-Archiv / hostrada4py | NetCDF / Dienstschnittstelle (geplant) | [Quelle](https://opendata.dwd.de/climate_environment/CDC/grids_germany/hourly/hostrada/) |
| 61 | Niederschlag | Oberfläche/Klima | Grundwasserneubildung | DWD | CSV | — |
| 62 | OpenStreetMap (OSM) – Berlin | Geobasisdaten | Generische UTT-Standardquelle (geplant) | — | — | — |
| 63 | Stromnetz / Umspannwerke | Infrastruktur | Stromnetzinfrastruktur | — | — | — |
