# frozen_string_literal: true

require "date"
require "yaml"

module Htmseek
  module Files
    # The YAML at the start of a Markdown file, between two lines of dashes. It is
    # read as plain values: nothing in it is made into an object or followed
    module FrontMatter
      BLOCK = /\A---[ \t]*\n(?:(.*?)\n)??(?:---|\.\.\.)[ \t]*(?:\n|\z)/m
      MOST  = 64 * 1024 # bytes of YAML

      module_function

      # @param text [String] with "\n" between lines
      # @return [Array(Hash, String)] what it says, keys in lower case, and the text after it.
      #   A head that cannot be read is left in the text
      def split(text)
        head = BLOCK.match(text)
        values = head && load(head[1].to_s)
        values ? [ values, head.post_match ] : [ {}, text ]
      end

      # @return [Hash, nil] nil: this is no head
      def load(yaml)
        return if yaml.bytesize > MOST

        values = YAML.safe_load(yaml, permitted_classes: [ Date, Time ], aliases: false) || {}
        values.transform_keys { it.to_s.downcase } if values.is_a?(Hash)
      rescue StandardError, SystemStackError
        nil # what somebody typed wrong, or meant as an attack
      end
    end
  end
end
