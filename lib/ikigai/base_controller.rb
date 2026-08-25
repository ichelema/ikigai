#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Il controller dell'app e' un Organizer (fa `extend Switchyard::Organizer` da solo):
  # `with`/`reduce` arrivano da li', la gem non li definisce. Il `call` di default esegue
  # la pipeline `steps`, controlla l'esito e, se esiste una view `<Nome>View`, la renderizza
  class BaseController
    include Ikigai::Log

    class << self
      # Entry point di default: pipeline -> check_result -> view (se definita)
      #
      # @param env [Hash] enviroment dell'applicazione
      # @return [nil]
      def call(env:)
        result = with(env: env).reduce(steps)
        check_result(result, detail: env.dig(:global_options, :verbose).to_s > "0")
        render(result) if Object.const_defined?(default_view)
        nil
      rescue => e
        msg = e.message + "\n"
        e.backtrace.each { |x| msg += x + "\n" if x.include? Ikigai.root&.basename.to_s }
        log.fatal msg
        exit 1
      end

      # Renderizza la view (dentro Layout se l'app lo definisce in app/views/layout.rb)
      #
      # @param ctx [Object] dati per la view, di norma il context finale della pipeline
      # @param view [String] nome della classe view, default "<Nome>View"
      def render(ctx, view: default_view)
        body = -> { Object.const_get(view).call(ctx) }
        Object.const_defined?(:Layout) ? Layout.call(ctx, &body) : body.call
      end

      # HelloController => "HelloView"
      #
      # @return [String]
      def default_view
        name.delete_suffix("Controller") + "View"
      end

      # Controlla il risultato della pipeline: logga ed esce con 2 su Failure
      #
      # @param result [#failure?, #message] context finale
      # @param detail [Boolean] mostra anche location e detail dell'errore
      def check_result(result, detail: false)
        controller = name.delete_suffix("Controller")
        if result.failure?
          message = if result.message.is_a?(Hash)
            msg = result.message[:message] || ""
            detail ? [msg, result.message[:location], result.message[:detail]].compact.join("\n\n") : msg
          else
            result.message
          end
          log.error "#{controller} => #{message}"
          exit 2
        elsif !result.message.to_s.empty?
          log.info "#{controller} => #{result.message}"
        else
          log.info "#{controller} eseguito correttamente"
        end
      end
    end
  end
end
