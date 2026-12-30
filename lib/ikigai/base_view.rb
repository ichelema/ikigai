#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Una view riceve il context e stampa (CLI) o disegna (TUI). Il Layout e' una view che fa `yield`
  class BaseView
    # @return [Object] dati ricevuti dal controller
    attr_reader :ctx

    # @param ctx [Object] dati per la view
    # @yield corpo da inserire nel layout
    def self.call(ctx, &block)
      new(ctx).render(&block)
    end

    def initialize(ctx)
      @ctx = ctx
    end

    # Da implementare nella view dell'app
    #
    # @raise [NotImplementedError]
    def render
      raise NotImplementedError, "#{self.class}#render is not implemented"
    end
  end
end
