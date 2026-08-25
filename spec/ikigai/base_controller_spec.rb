#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::BaseController do
  let(:env) { {controller: "hello", action: "call", command_options: {name: "mondo"}, global_options: {verbose: "0"}} }

  # Action Switchyard reali usate dai controller di prova
  let(:say_hello) do
    Class.new do
      extend Switchyard::Action

      expects :env
      promises :greeting
      executed { |ctx| ctx.greeting = "Ciao #{ctx.env.dig(:command_options, :name)}" }
    end
  end
  let(:fail_with_hash) do
    Class.new do
      extend Switchyard::Action

      executed { |ctx| ctx.fail_and_return!({message: "Nome mancante", detail: "KeyError: name", location: "say_hello.rb:12"}) }
    end
  end
  let(:fail_with_string) do
    Class.new do
      extend Switchyard::Action

      executed { |ctx| ctx.fail_and_return!("Errore secco") }
    end
  end
  let(:explode) do
    Class.new do
      extend Switchyard::Action

      executed { |_ctx| raise "kaboom" }
    end
  end
  let(:succeed_with_message) do
    Class.new do
      extend Switchyard::Action

      executed { |ctx| ctx.succeed!("Salutato") }
    end
  end

  # Controller come nell'app generata: Organizer con la pipeline in `steps`
  def controller_with(*actions)
    Class.new(described_class) do
      extend Switchyard::Organizer
      extend Switchyard::Prelude::Result

      define_singleton_method(:steps) { actions }
      private_class_method :steps
    end
  end

  before do
    silence_log
    Ikigai.root = File.expand_path("../..", __dir__)
  end

  describe ".call" do
    it "esegue la pipeline, logga il successo e ritorna nil (senza view non solleva)" do
      stub_const("HelloController", controller_with(say_hello))

      expect(HelloController.call(env: env)).to be_nil
      expect(log_output).to include("--[INFO]-- : Hello eseguito correttamente")
    end

    it "renderizza <Nome>View col context della pipeline" do
      stub_const("HelloController", controller_with(say_hello))
      stub_const("HelloView", Class.new(Ikigai::BaseView) { def render = puts(ctx.greeting) })

      expect { HelloController.call(env: env) }.to output("Ciao mondo\n").to_stdout
    end

    it "renderizza la view dentro Layout se definito" do
      stub_const("HelloController", controller_with(say_hello))
      stub_const("HelloView", Class.new(Ikigai::BaseView) { def render = puts(ctx.greeting) })
      stub_const("Layout", Class.new(Ikigai::BaseView) do
        def render
          puts "== #{ctx.env[:controller]} =="
          yield
          puts "== fine =="
        end
      end)

      expect { HelloController.call(env: env) }.to output("== hello ==\nCiao mondo\n== fine ==\n").to_stdout
    end

    it "su Failure con hash logga solo message ed esce con 2" do
      stub_const("HelloController", controller_with(say_hello, fail_with_hash))

      expect { HelloController.call(env: env) }.to raise_error(SystemExit) { |e| expect(e.status).to eq 2 }
      expect(log_output).to include("--[ERROR]-- : Hello => Nome mancante")
      expect(log_output).not_to include("say_hello.rb:12")
      expect(log_output).not_to include("KeyError")
    end

    it "con verbose 1 logga anche location e detail" do
      stub_const("HelloController", controller_with(fail_with_hash))
      verbose = env.merge(global_options: {verbose: "1"})

      expect { HelloController.call(env: verbose) }.to raise_error(SystemExit) { |e| expect(e.status).to eq 2 }
      expect(log_output).to include("Hello => Nome mancante\n\nsay_hello.rb:12\n\nKeyError: name")
    end

    it "su Failure con stringa logga la stringa" do
      stub_const("HelloController", controller_with(fail_with_string))

      expect { HelloController.call(env: env) }.to raise_error(SystemExit) { |e| expect(e.status).to eq 2 }
      expect(log_output).to include("Hello => Errore secco")
    end

    it "su eccezione logga fatal col backtrace filtrato ed esce con 1" do
      stub_const("HelloController", controller_with(explode))

      expect { HelloController.call(env: env) }.to raise_error(SystemExit) { |e| expect(e.status).to eq 1 }
      lines = log_output.lines.map(&:chomp).reject(&:empty?)
      expect(lines.first).to eq "kaboom"
      expect(lines.drop(1)).to include(a_string_including("base_controller_spec.rb"))
      expect(lines.drop(1)).to all(include(Ikigai.root.basename.to_s))
      expect(log_output).not_to include("switchyard-")
    end

    it "su Success con messaggio logga il messaggio" do
      stub_const("HelloController", controller_with(succeed_with_message))

      HelloController.call(env: env)

      expect(log_output).to include("--[INFO]-- : Hello => Salutato")
      expect(log_output).not_to include("eseguito correttamente")
    end

    it "su Success con messaggio nil (skip_remaining!) logga il successo" do
      skip_rest = Class.new do
        extend Switchyard::Action

        executed { |ctx| ctx.skip_remaining! }
      end
      stub_const("HelloController", controller_with(skip_rest, explode))

      expect(HelloController.call(env: env)).to be_nil
      expect(log_output).to include("Hello eseguito correttamente")
    end
  end

  describe ".default_view" do
    it "e' <Nome>View" do
      stub_const("HelloController", controller_with(say_hello))

      expect(HelloController.default_view).to eq "HelloView"
    end
  end

  describe ".render" do
    it "usa la view indicata" do
      stub_const("HelloController", controller_with(say_hello))
      stub_const("AltraView", Class.new(Ikigai::BaseView) { def render = "altra: #{ctx.greeting}" })
      ctx = HelloController.with(env: env).reduce(say_hello)

      expect(HelloController.render(ctx, view: "AltraView")).to eq "altra: Ciao mondo"
    end
  end
end
