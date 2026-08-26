# Ikigai

Micro-framework MVC per applicazioni da terminale in Ruby: oggi CLI con GLI, domani TUI.
È distribuito come gem e porta con sé un generatore (`ikigai new NOME`) che crea lo scheletro
di un'applicazione funzionante.

Il framework è nato come cartella `lib/ikigai` dentro il progetto STEG
(`d:\Desktop\STEG\Steg_V3_ruby_4\App`): quel progetto resta il riferimento per lo stile
del codice applicativo, ma qui il codice è stato riscritto e ha i suoi test.

## Struttura del repository

```
ikigai.gemspec              metadati della gem; files = lib/** + exe/** + README/CHANGELOG/LICENSE
Gemfile                     gemspec + gruppo development/test
Rakefile                    task rake: spec, rubocop; default = spec + rubocop
mise.toml                   Ruby 4.0.1 e i task check/spec/rubocop
.rubocop.yml .rspec .yardopts   tooling di sviluppo DELLA GEM (non finisce nelle app generate)

exe/ikigai                  eseguibile: require "ikigai" ed exit Ikigai::Generator.run(ARGV)
lib/ikigai.rb               require delle dipendenze, autoload dei moduli, Ikigai.root e Ikigai.camelize
lib/ikigai/version.rb       Ikigai::VERSION
lib/ikigai/application.rb   dispatch env -> <Nome>Controller
lib/ikigai/base_controller.rb  call di default, check_result, render
lib/ikigai/base_view.rb     view e layout
lib/ikigai/base_model.rb    connessione SQLite
lib/ikigai/config.rb        BetterSettings su config/config.yml
lib/ikigai/initialization.rb   boot: carica la config e registra gli autoload di app/
lib/ikigai/log.rb           logger memoizzato per classe, formatter colorato
lib/ikigai/generator.rb     comando `ikigai new`
lib/ikigai/templates/       file copiati nell'app generata (suffisso .tt o .raw)

spec/spec_helper.rb         SimpleCov opzionale, helper condivisi, reset dello stato globale
spec/ikigai/*_spec.rb       un file per classe del core, più generator_spec.rb
```

Attenzione alla distinzione, è la fonte di equivoci più frequente:

- i file di configurazione nella **radice** (`.rubocop.yml`, `mise.toml`, `Rakefile`, `.yardopts`)
  servono a sviluppare la gem;
- i file in **`lib/ikigai/templates/`** sono quelli che vengono copiati dentro l'applicazione
  quando qualcuno lancia `ikigai new`. L'app generata è volutamente minimale e non contiene
  RuboCop, mise, YARD o Solargraph.

## Come funziona un'applicazione

### Sequenza di boot

L'entry point dell'app (`app/app.rb`) fa, nell'ordine:

```ruby
require "ikigai"
Ikigai.root = File.expand_path("..", __dir__)   # cartella che contiene app/ e config/
ENV["APP_ENV"] = "development"                   # namespace di config/config.yml
Ikigai::Log.level = "info"
Ikigai::Initialization.call                      # Config.load + autoload di app/**
Ikigai::Application.call(env)
```

`Ikigai.root` va assegnato prima di `Initialization.call`, altrimenti il boot solleva un
`RuntimeError` esplicito.

### Flusso di un comando

```
app/app.rb (GLI)
   |  costruisce env = {controller:, action:, command_options:, global_options:}
   v
Ikigai::Application.call(env)
   |  Object.const_get("#{camelize(env[:controller])}Controller").__send__(env[:action], env: env)
   v
<Nome>Controller.call(env:)                     (ereditato da Ikigai::BaseController)
   |  with(env: env).reduce(steps)              <- Organizer Switchyard dell'app
   v
check_result(result, detail:)                   -> log.info | log.error + exit 2
   |
   v
render(result) se esiste <Nome>View             -> Layout.call(ctx) { View.call(ctx) }
```

Un'eccezione non catturata dentro la pipeline arriva al `rescue` di `BaseController.call`,
che logga `fatal` con il backtrace filtrato sulle righe dell'app ed esce con 1.

### Codici di uscita

| Situazione | Uscita |
|---|---|
| pipeline riuscita | 0 |
| `ctx.fail_and_return!` (Failure) | 2 |
| eccezione non gestita | 1 |

## Il core, classe per classe

### `Ikigai` (`lib/ikigai.rb`)

- `Ikigai.root` / `Ikigai.root=` — radice dell'app come `Pathname` assoluto.
- `Ikigai.camelize(name)` — `Dry::Inflector` memoizzato. **Conosce gli acronimi**:
  `camelize("read_db")` restituisce `"ReadDB"`, non `"ReadDb"`.
- Le classi del framework sono in `autoload`, quindi `require "ikigai"` non carica `sqlite3`
  finché non si usa `Ikigai::BaseModel`.

Dipendenze runtime: `better_settings`, `dry-inflector`, `logger`, `pastel`. **Nessuna dipendenza
da Switchyard**: è l'applicazione a scegliere la libreria di pipeline.

### `Ikigai::Application`

```ruby
Application.call(env)         # -> <Nome>Controller.<action>(env: env)
Application.controller(name)  # "read_file" -> ReadFileController; NameError se non esiste
```

Il dispatch è per convenzione sul nome del comando. Non c'è nessun registro da aggiornare.

### `Ikigai::BaseController`

Classe base dei controller. Include `Ikigai::Log`, quindi espone `log` privato.

- `call(env:)` — entry point di default: esegue `with(env: env).reduce(steps)`, chiama
  `check_result` e poi `render` se la view esiste. Restituisce `nil`.
  `with` e `reduce` **non** sono definiti qui: arrivano dall'Organizer che il controller
  dell'app estende (`extend Switchyard::Organizer`).
- `check_result(result, detail: false)` — su `failure?` logga `error` ed esce con 2; su successo
  con messaggio logga `info` col messaggio; altrimenti logga `"<Nome> eseguito correttamente"`.
  Se `result.message` è un `Hash` usa la chiave `:message`; con `detail: true` accoda anche
  `:location` e `:detail`. `detail` è acceso quando `global_options[:verbose]` è maggiore di `"0"`.
- `render(ctx, view: default_view)` — istanzia la view; se esiste una costante `Layout`
  la chiama passando il corpo come blocco.
- `default_view` — `HelloController` produce `"HelloView"`.

### `Ikigai::BaseView`

```ruby
BaseView.call(ctx, &block)   # new(ctx).render(&block)
```

`ctx` è leggibile nella view. `render` non implementato solleva `NotImplementedError`.
Un layout è una view il cui `render` chiama `yield` in mezzo.

### `Ikigai::BaseModel`

`connect` apre `<root>/<Ikigai::Config.database.path>.db` in SQLite, imposta i PRAGMA di
performance e `results_as_hash = true`. Sui soli errori SQLite restituisce `nil` e spiega
il motivo in `message`; gli errori di configurazione (chiave `database` assente) propagano.
La gem `sqlite3` la dichiara l'applicazione, non Ikigai.

### `Ikigai::Config`

Sottoclasse di `BetterSettings`. `Config.load` legge `<root>/config/config.yml` nel namespace
`ENV["APP_ENV"]`, o tutto il file se la variabile non è impostata; se il file manca non solleva
(`optional: true`). Una chiave inesistente solleva `BetterSettings::MissingSetting`, e così anche
un `APP_ENV` che non compare nel file: è un fail-fast voluto.

`Config.load` è cumulativa (fa merge): chiamarla due volte con namespace diversi somma le chiavi.
Nel boot viene chiamata una volta sola.

### `Ikigai::Initialization`

```ruby
DIRS = %w[models models/concerns controllers controllers/concerns actions services views]
```

`call` carica la config e poi registra in `Object.autoload` ogni `*.rb` di prim'ordine dentro
`app/<dir>` per ciascuna di queste cartelle. Le classi dell'app sono quindi **costanti
top-level senza namespace**, e il nome deriva dal file tramite `camelize`.

### `Ikigai::Log`

`include Ikigai::Log` aggiunge un metodo privato `log` sia a livello di classe sia di istanza.
Il logger è memoizzato per classe (`Log.logger_for(klass)`), con `progname` uguale al nome della
classe. Le tre impostazioni globali aggiornano anche i logger già creati:

- `Log.level=` — valida il livello con `Logger::Severity.coerce`, quindi un valore sconosciuto
  solleva `ArgumentError` e lo stato resta invariato; il lettore `Log.level` restituisce un Integer.
- `Log.log_destination=` — `IO` o percorso di file.
- `Log.formatter=` — di default `Log.colored_formatter`, che stampa
  `dd-mm-yyyy HH:MM:SS --[LIVELLO]-- : messaggio` colorato con Pastel; per `FATAL` stampa il solo
  messaggio.

## Il generatore

`exe/ikigai` chiama `Ikigai::Generator.run(ARGV)` e usa il valore restituito come exit status.

`run(["new", nome])` restituisce `1` e scrive su stderr quando:

1. il comando non è `new` o il nome non rispetta `/\A[a-z][a-z0-9_]*\z/`;
2. il modulo corrispondente è riservato — la costante `RESERVED` (`Layout`, `HelloController`,
   `HelloView`, `HelloActions`) o una costante già definita in `Object`. Vengono quindi rifiutati
   nomi come `set`, `data`, `class`, `kernel`, `layout`, che genererebbero un'app rotta;
3. esiste già una cartella con quel nome.

Altrimenti copia `lib/ikigai/templates/` in `./NOME/` e restituisce `0`, stampando
`  create  <path>` per ogni file.

Regola dei suffissi, che il generatore rimuove dal nome di destinazione:

| Suffisso | Trattamento |
|---|---|
| `.tt` | il contenuto passa in ERB con le variabili `name` e `module_name` |
| `.raw` | copia letterale, nessun ERB |

I file vengono scritti con `binwrite`, così su Windows non escono in CRLF e i `.raw` restano
byte per byte identici al template. Il generatore usa solo la standard library.

## L'applicazione generata

```
app/app.rb                          entry point GLI: flag globali, comandi, on_error, pre
app/controllers/hello_controller.rb HelloController: Organizer Switchyard con self.steps
app/controllers/concerns/.keep
app/actions/hello_actions.rb        namespace: require delle action + include Ikigai::Log
app/actions/hello/say_hello.rb      HelloActions::SayHello, una action per file
app/models/.keep
app/services/.keep                  organizer e action riusabili (spazio per la TUI futura)
app/views/layout.rb                 Layout: intestazione, yield, chiusura
app/views/hello_view.rb             HelloView: stampa ctx.greeting
config/config.yml                   defaults + development/test/production
spec/spec_helper.rb                 boot dell'app per i test con APP_ENV "test"
Gemfile  README.md  .gitignore  .rspec
```

Il `Gemfile` generato dichiara `gli`, `ikigai` e `switchyard`, più `debug`, `irb` e `rspec`
nel gruppo `development, :test`.

Dettaglio importante di `app/app.rb`: la riga

```ruby
on_error { |ex| ex.is_a?(SystemExit) ? raise(ex) : true }
```

serve perché `GLI::App#run` fa `rescue Exception`. Senza quella riga l'`exit 2` di `check_result`
verrebbe intercettato da GLI, che stamperebbe `error: exit` e uscirebbe con 1.

### Aggiungere un comando a un'applicazione

1. Dichiara il comando in `app/app.rb` con `command :nome do |c| ... end`; l'action del comando
   chiama sempre `Ikigai::Application.call(@env)`.
2. Crea `app/controllers/nome_controller.rb` con `NomeController < Ikigai::BaseController`,
   `extend Switchyard::Organizer`, `extend Switchyard::Prelude::Result`, `include NomeActions`
   e la pipeline in `self.steps`, dichiarato `private_class_method`.
3. Crea `app/actions/nome_actions.rb` sul modello di `hello_actions.rb`.
4. Metti una action per file in `app/actions/nome/` e, se serve output, la view in
   `app/views/nome_view.rb`.

## Convenzioni di codice

Ogni file Ruby, template inclusi, inizia con tre righe:

```ruby
#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true
```

Commenti, documentazione e messaggi d'errore sono in italiano; i messaggi di commit in inglese.
Stringhe con doppi apici, stile Standard Ruby. Il codice è deliberatamente minimale: niente
astrazioni, opzioni o gestione di casi che nessuno usa.

Le action delle applicazioni seguono il contratto Switchyard: `expects` e `promises` uno per riga,
con il tag YARD `@expects` / `@promises` nel commento immediatamente sopra la chiamata, errori
gestiti con `try!` più `map_err` e `ctx.fail_and_return!` con l'hash a tre chiavi
`message` / `detail` / `location`. Mai un `rescue` nudo dentro una action.

## Toolchain della gem

Runtime dichiarato in `mise.toml` (Ruby 4.0.1). Su questa macchina il binario di mise è
`/e/msys64/home/Sphynx/.local/bin/mise.exe` e non sta nel PATH della shell MSYS2.

```bash
mise exec -- bundle install
mise exec -- bundle exec rspec      # 47 esempi, devono essere tutti verdi
mise exec -- bundle exec rubocop    # deve dare 0 offense
mise exec -- bundle exec rake       # entrambi
mise run check                      # idem, via task mise
RUN_COVERAGE_REPORT=1 mise exec -- bundle exec rspec   # copertura, minimo 90%
```

`mise exec -C <cartella>` cambia anche la directory di lavoro del comando: per generare
un'applicazione fuori dal repository conviene invocare direttamente
`/e/msys64/home/Sphynx/.local/share/mise/installs/ruby/4.0.1/bin/ruby`.

I test del core usano controller e action Switchyard reali, non mock, e verificano le uscite
del processo aspettandosi `SystemExit`. Il test end-to-end del generatore crea un'applicazione
in una cartella temporanea e la lancia in un sottoprocesso con `BUNDLE_GEMFILE` puntato al
`Gemfile` della gem, perché la gem non è pubblicata su rubygems.org.

## Trappole verificate

Sono comportamenti reali, misurati durante lo sviluppo: tenerli presenti prima di "correggere"
il codice che li gestisce.

- **GLI cattura le uscite.** `GLI::App#run` fa `rescue Exception`: senza l'`on_error` del template
  ogni `exit` diventa 1 con un `error: exit` su stderr.
- **`camelize("read_db")` è `"ReadDB"`.** Un comando `read_db` cerca `ReadDBController`.
  `Application` e `Initialization` usano lo stesso metodo, quindi restano coerenti fra loro.
- **`Object.autoload` su una costante già definita è un no-op silenzioso.** Un file
  `app/models/data.rb` non verrà mai caricato, perché `Data` esiste già in Ruby. È il gemello,
  a livello di file, del controllo sui nomi riservati del generatore.
- **Un file con nome non camelizzabile** (`1_foo.rb`) fa fallire il boot di tutti i comandi con
  `NameError: autoload must be constant name`.
- **`better_settings` 1.0.2 non chiude il file YAML** che legge. Su Windows questo impedisce di
  cancellare la cartella temporanea nei test: `spec_helper.rb` chiude gli handle rimasti aperti
  nell'helper `with_tmpdir`.
- **`Pathname` è già caricato in Ruby 4.0.1**, quindi `require "pathname"` è ridondante e RuboCop
  lo segnala.
- Se il generatore fallisce a metà per un errore di I/O, la cartella parziale resta sul disco e
  va cancellata a mano. È una semplificazione accettata.

## Stato

Versione 0.1.0, non pubblicata su rubygems.org (il nome è libero). Repository git locale sul
ramo `main`, senza remote. Per usare la gem in un'applicazione oggi serve
`gem "ikigai", path: "D:/Sviluppo/Ikigai"`, oppure `gem build ikigai.gemspec` seguito da
`gem install ikigai-0.1.0.gem`.
