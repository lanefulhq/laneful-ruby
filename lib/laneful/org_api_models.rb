# frozen_string_literal: true

module Laneful
  # A DNS record a domain needs. Names and CNAME values are fully qualified and end with a dot;
  # TXT values are the literal record content. purpose is return_path, dkim1, dkim2, dmarc or tracking
  # (the only optional record). For dmarc the value is a suggested record: if the domain already has
  # one, keep it (only one may exist). status (verified, missing, invalid or multiple_records) and
  # reports_to_laneful (dmarc only) are returned only by verify_domain.
  class DnsRecord < Resource
    field :purpose
    field :type
    field :name
    field :value
    field :required, :boolean
    field :verified, :boolean
    field :status, nullable: true
    field :reports_to_laneful, :boolean, nullable: true
  end

  # A workspace of the organization.
  class Workspace < Resource
    field :workspace_id, :integer
    field :name
  end

  # Paginated list of workspaces.
  class ListWorkspacesResponse < Resource
    field :workspaces, [Workspace]
    field :next_cursor, :cursor
  end

  # The IP of an IP lane, assigned by Laneful.
  class IpLane < Resource
    field :ip
  end

  # SMTP relay of a relay lane. Set password when creating a relay lane; the API never returns it.
  class RelayLane < Resource
    field :hostname
    field :username
    field :port, :integer
    field :use_tls, :boolean
    # Set when creating a relay lane; the API never returns it.
    field :password, :string, nullable: true
  end

  # A sending path: a dedicated IP (ip_lane) or an SMTP relay (relay_lane).
  class Lane < Resource
    field :lane_id
    field :organization_id, :integer
    field :created_at, :integer
    field :title
    field :ip_lane, IpLane, nullable: true
    field :relay_lane, RelayLane, nullable: true
  end

  # Paginated list of lanes.
  class ListLanesResponse < Resource
    field :lanes, [Lane]
    field :next_cursor, :cursor
  end

  # A group of lanes that email is sent through. hourly_limit is the most emails the track's IP
  # lanes may send per hour.
  class Track < Resource
    unwrap 'track'
    field :track_id
    field :title
    field :type
    field :tags, [:string]
    field :hourly_limit, :integer
    field :created_at, :integer
  end

  # Paginated list of tracks.
  class ListTracksResponse < Resource
    field :tracks, [Track]
    field :next_cursor, :cursor
  end

  # Emails sent in one day or month (clipped to the requested range).
  class EmailUsageEntry < Resource
    field :start_date
    field :end_date
    field :sent, :integer
  end

  # Emails the organization sent over a range; usage has one entry per day or month, oldest first,
  # including empty ones.
  class EmailUsage < Resource
    field :start_date
    field :end_date
    field :granularity
    field :total_sent, :integer
    field :usage, [EmailUsageEntry]

    def self.from_hash(data)
      usage = super
      usage.instance_variable_set(:@total_sent, ((data || {}).dig('total', 'sent') || 0).to_i)
      usage
    end
  end

  # Email event counts of one day or month, or of the whole range (start_date and end_date are null
  # on totals). Events are counted on the UTC day they happened, so delivered can exceed sent.
  class EmailStatsCounts < Resource
    field :start_date, nullable: true
    field :end_date, nullable: true
    field :sent, :integer
    field :delivered, :integer
    field :hard_bounces, :integer
    field :soft_bounces, :integer
    field :drops, :integer
    field :spam_complaints, :integer
    field :unsubscribes, :integer
    field :opens, :integer
    field :clicks, :integer
  end

  # Email events over a range; stats has one entry per day or month, oldest first.
  class EmailStats < Resource
    field :start_date
    field :end_date
    field :granularity
    field :total, EmailStatsCounts
    field :stats, [EmailStatsCounts]
  end

  # A webhook endpoint of a workspace, managed with the Organization API. transformation_type is
  # laneful, mailgun or sendgrid; an empty event_types subscribes to all events.
  class WebhookConfig < Resource
    unwrap 'webhook'
    field :webhook_id, :integer
    field :workspace_id, :integer
    field :webhook_url
    field :event_types, [:string]
    field :batch_mode, :boolean
    field :transformation_type
    field :created_at, :integer
  end

  # A new webhook and its signing secret, which only create_webhook and get_webhook_secret return.
  class CreateWebhookResponse < Resource
    field :webhook, WebhookConfig
    field :signing_secret
  end

  # A bounce or spam complaint recorded for an address. code is the SMTP code or "spam-complaint";
  # only hard bounces suppress sends; deliverability_issue is true when the sending side caused it.
  class Bounce < Resource
    field :email
    field :code
    field :extended_code
    field :text
    field :is_hard, :boolean
    field :deliverability_issue, :boolean
    field :created_at, :integer
    field :profile_id, :integer, nullable: true
  end

  # Paginated list of bounces.
  class ListBouncesResponse < Resource
    field :bounces, [Bounce]
    field :next_cursor, :cursor
  end

  # An unsubscribed address and the groups it unsubscribed from.
  class Unsubscribe < Resource
    field :email
    field :unsubscribe_groups, [UnsubscribeGroup]
    field :created_at, :integer
  end

  # Paginated list of unsubscribes.
  class ListUnsubscribesResponse < Resource
    field :unsubscribes, [Unsubscribe]
    field :next_cursor, :cursor
  end

  # A workspace API key, used to send email for that workspace. Email sent with it goes through
  # track_id (a domain's email_track_id overrides it); empty allowed_ips allows any IP; key is the secret,
  # returned only by create_api_key.
  class ApiKey < Resource
    unwrap 'api_key'
    field :api_key_id
    field :workspace_id, :integer
    field :name
    field :track_id
    field :allowed_ips, [:string]
    field :created_at, :integer
    field :key, nullable: true
  end

  # Evidence behind a domain's health bands. source is outlook_snds, postmaster_spam, event_spam,
  # soft_bounce_warning, bounce_critical, hard_bounce, dmarc_auth or dmarc_policy; band is critical,
  # watch, healthy or nodata.
  class DomainFleetReason < Resource
    field :source
    field :band
    field :day
    field :value
    field :detail
    field :metric, nullable: true
  end

  # Deliverability health of one sending domain over the radar's window. health is the worst band
  # reached; daily_bands has one band per day, oldest first; workspace_id is null when the domain isn't
  # in a workspace; low_volume means fewer than 100 messages a day.
  class DomainFleetEntry < Resource
    field :domain
    field :workspace_id, :integer, nullable: true
    field :volume, :integer
    field :health
    field :daily_bands, [:string]
    field :reasons, [DomainFleetReason]
    field :low_volume, :boolean
    field :first_in_band_at, nullable: true
    field :computed_at
  end

  # Paginated domain fleet radar, worst band first, then highest volume first.
  class ListDomainFleetRadarResponse < Resource
    field :domains, [DomainFleetEntry]
    field :next_cursor, :cursor
  end

  # Mail of one track queued for delivery; isp is keyed by mailbox provider.
  class TrackQueueDepth < Resource
    field :total, :integer
    field :isp, { integer: true }
  end

  # Mail currently queued for delivery, keyed by track ID. enabled is false when queue depth isn't
  # enabled (enterprise only); complete is false when the counts are a lower bound.
  class QueueDepth < Resource
    field :enabled, :boolean
    field :complete, :boolean
    field :tracks, { TrackQueueDepth => true }
  end

  # Daily Google Postmaster Tools stats for a domain. Rates are percentages (0.05 = 0.05%).
  class GooglePostmasterDomainStats < Resource
    field :workspace_id, :integer
    field :domain
    field :date
    field :spam_rate, :float
    field :delivery_error_rate, :float
    field :reject_low_ip_reputation_rate, :float
    field :reject_low_domain_reputation_rate, :float
    field :reject_ip_in_rbls_rate, :float
    field :reject_spammy_content_rate, :float
    field :reject_bad_ptr_record_rate, :float
    field :reject_bad_attachment_rate, :float
    field :reject_stamp_policy_rate, :float
    field :reject_other_rate, :float
    field :temp_fail_anomalous_traffic_rate, :float
    field :temp_fail_other_rate, :float
    field :spf_success_rate, :float
    field :dkim_success_rate, :float
    field :dmarc_success_rate, :float
    field :tls_outbound_rate, :float
  end

  # Paginated list of Google Postmaster domain stats.
  class ListGooglePostmasterDomainStatsResponse < Resource
    field :domain_stats, [GooglePostmasterDomainStats]
    field :next_cursor, :cursor
  end

  # Google's verdict on one Gmail bulk-sender requirement for a domain, as named by Google (e.g.
  # DMARC_POLICY, COMPLIANT); the overall verdict is the DELIVERABILITY_STATUS requirement.
  class GooglePostmasterComplianceReport < Resource
    field :workspace_id, :integer
    field :domain
    field :date
    field :requirement
    field :status
    field :reason
  end

  # Paginated list of Google Postmaster compliance reports.
  class ListGooglePostmasterComplianceReportsResponse < Resource
    field :compliance_reports, [GooglePostmasterComplianceReport]
    field :next_cursor, :cursor
  end
end

module Laneful
  # Query parameters for listing workspaces; name filters by workspace name.
  class ListWorkspacesParams < QueryParams
    param :cursor
    param :limit
    param :name, key: 'filter[name]'
  end

  # Query parameters for listing lanes; type is "ip" or "relay".
  class ListLanesParams < QueryParams
    param :type
    param :cursor
    param :limit
  end

  # Cursor pagination for endpoints that take only a cursor and a limit.
  class PageParams < QueryParams
    param :cursor
    param :limit
  end

  # Range for email usage and stats. Dates are UTC days (YYYY-MM-DD); granularity is "day" or
  # "month"; empty workspace_ids means the whole organization.
  class TimeSeriesParams < QueryParams
    param :workspace_ids
    param :start_date
    param :end_date
    param :granularity
  end

  # Query parameters for listing bounces; email filters by address.
  class ListBouncesParams < QueryParams
    param :cursor
    param :limit
    param :email
  end

  # Query parameters for listing unsubscribes.
  class ListUnsubscribesParams < QueryParams
    param :cursor
    param :limit
    param :unsubscribe_group_id
  end

  # Query parameters for the domain fleet radar; days is the window, 1 to 7 (default 3).
  class ListDomainFleetRadarParams < QueryParams
    param :days
    param :cursor
    param :limit
  end

  # Query parameters for Google Postmaster domain stats and compliance reports. Dates are UTC
  # days (YYYY-MM-DD). latest_only (compliance reports only) keeps each domain's latest report.
  class GooglePostmasterParams < QueryParams
    param :workspace_ids
    param :domain
    param :start_date
    param :end_date
    param :cursor
    param :limit
    param :latest_only
  end

  # Request body to create a lane: an IP lane (Laneful assigns the IP) or an SMTP relay lane.
  class CreateLaneRequest
    attr_reader :title, :relay_lane

    def self.ip(title)
      new(title)
    end

    # relay must carry the relay's password.
    def self.relay(title, relay)
      new(title, relay)
    end

    def initialize(title, relay_lane = nil)
      @title = title
      @relay_lane = relay_lane
    end

    def to_hash
      return { 'title' => title, 'ip_lane' => {} } if relay_lane.nil?

      { 'title' => title, 'relay_lane' => relay_lane.to_hash }
    end
  end

  # Request body to create a track from existing lanes.
  class CreateTrackRequest < Resource
    field :title
    field :lane_ids, [:string]
    field :tags, [:string]
    field :type

    def initialize(type: 'email', **attrs)
      super
    end
  end

  # Changes to a track; nil fields are left unchanged. tags replaces all tags ([] removes them).
  class UpdateTrackRequest < Resource
    field :title, :string, nullable: true
    field :add_lane_ids, [:string], nullable: true
    field :remove_lane_ids, [:string], nullable: true
    field :tags, [:string], nullable: true
  end

  # Request body to create or update a webhook. An empty event_types subscribes to all events;
  # transformation_type is laneful, mailgun or sendgrid. Updating replaces the whole webhook: a nil
  # batch_mode or transformation_type resets it to false or laneful.
  class WebhookConfigRequest < Resource
    TRANSFORMATION_LANEFUL = 'laneful'
    TRANSFORMATION_MAILGUN = 'mailgun'
    TRANSFORMATION_SENDGRID = 'sendgrid'

    field :webhook_url
    field :event_types, [:string]
    field :batch_mode, :boolean, nullable: true
    field :transformation_type, :string, nullable: true
  end

  # Request body to create or update an API key. Creating needs name and track_id; when
  # updating, nil fields are left unchanged. allowed_ips lists IPv4 addresses or CIDR ranges;
  # [] allows any IP.
  class ApiKeyRequest < Resource
    field :name, :string, nullable: true
    field :track_id, :string, nullable: true
    field :allowed_ips, [:string], nullable: true
  end
end
