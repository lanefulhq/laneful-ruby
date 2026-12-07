# frozen_string_literal: true

module Laneful
  # Client for sending email.
  #
  # Create it with your account's sending host (https://your-endpoint.send.laneful.net) and a
  # send_only or full_access API key. Workspaces, domains, lanes and the other organization
  # resources are on OrgClient.
  class Client < BaseClient
    # Sends a single email
    def send_email(email, mail_settings = nil)
      send_emails([email], mail_settings)
    end

    # Sends multiple emails.
    # A 408 timeout means some of the emails may already have been accepted: retry with the same
    # MailSettings idempotency_key so they are not sent twice.
    def send_emails(emails, mail_settings = nil)
      validate_emails!(emails)

      request_data = { 'emails' => emails.map(&:to_hash) }
      request_data['mail_settings'] = mail_settings.to_hash if mail_settings

      request('POST', '/email/send', request_data)
    end

    private

    def validate_emails!(emails)
      raise ValidationException, 'Emails list cannot be empty' if emails.nil? || emails.empty?

      emails.each do |email|
        raise ValidationException, 'All emails must be Email instances' unless email.is_a?(Email)
      end
    end
  end
end
