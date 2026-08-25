#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "open3"

# Il generatore scrive in ./NOME: i test entrano nella tmpdir con Dir.chdir, rspec e' single-thread
# rubocop:disable ThreadSafety/DirChdir
RSpec.describe Ikigai::Generator do
  # Gemfile della gem: fornisce gli, switchyard e ikigai (path locale) all'app generata
  let(:gemfile) { File.expand_path("../../Gemfile", __dir__) }

  # Esegue `ikigai new NOME` dentro `dir`, senza sporcare lo stdout dei test
  def generate(dir, name)
    status = nil
    expect { Dir.chdir(dir) { status = described_class.run(["new", name]) } }.to output(/create  #{name}/).to_stdout
    status
  end

  # Lancia `ruby app/app.rb ARGS` nell'app generata col Gemfile della gem
  def run_app(app, *args)
    out, err, status = Open3.capture3({"BUNDLE_GEMFILE" => gemfile}, RbConfig.ruby, "app/app.rb", *args, chdir: app)
    [out.delete("\r"), err, status]
  end

  describe ".run" do
    it "crea l'albero dell'app espandendo i template ERB e copiando i .raw letteralmente" do
      with_tmpdir do |dir|
        expect(generate(dir, "demo_app")).to eq 0

        app = File.join(dir, "demo_app")
        %w[
          app/app.rb app/controllers/hello_controller.rb app/controllers/concerns/.keep
          app/actions/hello_actions.rb app/actions/hello/say_hello.rb app/models/.keep app/services/.keep
          app/views/layout.rb app/views/hello_view.rb config/config.yml spec/spec_helper.rb
          Gemfile mise.toml README.md .rubocop.yml .rspec .gitignore .yardopts .solargraph.yml
          yard-switchyard.rb solargraph-switchyard.rb yard_templates/default/fulldoc/html/css/common.css
          yard_templates/default/module/html/contract.erb yard_templates/default/module/setup.rb
        ].each { |path| expect(File).to exist(File.join(app, path)), "manca #{path}" }

        leftovers = Dir.glob("**/*", File::FNM_DOTMATCH, base: app).grep(/\.(tt|raw)\z/)
        expect(leftovers).to be_empty
        expect(File.read(File.join(app, "app/app.rb"))).to include("module DemoApp")
        expect(File.read(File.join(app, "config/config.yml"))).to include('name: "demo_app"')
        expect(File.read(File.join(app, ".yardopts"))).to include("--title 'DemoApp'")
        expect(File.read(File.join(app, "yard_templates/default/module/html/contract.erb"))).to include("<%= h tag.name.to_s %>")
        # i .raw sono byte-identici al template e nessun file esce in CRLF
        raw = File.join(described_class::TEMPLATES, "yard_templates/default/module/html/contract.erb.raw")
        expect(File.binread(File.join(app, "yard_templates/default/module/html/contract.erb"))).to eq File.binread(raw)
        expect(File.binread(File.join(app, "app/app.rb"))).not_to include("\r")
      end
    end

    it "rifiuta un nome che collide con una costante di Ruby o dei template" do
      with_tmpdir do |dir|
        Dir.chdir(dir) do
          %w[layout hello_controller class kernel].each do |name|
            expect { expect(described_class.run(["new", name])).to eq 1 }.to output(/#{name} e' riservato/).to_stderr
          end
        end
        expect(Dir.children(dir)).to be_empty
      end
    end

    it "rifiuta un nome non valido: ritorna 1, spiega l'uso e non crea nulla" do
      with_tmpdir do |dir|
        Dir.chdir(dir) do
          ["Demo", "1abc", ""].each do |name|
            expect { expect(described_class.run(["new", name])).to eq 1 }.to output("Uso: ikigai new NOME_APP\n").to_stderr
          end
          expect { expect(described_class.run([])).to eq 1 }.to output(/Uso/).to_stderr
        end
        expect(Dir.children(dir)).to be_empty
      end
    end

    it "rifiuta una cartella gia' esistente" do
      with_tmpdir do |dir|
        Dir.mkdir(File.join(dir, "demo_app"))
        Dir.chdir(dir) do
          expect { expect(described_class.run(["new", "demo_app"])).to eq 1 }.to output(/demo_app esiste gia'/).to_stderr
        end
        expect(Dir.children(File.join(dir, "demo_app"))).to be_empty
      end
    end
  end

  describe "app generata" do
    it "gira end-to-end: saluto dentro il layout, anche con --verbose, e fallisce su comando ignoto" do
      with_tmpdir do |dir|
        generate(dir, "demo_app")
        app = File.join(dir, "demo_app")

        out, err, status = run_app(app, "hello", "--name", "Sphynx")
        expect(status.exitstatus).to eq(0), err
        expect(out).to include("Hello eseguito correttamente")
        expect(out).to match(/== demo_app ==\nCiao Sphynx\n== fine ==\n/)

        out, err, status = run_app(app, "--verbose", "1", "hello")
        expect(status.exitstatus).to eq(0), err
        expect(out).to match(/== demo_app ==\nCiao mondo\n== fine ==\n/)

        _out, _err, status = run_app(app, "nope")
        expect(status.exitstatus).not_to eq 0
      end
    end

    it "porta alla shell exit 2 su Failure ed exit 1 su eccezione, senza l'errore generico di GLI" do
      with_tmpdir do |dir|
        generate(dir, "demo_app")
        app = File.join(dir, "demo_app")
        write_file(app, "app/controllers/boom_controller.rb", <<~RUBY)
          class BoomController < Ikigai::BaseController
            extend Switchyard::Organizer
            extend Switchyard::Prelude::Result
            Fail = Class.new { extend Switchyard::Action; executed { |ctx| ctx.fail_and_return!("Fallito apposta") } }
            def self.steps = [Fail]
          end
        RUBY
        write_file(app, "app/controllers/crash_controller.rb", <<~RUBY)
          class CrashController < Ikigai::BaseController
            extend Switchyard::Organizer
            Crash = Class.new { extend Switchyard::Action; executed { |_ctx| raise "kaboom" } }
            def self.steps = [Crash]
          end
        RUBY
        entry = File.join(app, "app/app.rb")
        expect(File.read(entry)).to include("  pre do"), "ancora del template cambiata: aggiorna il test"
        commands = "  command(:boom) { |c| c.action { Ikigai::Application.call(@env) } }\n" \
          "  command(:crash) { |c| c.action { Ikigai::Application.call(@env) } }\n\n  pre do"
        File.write(entry, File.read(entry).sub("  pre do", commands))

        out, err, status = run_app(app, "boom")
        expect(status.exitstatus).to eq 2
        expect(out).to include("--[ERROR]-- : Boom => Fallito apposta")
        expect(err).not_to include("error:")

        out, err, status = run_app(app, "crash")
        expect(status.exitstatus).to eq 1
        expect(out).to include("kaboom")
        expect(err).not_to include("error:")
      end
    end
  end
end

# rubocop:enable ThreadSafety/DirChdir
