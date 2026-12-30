## Unreleased
### Added
-  `Ikigai::CLI`: riga di comando basata su OptionParser. Ogni controller e' un comando, con descrizione e opzioni dichiarate da `desc` e `option`  ( 2026-12-30 ) [ ichelema]
### Changed
-  L'app creata da `ikigai new` usa `Ikigai::CLI` al posto di GLI e prende Ikigai da GitHub: `bundle install` ora funziona  ( 2026-12-30 ) [ ichelema]
-  Una chiave di configurazione mancante solleva `Ikigai::Config::MissingSetting` al posto di `BetterSettings::MissingSetting`  ( 2026-12-30 ) [ ichelema]
-  `log` restituisce un `Ikigai::Logger`, con i metodi debug, info, warn, error, fatal e i relativi predicati  ( 2026-12-30 ) [ ichelema]
-  I messaggi stampati da Ikigai e dall'app di `ikigai new` sono in inglese  ( 2026-12-30 ) [ ichelema]
### Removed
-  Tutte le dipendenze: better_settings, dry-inflector, logger e pastel  ( 2026-12-30 ) [ ichelema]

## 0.1.0 (2026-08-25)
### Added
-  Core del framework estratto da STEG: Application, BaseController, BaseView, BaseModel, Config, Initialization, Log  ( 2026-08-25 ) [ sphynx79]
-  Generatore `ikigai new NOME_APP`: eseguibile exe/ikigai, template dell'app di esempio (comando hello) e spec end-to-end  ( 2026-08-25 ) [ sphynx79]
-  Suite rspec del core con controller e action Switchyard reali, copertura SimpleCov  ( 2026-08-25 ) [ sphynx79]
-  Tooling della gem: rubocop/standard, rake, mise, yard  ( 2026-08-25 ) [ sphynx79]
