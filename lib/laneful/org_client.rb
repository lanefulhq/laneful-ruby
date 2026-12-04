# frozen_string_literal: true

module Laneful
  # Client for the organization API: workspaces, lanes, tracks, domains, unsubscribe groups,
  # webhooks, bounces and unsubscribes, API keys, usage and deliverability analytics.
  #
  # It needs an api_only, read_only or full_access API key. A key scoped to one workspace can only call
  # that workspace's endpoints.
  class OrgClient < BaseClient
    DEFAULT_BASE_URL = 'https://api.laneful.net'

    # base_url points the client at another host, such as a test server.
    def initialize(auth_token, base_url: DEFAULT_BASE_URL, timeout: DEFAULT_TIMEOUT)
      super(base_url, auth_token, timeout: timeout)
    end

    # List unsubscribe groups for a workspace.
    def list_unsubscribe_groups(workspace_id, params = nil)
      ListUnsubscribeGroupsResponse.from_hash(
        request('GET', "/workspaces/#{workspace_id}/unsubscribe-groups", nil, params&.to_query)
      )
    end

    # Create an unsubscribe group in a workspace.
    def create_unsubscribe_group(workspace_id, name)
      data = request('POST', "/workspaces/#{workspace_id}/unsubscribe-groups", { 'name' => name })
      UnsubscribeGroup.from_hash(data['unsubscribe_group'] || data)
    end

    # Update an unsubscribe group.
    def update_unsubscribe_group(workspace_id, unsubscribe_group_id, name)
      data = request(
        'PATCH',
        "/workspaces/#{workspace_id}/unsubscribe-groups/#{unsubscribe_group_id}",
        { 'name' => name }
      )
      UnsubscribeGroup.from_hash(data['unsubscribe_group'] || data)
    end

    # List sending domains for a workspace.
    def list_domains(workspace_id, params = nil)
      ListDomainsResponse.from_hash(
        request('GET', "/workspaces/#{workspace_id}/domains", nil, params&.to_query)
      )
    end

    # Get a single sending domain by name.
    def get_domain(workspace_id, domain)
      Domain.from_hash(
        request('GET', "/workspaces/#{workspace_id}/domains/#{encode_path(domain)}")
      )
    end

    # Create a sending domain in a workspace.
    def create_domain(workspace_id, create_request)
      Domain.from_hash(
        request('POST', "/workspaces/#{workspace_id}/domains", create_request.to_hash)
      )
    end

    # Update a domain's mutable settings (currently the email track).
    def update_domain(workspace_id, domain, update_request)
      Domain.from_hash(
        request(
          'PATCH',
          "/workspaces/#{workspace_id}/domains/#{encode_path(domain)}",
          update_request.to_hash
        )
      )
    end

    # Check the domain's DNS records now and return the domain with the result. Each DNS record
    # carries a status (verified, missing, invalid or multiple_records). Raises ApiException with
    # status 400 when the domain is not in the workspace, 429 when checks are rate limited, and
    # 503 when DNS lookups are unavailable (retry later).
    def verify_domain(workspace_id, domain)
      Domain.from_hash(
        request('POST', "/workspaces/#{workspace_id}/domains/#{encode_path(domain)}/verify")
      )
    end

    # Delete a sending domain from a workspace.
    def delete_domain(workspace_id, domain)
      SuccessResponse.from_hash(
        request('DELETE', "/workspaces/#{workspace_id}/domains/#{encode_path(domain)}")
      )
    end

    # List domains whose spam complaint ratio reached a critical level.
    def list_domain_spam_ratio_radar(params = nil)
      ListDomainSpamRatioRadarResponse.from_hash(
        request('GET', '/analytics/radar/domain-spam-ratio', nil, params&.to_query)
      )
    end

    # List daily Google Postmaster Tools spam-rate reports.
    def list_google_postmaster_spam_reports(params = nil)
      ListGooglePostmasterSpamReportsResponse.from_hash(
        request('GET', '/analytics/google-postmaster/spam-reports', nil, params&.to_query)
      )
    end

    # List daily Microsoft SNDS reports for the organization's sending IPs.
    def list_snds_reports(params = nil)
      ListSndsReportsResponse.from_hash(
        request('GET', '/analytics/microsoft-snds/reports', nil, params&.to_query)
      )
    end

    # List the organization's workspaces.
    def list_workspaces(params = nil)
      ListWorkspacesResponse.from_hash(request('GET', '/workspaces', nil, params&.to_query))
    end

    # Create a workspace.
    def create_workspace(name)
      Workspace.from_hash(request('POST', '/workspaces', { 'name' => name }))
    end

    # Rename a workspace.
    def update_workspace(workspace_id, name)
      SuccessResponse.from_hash(request('PUT', '/workspaces', { 'workspace_id' => workspace_id, 'name' => name }))
    end

    # Delete a workspace.
    def delete_workspace(workspace_id)
      SuccessResponse.from_hash(request('DELETE', "/workspaces/#{workspace_id}"))
    end

    # List the organization's lanes.
    def list_lanes(params = nil)
      ListLanesResponse.from_hash(request('GET', '/lanes', nil, params&.to_query))
    end

    # Create an IP or relay lane (CreateLaneRequest.ip / .relay) and return its ID.
    def create_lane(create_request)
      request('POST', '/lanes', create_request.to_hash)['lane_id'].to_s
    end

    # Get a lane.
    def get_lane(lane_id)
      Lane.from_hash(request('GET', "/lanes/#{encode_path(lane_id)}"))
    end

    # Delete a lane. Fails with a 400 while a track uses it.
    def delete_lane(lane_id)
      SuccessResponse.from_hash(request('DELETE', "/lanes/#{encode_path(lane_id)}"))
    end

    # List the organization's tracks.
    def list_tracks(params = nil)
      ListTracksResponse.from_hash(request('GET', '/tracks', nil, params&.to_query))
    end

    # Create a track.
    def create_track(create_request)
      Track.from_hash(request('POST', '/tracks', create_request.to_hash))
    end

    # Get a track.
    def get_track(track_id)
      Track.from_hash(request('GET', "/tracks/#{encode_path(track_id)}"))
    end

    # Update a track's title, tags or lanes.
    def update_track(track_id, update_request)
      Track.from_hash(request('PATCH', "/tracks/#{encode_path(track_id)}", update_request.to_hash))
    end

    # Delete a track. Fails with a 400 while an API key or domain uses it.
    def delete_track(track_id)
      SuccessResponse.from_hash(request('DELETE', "/tracks/#{encode_path(track_id)}"))
    end

    # List the lanes of a track.
    def list_track_lanes(track_id, params = nil)
      ListLanesResponse.from_hash(request('GET', "/tracks/#{encode_path(track_id)}/lanes", nil, params&.to_query))
    end

    # Get how many emails the organization sent, per day or month.
    def get_email_usage(params = nil)
      EmailUsage.from_hash(request('GET', '/usage/emails', nil, params&.to_query))
    end

    # Get email event counts (deliveries, bounces, opens, ...), per day or month.
    def get_email_stats(params = nil)
      EmailStats.from_hash(request('GET', '/stats/emails', nil, params&.to_query))
    end

    # List a workspace's webhooks.
    def list_webhooks(workspace_id)
      (request('GET', "/workspaces/#{workspace_id}/webhooks")['webhooks'] || []).map do |webhook|
        WebhookConfig.from_hash(webhook)
      end
    end

    # Create a webhook (at most 5 per workspace). The response carries its signing secret.
    def create_webhook(workspace_id, webhook_request)
      CreateWebhookResponse.from_hash(
        request('POST', "/workspaces/#{workspace_id}/webhooks", webhook_request.to_hash)
      )
    end

    # Get a webhook.
    def get_webhook(workspace_id, webhook_id)
      WebhookConfig.from_hash(request('GET', "/workspaces/#{workspace_id}/webhooks/#{webhook_id}"))
    end

    # Replace a webhook's settings. A nil batch_mode or transformation_type resets it to its default.
    def update_webhook(workspace_id, webhook_id, webhook_request)
      WebhookConfig.from_hash(
        request('PATCH', "/workspaces/#{workspace_id}/webhooks/#{webhook_id}", webhook_request.to_hash)
      )
    end

    # Delete a webhook.
    def delete_webhook(workspace_id, webhook_id)
      SuccessResponse.from_hash(request('DELETE', "/workspaces/#{workspace_id}/webhooks/#{webhook_id}"))
    end

    # Get the secret used to sign a webhook's payloads, for WebhookVerifier.
    def get_webhook_secret(workspace_id, webhook_id)
      request('GET', "/workspaces/#{workspace_id}/webhooks/#{webhook_id}/secret")['signing_secret'].to_s
    end

    # List a workspace's bounces and spam complaints.
    def list_bounces(workspace_id, params = nil)
      ListBouncesResponse.from_hash(request('GET', "/workspaces/#{workspace_id}/bounces", nil, params&.to_query))
    end

    # Remove addresses from a workspace's bounce list so they can be sent to again.
    def delete_bounces(workspace_id, emails)
      SuccessResponse.from_hash(request('DELETE', "/workspaces/#{workspace_id}/bounces", { 'emails' => emails }))
    end

    # List a workspace's unsubscribed addresses.
    def list_unsubscribes(workspace_id, params = nil)
      ListUnsubscribesResponse.from_hash(
        request('GET', "/workspaces/#{workspace_id}/unsubscribes", nil, params&.to_query)
      )
    end

    # Resubscribe addresses in a workspace.
    def delete_unsubscribes(workspace_id, emails)
      SuccessResponse.from_hash(
        request('DELETE', "/workspaces/#{workspace_id}/unsubscribes", { 'emails' => emails })
      )
    end

    # List a workspace's API keys. Their secrets are not returned.
    def list_api_keys(workspace_id)
      (request('GET', "/workspaces/#{workspace_id}/api_keys")['api_keys'] || []).map { |key| ApiKey.from_hash(key) }
    end

    # Create an API key. The returned key's key attribute is the secret, which is only returned here.
    def create_api_key(workspace_id, key_request)
      ApiKey.from_hash(request('POST', "/workspaces/#{workspace_id}/api_keys", key_request.to_hash))
    end

    # Get an API key.
    def get_api_key(workspace_id, api_key_id)
      ApiKey.from_hash(request('GET', "/workspaces/#{workspace_id}/api_keys/#{encode_path(api_key_id)}"))
    end

    # Update an API key's name, track or allowed IPs.
    def update_api_key(workspace_id, api_key_id, key_request)
      ApiKey.from_hash(
        request('PATCH', "/workspaces/#{workspace_id}/api_keys/#{encode_path(api_key_id)}", key_request.to_hash)
      )
    end

    # Delete an API key.
    def delete_api_key(workspace_id, api_key_id)
      SuccessResponse.from_hash(
        request('DELETE', "/workspaces/#{workspace_id}/api_keys/#{encode_path(api_key_id)}")
      )
    end

    # List the deliverability health of every sending domain, worst first.
    def list_domain_fleet_radar(params = nil)
      ListDomainFleetRadarResponse.from_hash(request('GET', '/analytics/radar/domain-fleet', nil, params&.to_query))
    end

    # Get the mail queued for delivery per track and mailbox provider (enterprise only).
    def get_queue_depth(track_id = nil)
      QueueDepth.from_hash(request('GET', '/analytics/queue-depth', nil, track_id ? { 'track_id' => track_id } : nil))
    end

    # List daily Google Postmaster Tools stats per domain.
    def list_google_postmaster_domain_stats(params = nil)
      ListGooglePostmasterDomainStatsResponse.from_hash(
        request('GET', '/analytics/google-postmaster/domain-stats', nil, params&.to_query)
      )
    end

    # List Google's verdicts on the Gmail bulk-sender requirements per domain.
    def list_google_postmaster_compliance_reports(params = nil)
      ListGooglePostmasterComplianceReportsResponse.from_hash(
        request('GET', '/analytics/google-postmaster/compliance-reports', nil, params&.to_query)
      )
    end
  end
end
