# frozen_string_literal: true

module Laneful
  # Base class for Organization API models. Each field maps to a JSON key; from_hash fills
  # missing values with a zero value (or nil for nullable fields) and to_hash leaves out nil.
  class Resource
    class << self
      def fields
        @fields ||= []
      end

      # Declares a field. type is :string, :integer, :float, :boolean, :cursor, :hash,
      # [:string], [Model] (list), { Model => true } (map of models), { integer: true } or a model class.
      def field(name, type = :string, nullable: false, key: name.to_s)
        fields << [name, type, nullable, key]
        attr_reader name
      end

      # Reads the model from data[key] when the response wraps it, e.g. { "track": { ... } }.
      def unwrap(key)
        @unwrap_key = key
      end

      def from_hash(data)
        data ||= {}
        data = data[@unwrap_key] if @unwrap_key && data[@unwrap_key].is_a?(Hash)
        new(**fields.to_h { |name, type, nullable, key| [name, cast(data[key], type, nullable)] })
      end

      def cast(value, type, nullable)
        return nil if value.nil? && nullable

        case type
        when :string then value.to_s
        when :integer then value.to_i
        when :float then value.to_f
        when :boolean then value == true
        when :cursor then value.nil? || value.to_s.empty? ? nil : value.to_s
        when :hash then value.is_a?(Hash) ? value : {}
        when Array then cast_list(value, type.first)
        when Hash then cast_map(value, type.keys.first)
        else value.is_a?(Hash) ? type.from_hash(value) : nil
        end
      end

      def zero(type, nullable)
        return nil if nullable || type == :cursor

        { string: '', integer: 0, float: 0.0, boolean: false, hash: {} }.fetch(type) do
          case type
          when Array then []
          when Hash then {}
          end
        end
      end

      private

      def cast_list(value, item_type)
        return [] unless value.is_a?(Array)

        value.map { |item| item_type.is_a?(Symbol) ? cast(item, item_type, false) : item_type.from_hash(item) }
      end

      def cast_map(value, item_type)
        return {} unless value.is_a?(Hash)

        value.transform_values do |item|
          item_type.is_a?(Symbol) ? cast(item, item_type, false) : item_type.from_hash(item)
        end
      end
    end

    def initialize(**attrs)
      unknown = attrs.keys - self.class.fields.map(&:first)
      raise ArgumentError, "unknown keyword: #{unknown.join(', ')}" unless unknown.empty?

      self.class.fields.each do |name, type, nullable, _key|
        value = attrs.key?(name) ? attrs[name] : self.class.zero(type, nullable)
        instance_variable_set("@#{name}", value)
      end
    end

    def to_hash
      self.class.fields.each_with_object({}) do |(name, _type, _nullable, key), hash|
        value = public_send(name)
        hash[key] = serialize(value) unless value.nil?
      end
    end
    alias to_h to_hash

    def ==(other)
      other.instance_of?(self.class) && to_hash == other.to_hash
    end
    alias eql? ==

    def hash
      [self.class, to_hash].hash
    end

    private

    def serialize(value)
      case value
      when Resource then value.to_hash
      when Array then value.map { |item| serialize(item) }
      when Hash then value.transform_values { |item| serialize(item) }
      else value
      end
    end
  end

  # Base class for query parameters. Leaves out nil and empty values; repeats array values.
  class QueryParams
    class << self
      def params
        @params ||= []
      end

      def param(name, key: name.to_s)
        params << [name, key]
        attr_reader name
      end
    end

    def initialize(**attrs)
      unknown = attrs.keys - self.class.params.map(&:first)
      raise ArgumentError, "unknown keyword: #{unknown.join(', ')}" unless unknown.empty?

      self.class.params.map(&:first).each { |name| instance_variable_set("@#{name}", attrs[name]) }
    end

    def to_query
      self.class.params.each_with_object({}) do |(name, key), query|
        value = public_send(name)
        next if value.nil? || (value.respond_to?(:empty?) && value.empty?)
        next if key == 'limit' && !value.positive?

        query[key] = value.is_a?(Array) ? value : value.to_s
      end
    end
  end
end
