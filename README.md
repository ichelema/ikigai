# Ikigai

Micro-framework MVC per applicazioni da terminale: oggi CLI, domani TUI. Non ha
dipendenze: usa solo la standard library di Ruby.

Organizza l'app in controller (pipeline di action Switchyard), view, model SQLite,
con log colorato e configurazione YAML per ambiente.

## Installazione

```ruby
# Gemfile dell'app
gem "ikigai", github: "ichelema/ikigai"
gem "switchyard", "~> 7.0"
```

La gem non e' ancora su rubygems.org. Per avere il comando `ikigai`, installala dal sorgente:
`gem build ikigai.gemspec && gem install ikigai-0.1.0.gem`, oppure nel Gemfile
`gem "ikigai", path: "/percorso/di/Ikigai"`.

## Creare un'app

```bash
ikigai new nome_app
cd nome_app
bundle install
ruby nome_app.rb hello --name Sphynx
```

`ikigai new` (nome in snake_case: `/\A[a-z][a-z0-9_]*\z/`,
non coincidente con una costante di Ruby o dei template: `set`, `data`, `layout`... vengono
rifiutati) copia i template della gem
in `./nome_app/` con il comando `hello` di esempio, `config/config.yml`, `Gemfile`,
`.gitignore` e `.rspec`. Il README dell'app spiega come aggiungere un comando.

## Struttura di un'app

```
nome_app.rb                         entry point (prende il nome dell'app)
app/
  controllers/hello_controller.rb   HelloController < Ikigai::BaseController
  controllers/concerns/*.rb
  actions/hello_actions.rb          module HelloActions: require di actions/hello/**/*.rb
  actions/hello/say_hello.rb        HelloActions::SayHello (extend Switchyard::Action)
  models/*.rb                       < Ikigai::BaseModel
  services/*.rb                     organizer/action riusabili (TUI futura)
  views/layout.rb                   Layout < Ikigai::BaseView, render fa yield
  views/hello_view.rb               HelloView < Ikigai::BaseView, render stampa ctx.greeting
config/config.yml                   defaults + development/production
```

Le classi sotto `app/` sono costanti top-level, senza namespace: il nome viene dal
file (`read_file.rb` => `ReadFile`, con gli acronimi
`API`, `CSRF`, `CSV`, `DB`, `HMAC`, `HTTP`, `JSON`, `OpenSSL`
in maiuscolo: `read_db.rb` => `ReadDB`). Il nome del file non deve coincidere
con una costante di Ruby (`data.rb`, `set.rb`...): l'autoload verrebbe ignorato in silenzio.

## A cosa serve ogni cartella

| Percorso | Contenuto | Quando ci metti un file |
|---|---|---|
| `nome_app.rb` | entry point: avvia `Ikigai::CLI`, che trova i comandi da solo | mai: un nuovo comando e' un nuovo controller |
| `app/controllers/` | un `NomeController < Ikigai::BaseController` per comando: l'Organizer che elenca i `steps` della pipeline | per ogni comando |
| `app/controllers/concerns/` | moduli condivisi tra piu' controller (`include` nel controller) | quando due controller ripetono lo stesso codice |
| `app/actions/` | `nome_actions.rb`: namespace `NomeActions` che fa `require` di `actions/nome/**/*.rb` | uno per comando |
| `app/actions/nome/` | una action Switchyard per file (`NomeActions::Passo`): un solo passo della pipeline, con `expects`/`promises` | per ogni passo del comando |
| `app/models/` | classi `< Ikigai::BaseModel`: accesso a SQLite (`config.database.path`) | quando un comando legge o scrive il database |
| `app/services/` | organizer e action riusabili da piu' comandi o dalla futura TUI, non legati a un controller | quando una pipeline serve a piu' comandi |
| `app/views/` | `Layout` (intestazione, `yield`, chiusura) e una `NomeView` per comando che stampa `ctx` | quando un comando produce output |
| `config/config.yml` | impostazioni per ambiente (`defaults`, `development`, `test`, `production`), lette da `Ikigai::Config` | per ogni valore che cambia tra ambienti |
| `spec/` | test RSpec; `spec_helper.rb` avvia l'app con `APP_ENV=test` | per ogni action o comando |

Nessun `require` nei controller: al boot `Ikigai::Initialization` registra in
`Object.autoload` ogni `*.rb` di primo livello di queste cartelle, quindi una classe
come `ExportCSV` in `app/services/export_csv.rb` è disponibile in tutti i controller
al primo uso. Vincoli: solo i file di primo livello (niente sottocartelle, tranne
`actions/nome/` che viene caricata da `nome_actions.rb`), il nome della classe
deriva dal nome del file, e non deve coincidere con una costante di Ruby
(`data.rb`, `set.rb`...): l'autoload verrebbe ignorato in silenzio.

## Riga di comando

L'entry point dell'app chiama `Ikigai::CLI`:

```ruby
exit Ikigai::CLI.run(ARGV, root: __dir__, version: "0.1.0")
```

Ogni `app/controllers/<nome>_controller.rb` e' il comando `<nome>`. La descrizione e le
opzioni si dichiarano nel controller; gli argomenti di `option` sono quelli di
`OptionParser#on`, piu' `default:` e `required:`:

```ruby
class ReportController < Ikigai::BaseController
  extend Switchyard::Organizer
  include ReportActions

  desc "Stampa il report del giorno"
  option :date, "-d", "--date DATA", "Giorno del report", required: true
  option :copies, "-c", "--copies N", Integer, "Numero di copie", default: 1
  # ...
end
```

Un'action legge il valore con `ctx.env.dig(:command_options, :date)`.

```bash
ruby nome_app.rb --help                  # comandi e opzioni globali
ruby nome_app.rb report --help           # opzioni del comando
ruby nome_app.rb --log debug report --date 30/12/2026
```

Le opzioni globali vanno prima del comando: `-l/--log`, `-e/--environment` (sezione di
`config.yml`, default `APP_ENV` o `development`) e `-v/--verbose` (0|1). Una riga di
comando errata esce con 1, una pipeline fallita con 2.

## Sequenza di boot

`Ikigai::CLI` esegue questi passi. Chi usa un altro parser, per esempio GLI, li chiama da se':

```ruby
require "ikigai"
Ikigai.root = __dir__                            # cartella con app/ e config/
ENV["APP_ENV"] = "development"                    # namespace di config/config.yml
Ikigai::Log.level = "info"
Ikigai::Initialization.call                       # Config.load + autoload di app/**
Ikigai::Application.call(controller: "hello", action: "call", command_options: {name: "mondo"}, global_options: {verbose: "0"})
```

`Ikigai::Application.call(env)` chiama `<Controller>Controller.<action>(env: env)`:
`env[:controller]` e' il nome del comando in snake_case, `env[:action]` di norma `"call"`.

## Controller

Un controller e' un Organizer Switchyard con la pipeline in `steps`:

```ruby
class HelloController < Ikigai::BaseController
  extend Switchyard::Organizer
  extend Switchyard::Prelude::Result
  include HelloActions

  def self.steps
    [
      SayHello # E:[env]  P:[greeting]
    ]
  end

  private_class_method :steps
end
```

Il `call(env:)` di default fa `with(env: env).reduce(steps)`, poi `check_result` e,
se esiste `<Nome>View`, la renderizza col context finale (dentro `Layout` se definito).

`check_result`:

- Success senza messaggio: `log.info "Hello eseguito correttamente"`;
- Success con `ctx.succeed!("msg")`: `log.info "Hello => msg"`;
- Failure: `log.error "Hello => message"` e `exit 2`. Con `global_options[:verbose]`
  maggiore di `"0"` il log mostra anche `location` e `detail`;
- eccezione non catturata da `try!`: `log.fatal` col backtrace filtrato sulle righe
  dell'app e `exit 1`.

## Action

```ruby
module HelloActions
  ##
  # Costruisce il saluto
  #
  # @example promises greeting value
  #     "Ciao mondo"
  class SayHello
    extend Switchyard::Action

    # @expects env [Hash] enviroment dell'applicazione
    expects :env
    # @promises greeting [String] saluto da stampare
    promises :greeting

    executed do |ctx|
      try! do
        ctx.greeting = "Ciao #{ctx.env.dig(:command_options, :name)}"
      end.map_err do |err|
        ctx.fail_and_return!(
          {message: "Non riesco a costruire il saluto",
           detail: err.message,
           location: "#{__FILE__}:#{__LINE__}"}
        )
      end
    end
  end
end
```

L'errore e' sempre un hash a tre chiavi: `message` per l'utente, `detail` con
`err.message`, `location` con file e riga. `include Ikigai::Log` nell'action da' `log`.

## View e Layout

```ruby
class HelloView < Ikigai::BaseView
  def render = puts(ctx.greeting)
end

class Layout < Ikigai::BaseView
  def render
    puts "== #{Ikigai::Config.app.name} =="
    yield
    puts "== fine =="
  end
end
```

`Ikigai::BaseView.call(ctx)` istanzia la view e chiama `render`; il controller
puo' scegliere un'altra view con `render(ctx, view: "AltraView")`.

## Model

```ruby
class Storico < Ikigai::BaseModel
  def ultimi
    connect&.execute("SELECT * FROM storico ORDER BY id DESC LIMIT 10")
  end
end
```

`connect` apre `<root>/<Ikigai::Config.database.path>.db` (SQLite, risultati come
hash); se fallisce ritorna `nil` e spiega il motivo in `message`. La gem `sqlite3`
la porta l'app.

## Log

`include Ikigai::Log` da' `log` privato a livello di classe e di istanza, un Logger
memoizzato per classe (`Ikigai::Logger`). `Ikigai::Log.level=`, `log_destination=` e `formatter=`
aggiornano anche i logger gia' creati. Il formatter di default colora
l'output se la destinazione e' un terminale e `NO_COLOR` non e' impostata:
`dd-mm-yyyy HH:MM:SS --[INFO]-- : msg`; FATAL stampa solo il messaggio.

## Config

`Ikigai::Config` legge `<root>/config/config.yml` nel namespace `ENV["APP_ENV"]`
(tutto il file se non impostato); se il file manca non solleva. Il file passa prima in ERB.

```yaml
defaults: &defaults
  app:
    name: nome_app
  database:
    path: db/nome_app
development:
  <<: *defaults
production:
  <<: *defaults
```

```ruby
Ikigai::Config.app.name        # => "nome_app"
Ikigai::Config.non_esiste      # => Ikigai::Config::MissingSetting
```

## Sviluppo della gem

```bash
mise install
bundle install
bundle exec rake        # rspec + rubocop
mise run check          # idem
RUN_COVERAGE_REPORT=1 bundle exec rspec   # copertura (minimo 90%)
```
