# frozen_string_literal: true

require 'cgi'
require 'json'

module Laneful
  # Shared HTTP handling for Client (sending) and OrgClient (organization API).
  class BaseClient
    include HTTParty

    DEFAULT_TIMEOUT = 30

    # Repeat array keys as workspace_ids=1&workspace_ids=2 (not workspace_ids[]=).
    query_string_normalizer HTTParty::Request::NON_RAILS_QUERY_STRING_NORMALIZER

    attr_reader :base_url, :auth_token, :timeout

    def initialize(base_url, auth_token, timeout: DEFAULT_TIMEOUT)
      @base_url = base_url&.strip
      @auth_token = auth_token&.strip
      @timeout = timeout

      validate_configuration!
    end

    private

    def validate_configuration!
      raise ValidationException, 'Base URL cannot be empty' if base_url.nil? || base_url.empty?

      raise ValidationException, 'Auth token cannot be empty' if auth_token.nil? || auth_token.empty?

      return if base_url.match?(%r{^https?://})

      raise ValidationException, 'Base URL must be a valid HTTP/HTTPS URL'
    end

    def default_headers(with_json: true)
      headers = {
        'Authorization' => "Bearer #{auth_token}",
        'Accept' => 'application/json',
        'User-Agent' => USER_AGENT
      }
      headers['Content-Type'] = 'application/json' if with_json
      headers
    end

    def build_url(path)
      "#{base_url.chomp('/')}/#{API_VERSION}/#{path.sub(%r{\A/}, '')}"
    end

    def encode_path(value)
      CGI.escape(value.to_s).gsub('+', '%20')
    end

    def request(method, path, json = nil, query = nil)
      url = build_url(path)

      options = {
        headers: default_headers(with_json: !json.nil?),
        timeout: timeout
      }
      options[:query] = query unless query.nil? || query.empty?
      options[:body] = json.to_json unless json.nil?

      begin
        response = self.class.send(method.downcase, url, options)
      rescue StandardError => e
        raise HttpException.new("HTTP request failed: #{e.message}", 0, e)
      end

      handle_response(response)
    end

    def handle_response(response)
      case response.code
      when 200, 201, 202, 204
        parse_success_response(response)
      when 404
        raise_not_found(response)
      else
        handle_error_response(response)
      end
    rescue JSON::ParserError => e
      error_message = "Failed to decode JSON response: #{e.message}. " \
                      "Response body: #{truncate_response_body(response.body)}. " \
                      "URL: #{response.request.last_uri}"
      raise HttpException.new(error_message, response.code, e)
    end

    def parse_success_response(response)
      return {} if response.body.nil? || response.body.strip.empty?

      JSON.parse(response.body)
    end

    # A 404 without an API error body likely means a wrong base URL.
    def raise_not_found(response)
      body = begin
        JSON.parse(response.body.to_s)
      rescue JSON::ParserError
        nil
      end
      handle_error_response(response) if api_error_message(body)

      raise HttpException.new(
        "API endpoint not found (404). Check your base URL. Requested: #{response.request.last_uri}",
        response.code
      )
    end

    def handle_error_response(response)
      error_data = parse_error_response(response)
      error_message = api_error_message(error_data) || 'Unknown API error'
      details = error_data['details'] || ''
      full_error = details.empty? ? error_message : "#{error_message} - #{details}"

      raise ApiException.new(
        "API request failed to #{response.request.last_uri}",
        response.code,
        full_error
      )
    end

    # Most errors are {"error": "..."}; request-validation errors and unknown routes on the
    # organization API are {"message": "..."}; a failed lane creation has both, an error code
    # and a message.
    def api_error_message(error_data)
      return nil unless error_data.is_a?(Hash)

      error = error_data['error'].is_a?(String) && !error_data['error'].empty? ? error_data['error'] : nil
      message = error_data['message'].is_a?(String) && !error_data['message'].empty? ? error_data['message'] : nil
      return "#{error}: #{message}" if error && message && error != message

      error || message
    end

    def parse_error_response(response)
      return {} if response.body.nil? || response.body.strip.empty?

      JSON.parse(response.body)
    rescue JSON::ParserError
      { 'error' => 'Invalid JSON response', 'details' => truncate_response_body(response.body) }
    end

    def truncate_response_body(body, max_length: 500)
      return body if body.nil? || body.length <= max_length

      "#{body[0, max_length]}..."
    end
  end
end
