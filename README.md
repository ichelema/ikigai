# Ikigai

Micro-framework MVC per applicazioni da terminale: oggi CLI con GLI, domani TUI.
Organizza l'app in controller (pipeline di action Switchyard), view, model SQLite,
con log colorato e configurazione YAML per ambiente.

## Installazione

```ruby
# Gemfile dell'app
gem "ikigai", "~> 0.1"
gem "gli", "~> 2.22"
gem "switchyard", "~> 7.0"
```

Finche' la gem non e' su rubygems.org, installala dal sorgente:
`gem build ikigai.gemspec && gem install ikigai-0.1.0.gem`, oppure nel Gemfile
`gem "ikigai", path: "/percorso/di/Ikigai"`.

## Creare un'app

```bash
ikigai new nome_app
cd nome_app
mise install && bundle install
mise run run -- hello --name Sphynx   # oppure: ruby app/app.rb hello --name Sphynx
```

`ikigai new` (nome in snake_case: `/\A[a-z][a-z0-9_]*\z/`,
non coincidente con una costante di Ruby o dei template: `set`, `data`, `layout`... vengono
rifiutati) copia i template della gem
in `./nome_app/` con il comando `hello` di esempio, `config/config.yml`, `Gemfile`,
`mise.toml`, i dotfile di rubocop/rspec/yard/solargraph e i plugin YARD/Solargraph per
il contratto delle action. Il README dell'app spiega come aggiungere un comando.

## Struttura di un'app

```
app/
  app.rb                            entry point GLI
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
file (`read_file.rb` => `ReadFile`, tramite `Dry::Inflector`, che conosce acronimi
come `DB` e `API`: `read_db.rb` => `ReadDB`). Il nome del file non deve coincidere
con una costante di Ruby (`data.rb`, `set.rb`...): l'autoload verrebbe ignorato in silenzio.

## Sequenza di boot

```ruby
require "ikigai"
Ikigai.root = File.expand_path("..", __dir__)   # cartella con app/ e config/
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
memoizzato per classe. `Ikigai::Log.level=`, `log_destination=` e `formatter=`
aggiornano anche i logger gia' creati. Il formatter di default e' colorato:
`dd-mm-yyyy HH:MM:SS --[INFO]-- : msg`; FATAL stampa solo il messaggio.

## Config

`Ikigai::Config` (BetterSettings) legge `<root>/config/config.yml` nel namespace
`ENV["APP_ENV"]` (tutto il file se non impostato); se il file manca non solleva.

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
Ikigai::Config.non_esiste      # => BetterSettings::MissingSetting
```

## Sviluppo della gem

```bash
mise install
bundle install
bundle exec rake        # rspec + rubocop
mise run check          # idem
RUN_COVERAGE_REPORT=1 bundle exec rspec   # copertura (minimo 90%)
```
